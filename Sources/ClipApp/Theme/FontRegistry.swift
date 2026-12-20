import CoreText
import Foundation
import SwiftUI

/// Makes the fonts bundled with the app (the Ubuntu fonts, when present) available to this process.
enum FontRegistry {
    /// Registers every .ttf and .otf file in the folder and returns how many were registered.
    /// A missing or empty folder registers nothing.
    @discardableResult
    static func registerFonts(in folder: URL?) -> Int {
        guard let folder,
              let files = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        else { return 0 }
        var count = 0
        for file in files where ["ttf", "otf"].contains(file.pathExtension.lowercased()) {
            var error: Unmanaged<CFError>?
            if CTFontManagerRegisterFontsForURL(file as CFURL, .process, &error) {
                count += 1
            }
        }
        return count
    }
}

extension FontSpec {
    /// The SwiftUI font, at another size or weight when given. A named font that is not installed
    /// becomes the system font with the theme's fallback design.
    func font(size: CGFloat? = nil, weight: Font.Weight? = nil) -> Font {
        switch self {
        case .system(let baseSize, let baseWeight, let design):
            return .system(size: size ?? baseSize, weight: weight ?? baseWeight, design: design)
        case .named(let name, let baseSize, let fallbackWeight, let fallbackDesign):
            let size = size ?? baseSize
            guard NSFont(name: name, size: size) != nil else {
                return .system(size: size, weight: weight ?? fallbackWeight, design: fallbackDesign)
            }
            let font = Font.custom(name, size: size)
            return weight.map { font.weight($0) } ?? font
        }
    }
}
