import XCTest
@testable import ClipApp

@MainActor
final class SetupGuideTests: XCTestCase {
    private var allowed = false
    private var finished = 0

    private func makeGuide(target: SetupGuide.Target? = nil, style: PermissionStyle = .protectionOverride) -> SetupGuide {
        SetupGuide(target: target, style: style, isAllowed: { [unowned self] in self.allowed },
                   onFinish: { [unowned self] in self.finished += 1 })
    }

    func testNextWaitsUntilTheHistoryWasOpened() {
        let guide = makeGuide()
        XCTAssertEqual(guide.step, .shortcut)
        XCTAssertFalse(guide.isStepDone)
        guide.next()
        XCTAssertEqual(guide.step, .shortcut)
        guide.historyOpened()
        XCTAssertTrue(guide.isStepDone)
        guide.next()
        XCTAssertEqual(guide.step, .permission)
    }

    func testPermissionStepIsDoneWhenMacOSAllowsClip() {
        let guide = makeGuide()
        guide.historyOpened()
        guide.next()
        guide.refresh()
        XCTAssertFalse(guide.isStepDone)
        allowed = true
        guide.refresh()
        XCTAssertTrue(guide.isStepDone)
        guide.next()
        XCTAssertEqual(guide.step, .ready)
        XCTAssertTrue(guide.isStepDone)
        guide.next()
        XCTAssertEqual(finished, 1)
    }

    func testStepsCanBeSkippedAndRevisited() {
        let guide = makeGuide()
        guide.skip()
        XCTAssertEqual(guide.step, .permission)
        guide.back()
        XCTAssertEqual(guide.step, .shortcut)
        guide.skip()
        guide.skip()
        XCTAssertEqual(guide.step, .ready)
        XCTAssertEqual(finished, 0)
    }

    func testGuideForOneAppOnlyShowsThePermission() {
        let guide = makeGuide(target: .init(bundleID: "com.apple.Notes", name: "Notes"))
        XCTAssertEqual(guide.steps, [.permission])
        XCTAssertEqual(guide.step, .permission)
        allowed = true
        guide.refresh()
        guide.next()
        XCTAssertEqual(finished, 1)
    }

    func testInstructionsFollowTheMacOSVersion() {
        XCTAssertEqual(PermissionStyle(major: 26, minor: 4), .accessibility)
        XCTAssertEqual(PermissionStyle(major: 27, minor: 2), .deviceControl)
        XCTAssertEqual(PermissionStyle(major: 27, minor: 3), .protectionOverride)
        XCTAssertEqual(PermissionStyle(major: 28, minor: 0), .protectionOverride)
        XCTAssertEqual(PermissionStyle.accessibility.instructions(target: nil).count, 2)
        XCTAssertEqual(PermissionStyle.protectionOverride.instructions(target: nil).count, 4)
        XCTAssertTrue(PermissionStyle.protectionOverride.instructions(target: "Notes").last?.contains("Notes") ?? false)
    }
}
