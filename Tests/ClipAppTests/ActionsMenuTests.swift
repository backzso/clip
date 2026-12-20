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
}
