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
                          ("placeholder", theme.placeholder)]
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
}
