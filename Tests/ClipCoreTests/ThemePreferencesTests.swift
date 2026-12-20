import XCTest
@testable import ClipCore

final class ThemePreferencesTests: XCTestCase {
    var defaults: UserDefaults!
    var suiteName: String!

    override func setUp() {
        suiteName = "clip-tests-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
    }

    func testThemeAndOpacityRoundTrip() {
        let store = PreferencesStore(defaults: defaults)
        var preferences = store.load()
        XCTAssertEqual(preferences.theme, .system)
        XCTAssertEqual(preferences.backgroundOpacity, 100)
        preferences.theme = .cyberpunk
        preferences.backgroundOpacity = 70
        store.save(preferences)
        let loaded = store.load()
        XCTAssertEqual(loaded.theme, .cyberpunk)
        XCTAssertEqual(loaded.backgroundOpacity, 70)
        XCTAssertEqual(defaults.string(forKey: "theme"), "cyberpunk")
    }

    func testUnknownThemeFallsBackToSystem() {
        defaults.set("hive", forKey: "theme")
        XCTAssertEqual(PreferencesStore(defaults: defaults).load().theme, .system)
    }

    func testOpacityIsClamped() {
        var preferences = ClipPreferences.standard
        preferences.backgroundOpacity = 10
        XCTAssertEqual(preferences.backgroundOpacity, 40)
        preferences.backgroundOpacity = 120
        XCTAssertEqual(preferences.backgroundOpacity, 100)
        defaults.set(5, forKey: "backgroundOpacity")
        XCTAssertEqual(PreferencesStore(defaults: defaults).load().backgroundOpacity, 40)
    }
}
