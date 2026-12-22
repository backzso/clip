import XCTest
import ClipCore

final class ClipActionTests: XCTestCase {
    private func entry(_ kind: ClipKind) -> ClipSummary {
        ClipSummary(id: ClipID(rawValue: 1), kind: kind, preview: "x", source: .unknown, firstCopiedAt: Date(),
                    lastCopiedAt: Date(), copyCount: 1, isPinned: false, metadata: ClipMetadata(byteCount: 1),
                    thumbnailURL: nil)
    }

    func testTextLinkFileImageActions() {
        XCTAssertEqual(ClipAction.actions(for: entry(.text)),
                       [[.paste, .pastePlainText, .copy], [.togglePin], [.delete]])
        XCTAssertEqual(ClipAction.actions(for: entry(.link)),
                       [[.paste, .pastePlainText, .copy], [.togglePin, .openLink], [.delete]])
        XCTAssertEqual(ClipAction.actions(for: entry(.file)),
                       [[.paste, .pastePlainText, .copy], [.togglePin, .revealInFinder], [.delete]])
        XCTAssertEqual(ClipAction.actions(for: entry(.image)),
                       [[.paste, .copy], [.togglePin], [.delete]])
    }

    func testTransformsComeAfterTheUseActionsForTextAndLinks() {
        XCTAssertEqual(ClipAction.actions(for: entry(.text), transforms: [.formatJSON, .encodeBase64]),
                       [[.paste, .pastePlainText, .copy], [.transform(.formatJSON), .transform(.encodeBase64)],
                        [.togglePin], [.delete]])
        XCTAssertEqual(ClipAction.actions(for: entry(.link), transforms: [.decodeURL]),
                       [[.paste, .pastePlainText, .copy], [.transform(.decodeURL)], [.togglePin, .openLink], [.delete]])
        XCTAssertEqual(ClipAction.actions(for: entry(.image), transforms: [.encodeBase64]),
                       [[.paste, .copy], [.togglePin], [.delete]])
    }

    func testImageWithTextOffersCopyText() {
        XCTAssertEqual(ClipAction.actions(for: entry(.image), hasRecognizedText: true),
                       [[.paste, .copy, .copyRecognizedText], [.togglePin], [.delete]])
        XCTAssertEqual(ClipAction.actions(for: entry(.text), hasRecognizedText: true),
                       [[.paste, .pastePlainText, .copy], [.togglePin], [.delete]])
    }

    func testPreviewSuggestsWhatFitsTheContent() {
        XCTAssertEqual(ClipAction.suggested(for: .link, transforms: [.encodeBase64, .decodeURL, .encodeURL]),
                       [.init(.transform(.decodeURL))])
        XCTAssertEqual(ClipAction.suggested(for: .text, transforms: [.encodeBase64, .encodeURL]), [])
        XCTAssertEqual(ClipAction.suggested(for: .image, transforms: [], hasRecognizedText: true),
                       [.init(.copyRecognizedText)])
        XCTAssertEqual(ClipAction.suggested(for: .image, transforms: []), [])
    }

    func testJSONAlwaysShowsBothLayoutsAndDimsTheOneItAlreadyHas() {
        XCTAssertEqual(ClipAction.suggested(for: .text, transforms: [.formatJSON, .encodeBase64, .encodeURL]),
                       [.init(.transform(.formatJSON)), .init(.transform(.minifyJSON), isEnabled: false)])
        XCTAssertEqual(ClipAction.suggested(for: .text, transforms: [.minifyJSON, .encodeBase64, .encodeURL]),
                       [.init(.transform(.formatJSON), isEnabled: false), .init(.transform(.minifyJSON))])
        XCTAssertEqual(ClipAction.suggested(for: .text, transforms: [.formatJSON, .minifyJSON]),
                       [.init(.transform(.formatJSON)), .init(.transform(.minifyJSON))])
    }
}
