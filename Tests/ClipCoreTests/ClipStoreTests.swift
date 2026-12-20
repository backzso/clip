import XCTest
@testable import ClipCore

/// Builds stores in throwaway directories and clips through the real Classifier.
class StoreTestCase: XCTestCase {
    var directories: [URL] = []
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    func makeStore() throws -> (ClipStore, URL) {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("clip-store-\(UUID().uuidString)")
        directories.append(dir)
        return (try ClipStore(directory: dir), dir)
    }

    override func tearDown() {
        for dir in directories { try? FileManager.default.removeItem(at: dir) }
        directories = []
    }

    func clip(_ reps: [(String, Data)]) -> ClassifiedClip {
        Classifier.classify(PasteboardSnapshot(items: [
            PasteboardSnapshotItem(representations: reps.map { PasteboardRepresentation(type: $0.0, data: $0.1) }),
        ]))!
    }

    func textClip(_ text: String) -> ClassifiedClip {
        clip([("public.utf8-plain-text", Data(text.utf8))])
    }

    func source(_ id: String) -> ClipSource {
        ClipSource(bundleIdentifier: id, name: id.uppercased())
    }

    func fileCount(in dir: URL) -> Int {
        (try? FileManager.default.contentsOfDirectory(atPath: dir.path).count) ?? 0
    }
}

final class ClipStoreTests: StoreTestCase {
    func testRecordThenListNewestFirst() async throws {
        let (store, _) = try makeStore()
        try await store.record(textClip("bir"), source: source("a"), at: t0)
        try await store.record(textClip("iki"), source: source("a"), at: t0 + 1)
        try await store.record(textClip("üç"), source: source("a"), at: t0 + 2)
        let previews = try await store.list(ClipQuery()).map(\.preview)
        XCTAssertEqual(previews, ["üç", "iki", "bir"])
    }

    func testNewCopyGoesFirstEvenIfTheClockWentBack() async throws {
        let (store, _) = try makeStore()
        try await store.record(textClip("önce"), source: source("a"), at: t0 + 100)
        try await store.record(textClip("sonra"), source: source("a"), at: t0)
        let previews = try await store.list(ClipQuery()).map(\.preview)
        XCTAssertEqual(previews, ["sonra", "önce"])
    }

    func testPastedEntryGoesFirstEvenIfTheClockWentBack() async throws {
        let (store, _) = try makeStore()
        let first = try await store.record(textClip("bir"), source: source("a"), at: t0)
        try await store.record(textClip("iki"), source: source("a"), at: t0 + 100)
        try await store.markUsed(first, at: t0 + 50)
        let previews = try await store.list(ClipQuery()).map(\.preview)
        XCTAssertEqual(previews, ["bir", "iki"])
    }

    func testListStopsAtLimitAndKeepsOrder() async throws {
        let (store, _) = try makeStore()
        let first = try await store.record(textClip("bir"), source: source("a"), at: t0)
        try await store.record(textClip("iki"), source: source("a"), at: t0 + 1)
        try await store.record(textClip("üç"), source: source("a"), at: t0 + 2)
        try await store.setPinned(first, true, at: t0 + 3)
        let previews = try await store.list(ClipQuery(limit: 2)).map(\.preview)
        XCTAssertEqual(previews, ["bir", "üç"])
    }

    func testDuplicateContentBumpsCountAndKeepsNewestSource() async throws {
        let (store, _) = try makeStore()
        let first = try await store.record(textClip("aynı"), source: source("A"), at: t0)
        let second = try await store.record(textClip("aynı"), source: source("B"), at: t0 + 5)
        XCTAssertEqual(first, second)
        let count = try await store.count()
        XCTAssertEqual(count, 1)
        let all = try await store.list(ClipQuery())
        let item = try XCTUnwrap(all.first)
        XCTAssertEqual(item.copyCount, 2)
        XCTAssertEqual(item.firstCopiedAt, t0)
        XCTAssertEqual(item.lastCopiedAt, t0 + 5)
        XCTAssertEqual(item.source.bundleIdentifier, "B")
        XCTAssertEqual(item.source.name, "B")
    }

    func testRecopyKeepsNewestRepresentations() async throws {
        let (store, _) = try makeStore()
        let plain = ("public.utf8-plain-text", Data("aynı".utf8))
        let id = try await store.record(clip([plain, ("public.rtf", Data("eski".utf8))]), source: .unknown, at: t0)
        let newer = clip([plain, ("public.rtf", Data("yeni".utf8))])
        try await store.record(newer, source: .unknown, at: t0 + 1)
        let reps = try await store.representations(id)
        XCTAssertEqual(reps, newer.items)
    }

    func testSearchIsTurkishInsensitiveAndRequiresAllTokens() async throws {
        let (store, _) = try makeStore()
        try await store.record(textClip("Şifre kapı"), source: .unknown, at: t0)
        try await store.record(textClip("kapı açık"), source: .unknown, at: t0 + 1)
        try await store.record(textClip("pencere"), source: .unknown, at: t0 + 2)
        let both = try await store.list(ClipQuery(text: "kapi sifre")).map(\.preview)
        XCTAssertEqual(both, ["Şifre kapı"])
        let kapi = try await store.list(ClipQuery(text: "KAPI"))
        XCTAssertEqual(kapi.count, 2)
    }

    func testKindFilter() async throws {
        let (store, _) = try makeStore()
        try await store.record(textClip("metin"), source: .unknown, at: t0)
        try await store.record(textClip("https://backz.dev"), source: .unknown, at: t0 + 1)
        let links = try await store.list(ClipQuery(kind: .link))
        XCTAssertEqual(links.map(\.preview), ["https://backz.dev"])
    }

    func testDetailCapsTextAt20000() async throws {
        let (store, _) = try makeStore()
        let id = try await store.record(textClip(String(repeating: "a", count: 25_000)), source: .unknown, at: t0)
        let found = try await store.detail(id)
        let detail = try XCTUnwrap(found)
        XCTAssertEqual(detail.text?.count, 20_000)
        XCTAssertEqual(detail.remainingCharacters, 5_000)
    }

    func testLargeRepresentationGoesToBlobFile() async throws {
        let (store, dir) = try makeStore()
        let big = Data((0..<300_000).map { UInt8($0 % 251) })
        let input = clip([("public.utf8-plain-text", Data("büyük".utf8)), ("dev.backz.clip.test", big)])
        let id = try await store.record(input, source: .unknown, at: t0)
        XCTAssertEqual(fileCount(in: dir.appendingPathComponent("blobs")), 1)
        let reps = try await store.representations(id)
        XCTAssertEqual(reps, input.items)
    }

    func testReplacedBlobIsRemoved() async throws {
        let (store, dir) = try makeStore()
        let plain = ("public.utf8-plain-text", Data("aynı".utf8))
        try await store.record(clip([plain, ("dev.backz.clip.test", Data(repeating: 1, count: 300_000))]), source: .unknown, at: t0)
        try await store.record(clip([plain, ("dev.backz.clip.test", Data(repeating: 2, count: 300_000))]), source: .unknown, at: t0 + 1)
        XCTAssertEqual(fileCount(in: dir.appendingPathComponent("blobs")), 1)
    }

    func testImageStoresPNGFileAndThumbnail() async throws {
        let (store, _) = try makeStore()
        let png = TestImages.png(width: 300, height: 200)
        let id = try await store.record(clip([("public.png", png)]), source: .unknown, at: t0)
        let found = try await store.detail(id)
        let detail = try XCTUnwrap(found)
        let imageURL = try XCTUnwrap(detail.imageFileURL)
        XCTAssertEqual(try Data(contentsOf: imageURL), png)
        let thumbURL = try XCTUnwrap(detail.summary.thumbnailURL)
        let thumbSize = try XCTUnwrap(ImageNormalizer.pixelSize(of: try Data(contentsOf: thumbURL)))
        XCTAssertEqual(thumbSize.width, 128)
        XCTAssertEqual(detail.summary.metadata.imageWidth, 300)
    }

    func testFileDetailListsURLs() async throws {
        let (store, _) = try makeStore()
        let id = try await store.record(clip([("public.file-url", Data("file:///tmp/a.pdf".utf8))]), source: .unknown, at: t0)
        let found = try await store.detail(id)
        let detail = try XCTUnwrap(found)
        XCTAssertEqual(detail.fileURLs.map(\.path), ["/tmp/a.pdf"])
        XCTAssertNil(detail.text)
    }

    func testMarkUsedMovesToTopAndCounts() async throws {
        let (store, _) = try makeStore()
        let a = try await store.record(textClip("a"), source: .unknown, at: t0)
        try await store.record(textClip("b"), source: .unknown, at: t0 + 1)
        try await store.markUsed(a, at: t0 + 2)
        let all = try await store.list(ClipQuery())
        let top = try XCTUnwrap(all.first)
        XCTAssertEqual(top.id, a)
        XCTAssertEqual(top.copyCount, 2)
        XCTAssertEqual(top.lastCopiedAt, t0 + 2)
    }

    func testReopenKeepsEntries() async throws {
        let (store, dir) = try makeStore()
        try await store.record(textClip("kalıcı"), source: source("x"), at: t0)
        let reopened = try ClipStore(directory: dir)
        let items = try await reopened.list(ClipQuery())
        XCTAssertEqual(items.map(\.preview), ["kalıcı"])
        XCTAssertEqual(items.first?.source.bundleIdentifier, "x")
    }

    func testPermissions() async throws {
        let (store, dir) = try makeStore()
        try await store.record(textClip("gizli"), source: .unknown, at: t0)
        let fm = FileManager.default
        let dirMode = try XCTUnwrap(fm.attributesOfItem(atPath: dir.path)[.posixPermissions] as? NSNumber)
        let dbMode = try XCTUnwrap(fm.attributesOfItem(atPath: dir.appendingPathComponent("clip.sqlite").path)[.posixPermissions] as? NSNumber)
        XCTAssertEqual(dirMode.intValue, 0o700)
        XCTAssertEqual(dbMode.intValue, 0o600)
    }

    func testSearchTenThousandItemsFast() async throws {
        let (store, _) = try makeStore()
        let clips = (0..<10_000).map { (textClip("kelime \($0)"), ClipSource.unknown, t0 + Double($0)) }
        try await store.record(contentsOf: clips)
        let start = Date()
        let found = try await store.list(ClipQuery(text: "kelime 9999"))
        let elapsed = Date().timeIntervalSince(start)
        XCTAssertEqual(found.map(\.preview), ["kelime 9999"])
        XCTAssertLessThan(elapsed, 0.05)
    }
}
