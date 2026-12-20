import XCTest
@testable import ClipCore

final class ClipStoreMaintenanceTests: StoreTestCase {
    private let day: TimeInterval = 86_400

    private func previews(_ store: ClipStore) async throws -> [String] {
        try await store.list(ClipQuery()).map(\.preview)
    }

    func testPinnedComeFirstInPinOrder() async throws {
        let (store, _) = try makeStore()
        let a = try await store.record(textClip("a"), source: .unknown, at: t0)
        try await store.record(textClip("b"), source: .unknown, at: t0 + 1)
        let c = try await store.record(textClip("c"), source: .unknown, at: t0 + 2)
        try await store.setPinned(a, true, at: t0 + 10)
        try await store.setPinned(c, true, at: t0 + 11)
        let items = try await store.list(ClipQuery())
        XCTAssertEqual(items.map(\.preview), ["a", "c", "b"])
        XCTAssertEqual(items.map(\.isPinned), [true, true, false])
    }

    func testUnpinRestoresDateOrder() async throws {
        let (store, _) = try makeStore()
        let a = try await store.record(textClip("a"), source: .unknown, at: t0)
        try await store.record(textClip("b"), source: .unknown, at: t0 + 1)
        try await store.setPinned(a, true, at: t0 + 10)
        try await store.setPinned(a, false, at: t0 + 11)
        let order = try await previews(store)
        XCTAssertEqual(order, ["b", "a"])
    }

    func testDeleteRemovesRowBlobAndThumbnail() async throws {
        let (store, dir) = try makeStore()
        let id = try await store.record(clip([("public.png", TestImages.png(width: 300, height: 200))]), source: .unknown, at: t0)
        XCTAssertEqual(fileCount(in: dir.appendingPathComponent("blobs")), 1)
        XCTAssertEqual(fileCount(in: dir.appendingPathComponent("thumbs")), 1)
        try await store.delete(id)
        let count = try await store.count()
        XCTAssertEqual(count, 0)
        XCTAssertEqual(fileCount(in: dir.appendingPathComponent("blobs")), 0)
        XCTAssertEqual(fileCount(in: dir.appendingPathComponent("thumbs")), 0)
    }

    func testDeleteKeepsBlobUsedByAnotherEntry() async throws {
        let (store, dir) = try makeStore()
        let shared = ("dev.backz.clip.test", Data(repeating: 7, count: 300_000))
        let first = try await store.record(clip([("public.utf8-plain-text", Data("bir".utf8)), shared]), source: .unknown, at: t0)
        let second = try await store.record(clip([("public.utf8-plain-text", Data("iki".utf8)), shared]), source: .unknown, at: t0 + 1)
        try await store.delete(first)
        XCTAssertEqual(fileCount(in: dir.appendingPathComponent("blobs")), 1)
        let reps = try await store.representations(second)
        XCTAssertEqual(reps.first?.data(forType: "dev.backz.clip.test")?.count, 300_000)
    }

    func testClearUnpinnedKeepsPinned() async throws {
        let (store, _) = try makeStore()
        try await store.record(textClip("a"), source: .unknown, at: t0)
        let b = try await store.record(textClip("b"), source: .unknown, at: t0 + 1)
        try await store.record(textClip("c"), source: .unknown, at: t0 + 2)
        try await store.setPinned(b, true, at: t0 + 3)
        try await store.clearUnpinned()
        let left = try await previews(store)
        XCTAssertEqual(left, ["b"])
    }

    func testRetentionByAgeSkipsPinned() async throws {
        let (store, _) = try makeStore()
        let now = t0 + 40 * day
        let oldPinned = try await store.record(textClip("eski sabit"), source: .unknown, at: t0)
        try await store.record(textClip("eski"), source: .unknown, at: t0 + 1)
        try await store.record(textClip("yeni"), source: .unknown, at: now - 60)
        try await store.setPinned(oldPinned, true, at: t0 + 2)
        let deleted = try await store.applyRetention(maxAge: 30 * day, maxItems: 5_000, now: now)
        XCTAssertEqual(deleted, 1)
        let left = try await previews(store)
        XCTAssertEqual(left, ["eski sabit", "yeni"])
    }

    func testRetentionByCountKeepsNewestAndPinned() async throws {
        let (store, _) = try makeStore()
        let p1 = try await store.record(textClip("sabit 1"), source: .unknown, at: t0 - 20)
        let p2 = try await store.record(textClip("sabit 2"), source: .unknown, at: t0 - 10)
        try await store.setPinned(p1, true, at: t0)
        try await store.setPinned(p2, true, at: t0 + 1)
        for i in 0..<7 {
            try await store.record(textClip("öğe \(i)"), source: .unknown, at: t0 + Double(i))
        }
        let deleted = try await store.applyRetention(maxAge: 365 * day, maxItems: 5, now: t0 + 7)
        XCTAssertEqual(deleted, 2)
        let left = try await previews(store)
        XCTAssertEqual(left, ["sabit 1", "sabit 2", "öğe 6", "öğe 5", "öğe 4", "öğe 3", "öğe 2"])
    }

    func testRetentionByCountKeepsTheLatestCopyEvenIfTheClockWentBack() async throws {
        let (store, _) = try makeStore()
        try await store.record(textClip("önce"), source: source("a"), at: t0 + 100)
        try await store.record(textClip("sonra"), source: source("a"), at: t0)
        try await store.applyRetention(maxAge: 1_000_000_000, maxItems: 1, now: t0 + 200)
        let previews = try await store.list(ClipQuery()).map(\.preview)
        XCTAssertEqual(previews, ["sonra"])
    }

    func testRetentionWithNothingToDeleteReturnsZero() async throws {
        let (store, _) = try makeStore()
        try await store.record(textClip("a"), source: .unknown, at: t0)
        let deleted = try await store.applyRetention(maxAge: 30 * day, maxItems: 5_000, now: t0 + 1)
        XCTAssertEqual(deleted, 0)
    }
}
