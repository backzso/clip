import XCTest
@testable import ClipCore

final class PasteboardMonitorTests: XCTestCase {
    var pasteboard: FakePasteboard!
    var captured: [CapturedSnapshot] = []
    var frontmost = ClipSource(bundleIdentifier: "com.apple.TextEdit", name: "TextEdit")
    let fixedDate = Date(timeIntervalSince1970: 1_800_000_000)
    var monitor: PasteboardMonitor!

    override func setUp() {
        pasteboard = FakePasteboard()
        captured = []
        monitor = PasteboardMonitor(
            pasteboard: pasteboard,
            filter: { CaptureFilter(excludedBundleIDs: ["com.apple.Passwords"]) },
            frontmostApp: { [unowned self] in self.frontmost },
            nameForBundleID: { "Name of \($0)" },
            now: { [unowned self] in self.fixedDate },
            onCapture: { [unowned self] in self.captured.append($0) }
        )
    }

    override func tearDown() {
        monitor.stop()
    }

    private var capturedTexts: [String?] { captured.map(\.snapshot.plainText) }

    func testPollEmitsOnlyOnChange() {
        monitor.poll()
        monitor.poll()
        XCTAssertEqual(captured.count, 0)
        pasteboard.copy("merhaba")
        monitor.poll()
        monitor.poll()
        XCTAssertEqual(capturedTexts, ["merhaba"])
        XCTAssertEqual(captured.first?.source, frontmost)
        XCTAssertEqual(captured.first?.date, fixedDate)
    }

    func testIgnoredTypeNeverReadsData() {
        pasteboard.copy("parola", extraTypes: ["org.nspasteboard.ConcealedType"])
        monitor.poll()
        XCTAssertEqual(captured.count, 0)
        XCTAssertEqual(pasteboard.readSnapshotCallCount, 0)
    }

    func testIgnoredTypeNeverReadsTheSourceMarker() {
        pasteboard.copy("parola", extraTypes: ["org.nspasteboard.ConcealedType", "org.nspasteboard.source"],
                        strings: ["org.nspasteboard.source": "com.example.vault"])
        monitor.poll()
        XCTAssertEqual(captured.count, 0)
        XCTAssertEqual(pasteboard.stringReadCount, 0)
    }

    func testExcludedFrontmostAppNeverReadsData() {
        frontmost = ClipSource(bundleIdentifier: "com.apple.Passwords", name: "Passwords")
        pasteboard.copy("parola")
        monitor.poll()
        XCTAssertEqual(captured.count, 0)
        XCTAssertEqual(pasteboard.readSnapshotCallCount, 0)
    }

    func testOwnWriteIgnored() {
        pasteboard.copy("kendi yazdığımız")
        monitor.ignoreCurrentChange()
        monitor.poll()
        XCTAssertEqual(captured.count, 0)
        pasteboard.copy("sonraki")
        monitor.poll()
        XCTAssertEqual(capturedTexts, ["sonraki"])
    }

    func testStartDoesNotCaptureExistingContent() {
        pasteboard.copy("açılıştan önce")
        monitor.start()
        monitor.poll()
        XCTAssertEqual(captured.count, 0)
    }

    func testRemoteClipboardSource() {
        pasteboard.copy("iphone'dan", extraTypes: ["com.apple.is-remote-clipboard"])
        monitor.poll()
        XCTAssertEqual(captured.first?.source, .remote)
    }

    func testSourceTypeOverridesFrontmost() {
        pasteboard.copy("x", extraTypes: ["org.nspasteboard.source"], strings: ["org.nspasteboard.source": "com.x.app"])
        monitor.poll()
        XCTAssertEqual(captured.first?.source, ClipSource(bundleIdentifier: "com.x.app", name: "Name of com.x.app"))
    }

    func testSourceTypeNamingExcludedAppIsSkipped() {
        pasteboard.copy("x", extraTypes: ["org.nspasteboard.source"], strings: ["org.nspasteboard.source": "com.apple.Passwords"])
        monitor.poll()
        XCTAssertEqual(captured.count, 0)
        XCTAssertEqual(pasteboard.readSnapshotCallCount, 0)
    }

    func testTooLargeIsNotCaptured() {
        pasteboard.copy("büyük")
        pasteboard.result = .tooLarge
        monitor.poll()
        XCTAssertEqual(captured.count, 0)
    }
}
