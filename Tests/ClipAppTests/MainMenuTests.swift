import AppKit
import XCTest
@testable import ClipApp

/// Clip shows no menu bar, but macOS sends the editing shortcuts to text fields through the main menu.
@MainActor
final class MainMenuTests: XCTestCase {
    func testEditingShortcutsReachTheFocusedTextField() throws {
        let expected: [(String, NSEvent.ModifierFlags, String)] = [
            ("a", .command, "selectAll:"),
            ("x", .command, "cut:"),
            ("c", .command, "copy:"),
            ("v", .command, "paste:"),
            ("z", .command, "undo:"),
            ("z", [.command, .shift], "redo:"),
            ("w", .command, "performClose:"),
        ]
        let items = MainMenu.make().items.flatMap { $0.submenu?.items ?? [] }
        for (key, modifiers, action) in expected {
            let item = try XCTUnwrap(items.first {
                $0.keyEquivalent == key && $0.keyEquivalentModifierMask == modifiers
            }, "no item for \(key)")
            XCTAssertEqual(item.action.map(NSStringFromSelector), action)
            XCTAssertNil(item.target, "\(action) must go to whatever has the focus")
        }
    }
}
