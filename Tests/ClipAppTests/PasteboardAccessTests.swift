import AppKit
import XCTest
@testable import ClipApp

final class PasteboardAccessTests: XCTestCase {
    func testWarnsOnlyWhenClipIsDenied() throws {
        guard #available(macOS 15.4, *) else { throw XCTSkip("No pasteboard access setting before macOS 15.4") }
        XCTAssertTrue(PasteboardAccess.isDenied(.alwaysDeny))
        XCTAssertFalse(PasteboardAccess.isDenied(.alwaysAllow))
        // "Ask" is also what macOS reports while the alerts are off, so it is no reason to warn.
        XCTAssertFalse(PasteboardAccess.isDenied(.ask))
        XCTAssertFalse(PasteboardAccess.isDenied(.default))
    }
}
