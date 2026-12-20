import AppKit
import XCTest
@testable import ClipCore

final class PasteboardReaderTests: XCTestCase {
    var pasteboard: NSPasteboard!

    override func setUp() {
        pasteboard = NSPasteboard(name: .init("clip-tests-\(UUID().uuidString)"))
        pasteboard.clearContents()
    }

    override func tearDown() {
        pasteboard.releaseGlobally()
    }

    func testReadsPlainAndRTF() throws {
        let rtf = try NSAttributedString(string: "merhaba").data(
            from: NSRange(location: 0, length: 7),
            documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf]
        )
        let item = NSPasteboardItem()
        item.setString("merhaba", forType: .string)
        item.setData(rtf, forType: .rtf)
        pasteboard.writeObjects([item])

        guard case .snapshot(let snapshot) = PasteboardReader.read(pasteboard) else {
            return XCTFail("expected a snapshot")
        }
        XCTAssertEqual(snapshot.items.count, 1)
        XCTAssertTrue(snapshot.types.isSuperset(of: ["public.utf8-plain-text", "public.rtf"]))
        XCTAssertEqual(snapshot.plainText, "merhaba")
        XCTAssertEqual(snapshot.data(forType: "public.rtf"), rtf)
        XCTAssertEqual(snapshot.byteCount, 7 + rtf.count)
    }

    func testSkipsSystemDerivedTextEncodings() throws {
        // With RTF present the system also offers a UTF-16 copy of the plain text; it is derived, not stored.
        let rtf = try NSAttributedString(string: "merhaba").data(
            from: NSRange(location: 0, length: 7),
            documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf]
        )
        let item = NSPasteboardItem()
        item.setString("merhaba", forType: .string)
        item.setData(rtf, forType: .rtf)
        pasteboard.writeObjects([item])

        guard case .snapshot(let snapshot) = PasteboardReader.read(pasteboard) else {
            return XCTFail("expected a snapshot")
        }
        XCTAssertEqual(snapshot.types, ["public.utf8-plain-text", "public.rtf"])
    }

    func testPlainTextFallsBackToUTF16() {
        let utf16 = "merhaba".data(using: .utf16)!
        let snapshot = PasteboardSnapshot(items: [PasteboardSnapshotItem(representations: [
            PasteboardRepresentation(type: "public.utf16-external-plain-text", data: utf16),
        ])])
        XCTAssertEqual(snapshot.plainText, "merhaba")
    }

    func testReadsMultipleFileURLs() {
        pasteboard.writeObjects([NSURL(fileURLWithPath: "/tmp/a.txt"), NSURL(fileURLWithPath: "/tmp/b.txt")])

        guard case .snapshot(let snapshot) = PasteboardReader.read(pasteboard) else {
            return XCTFail("expected a snapshot")
        }
        XCTAssertEqual(snapshot.items.count, 2)
        XCTAssertEqual(snapshot.fileURLs.map(\.path), ["/tmp/a.txt", "/tmp/b.txt"])
    }

    func testEmptyPasteboardIsEmpty() {
        XCTAssertEqual(PasteboardReader.read(pasteboard), .empty)
    }

    func testTooLarge() {
        let item = NSPasteboardItem()
        item.setData(Data(count: 2_000_000), forType: .init("dev.backz.clip.test-blob"))
        pasteboard.writeObjects([item])

        XCTAssertEqual(PasteboardReader.read(pasteboard, maxBytes: 1_000_000), .tooLarge)
    }

    func testUnderLimitIsRead() {
        let item = NSPasteboardItem()
        item.setData(Data(count: 900_000), forType: .init("dev.backz.clip.test-blob"))
        pasteboard.writeObjects([item])

        guard case .snapshot(let snapshot) = PasteboardReader.read(pasteboard, maxBytes: 1_000_000) else {
            return XCTFail("expected a snapshot")
        }
        XCTAssertEqual(snapshot.byteCount, 900_000)
    }

    func testSkipsTIFFNextToPNG() {
        // Screenshots carry the picture as PNG and as a much larger TIFF. Images are stored as PNG
        // and TIFF is written again on paste, so the TIFF is not read and does not count toward the limit.
        let png = TestImages.png(width: 64, height: 64)
        let tiff = TestImages.tiff(width: 64, height: 64)
        let item = NSPasteboardItem()
        item.setData(png, forType: .png)
        item.setData(tiff, forType: .tiff)
        pasteboard.writeObjects([item])

        guard case .snapshot(let snapshot) = PasteboardReader.read(pasteboard, maxBytes: png.count + 16) else {
            return XCTFail("the PNG alone fits the limit; types: \(pasteboard.pasteboardItems?.first?.types ?? [])")
        }
        XCTAssertEqual(snapshot.data(forType: "public.png"), png)
        XCTAssertNil(snapshot.data(forType: "public.tiff"))
    }

    func testKeepsTIFFWhenItIsTheOnlyImage() {
        let tiff = TestImages.tiff(width: 8, height: 8)
        let item = NSPasteboardItem()
        item.setData(tiff, forType: .tiff)
        pasteboard.writeObjects([item])
        guard case .snapshot(let snapshot) = PasteboardReader.read(pasteboard) else {
            return XCTFail("expected a snapshot")
        }
        XCTAssertEqual(snapshot.data(forType: "public.tiff"), tiff)
    }

    func testReadsATIFFPastTheItemLimitWhenItIsTheOnlyImage() {
        // A large photo copied from Preview comes as TIFF alone. It is stored as PNG, so only the PNG
        // has to fit the item limit; the TIFF has its own, higher ceiling.
        let tiff = TestImages.tiff(width: 8, height: 8)
        let item = NSPasteboardItem()
        item.setData(tiff, forType: .tiff)
        pasteboard.writeObjects([item])
        guard case .snapshot(let snapshot) = PasteboardReader.read(pasteboard, maxBytes: 100, maxImageBytes: 1_000_000) else {
            return XCTFail("the TIFF is under its own ceiling")
        }
        XCTAssertEqual(snapshot.data(forType: "public.tiff"), tiff)
        XCTAssertEqual(PasteboardReader.read(pasteboard, maxBytes: 100, maxImageBytes: 100), .tooLarge)
    }
}
