import XCTest
@testable import ClipCore

final class LimitsTests: XCTestCase {
    func testSpecValues() {
        XCTAssertEqual(ClipLimits.maxItemBytes, 52_428_800)
        XCTAssertEqual(ClipLimits.previewCharacters, 20_000)
        XCTAssertEqual(ClipLimits.searchCharacters, 100_000)
        XCTAssertEqual(ClipLimits.listPreviewCharacters, 300)
        XCTAssertEqual(ClipLimits.pollInterval, 0.3)
    }
}
