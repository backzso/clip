import AppKit
import XCTest
@testable import ClipApp

final class ImageViewerTests: XCTestCase {
    private let limit = CGSize(width: 1_300, height: 800)

    func testAScreenshotShowsAtItsOwnSize() {
        let layout = ImageLayout(pixels: CGSize(width: 1_590, height: 996), scale: 2, limit: limit)
        XCTAssertEqual(layout.image, CGSize(width: 795, height: 498))
        XCTAssertEqual(layout.viewport, layout.image)
        XCTAssertFalse(layout.scrolls)
    }

    func testALargeImageIsFittedWhole() {
        let layout = ImageLayout(pixels: CGSize(width: 5_200, height: 3_200), scale: 2, limit: limit)
        XCTAssertEqual(layout.image, limit)
        XCTAssertEqual(layout.viewport, layout.image)
        XCTAssertFalse(layout.scrolls)
    }

    func testAVeryTallImageKeepsAReadableWidthAndScrolls() {
        let layout = ImageLayout(pixels: CGSize(width: 1_200, height: 9_000), scale: 2, limit: limit)
        XCTAssertEqual(layout.image, CGSize(width: 600, height: 4_500))
        XCTAssertEqual(layout.viewport, CGSize(width: 600, height: 800))
        XCTAssertTrue(layout.scrolls)
    }

    func testAnUnknownSizeTakesTheWholeLimit() {
        XCTAssertEqual(ImageLayout(pixels: .zero, scale: 2, limit: limit).viewport, limit)
    }
}
