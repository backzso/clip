import XCTest
@testable import ClipCore

final class SearchFoldingTests: XCTestCase {
    func testTurkishAndCase() {
        XCTAssertEqual(SearchFolding.fold("ŞİFRE kapı Ğüç ÖĞRENCİ"), "sifre kapi guc ogrenci")
    }

    func testDiacritics() {
        XCTAssertEqual(SearchFolding.fold("Résumé"), "resume")
    }

    func testTokens() {
        XCTAssertEqual(SearchFolding.tokens(from: "  Kapı   ŞİFRE "), ["kapi", "sifre"])
    }

    func testTokensSplitOnNewlinesAndTabs() {
        XCTAssertEqual(SearchFolding.tokens(from: "bir\niki\tüç"), ["bir", "iki", "uc"])
    }

    func testEmptyQueryHasNoTokens() {
        XCTAssertEqual(SearchFolding.tokens(from: " \n "), [])
    }

    func testQueryExposesFoldedTokens() {
        XCTAssertEqual(ClipQuery(text: "Şifre  Kapı", kind: .text).tokens, ["sifre", "kapi"])
        XCTAssertNil(ClipQuery().kind)
    }
}
