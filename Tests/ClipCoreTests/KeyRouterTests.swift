import AppKit
import XCTest
@testable import ClipCore

final class KeyRouterTests: XCTestCase {
    func testTable() {
        let arrowFlags: NSEvent.ModifierFlags = [.function, .numericPad]
        let cases: [(UInt16, NSEvent.ModifierFlags, String?, PanelCommand?, Int)] = [
            (36, [], "\r", .paste(.original), #line),
            (76, [], "\u{3}", .paste(.original), #line),
            (36, .shift, "\r", .paste(.plainText), #line),
            (36, .command, "\r", .copyOnly, #line),
            (36, [.capsLock], "\r", .paste(.original), #line),
            (18, .command, "1", .pasteIndex(0), #line),
            (25, .command, "9", .pasteIndex(8), #line),
            (29, .command, "0", nil, #line),
            (35, .command, "p", .togglePin, #line),
            (51, .command, "\u{7f}", .delete, #line),
            (51, [], "\u{7f}", nil, #line),
            (40, .command, "k", .showActions, #line),
            (17, .command, "t", .cycleKindFilter, #line),
            (43, .command, ",", .openSettings, #line),
            (16, .command, "y", .toggleImage, #line),
            (53, [], "\u{1b}", .escape, #line),
            (126, [], nil, .moveSelection(-1), #line),
            (125, [], nil, .moveSelection(1), #line),
            (126, arrowFlags, nil, .moveSelection(-1), #line),
            (125, arrowFlags, nil, .moveSelection(1), #line),
            (126, .shift, nil, .extendSelection(-1), #line),
            (0, [], "a", nil, #line),
            (0, .command, "a", nil, #line),
            (8, .command, "c", nil, #line),
            (9, .command, "v", nil, #line),
        ]
        for (keyCode, modifiers, characters, expected, line) in cases {
            XCTAssertEqual(KeyRouter.command(keyCode: keyCode, modifiers: modifiers, characters: characters),
                           expected, "key \(keyCode)", line: UInt(line))
        }
    }

    func testLettersMatchByCharacterNotPosition() {
        // On a Turkish F keyboard the key labelled P is not at QWERTY's P position (35).
        XCTAssertEqual(KeyRouter.command(keyCode: 17, modifiers: .command, characters: "p"), .togglePin)
    }

    func testTheKeyPrintedWithACommaOpensSettingsOnATurkishLayout() {
        // A US keyboard with the Turkish Q layout types "ö" with its comma key.
        XCTAssertEqual(KeyRouter.command(keyCode: 43, modifiers: .command, characters: "ö"), .openSettings)
        // On Dvorak the same key is W, a shortcut of its own.
        XCTAssertNil(KeyRouter.command(keyCode: 43, modifiers: .command, characters: "w"))
        XCTAssertNil(KeyRouter.command(keyCode: 43, modifiers: [], characters: "ö"))
    }

    func testShiftArrowsExtendTheSelection() {
        XCTAssertEqual(KeyRouter.command(keyCode: 126, modifiers: [.shift, .numericPad, .function], characters: nil),
                       .extendSelection(-1))
        XCTAssertEqual(KeyRouter.command(keyCode: 125, modifiers: .shift, characters: nil), .extendSelection(1))
    }
}
