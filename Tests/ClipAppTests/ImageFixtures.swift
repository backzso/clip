import AppKit
import ClipCore

/// Image entries for app tests.
enum ImageFixtures {
    /// A blank PNG; different widths give different entries.
    static func png(width: Int, height: Int = 4) -> Data {
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        )!
        return rep.representation(using: .png, properties: [:])!
    }

    static func imageClip(width: Int) -> ClassifiedClip {
        Classifier.classify(PasteboardSnapshot(items: [PasteboardSnapshotItem(representations: [
            PasteboardRepresentation(type: "public.png", data: png(width: width)),
        ])]))!
    }
}
