#if !CLIP_APP_STORE
import CoreGraphics
import XCTest
@testable import ClipCore

final class PasteEventPosterTests: XCTestCase {
    func testPasteEventsHaveOnlyCommandFlag() throws {
        let events = try XCTUnwrap(PasteEventPoster.makePasteEvents(keyCode: 9))
        for event in [events.down, events.up] {
            XCTAssertTrue(event.flags.contains(.maskCommand))
            XCTAssertTrue(event.flags.intersection([.maskShift, .maskAlternate, .maskControl]).isEmpty)
            XCTAssertEqual(event.getIntegerValueField(.keyboardEventKeycode), 9)
        }
        XCTAssertEqual(events.down.type, .keyDown)
        XCTAssertEqual(events.up.type, .keyUp)
    }

    func testRouteGoesStraightToTheAppWhenOnlySomeAppsAreAllowed() {
        XCTAssertEqual(PasteEventPoster.route(allAppsAllowed: true, processID: 42), .session)
        XCTAssertEqual(PasteEventPoster.route(allAppsAllowed: false, processID: 42), .process(42))
        XCTAssertEqual(PasteEventPoster.route(allAppsAllowed: false, processID: nil), .session)
    }

    func testPasteEventsUseTheGivenKey() throws {
        let events = try XCTUnwrap(PasteEventPoster.makePasteEvents(keyCode: 8))
        XCTAssertEqual(events.down.getIntegerValueField(.keyboardEventKeycode), 8)
    }
}
#endif
