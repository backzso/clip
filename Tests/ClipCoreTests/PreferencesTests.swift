import XCTest
@testable import ClipCore

final class PreferencesTests: XCTestCase {
    var defaults: UserDefaults!
    var suiteName: String!

    override func setUp() {
        suiteName = "clip-tests-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
    }

    func testEmptyDefaultsLoadSpecValues() {
        let p = PreferencesStore(defaults: defaults).load()
        XCTAssertEqual(p.retentionDays, 30)
        XCTAssertEqual(p.maxItems, 5_000)
        XCTAssertTrue(p.autoPaste)
        XCTAssertTrue(p.showMenuBarIcon)
        XCTAssertNil(p.customHotKey)
        XCTAssertFalse(p.hasCompletedOnboarding)
        XCTAssertEqual(p.excludedBundleIDs, ClipPreferences.defaultExcludedBundleIDs)
    }

    func testDefaultExcludedAppsIncludePasswordManagers() {
        for id in ["com.apple.keychainaccess", "com.apple.Passwords", "com.1password.1password",
                   "com.agilebits.onepassword7", "com.bitwarden.desktop", "com.kaspersky.kpm"] {
            XCTAssertTrue(ClipPreferences.defaultExcludedBundleIDs.contains(id), id)
        }
    }

    func testRoundTrip() {
        let store = PreferencesStore(defaults: defaults)
        var p = ClipPreferences.standard
        p.retentionDays = 7
        p.maxItems = 500
        p.excludedBundleIDs = ["a.b"]
        p.autoPaste = false
        p.showMenuBarIcon = false
        p.customHotKey = HotKeyCombo(keyCode: 8, modifiers: 768)
        p.hasCompletedOnboarding = true
        store.save(p)
        XCTAssertEqual(PreferencesStore(defaults: defaults).load(), p)
    }

    func testMissingKeysFallBackToStandard() {
        defaults.set(7, forKey: "retentionDays")
        let p = PreferencesStore(defaults: defaults).load()
        XCTAssertEqual(p.retentionDays, 7)
        XCTAssertEqual(p.maxItems, 5_000)
        XCTAssertTrue(p.autoPaste)
    }

    func testCorruptHotKeyDataLoadsNil() {
        defaults.set(Data("not json".utf8), forKey: "customHotKey")
        XCTAssertNil(PreferencesStore(defaults: defaults).load().customHotKey)
    }

    func testExcludingAnAppTwiceKeepsOneEntry() {
        let preferences = ClipPreferences.standard.excludingApp("com.apple.TextEdit").excludingApp("com.apple.TextEdit")
        XCTAssertEqual(preferences.excludedBundleIDs.filter { $0 == "com.apple.TextEdit" }.count, 1)
        XCTAssertEqual(preferences.excludedBundleIDs.count, ClipPreferences.defaultExcludedBundleIDs.count + 1)
    }

    func testDefaultComboIsCommandShift() {
        XCTAssertEqual(HotKeyCombo.defaultCombo(vKeyCode: 9), HotKeyCombo(keyCode: 9, modifiers: 768))
    }
}
