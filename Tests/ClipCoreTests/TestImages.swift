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

    /// Black text on white, large enough for text recognition.
    static func textPNG(_ text: String) -> Data {
        let rep = bitmap(width: 900, height: 160)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSColor.white.setFill()
        NSRect(x: 0, y: 0, width: 900, height: 160).fill()
        (text as NSString).draw(at: NSPoint(x: 30, y: 50),
                                withAttributes: [.font: NSFont.systemFont(ofSize: 56), .foregroundColor: NSColor.black])
        NSGraphicsContext.restoreGraphicsState()
        return rep.representation(using: .png, properties: [:])!
    }
}
