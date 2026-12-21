import XCTest
import ClipCore
@testable import ClipApp

private struct FakeRecognizer: TextRecognizer {
    let text: String?

    func recognizeText(in imageURL: URL) throws -> String {
        guard let text else { throw CocoaError(.fileReadCorruptFile) }
        return text
    }
}

@MainActor
final class RecognitionQueueTests: XCTestCase {
    var directory: URL!
    var store: ClipStore!

    override func setUp() async throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("clip-ocr-\(UUID().uuidString)")
        store = try ClipStore(directory: directory)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: directory)
    }

    func testReadsEveryWaitingImageAndReportsEach() async throws {
        let first = try await store.record(ImageFixtures.imageClip(width: 4), source: .unknown, at: Date())
        let second = try await store.record(ImageFixtures.imageClip(width: 5), source: .unknown, at: Date())
        let queue = RecognitionQueue(store: store, recognizer: FakeRecognizer(text: "Fatura 1.250 TL"))
        var reported = 0
        queue.onRecognized = { reported += 1 }
        queue.wake()
        await queue.running?.value
        XCTAssertEqual(reported, 2)
        for id in [first, second] {
            let text = try await store.detail(id)?.recognizedText
            XCTAssertEqual(text, "Fatura 1.250 TL")
        }
        let waiting = try await store.imagesAwaitingRecognition(limit: 10)
        XCTAssertEqual(waiting, [])
    }

    func testAnImageThatCannotBeReadIsNotTriedAgain() async throws {
        try await store.record(ImageFixtures.imageClip(width: 4), source: .unknown, at: Date())
        let queue = RecognitionQueue(store: store, recognizer: FakeRecognizer(text: nil))
        queue.wake()
        await queue.running?.value
        let waiting = try await store.imagesAwaitingRecognition(limit: 10)
        XCTAssertEqual(waiting, [])
    }
}
