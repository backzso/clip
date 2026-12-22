import AppKit
import XCTest
import ClipCore
@testable import ClipApp

extension PasteCoordinator {
    func settle() async {
        await pending?.value
    }
}

@MainActor
final class PasteCoordinatorTests: XCTestCase {
    var directory: URL!
    var store: ClipStore!
    var pasteboard: NSPasteboard!
    var model: HistoryViewModel!
    var preferences = ClipPreferences.standard
    var trusted = true
    var hidden = 0
    var posted = 0
    var permissionRequests = 0
    var target: String? = "com.apple.Notes"
    var ignoredWhilePasteboardHeld: [String?] = []
    var toasts: [String] = []
    var opened: [URL] = []
    var revealed: [[URL]] = []

    override func setUp() async throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("clip-paste-\(UUID().uuidString)")
        store = try ClipStore(directory: directory)
        pasteboard = NSPasteboard(name: .init("clip-tests-\(UUID().uuidString)"))
        model = HistoryViewModel(store: store)
    }

    override func tearDown() async throws {
        pasteboard.releaseGlobally()
        try? FileManager.default.removeItem(at: directory)
    }

    private func makeCoordinator() -> PasteCoordinator {
        PasteCoordinator(
            store: store, model: model, pasteboard: pasteboard,
            preferences: { [unowned self] in self.preferences },
            ignoreCurrentChange: { [unowned self] in
                self.ignoredWhilePasteboardHeld.append(self.pasteboard.string(forType: .string))
            },
            hidePanel: { [unowned self] in self.hidden += 1 },
            targetBundleID: { [unowned self] in self.target },
            isTrusted: { [unowned self] in self.trusted },
            postPaste: { [unowned self] in self.posted += 1 },
            requestPermission: { [unowned self] in self.permissionRequests += 1 },
            toast: { [unowned self] in self.toasts.append($0) },
            openURL: { [unowned self] in self.opened.append($0) },
            revealInFinder: { [unowned self] in self.revealed.append($0) }
        )
    }

    @discardableResult
    private func record(_ text: String, _ offset: Double, rtf: Bool = false) async throws -> ClipID {
        var reps = [PasteboardRepresentation(type: "public.utf8-plain-text", data: Data(text.utf8))]
        if rtf { reps.append(PasteboardRepresentation(type: "public.rtf", data: Data("{\\rtf1\\ansi \(text)}".utf8))) }
        let clip = Classifier.classify(PasteboardSnapshot(items: [PasteboardSnapshotItem(representations: reps)]))!
        return try await store.record(clip, source: .unknown, at: Date(timeIntervalSince1970: 1_800_000_000 + offset))
    }

    private func loadModel() async {
        model.reset()
        await model.settle()
    }

    func testPasteWritesHidesThenPostsCommandV() async throws {
        try await record("merhaba", 0, rtf: true)
        await loadModel()
        let coordinator = makeCoordinator()
        XCTAssertTrue(coordinator.handle(.paste(.original)))
        await coordinator.settle()
        XCTAssertEqual(pasteboard.string(forType: .string), "merhaba")
        XCTAssertNotNil(pasteboard.data(forType: .rtf))
        XCTAssertEqual(ignoredWhilePasteboardHeld, ["merhaba"], "the write must be ignored after it is made")
        XCTAssertEqual(hidden, 1)
        XCTAssertEqual(posted, 1)
        XCTAssertEqual(toasts, [])
        let first = try await store.list(ClipQuery()).first
        XCTAssertEqual(first?.copyCount, 2)
    }

    func testPasteWithoutPermissionShowsHint() async throws {
        try await record("merhaba", 0)
        await loadModel()
        trusted = false
        let coordinator = makeCoordinator()
        _ = coordinator.handle(.paste(.original))
        await coordinator.settle()
        XCTAssertEqual(posted, 0)
        XCTAssertEqual(toasts, ["Copied. Press ⌘V to paste."])
        XCTAssertEqual(pasteboard.string(forType: .string), "merhaba")
    }

    func testAutoPasteOffShowsHint() async throws {
        try await record("merhaba", 0)
        await loadModel()
        preferences.autoPaste = false
        let coordinator = makeCoordinator()
        _ = coordinator.handle(.paste(.original))
        await coordinator.settle()
        XCTAssertEqual(posted, 0)
        XCTAssertEqual(toasts, ["Copied. Press ⌘V to paste."])
    }

    func testPasteWithoutPermissionAsksOncePerTargetApp() async throws {
        try await record("merhaba", 0)
        await loadModel()
        trusted = false
        let coordinator = makeCoordinator()
        for _ in 0..<2 {
            _ = coordinator.handle(.paste(.original))
            await coordinator.settle()
            await model.settle()
        }
        XCTAssertEqual(permissionRequests, 1)
        target = "com.apple.TextEdit"
        _ = coordinator.handle(.paste(.original))
        await coordinator.settle()
        XCTAssertEqual(permissionRequests, 2)
        XCTAssertEqual(pasteboard.string(forType: .string), "merhaba")
    }

    func testNoPermissionRequestWhenAutoPasteIsOffOrOnlyCopying() async throws {
        try await record("merhaba", 0)
        await loadModel()
        trusted = false
        let coordinator = makeCoordinator()
        _ = coordinator.handle(.copyOnly)
        await coordinator.settle()
        await model.settle()
        preferences.autoPaste = false
        _ = coordinator.handle(.paste(.original))
        await coordinator.settle()
        XCTAssertEqual(permissionRequests, 0)
    }

    func testPlainTextPasteDropsFormatting() async throws {
        try await record("kalın", 0, rtf: true)
        await loadModel()
        let coordinator = makeCoordinator()
        _ = coordinator.handle(.paste(.plainText))
        await coordinator.settle()
        XCTAssertEqual(pasteboard.string(forType: .string), "kalın")
        XCTAssertNil(pasteboard.data(forType: .rtf))
        XCTAssertEqual(posted, 1)
    }

    func testCopyOnlyDoesNotPaste() async throws {
        try await record("merhaba", 0)
        await loadModel()
        let coordinator = makeCoordinator()
        _ = coordinator.handle(.copyOnly)
        await coordinator.settle()
        XCTAssertEqual(pasteboard.string(forType: .string), "merhaba")
        XCTAssertEqual(posted, 0)
        XCTAssertEqual(hidden, 1)
        XCTAssertEqual(toasts, ["Copied"])
    }

    func testPasteIndexUsesVisibleOrder() async throws {
        for (index, text) in ["bir", "iki", "üç"].enumerated() { try await record(text, Double(index)) }
        await loadModel()
        let coordinator = makeCoordinator()
        _ = coordinator.handle(.pasteIndex(1))
        await coordinator.settle()
        XCTAssertEqual(pasteboard.string(forType: .string), "iki")
    }

    func testPasteIndexOutOfRangeDoesNothing() async throws {
        try await record("bir", 0)
        await loadModel()
        let coordinator = makeCoordinator()
        XCTAssertTrue(coordinator.handle(.pasteIndex(8)))
        await coordinator.settle()
        XCTAssertEqual(hidden, 0)
        XCTAssertEqual(posted, 0)
    }

    func testTogglePinPinsSelectedAndKeepsSelection() async throws {
        try await record("a", 0)
        try await record("b", 1)
        await loadModel()
        model.moveSelection(by: 1)
        let coordinator = makeCoordinator()
        _ = coordinator.handle(.togglePin)
        await coordinator.settle()
        await model.settle()
        XCTAssertEqual(model.flatItems.map(\.preview), ["a", "b"])
        XCTAssertEqual(model.selectedItem?.preview, "a")
        XCTAssertEqual(model.selectedItem?.isPinned, true)
    }

    func testDeleteRemovesAndSelectsNext() async throws {
        for (index, text) in ["a", "b", "c"].enumerated() { try await record(text, Double(index)) }
        await loadModel()
        model.moveSelection(by: 1) // b
        let coordinator = makeCoordinator()
        _ = coordinator.handle(.delete)
        await coordinator.settle()
        await model.settle()
        XCTAssertEqual(model.flatItems.map(\.preview), ["c", "a"])
        XCTAssertEqual(model.selectedItem?.preview, "a")
    }

    func testDeleteLastSelectsPrevious() async throws {
        for (index, text) in ["a", "b", "c"].enumerated() { try await record(text, Double(index)) }
        await loadModel()
        model.moveSelection(by: 2) // a, the last row
        let coordinator = makeCoordinator()
        _ = coordinator.handle(.delete)
        await coordinator.settle()
        await model.settle()
        XCTAssertEqual(model.flatItems.map(\.preview), ["c", "b"])
        XCTAssertEqual(model.selectedItem?.preview, "b")
    }

    func testPanelCommandsAreLeftToThePanel() {
        let coordinator = makeCoordinator()
        for command in [PanelCommand.moveSelection(1), .escape, .cycleKindFilter, .openSettings] {
            XCTAssertFalse(coordinator.handle(command), "\(command)")
        }
    }

    func testOpenLinkAndRevealFilesOfTheGivenEntry() async throws {
        try await record("https://backz.dev", 0)
        let fileClip = Classifier.classify(PasteboardSnapshot(items: [PasteboardSnapshotItem(representations: [
            PasteboardRepresentation(type: "public.file-url", data: Data("file:///tmp/a.pdf".utf8)),
        ])]))!
        try await store.record(fileClip, source: .unknown, at: Date(timeIntervalSince1970: 1_800_000_010))
        await loadModel()
        let coordinator = makeCoordinator()
        let link = try XCTUnwrap(model.flatItems.first { $0.kind == .link })
        let file = try XCTUnwrap(model.flatItems.first { $0.kind == .file })
        coordinator.perform(.openLink, on: link)
        XCTAssertEqual(opened, [URL(string: "https://backz.dev")!])
        model.selectedID = link.id
        coordinator.perform(.revealInFinder, on: file)
        await coordinator.settle()
        XCTAssertEqual(revealed.map { $0.map(\.path) }, [["/tmp/a.pdf"]])
    }

    func testTogglePinActsOnTheGivenItem() async throws {
        try await record("eski", 0)
        try await record("yeni", 1)
        await loadModel()
        let coordinator = makeCoordinator()
        let eski = try XCTUnwrap(model.flatItems.first { $0.preview == "eski" })
        coordinator.perform(.togglePin, on: eski)
        await coordinator.settle()
        await model.settle()
        XCTAssertEqual(model.flatItems.map(\.preview), ["eski", "yeni"])
        XCTAssertEqual(model.flatItems.first?.isPinned, true)
        XCTAssertEqual(model.selectedItem?.preview, "yeni")
    }

    func testDeleteOfAnotherRowKeepsTheSelection() async throws {
        for (index, text) in ["a", "b", "c"].enumerated() { try await record(text, Double(index)) }
        await loadModel()
        let coordinator = makeCoordinator()
        let a = try XCTUnwrap(model.flatItems.first { $0.preview == "a" })
        coordinator.perform(.delete, on: a)
        await coordinator.settle()
        await model.settle()
        XCTAssertEqual(model.flatItems.map(\.preview), ["c", "b"])
        XCTAssertEqual(model.selectedItem?.preview, "c")
    }

    func testPasteMovesTheEntryToTheTopForTheNextOpening() async throws {
        // Copied in the past, so the paste (now) is the most recent use.
        try await record("eski", -300_000_000)
        try await record("yeni", -299_999_999)
        await loadModel()
        model.moveSelection(by: 1)
        let coordinator = makeCoordinator()
        _ = coordinator.handle(.paste(.original))
        await coordinator.settle()
        await model.settle()
        XCTAssertEqual(model.flatItems.map(\.preview), ["eski", "yeni"])
        XCTAssertEqual(model.selectedItem?.preview, "eski")
    }

    private let formatted = "{\n  \"b\": 1,\n  \"a\": 2\n}"

    func testTransformShowsTheResultThenReturnPastesIt() async throws {
        try await record(#"{"b":1,"a":2}"#, 0)
        await loadModel()
        let coordinator = makeCoordinator()
        coordinator.perform(.transform(.formatJSON), on: model.flatItems[0])
        await coordinator.settle()
        XCTAssertEqual(model.transformPreview?.text, formatted)
        XCTAssertEqual(hidden, 0)
        XCTAssertEqual(posted, 0)
        XCTAssertNil(pasteboard.string(forType: .string))

        _ = coordinator.handle(.paste(.original))
        await coordinator.settle()
        XCTAssertEqual(pasteboard.string(forType: .string), formatted)
        XCTAssertEqual(ignoredWhilePasteboardHeld, [formatted])
        XCTAssertEqual(hidden, 1)
        XCTAssertEqual(posted, 1)
        let count = try await store.count()
        XCTAssertEqual(count, 1)
    }

    func testCopyWhileAResultIsShownCopiesTheResult() async throws {
        try await record(#"{"b":1,"a":2}"#, 0)
        await loadModel()
        let coordinator = makeCoordinator()
        coordinator.perform(.transform(.formatJSON), on: model.flatItems[0])
        _ = coordinator.handle(.copyOnly)
        await coordinator.settle()
        XCTAssertEqual(pasteboard.string(forType: .string), formatted)
        XCTAssertEqual(posted, 0)
        XCTAssertEqual(toasts, ["Copied"])
    }

    func testCopyRecognizedTextWritesItAsPlainText() async throws {
        let id = try await store.record(ImageFixtures.imageClip(width: 6), source: .unknown, at: Date())
        try await store.setRecognizedText("Fatura 1.250 TL", for: id)
        await loadModel()
        let coordinator = makeCoordinator()
        coordinator.perform(.copyRecognizedText, on: model.flatItems[0])
        await coordinator.settle()
        XCTAssertEqual(pasteboard.string(forType: .string), "Fatura 1.250 TL")
        XCTAssertEqual(ignoredWhilePasteboardHeld, ["Fatura 1.250 TL"])
        XCTAssertEqual(hidden, 1)
        XCTAssertEqual(posted, 0)
        XCTAssertEqual(toasts, ["Copied"])
    }

    @discardableResult
    private func recordFile(_ path: String, _ offset: Double) async throws -> ClipID {
        let clip = Classifier.classify(PasteboardSnapshot(items: [PasteboardSnapshotItem(representations: [
            PasteboardRepresentation(type: "public.file-url", data: Data(URL(fileURLWithPath: path).absoluteString.utf8)),
        ])]))!
        return try await store.record(clip, source: .unknown, at: Date(timeIntervalSince1970: 1_800_000_000 + offset))
    }

    func testPasteSelectionJoinsTheEntriesInOrder() async throws {
        let bir = try await record("bir", 0)
        try await record("iki", 1)
        await loadModel()
        model.toggleInSelection(bir)
        let coordinator = makeCoordinator()
        XCTAssertTrue(coordinator.handle(.paste(.original)))
        await coordinator.settle()
        XCTAssertEqual(pasteboard.string(forType: .string), "iki\nbir")
        XCTAssertEqual(ignoredWhilePasteboardHeld, ["iki\nbir"])
        XCTAssertEqual(posted, 1)
        await model.settle()
        XCTAssertEqual(model.flatItems.map(\.preview), ["bir", "iki"])
        XCTAssertEqual(model.selection, [])
    }

    func testPasteSelectionOfFilesPastesEveryFile() async throws {
        let first = try await recordFile("/tmp/a.pdf", 0)
        try await recordFile("/tmp/b.txt", 1)
        await loadModel()
        model.toggleInSelection(first)
        let coordinator = makeCoordinator()
        _ = coordinator.handle(.paste(.original))
        await coordinator.settle()
        let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL]
        XCTAssertEqual(urls?.map(\.path), ["/tmp/b.txt", "/tmp/a.pdf"])
    }

    func testMixedSelectionJoinsFilePathsIntoTheText() async throws {
        let file = try await recordFile("/tmp/a.pdf", 0)
        try await record("not", 1)
        await loadModel()
        model.toggleInSelection(file)
        let coordinator = makeCoordinator()
        _ = coordinator.handle(.paste(.plainText))
        await coordinator.settle()
        XCTAssertEqual(pasteboard.string(forType: .string), "not\n/tmp/a.pdf")
    }

    func testCopySelectionDoesNotPaste() async throws {
        let bir = try await record("bir", 0)
        try await record("iki", 1)
        await loadModel()
        model.toggleInSelection(bir)
        let coordinator = makeCoordinator()
        _ = coordinator.handle(.copyOnly)
        await coordinator.settle()
        XCTAssertEqual(pasteboard.string(forType: .string), "iki\nbir")
        XCTAssertEqual(posted, 0)
        XCTAssertEqual(toasts, ["Copied"])
    }
}
