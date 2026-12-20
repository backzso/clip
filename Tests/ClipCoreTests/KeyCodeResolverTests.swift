import CoreGraphics
import XCTest
@testable import ClipCore

final class KeyCodeResolverTests: XCTestCase {
    let turkishF: [CGKeyCode: String] = [8: "v", 9: "c", 7: "ö"]
    let usQwerty: [CGKeyCode: String] = [8: "c", 9: "v"]

    func testKeyCodeTurkishF() {
        XCTAssertEqual(KeyCodeResolver.keyCode(for: "v") { self.turkishF[$0] }, 8)
    }

    func testKeyCodeUS() {
        XCTAssertEqual(KeyCodeResolver.keyCode(for: "v") { self.usQwerty[$0] }, 9)
    }

    func testKeyCodeFallsBackWhenMissing() {
        XCTAssertNil(KeyCodeResolver.keyCode(for: "v") { _ in "м" })
    }

    func testScansWholeRange() {
        XCTAssertEqual(KeyCodeResolver.keyCode(for: "v") { $0 == 120 ? "v" : nil }, 120)
    }

    func testMatchesUppercaseOutput() {
        XCTAssertEqual(KeyCodeResolver.keyCode(for: "v") { $0 == 9 ? "V" : nil }, 9)
    }

    func testDefaultHotKeyOnTurkishF() throws {
        let code = try XCTUnwrap(KeyCodeResolver.keyCode(for: "v") { self.turkishF[$0] })
        XCTAssertEqual(HotKeyCombo.defaultCombo(vKeyCode: UInt32(code)), HotKeyCombo(keyCode: 8, modifiers: 768))
    }
}
