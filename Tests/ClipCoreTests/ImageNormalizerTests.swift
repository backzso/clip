import XCTest
@testable import ClipCore

final class ImageNormalizerTests: XCTestCase {
    func testTIFFToPNGKeepsSize() throws {
        let png = try XCTUnwrap(ImageNormalizer.pngData(from: TestImages.tiff(width: 2, height: 3)))
        XCTAssertEqual(Array(png.prefix(4)), [0x89, 0x50, 0x4E, 0x47])
        let size = try XCTUnwrap(ImageNormalizer.pixelSize(of: png))
        XCTAssertEqual(size.width, 2)
        XCTAssertEqual(size.height, 3)
    }

    func testPNGToTIFFKeepsSize() throws {
        let tiff = try XCTUnwrap(ImageNormalizer.tiffData(fromPNG: TestImages.png(width: 4, height: 5)))
        let size = try XCTUnwrap(ImageNormalizer.pixelSize(of: tiff))
        XCTAssertEqual(size.width, 4)
        XCTAssertEqual(size.height, 5)
    }

    func testThumbnailFitsMaxPixel() throws {
        let thumb = try XCTUnwrap(ImageNormalizer.thumbnailPNG(from: TestImages.png(width: 300, height: 200), maxPixel: 128))
        let size = try XCTUnwrap(ImageNormalizer.pixelSize(of: thumb))
        XCTAssertEqual(max(size.width, size.height), 128)
        XCTAssertLessThan(size.height, size.width)
    }

    func testGarbageIsNotAnImage() {
        XCTAssertNil(ImageNormalizer.pngData(from: Data("not an image".utf8)))
        XCTAssertNil(ImageNormalizer.pixelSize(of: Data("not an image".utf8)))
    }
}
