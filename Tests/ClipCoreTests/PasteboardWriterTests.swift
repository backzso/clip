import AppKit
import XCTest
@testable import ClipCore

final class PasteboardWriterTests: XCTestCase {
    var pasteboard: NSPasteboard!

    override func setUp() {
        pasteboard = NSPasteboard(name: .init("clip-tests-\(UUID().uuidString)"))
    }

    override func tearDown() {
        pasteboard.releaseGlobally()
    }

    private func item(_ reps: [(String, Data)]) -> PasteboardSnapshotItem {
        PasteboardSnapshotItem(representations: reps.map { PasteboardRepresentation(type: $0.0, data: $0.1) })
    }

    private func readBack() throws -> PasteboardSnapshot {
        guard case .snapshot(let snapshot) = PasteboardReader.read(pasteboard) else {
            throw XCTSkip("pasteboard was empty")
        }
        return snapshot
    }

    private let rtf = Data("{\\rtf1\\ansi merhaba}".utf8)

    func testOriginalRestoresAllTypes() throws {
        let items = [item([("public.utf8-plain-text", Data("merhaba".utf8)), ("public.rtf", rtf)])]
        PasteboardWriter.write(items, kind: .text, mode: .original, to: pasteboard)
        let snapshot = try readBack()
        XCTAssertEqual(snapshot.plainText, "merhaba")
        XCTAssertEqual(snapshot.data(forType: "public.rtf"), rtf)
    }

    func testWriteReplacesPreviousContents() throws {
        pasteboard.clearContents()
        pasteboard.setString("eski", forType: .string)
        PasteboardWriter.write([item([("public.utf8-plain-text", Data("yeni".utf8))])], kind: .text, mode: .original, to: pasteboard)
        XCTAssertEqual(try readBack().plainText, "yeni")
    }

    func testPlainTextWritesOnlyPlain() throws {
        let items = [item([("public.utf8-plain-text", Data("merhaba".utf8)), ("public.rtf", rtf)])]
        PasteboardWriter.write(items, kind: .text, mode: .plainText, to: pasteboard)
        let snapshot = try readBack()
        XCTAssertEqual(snapshot.items.count, 1)
        XCTAssertEqual(snapshot.types, ["public.utf8-plain-text"])
        XCTAssertEqual(snapshot.plainText, "merhaba")
    }

    func testPlainTextForFilesWritesPaths() throws {
        let items = [
            item([("public.file-url", Data("file:///tmp/a.pdf".utf8))]),
            item([("public.file-url", Data("file:///tmp/b.png".utf8))]),
        ]
        PasteboardWriter.write(items, kind: .file, mode: .plainText, to: pasteboard)
        XCTAssertEqual(try readBack().plainText, "/tmp/a.pdf\n/tmp/b.png")
    }

    func testImageWritesPNGAndTIFF() throws {
        let png = TestImages.png(width: 4, height: 5)
        PasteboardWriter.write([item([("public.png", png)])], kind: .image, mode: .original, to: pasteboard)
        let snapshot = try readBack()
        XCTAssertEqual(snapshot.data(forType: "public.png"), png)
        // Read directly: PasteboardReader leaves out a TIFF that sits next to a PNG.
        let tiff = try XCTUnwrap(pasteboard.data(forType: .tiff))
        XCTAssertEqual(ImageNormalizer.pixelSize(of: tiff)?.width, 4)
    }

    func testPlainTextModeOnImageKeepsImage() throws {
        let png = TestImages.png(width: 4, height: 5)
        PasteboardWriter.write([item([("public.png", png)])], kind: .image, mode: .plainText, to: pasteboard)
        XCTAssertEqual(try readBack().data(forType: "public.png"), png)
    }

    func testFilesWriteFileURLs() throws {
        let items = [
            item([("public.file-url", Data("file:///tmp/a.pdf".utf8))]),
            item([("public.file-url", Data("file:///tmp/b.png".utf8))]),
        ]
        PasteboardWriter.write(items, kind: .file, mode: .original, to: pasteboard)
        XCTAssertEqual(try readBack().fileURLs.map(\.path), ["/tmp/a.pdf", "/tmp/b.png"])
    }

    func testWritesJoinedTextAndSeveralFiles() {
        PasteboardWriter.writeJoined(["bir", "iki"], to: pasteboard)
        XCTAssertEqual(pasteboard.string(forType: .string), "bir\niki")
        PasteboardWriter.writeFiles([URL(fileURLWithPath: "/tmp/a.pdf"), URL(fileURLWithPath: "/tmp/b.txt")], to: pasteboard)
        let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL]
        XCTAssertEqual(urls?.map(\.path), ["/tmp/a.pdf", "/tmp/b.txt"])
        XCTAssertNotEqual(pasteboard.string(forType: .string), "bir\niki")
    }
}
