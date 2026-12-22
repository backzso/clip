import XCTest
@testable import ClipApp

final class PasteAbilityTests: XCTestCase {
    func testFollowsPreferenceAndPermission() {
        XCTAssertEqual(PasteAbility(autoPaste: true, isTrusted: true), .pastes)
        XCTAssertEqual(PasteAbility(autoPaste: true, isTrusted: false), .needsPermission)
        XCTAssertEqual(PasteAbility(autoPaste: false, isTrusted: true), .copiesOnly)
        XCTAssertEqual(PasteAbility(autoPaste: false, isTrusted: false), .copiesOnly)
    }

    func testReturnKeyTitleSaysWhatReallyHappens() {
        XCTAssertEqual(FooterBar.returnTitle(ability: .pastes, count: 1, targetAppName: "Notes"), "Paste to Notes")
        XCTAssertEqual(FooterBar.returnTitle(ability: .needsPermission, count: 1, targetAppName: "Notes"), "Copy")
        XCTAssertEqual(FooterBar.returnTitle(ability: .copiesOnly, count: 3, targetAppName: "Notes"), "Copy 3 items")
    }
}
