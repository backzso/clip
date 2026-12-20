import AppKit
import XCTest
@testable import ClipApp

@MainActor
final class MenuItemTests: XCTestCase {
    func testShortcutShowsAsWrittenOnEveryKeyboardLayout() {
        // macOS would otherwise move ⌘, to the key in the same place on the current layout (⌘Ö on Turkish Q).
        let item = ClosureMenuItem("Settings…", key: ",", modifiers: .command) {}
        XCTAssertFalse(item.allowsAutomaticKeyEquivalentLocalization)
        XCTAssertEqual(item.keyEquivalent, ",")
        XCTAssertEqual(item.keyEquivalentModifierMask, .command)
    }
}
