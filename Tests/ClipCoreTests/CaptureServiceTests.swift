import XCTest
@testable import ClipCore

final class CaptureServiceTests: StoreTestCase {
    func testStoresCapturesInOrder() throws {
        let (store, _) = try makeStore()
        let pasteboard = FakePasteboard()
        let service = CaptureService(store: store, preferences: { .standard }, pasteboard: pasteboard,
                                     frontmostApp: { ClipSource(bundleIdentifier: "com.apple.TextEdit", name: "TextEdit") },
                                     interval: 0.01)
        let stored = expectation(description: "two stored")
        stored.expectedFulfillmentCount = 2
        stored.assertForOverFulfill = true
        service.onStored = { stored.fulfill() }
        service.start()
        defer { service.stop() }

        pasteboard.copy("bir")
        RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        pasteboard.copy("iki")
        wait(for: [stored], timeout: 5)

        let items = try waitForList(store)
        XCTAssertEqual(items.map(\.preview), ["iki", "bir"])
        XCTAssertEqual(items.first?.source.bundleIdentifier, "com.apple.TextEdit")
    }

    func testExcludedAppsComeFromPreferences() throws {
        let (store, _) = try makeStore()
        let pasteboard = FakePasteboard()
        var frontmost = ClipSource(bundleIdentifier: "com.secret.app", name: "Secret")
        var preferences = ClipPreferences.standard
        preferences.excludedBundleIDs = ["com.secret.app"]
        let service = CaptureService(store: store, preferences: { preferences }, pasteboard: pasteboard,
                                     frontmostApp: { frontmost }, interval: 0.01)
        let stored = expectation(description: "one stored")
        stored.assertForOverFulfill = true
        service.onStored = { stored.fulfill() }
        service.start()
        defer { service.stop() }

        pasteboard.copy("gizli")
        RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        frontmost = ClipSource(bundleIdentifier: "com.apple.TextEdit", name: "TextEdit")
        pasteboard.copy("açık")
        wait(for: [stored], timeout: 5)

        XCTAssertEqual(try waitForList(store).map(\.preview), ["açık"])
    }

    func testKeepsTheEntryLimitAfterEachCopy() throws {
        let (store, _) = try makeStore()
        let pasteboard = FakePasteboard()
        var preferences = ClipPreferences.standard
        preferences.maxItems = 2
        let service = CaptureService(store: store, preferences: { preferences }, pasteboard: pasteboard,
                                     frontmostApp: { .unknown }, interval: 0.01)
        let stored = expectation(description: "three stored")
        stored.expectedFulfillmentCount = 3
        stored.assertForOverFulfill = true
        service.onStored = { stored.fulfill() }
        service.start()
        defer { service.stop() }

        for text in ["bir", "iki", "üç"] {
            pasteboard.copy(text)
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        }
        wait(for: [stored], timeout: 5)

        XCTAssertEqual(try waitForList(store).map(\.preview), ["üç", "iki"])
    }

    /// Reads the store from a synchronous test.
    private func waitForList(_ store: ClipStore) throws -> [ClipSummary] {
        var result: Result<[ClipSummary], Error>?
        let done = expectation(description: "list")
        Task {
            do { result = .success(try await store.list(ClipQuery())) } catch { result = .failure(error) }
            done.fulfill()
        }
        wait(for: [done], timeout: 5)
        return try XCTUnwrap(result).get()
    }
}
