import AppKit
import XCTest
@testable import ClipCore

final class HotKeyComboTests: XCTestCase {
    func testFromRequiresCommandOptionOrControl() {
        XCTAssertEqual(HotKeyCombo.from(keyCode: 9, modifiers: [.command, .shift]), HotKeyCombo(keyCode: 9, modifiers: 768))
        XCTAssertEqual(HotKeyCombo.from(keyCode: 8, modifiers: [.option, .command]), HotKeyCombo(keyCode: 8, modifiers: 2304))
        XCTAssertEqual(HotKeyCombo.from(keyCode: 9, modifiers: [.control]), HotKeyCombo(keyCode: 9, modifiers: 4096))
        XCTAssertNil(HotKeyCombo.from(keyCode: 9, modifiers: [.shift]))
        XCTAssertNil(HotKeyCombo.from(keyCode: 9, modifiers: []))
    }

    func testFromIgnoresCapsLockAndFunction() {
        XCTAssertEqual(HotKeyCombo.from(keyCode: 9, modifiers: [.command, .capsLock, .function]),
                       HotKeyCombo(keyCode: 9, modifiers: 256))
    }

    func testDisplayStringUsesMacOrder() {
        XCTAssertEqual(HotKeyCombo(keyCode: 9, modifiers: 768).displayString(keyName: "v"), "⇧⌘V")
        XCTAssertEqual(HotKeyCombo(keyCode: 9, modifiers: 768 | 2048 | 4096).displayString(keyName: "v"), "⌃⌥⇧⌘V")
    }

    func testModifierFlags() {
        XCTAssertEqual(HotKeyCombo(keyCode: 9, modifiers: 768).modifierFlags, [.command, .shift])
        XCTAssertEqual(HotKeyCombo(keyCode: 9, modifiers: 6144).modifierFlags, [.option, .control])
    }
}
