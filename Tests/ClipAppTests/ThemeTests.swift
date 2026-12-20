import SwiftUI
import XCTest
import ClipCore
@testable import ClipApp

@MainActor
final class ThemeTests: XCTestCase {
    func testContrastOfBlackAndWhite() {
        XCTAssertEqual(RGB(hex: 0x000000).contrast(with: RGB(hex: 0xFFFFFF)), 21, accuracy: 0.01)
        XCTAssertEqual(RGB(hex: 0x777777).contrast(with: RGB(hex: 0xFFFFFF)), 4.48, accuracy: 0.01)
    }

    func testThemesAreNamedAfterTheirID() {
        for id in ThemeID.allCases {
            XCTAssertEqual(Theme.named(id).id, id)
        }
    }

    func testEveryThemeMeetsTextContrast() throws {
        for id in ThemeID.allCases where id != .system {
            let theme = Theme.named(id)
            let background = try XCTUnwrap(theme.solidBackground, "\(id)")
            let colors = [("text", theme.text), ("secondary", theme.secondary), ("section", theme.section),
                          ("placeholder", theme.placeholder), ("preview text", theme.previewText)]
            for (name, color) in colors {
                let rgb = try XCTUnwrap(color.rgb, "\(id) \(name)").over(background)
                XCTAssertGreaterThanOrEqual(rgb.contrast(with: background), 4.5, "\(id) \(name)")
            }
        }
    }

    func testSelectedTextContrast() throws {
        for id in ThemeID.allCases where id != .system {
            let theme = Theme.named(id)
            let background = try XCTUnwrap(theme.solidBackground, "\(id)")
            let behindText = try theme.selection.fill.map { try XCTUnwrap($0.rgb).over(background) } ?? background
            let text = try XCTUnwrap(theme.selectedText.rgb, "\(id)").over(behindText)
            XCTAssertGreaterThanOrEqual(text.contrast(with: behindText), 4.5, "\(id)")
        }
    }

    func testMissingFontFallsBackToTheSystemFont() {
        let spec = FontSpec.named("NoSuchFont-Regular", size: 13, fallbackDesign: .monospaced)
        XCTAssertEqual(spec.font(), Font.system(size: 13, design: .monospaced))
        XCTAssertEqual(spec.font(size: 11), Font.system(size: 11, design: .monospaced))
    }

    func testInstalledFontIsUsed() {
        XCTAssertEqual(FontSpec.named("Menlo-Regular", size: 12).font(), Font.custom("Menlo-Regular", size: 12))
    }

    func testRegisteringAnEmptyOrMissingFolderDoesNothing() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("clip-fonts-\(UUID().uuidString)")
        XCTAssertEqual(FontRegistry.registerFonts(in: folder), 0)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        XCTAssertEqual(FontRegistry.registerFonts(in: folder), 0)
    }

    func testIconPathsAcceptAbsoluteAndRelativeCommands() {
        XCTAssertEqual(SVGPath.path("M7 4h10v16H7z").boundingRect, CGRect(x: 7, y: 4, width: 10, height: 16))
        XCTAssertEqual(SVGPath.path("M9.5 14.5l5-5").boundingRect, CGRect(x: 9.5, y: 9.5, width: 5, height: 5))
        XCTAssertEqual(SVGPath.path("M4 9V4h5 M15 4h5v5").boundingRect, CGRect(x: 4, y: 4, width: 16, height: 5))
    }
}
