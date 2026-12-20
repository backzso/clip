import XCTest
import ClipCore

final class TextTransformTests: XCTestCase {
    let istanbul = TimeZone(identifier: "Europe/Istanbul")!

    func testJSONFormatKeepsKeyOrder() {
        XCTAssertEqual(TextTransform.formatJSON.apply(to: #"{"b":1,"a":[1,2],"c":{}}"#),
                       "{\n  \"b\": 1,\n  \"a\": [\n    1,\n    2\n  ],\n  \"c\": {}\n}")
    }

    func testJSONFormatLeavesStringsAlone() {
        XCTAssertEqual(TextTransform.formatJSON.apply(to: #"{"s":"a{,}\"b: [x]"}"#),
                       "{\n  \"s\": \"a{,}\\\"b: [x]\"\n}")
    }

    func testJSONMinify() {
        XCTAssertEqual(TextTransform.minifyJSON.apply(to: "{\n  \"a\" : [ 1, \"x y\" ]\n}"), #"{"a":[1,"x y"]}"#)
    }

    func testInvalidJSONNotOffered() {
        XCTAssertNil(TextTransform.formatJSON.apply(to: "{a:1}"))
        XCTAssertNil(TextTransform.minifyJSON.apply(to: "hello"))
        XCTAssertFalse(TextTransform.available(for: "hello world").contains(.formatJSON))
    }

    func testBareValueIsNotOfferedAsJSON() {
        XCTAssertNil(TextTransform.formatJSON.apply(to: "42"))
        XCTAssertNil(TextTransform.formatJSON.apply(to: "\"text\""))
    }

    func testBase64RoundTrip() {
        XCTAssertEqual(TextTransform.encodeBase64.apply(to: "Merhaba dünya"), "TWVyaGFiYSBkw7xueWE=")
        XCTAssertEqual(TextTransform.decodeBase64.apply(to: "TWVyaGFiYSBkw7xueWE="), "Merhaba dünya")
    }

    func testBase64URLSafeWithoutPaddingAndLineBreaks() {
        XCTAssertEqual(TextTransform.decodeBase64.apply(to: "Pz4_"), "?>?")
        XCTAssertEqual(TextTransform.decodeBase64.apply(to: "TWVyaGFiYSBkw7xueWE"), "Merhaba dünya")
        XCTAssertEqual(TextTransform.decodeBase64.apply(to: "TWVyaGFi\nYSBkw7xueWE="), "Merhaba dünya")
    }

    func testBase64DecodeNeedsReadableText() {
        // Plain words often look like Base64 but decode to bytes that are not text.
        for word in ["test", "hello", "abcd"] {
            XCTAssertNil(TextTransform.decodeBase64.apply(to: word), word)
            XCTAssertFalse(TextTransform.available(for: word).contains(.decodeBase64), word)
        }
    }

    func testURLDecodeAndEncode() {
        XCTAssertEqual(TextTransform.decodeURL.apply(to: "a%20b%2Bc+d"), "a b+c d")
        XCTAssertEqual(TextTransform.encodeURL.apply(to: "a b+c&d=ğ"), "a%20b%2Bc%26d%3D%C4%9F")
    }

    func testURLDecodeNeedsPercentEncoding() {
        XCTAssertNil(TextTransform.decodeURL.apply(to: "plain text"))
        XCTAssertNil(TextTransform.decodeURL.apply(to: "+90 555 123 45 67"))
        XCTAssertFalse(TextTransform.available(for: "1+1=2").contains(.decodeURL))
    }

    func testUnixSecondsAndMillis() {
        XCTAssertEqual(TextTransform.unixTimeToDate.apply(to: "1797801257", timeZone: istanbul), "2026-12-21 00:14:17")
        XCTAssertEqual(TextTransform.unixTimeToDate.apply(to: "1797801257000", timeZone: istanbul), "2026-12-21 00:14:17")
        XCTAssertEqual(TextTransform.unixTimeToDate.apply(to: " 1797801257\n", timeZone: istanbul), "2026-12-21 00:14:17")
    }

    func testOutOfRangeNumberIsNotATime() {
        XCTAssertNil(TextTransform.unixTimeToDate.apply(to: "123456"))
        XCTAssertNil(TextTransform.unixTimeToDate.apply(to: "9999999999"))
        XCTAssertNil(TextTransform.unixTimeToDate.apply(to: "0978307199"))
        XCTAssertEqual(TextTransform.unixTimeToDate.apply(to: "0978307200", timeZone: TimeZone(identifier: "UTC")!),
                       "2001-01-01 00:00:00")
    }

    func testAvailableTransformsFollowTheText() {
        XCTAssertEqual(TextTransform.available(for: #"{"a":1}"#), [.formatJSON, .encodeBase64, .encodeURL])
        XCTAssertEqual(TextTransform.available(for: "{\n  \"a\": 1\n}"), [.minifyJSON, .encodeBase64, .encodeURL])
        XCTAssertEqual(TextTransform.available(for: "1797801257"), [.encodeBase64, .encodeURL, .unixTimeToDate])
        XCTAssertEqual(TextTransform.available(for: ""), [])
    }

    func testHugeTextGetsNoTransforms() {
        XCTAssertEqual(TextTransform.available(for: String(repeating: "a", count: ClipLimits.maxTransformBytes + 1)), [])
    }
}
