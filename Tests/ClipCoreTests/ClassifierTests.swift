import AppKit
import XCTest
@testable import ClipCore

final class ClassifierTests: XCTestCase {
    private func snapshot(_ items: [[(String, Data)]]) -> PasteboardSnapshot {
        PasteboardSnapshot(items: items.map { reps in
            PasteboardSnapshotItem(representations: reps.map { PasteboardRepresentation(type: $0.0, data: $0.1) })
        })
    }

    private func plain(_ text: String) -> (String, Data) { ("public.utf8-plain-text", Data(text.utf8)) }

    private func rtf(_ text: String) -> (String, Data) {
        let data = try! NSAttributedString(string: text).data(
            from: NSRange(location: 0, length: (text as NSString).length),
            documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf]
        )
        return ("public.rtf", data)
    }

    private func storedTypes(_ clip: ClassifiedClip) -> [String] {
        clip.items.flatMap { $0.representations.map(\.type) }
    }

    func testPlainTextIsText() throws {
        let clip = try XCTUnwrap(Classifier.classify(snapshot([[plain("merhaba dünya")]])))
        XCTAssertEqual(clip.kind, .text)
        XCTAssertEqual(clip.preview, "merhaba dünya")
        XCTAssertEqual(clip.searchText, "merhaba dunya")
        XCTAssertEqual(clip.metadata.characterCount, 13)
        XCTAssertEqual(clip.metadata.wordCount, 2)
        XCTAssertEqual(clip.metadata.byteCount, 14)
    }

    func testHashIsLowercaseHexSHA256OfKindAndContent() throws {
        let clip = try XCTUnwrap(Classifier.classify(snapshot([[plain("abc")]])))
        XCTAssertEqual(clip.contentHash, "4ca8ae4f353a7a779caa4e3f1e0b0c86d1c79fda8d9ef05999e6f7dc071e76d7")
    }

    func testMultilinePreviewIsSingleLine() throws {
        let clip = try XCTUnwrap(Classifier.classify(snapshot([[plain("a\n\n  b\tc")]])))
        XCTAssertEqual(clip.preview, "a b c")
    }

    func testSingleURLIsLink() throws {
        let clip = try XCTUnwrap(Classifier.classify(snapshot([[plain(" https://backz.dev/x \n")]])))
        XCTAssertEqual(clip.kind, .link)
        XCTAssertEqual(clip.preview, "https://backz.dev/x")
        XCTAssertEqual(clip.searchText, "https://backz.dev/x")
    }

    func testURLInsideSentenceIsText() throws {
        XCTAssertEqual(try XCTUnwrap(Classifier.classify(snapshot([[plain("bak: https://x.com")]]))).kind, .text)
    }

    func testNonWebSchemeIsText() throws {
        XCTAssertEqual(try XCTUnwrap(Classifier.classify(snapshot([[plain("mailto:a@b.com")]]))).kind, .text)
    }

    func testFinderCopyIsFileAndDropsIcon() throws {
        let clip = try XCTUnwrap(Classifier.classify(snapshot([[
            ("public.file-url", Data("file:///tmp/a.pdf".utf8)),
            ("public.tiff", TestImages.tiff(width: 2, height: 3)),
            plain("a.pdf"),
        ]])))
        XCTAssertEqual(clip.kind, .file)
        XCTAssertEqual(clip.metadata.fileCount, 1)
        XCTAssertEqual(clip.preview, "a.pdf")
        XCTAssertFalse(storedTypes(clip).contains("public.tiff"))
        XCTAssertTrue(storedTypes(clip).contains("public.file-url"))
        XCTAssertTrue(clip.searchText.contains("a.pdf"))
        XCTAssertTrue(clip.searchText.contains("/tmp/a.pdf"))
    }

    func testMultipleFilesAreOneClip() throws {
        let clip = try XCTUnwrap(Classifier.classify(snapshot([
            [("public.file-url", Data("file:///tmp/a.pdf".utf8))],
            [("public.file-url", Data("file:///tmp/b.png".utf8))],
        ])))
        XCTAssertEqual(clip.kind, .file)
        XCTAssertEqual(clip.metadata.fileCount, 2)
        XCTAssertEqual(clip.preview, "a.pdf, b.png")
        XCTAssertEqual(clip.items.count, 2)
    }

    func testTIFFImageStoredAsPNG() throws {
        let clip = try XCTUnwrap(Classifier.classify(snapshot([[("public.tiff", TestImages.tiff(width: 2, height: 3))]])))
        XCTAssertEqual(clip.kind, .image)
        XCTAssertEqual(clip.metadata.imageWidth, 2)
        XCTAssertEqual(clip.metadata.imageHeight, 3)
        XCTAssertEqual(storedTypes(clip), ["public.png"])
        XCTAssertEqual(clip.preview, "")
        XCTAssertEqual(clip.searchText, "")
    }

    func testPNGAndTIFFKeepsOnlyPNG() throws {
        let png = TestImages.png(width: 2, height: 3)
        let clip = try XCTUnwrap(Classifier.classify(snapshot([[("public.png", png), ("public.tiff", TestImages.tiff(width: 2, height: 3))]])))
        XCTAssertEqual(storedTypes(clip), ["public.png"])
        XCTAssertEqual(clip.items.first?.representations.first?.data, png)
    }

    func testImageWithURLTextIsImage() throws {
        let clip = try XCTUnwrap(Classifier.classify(snapshot([[("public.png", TestImages.png(width: 2, height: 3)), plain("https://site/img.png")]])))
        XCTAssertEqual(clip.kind, .image)
    }

    func testImageWithRealTextIsText() throws {
        let clip = try XCTUnwrap(Classifier.classify(snapshot([[("public.png", TestImages.png(width: 2, height: 3)), plain("Merhaba")]])))
        XCTAssertEqual(clip.kind, .text)
        XCTAssertTrue(storedTypes(clip).contains("public.png"))
    }

    func testSameTextDifferentRTFSameHash() throws {
        let a = try XCTUnwrap(Classifier.classify(snapshot([[plain("aynı"), rtf("aynı")]])))
        let b = try XCTUnwrap(Classifier.classify(snapshot([[plain("aynı"), rtf("başka biçim")]])))
        XCTAssertEqual(a.contentHash, b.contentHash)
    }

    func testDifferentTextDifferentHash() throws {
        let a = try XCTUnwrap(Classifier.classify(snapshot([[plain("bir")]])))
        let b = try XCTUnwrap(Classifier.classify(snapshot([[plain("iki")]])))
        XCTAssertNotEqual(a.contentHash, b.contentHash)
    }

    func testHugeTextIsCapped() throws {
        let text = String(repeating: "kelime ", count: 50_000)
        let clip = try XCTUnwrap(Classifier.classify(snapshot([[plain(text)]])))
        XCTAssertLessThanOrEqual(clip.preview.count, 300)
        XCTAssertFalse(clip.preview.contains("\n"))
        XCTAssertEqual(clip.searchText.count, 100_000)
        XCTAssertEqual(clip.metadata.characterCount, 350_000)
        XCTAssertEqual(clip.metadata.wordCount, 50_000)
    }

    func testWhitespaceOnlyIsNil() {
        XCTAssertNil(Classifier.classify(snapshot([[plain("  \n ")]])))
    }

    func testEmptySnapshotIsNil() {
        XCTAssertNil(Classifier.classify(PasteboardSnapshot(items: [])))
    }

    func testRTFOnlyDerivesPlainText() throws {
        let clip = try XCTUnwrap(Classifier.classify(snapshot([[rtf("Kalın")]])))
        XCTAssertEqual(clip.kind, .text)
        XCTAssertEqual(clip.preview, "Kalın")
    }

    func testHTMLOnlyDerivesPlainText() throws {
        let clip = try XCTUnwrap(Classifier.classify(snapshot([[("public.html", Data("<p>Merhaba <b>d&#252;nya</b> &amp; sen</p>".utf8))]])))
        XCTAssertEqual(clip.kind, .text)
        XCTAssertEqual(clip.preview, "Merhaba dünya & sen")
    }

    func testDropsAClipWhoseStoredFormIsOverTheLimit() {
        let snapshot = PasteboardSnapshot(items: [PasteboardSnapshotItem(representations: [
            PasteboardRepresentation(type: "public.utf8-plain-text", data: Data("merhaba".utf8)),
        ])])
        XCTAssertNil(Classifier.classify(snapshot, maxBytes: 3))
        XCTAssertNotNil(Classifier.classify(snapshot, maxBytes: 100))
    }

    func testImageLimitCountsTheStoredPNG() throws {
        let tiff = TestImages.tiff(width: 64, height: 64)
        let snapshot = PasteboardSnapshot(items: [PasteboardSnapshotItem(representations: [
            PasteboardRepresentation(type: "public.tiff", data: tiff),
        ])])
        let clip = try XCTUnwrap(Classifier.classify(snapshot, maxBytes: tiff.count - 1))
        XCTAssertEqual(clip.kind, .image)
        XCTAssertLessThan(clip.metadata.byteCount, tiff.count)
    }
}
