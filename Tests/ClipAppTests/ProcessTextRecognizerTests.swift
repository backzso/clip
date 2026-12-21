import XCTest
@testable import ClipApp

final class ProcessTextRecognizerTests: XCTestCase {
    private let image = URL(fileURLWithPath: "/tmp/x.png")

    func testReadsWhatTheHelperPrints() throws {
        let recognizer = ProcessTextRecognizer(executable: URL(fileURLWithPath: "/bin/echo"),
                                               arguments: { ["Fatura", $0.lastPathComponent] })
        XCTAssertEqual(try recognizer.recognizeText(in: image), "Fatura x.png")
    }

    func testAFailingHelperThrows() {
        let recognizer = ProcessTextRecognizer(executable: URL(fileURLWithPath: "/usr/bin/false"), arguments: { _ in [] })
        XCTAssertThrowsError(try recognizer.recognizeText(in: image))
    }

    func testAHelperThatHangsIsStopped() {
        let recognizer = ProcessTextRecognizer(executable: URL(fileURLWithPath: "/bin/sleep"), arguments: { _ in ["30"] },
                                               timeout: 0.5)
        let start = Date()
        XCTAssertThrowsError(try recognizer.recognizeText(in: image))
        XCTAssertLessThan(Date().timeIntervalSince(start), 5)
    }
}
