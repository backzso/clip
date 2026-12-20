import AppKit

/// Small images built in memory for tests.
enum TestImages {
    static func bitmap(width: Int, height: Int) -> NSBitmapImageRep {
        NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        )!
    }

    static func tiff(width: Int, height: Int) -> Data {
        bitmap(width: width, height: height).tiffRepresentation!
    }

    static func png(width: Int, height: Int) -> Data {
        bitmap(width: width, height: height).representation(using: .png, properties: [:])!
    }
}
