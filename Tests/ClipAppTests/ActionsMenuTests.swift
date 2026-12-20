import AppKit
import XCTest
import ClipCore
@testable import ClipApp

@MainActor
final class ActionsMenuTests: XCTestCase {
    func testMenuFollowsTheActionList() {
        let item = ClipSummary(id: ClipID(rawValue: 1), kind: .link, preview: "https://backz.dev", source: .unknown,
                               firstCopiedAt: Date(), lastCopiedAt: Date(), copyCount: 1, isPinned: true,
                               metadata: ClipMetadata(byteCount: 17), thumbnailURL: nil)
        var performed: [ClipAction] = []
        let menu = ActionsMenu.make(for: item, actions: ClipAction.actions(for: item), targetAppName: "Notes") {
            performed.append($0)
        }
        XCTAssertEqual(menu.items.map { $0.isSeparatorItem ? "-" : $0.title },
                       ["Paste to Notes", "Paste as Plain Text", "Copy", "-", "Unpin", "Open Link", "-", "Delete"])
        XCTAssertEqual(menu.items[4].keyEquivalent, "p")
        XCTAssertEqual(menu.items[4].keyEquivalentModifierMask, .command)
        let openLink = menu.items[5]
        _ = (openLink.target as? NSObject)?.perform(openLink.action, with: openLink)
        XCTAssertEqual(performed, [.openLink])
    }

    func testTransformsGoIntoASubmenu() {
        let item = ClipSummary(id: ClipID(rawValue: 1), kind: .text, preview: "{}", source: .unknown,
                               firstCopiedAt: Date(), lastCopiedAt: Date(), copyCount: 1, isPinned: false,
                               metadata: ClipMetadata(byteCount: 2), thumbnailURL: nil)
        var performed: [ClipAction] = []
        let menu = ActionsMenu.make(for: item, actions: ClipAction.actions(for: item, transforms: [.formatJSON, .encodeURL]),
                                    targetAppName: nil) { performed.append($0) }
        let transform = menu.items[4]
        XCTAssertEqual(transform.title, "Transform")
        XCTAssertEqual(transform.submenu?.items.map(\.title), ["Format JSON", "Encode URL"])
        let format = transform.submenu!.items[0]
        _ = (format.target as? NSObject)?.perform(format.action, with: format)
        XCTAssertEqual(performed, [.transform(.formatJSON)])
    }
}
