import XCTest
import ClipCore
@testable import ClipApp

extension HistoryViewModel {
    /// Waits for the list and preview loads started so far.
    func settle() async {
        await listTask?.value
        await detailTask?.value
    }
}

@MainActor
final class HistoryViewModelTests: XCTestCase {
    var directory: URL!
    var store: ClipStore!

    override func setUp() async throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("clip-vm-\(UUID().uuidString)")
        store = try ClipStore(directory: directory)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: directory)
    }

    @discardableResult
    private func record(_ text: String, _ offset: Double) async throws -> ClipID {
        let snapshot = PasteboardSnapshot(items: [PasteboardSnapshotItem(representations: [
            PasteboardRepresentation(type: "public.utf8-plain-text", data: Data(text.utf8)),
        ])])
        return try await store.record(Classifier.classify(snapshot)!, source: .unknown,
                                      at: Date(timeIntervalSince1970: 1_800_000_000 + offset))
    }

    func testResetSelectsNewestAndClearsSearch() async throws {
        try await record("eski", 0)
        try await record("yeni", 1)
        let model = HistoryViewModel(store: store)
        model.query = "eski"
        model.kindFilter = .link
        model.reset()
        await model.settle()
        XCTAssertEqual(model.query, "")
        XCTAssertNil(model.kindFilter)
        XCTAssertEqual(model.flatItems.map(\.preview), ["yeni", "eski"])
        XCTAssertEqual(model.selectedItem?.preview, "yeni")
    }

    func testQueryFiltersAndSelectsFirstMatch() async throws {
        try await record("Şifre kapı", 0)
        try await record("pencere", 1)
        let model = HistoryViewModel(store: store)
        model.reset()
        await model.settle()
        model.query = "sifre"
        await model.settle()
        XCTAssertEqual(model.flatItems.map(\.preview), ["Şifre kapı"])
        XCTAssertEqual(model.selectedItem?.preview, "Şifre kapı")
    }

    func testMoveSelectionStopsAtEnds() async throws {
        for (index, text) in ["a", "b", "c"].enumerated() { try await record(text, Double(index)) }
        let model = HistoryViewModel(store: store)
        model.reset()
        await model.settle()
        model.moveSelection(by: -1)
        XCTAssertEqual(model.selectedItem?.preview, "c")
        model.moveSelection(by: 1)
        model.moveSelection(by: 1)
        model.moveSelection(by: 1)
        XCTAssertEqual(model.selectedItem?.preview, "a")
    }

    func testDetailFollowsSelection() async throws {
        try await record("ilk", 0)
        try await record("ikinci", 1)
        let model = HistoryViewModel(store: store)
        model.reset()
        await model.settle()
        model.moveSelection(by: 1)
        await model.settle()
        XCTAssertEqual(model.detail?.text, "ilk")
    }

    func testReloadKeepsSelectionWhenStillListed() async throws {
        try await record("a", 0)
        try await record("b", 1)
        let model = HistoryViewModel(store: store)
        model.reset()
        await model.settle()
        model.moveSelection(by: 1)
        try await record("c", 2)
        model.reload()
        await model.settle()
        XCTAssertEqual(model.flatItems.map(\.preview), ["c", "b", "a"])
        XCTAssertEqual(model.selectedItem?.preview, "a")
    }

    func testCycleKindFilterOrder() {
        let model = HistoryViewModel(store: store)
        var seen: [ClipKind?] = []
        for _ in 0..<5 {
            model.cycleKindFilter()
            seen.append(model.kindFilter)
        }
        XCTAssertEqual(seen, [.text, .image, .file, .link, nil])
    }

    func testSectionsGroupTheList() async throws {
        let pinned = try await record("sabit", 0)
        try await store.setPinned(pinned, true, at: Date(timeIntervalSince1970: 1_800_000_010))
        try await record("normal", 1)
        let model = HistoryViewModel(store: store)
        model.reset()
        await model.settle()
        XCTAssertEqual(model.sections.first?.section, .pinned)
        XCTAssertEqual(model.sections.first?.items.map(\.preview), ["sabit"])
    }

    private func recordFive() async throws {
        for index in 0..<5 { try await record("öğe \(index)", Double(index)) }
    }

    func testListLoadsOnePageThenMoreOnRequest() async throws {
        try await recordFive()
        let model = HistoryViewModel(store: store, pageSize: 2)
        model.reset()
        await model.settle()
        XCTAssertEqual(model.flatItems.map(\.preview), ["öğe 4", "öğe 3"])
        XCTAssertTrue(model.hasMore)
        model.loadMore()
        await model.settle()
        XCTAssertEqual(model.flatItems.map(\.preview), ["öğe 4", "öğe 3", "öğe 2", "öğe 1"])
        XCTAssertTrue(model.hasMore)
        model.loadMore()
        await model.settle()
        XCTAssertEqual(model.flatItems.count, 5)
        XCTAssertFalse(model.hasMore)
        XCTAssertEqual(model.selectedItem?.preview, "öğe 4")
    }

    func testLoadMoreTwiceBeforeTheResultLoadsOnePage() async throws {
        try await recordFive()
        let model = HistoryViewModel(store: store, pageSize: 2)
        model.reset()
        await model.settle()
        model.loadMore()
        model.loadMore()
        await model.settle()
        XCTAssertEqual(model.flatItems.count, 4)
    }

    func testReloadKeepsLoadedPages() async throws {
        try await recordFive()
        let model = HistoryViewModel(store: store, pageSize: 2)
        model.reset()
        await model.settle()
        model.loadMore()
        await model.settle()
        try await record("yeni", 10)
        model.reload()
        await model.settle()
        XCTAssertEqual(model.flatItems.map(\.preview), ["yeni", "öğe 4", "öğe 3", "öğe 2"])
    }

    func testNewSearchStartsFromTheFirstPage() async throws {
        try await recordFive()
        let model = HistoryViewModel(store: store, pageSize: 2)
        model.reset()
        await model.settle()
        model.loadMore()
        await model.settle()
        model.query = "öğe"
        await model.settle()
        XCTAssertEqual(model.flatItems.map(\.preview), ["öğe 4", "öğe 3"])
        XCTAssertTrue(model.hasMore)
    }

    func testPrepareForShowKeepsTheSelection() async throws {
        try await record("eski", 0)
        try await record("yeni", 1)
        let model = HistoryViewModel(store: store)
        model.reset()
        await model.settle()
        model.moveSelection(by: 1)
        let focus = model.focusRequest
        model.prepareForShow()
        await model.settle()
        XCTAssertEqual(model.selectedItem?.preview, "eski")
        XCTAssertEqual(model.focusRequest, focus + 1)
    }

    func testHoverFollowsTheRowUnderThePointer() {
        let model = HistoryViewModel(store: store)
        let first = ClipID(rawValue: 1)
        let second = ClipID(rawValue: 2)
        model.setHovered(first, true)
        model.setHovered(second, true)
        // The first row's exit can arrive after the second row's entry.
        model.setHovered(first, false)
        XCTAssertEqual(model.hoveredID, second)
        model.setHovered(second, false)
        XCTAssertNil(model.hoveredID)
    }

    func testHoverLoadsTheDetailsAndTransformsOfTheRowUnderThePointer() async throws {
        let json = try await record(#"{"a":1}"#, 0)
        let plain = try await record("düz metin", 1)
        let model = HistoryViewModel(store: store)
        model.reload()
        await model.settle()
        XCTAssertEqual(model.selectedID, plain)
        XCTAssertEqual(model.transforms(for: plain), [.encodeBase64, .encodeURL])
        XCTAssertEqual(model.transforms(for: json), [])
        model.setHovered(json, true)
        await model.hoverTask?.value
        XCTAssertEqual(model.transforms(for: json), [.formatJSON, .encodeBase64, .encodeURL])
    }
}
