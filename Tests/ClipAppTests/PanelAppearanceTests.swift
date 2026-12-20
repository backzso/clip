import AppKit
import XCTest
import ClipCore
@testable import ClipApp

@MainActor
final class PanelAppearanceTests: XCTestCase {
    func testFollowsThemeAndOpacityPreferences() {
        let appearance = PanelAppearance(preferences: .standard)
        XCTAssertEqual(appearance.theme.id, .system)
        XCTAssertEqual(appearance.backgroundOpacity, 100)
        var preferences = ClipPreferences.standard
        preferences.theme = .aubergine
        preferences.backgroundOpacity = 70
        appearance.update(from: preferences)
        XCTAssertEqual(appearance.theme.id, .aubergine)
        XCTAssertEqual(appearance.backgroundOpacity, 70)
    }

    func testSolidThemeFillsAtTheChosenOpacity() {
        let view = PanelBackgroundView(frame: NSRect(x: 0, y: 0, width: 780, height: 480))
        view.apply(.cyberpunk, opacity: 70)
        XCTAssertEqual(view.fill.color?.alphaComponent ?? 0, 0.7, accuracy: 0.001)
        XCTAssertFalse(view.glass.isHidden, "blur behind a see-through background")
        view.apply(.cyberpunk, opacity: 100)
        XCTAssertEqual(view.fill.color?.alphaComponent ?? 0, 1, accuracy: 0.001)
        XCTAssertTrue(view.glass.isHidden, "nothing shows through an opaque background")
    }

    func testSystemThemeFadesTheGlass() {
        let view = PanelBackgroundView(frame: NSRect(x: 0, y: 0, width: 780, height: 480))
        view.apply(.cyberpunk, opacity: 100)
        view.apply(.system, opacity: 60)
        XCTAssertNil(view.fill.color)
        XCTAssertFalse(view.glass.isHidden)
        XCTAssertEqual(view.glass.material, .popover)
        XCTAssertEqual(view.glass.alphaValue, 0.6, accuracy: 0.001)
    }

    func testChamferedShapeCutsTopLeftAndBottomRight() {
        let rect = CGRect(x: 0, y: 0, width: 100, height: 80)
        let flipped = PanelShape.chamfered(18).path(in: rect, flipped: true)
        XCTAssertFalse(flipped.contains(CGPoint(x: 2, y: 2)))
        XCTAssertTrue(flipped.contains(CGPoint(x: 98, y: 2)))
        XCTAssertFalse(flipped.contains(CGPoint(x: 98, y: 78)))
        XCTAssertTrue(flipped.contains(CGPoint(x: 2, y: 78)))
        // AppKit's y axis points up: the top-left corner is at the top of the rect.
        let unflipped = PanelShape.chamfered(18).path(in: rect, flipped: false)
        XCTAssertFalse(unflipped.contains(CGPoint(x: 2, y: 78)))
        XCTAssertTrue(unflipped.contains(CGPoint(x: 2, y: 2)))
    }

    func testRoundedShapeRoundsEveryCorner() {
        let path = PanelShape.rounded(14).path(in: CGRect(x: 0, y: 0, width: 100, height: 80), flipped: true)
        for corner in [CGPoint(x: 1, y: 1), CGPoint(x: 99, y: 1), CGPoint(x: 1, y: 79), CGPoint(x: 99, y: 79)] {
            XCTAssertFalse(path.contains(corner), "\(corner)")
        }
        XCTAssertTrue(path.contains(CGPoint(x: 50, y: 40)))
    }
}
