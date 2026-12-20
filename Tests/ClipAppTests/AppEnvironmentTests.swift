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
}
