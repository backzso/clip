import XCTest
@testable import ClipCore

final class TextRecognitionTests: StoreTestCase {
    func imageClip(_ png: Data) -> ClassifiedClip {
        clip([("public.png", png)])
    }

    func testVisionReadsRenderedText() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("clip-ocr-\(UUID().uuidString).png")
        try TestImages.textPNG("Merhaba OCR 2026").write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        let text = try VisionTextRecognizer().recognizeText(in: url)
        XCTAssertTrue(text.contains("Merhaba"), text)
        XCTAssertTrue(text.contains("2026"), text)
    }

    func testRecognizedTextIsSearchableAndShown() async throws {
        let (store, _) = try makeStore()
        let id = try await store.record(imageClip(TestImages.png(width: 8, height: 8)), source: source("a"), at: t0)
        let waiting = try await store.imagesAwaitingRecognition(limit: 10)
        XCTAssertEqual(waiting, [id])
        try await store.setRecognizedText("Fatura Toplamı 1.250 TL", for: id)
        let found = try await store.list(ClipQuery(text: "toplami")).map(\.id)
        XCTAssertEqual(found, [id])
        let detail = try await store.detail(id)
        XCTAssertEqual(detail?.recognizedText, "Fatura Toplamı 1.250 TL")
        let after = try await store.imagesAwaitingRecognition(limit: 10)
        XCTAssertEqual(after, [])
    }

    func testRecognizedTextSurvivesCopyingTheImageAgain() async throws {
        let (store, _) = try makeStore()
        let png = TestImages.png(width: 8, height: 8)
        let id = try await store.record(imageClip(png), source: source("a"), at: t0)
        try await store.setRecognizedText("kargo takip", for: id)
        try await store.record(imageClip(png), source: source("b"), at: t0.addingTimeInterval(60))
        let found = try await store.list(ClipQuery(text: "kargo")).map(\.id)
        XCTAssertEqual(found, [id])
        let waiting = try await store.imagesAwaitingRecognition(limit: 10)
        XCTAssertEqual(waiting, [])
    }

    func testRecognizedTextForDeletedItemIsIgnored() async throws {
        let (store, _) = try makeStore()
        try await store.setRecognizedText("yok", for: ClipID(rawValue: 999))
        let count = try await store.count()
        XCTAssertEqual(count, 0)
    }

    func testImageWithoutTextIsMarkedDone() async throws {
        let (store, _) = try makeStore()
        let id = try await store.record(imageClip(TestImages.png(width: 8, height: 8)), source: source("a"), at: t0)
        try await store.setRecognizedText("", for: id)
        let waiting = try await store.imagesAwaitingRecognition(limit: 10)
        XCTAssertEqual(waiting, [])
        let detail = try await store.detail(id)
        XCTAssertNil(detail?.recognizedText)
    }

    func testTextEntriesNeverWaitForRecognition() async throws {
        let (store, _) = try makeStore()
        try await store.record(textClip("metin"), source: source("a"), at: t0)
        let waiting = try await store.imagesAwaitingRecognition(limit: 10)
        XCTAssertEqual(waiting, [])
    }
}
