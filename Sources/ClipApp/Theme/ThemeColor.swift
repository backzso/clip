import AppKit
import SwiftUI

/// An sRGB color with values from 0 to 1, used to check contrast.
struct RGB: Equatable {
    var red: Double
    var green: Double
    var blue: Double
    var alpha: Double

    init(red: Double, green: Double, blue: Double, alpha: Double = 1) {
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = alpha
    }

    init(hex: UInt32, alpha: Double = 1) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, alpha: alpha)
    }

    /// This color painted over an opaque background.
    func over(_ background: RGB) -> RGB {
        RGB(red: red * alpha + background.red * (1 - alpha),
            green: green * alpha + background.green * (1 - alpha),
            blue: blue * alpha + background.blue * (1 - alpha))
    }

    /// Relative luminance as WCAG 2 defines it.
    var luminance: Double {
        func linear(_ value: Double) -> Double {
            value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    }

    /// WCAG 2 contrast ratio, from 1 to 21. Body text needs at least 4.5.
    func contrast(with other: RGB) -> Double {
        let (first, second) = (luminance, other.luminance)
        return (max(first, second) + 0.05) / (min(first, second) + 0.05)
    }
}

/// A theme color: a fixed sRGB value, or a system color that follows the Mac's light or dark appearance.
struct ThemeColor {
    let nsColor: NSColor
    /// The fixed value; nil for system colors.
    let rgb: RGB?

    static func hex(_ value: UInt32, alpha: Double = 1) -> ThemeColor {
        let rgb = RGB(hex: value, alpha: alpha)
        return ThemeColor(nsColor: NSColor(srgbRed: rgb.red, green: rgb.green, blue: rgb.blue, alpha: alpha), rgb: rgb)
    }

    static func system(_ color: NSColor) -> ThemeColor {
        ThemeColor(nsColor: color, rgb: nil)
    }

    var color: Color { Color(nsColor: nsColor) }
}
