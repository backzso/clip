import XCTest
import ClipCore
@testable import ClipApp

@MainActor
final class AppEnvironmentTests: XCTestCase {
    func testApplySavesAndNotifiesOnlyOnChange() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("clip-env-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        let suite = "clip-tests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let environment = AppEnvironment(store: try ClipStore(directory: directory),
                                         preferences: PreferencesStore(defaults: defaults))
        var changes: [(old: ClipPreferences, new: ClipPreferences)] = []
        environment.onChange = { changes.append((old: $0, new: $1)) }

        var updated = environment.current
        updated.retentionDays = 7
        environment.apply(updated)
        environment.apply(updated)

        XCTAssertEqual(changes.count, 1)
        XCTAssertEqual(changes.first?.old.retentionDays, 30)
        XCTAssertEqual(changes.first?.new.retentionDays, 7)
        XCTAssertEqual(environment.current.retentionDays, 7)
        XCTAssertEqual(PreferencesStore(defaults: defaults).load().retentionDays, 7)
    }

    private func makeEnvironment() throws -> AppEnvironment {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("clip-env-\(UUID().uuidString)")
        addTeardownBlock { try? FileManager.default.removeItem(at: directory) }
        let suite = "clip-tests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        addTeardownBlock { defaults.removePersistentDomain(forName: suite) }
        return AppEnvironment(store: try ClipStore(directory: directory), preferences: PreferencesStore(defaults: defaults))
    }

    @discardableResult
    private func record(_ text: String, in environment: AppEnvironment, at date: Date) async throws -> ClipID {
        let snapshot = PasteboardSnapshot(items: [PasteboardSnapshotItem(representations: [
            PasteboardRepresentation(type: "public.utf8-plain-text", data: Data(text.utf8)),
        ])])
        return try await environment.store.record(Classifier.classify(snapshot)!, source: .unknown, at: date)
    }

    func testClearHistoryKeepsPinnedAndNotifies() async throws {
        let environment = try makeEnvironment()
        let pinned = try await record("sabit", in: environment, at: Date())
        try await environment.store.setPinned(pinned, true, at: Date())
        try await record("geçici", in: environment, at: Date())
        var notified = 0
        environment.onHistoryChanged = { notified += 1 }
        await environment.clearHistory()
        let left = try await environment.store.list(ClipQuery()).map(\.preview)
        XCTAssertEqual(left, ["sabit"])
        XCTAssertEqual(notified, 1)
    }

    func testRetentionNotifiesOnlyWhenSomethingWasRemoved() async throws {
        let environment = try makeEnvironment()
        try await record("yeni", in: environment, at: Date())
        var notified = 0
        environment.onHistoryChanged = { notified += 1 }
        await environment.applyRetention()
        XCTAssertEqual(notified, 0)
        try await record("eski", in: environment, at: Date(timeIntervalSinceNow: -40 * 86_400))
        await environment.applyRetention()
        XCTAssertEqual(notified, 1)
        let left = try await environment.store.list(ClipQuery()).map(\.preview)
        XCTAssertEqual(left, ["yeni"])
    }
}
