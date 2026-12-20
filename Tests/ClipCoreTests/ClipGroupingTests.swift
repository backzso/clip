import XCTest
@testable import ClipCore

final class ClipGroupingTests: XCTestCase {
    var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Istanbul")!
        return calendar
    }()

    func date(_ month: Int, _ day: Int, _ hour: Int, _ minute: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute))!
    }

    var now: Date { date(12, 20, 17, 0) }

    func summary(_ id: Int64, _ date: Date, pinned: Bool = false) -> ClipSummary {
        ClipSummary(id: ClipID(rawValue: id), kind: .text, preview: "\(id)", source: .unknown,
                    firstCopiedAt: date, lastCopiedAt: date, copyCount: 1, isPinned: pinned,
                    metadata: ClipMetadata(byteCount: 1), thumbnailURL: nil)
    }

    func section(_ date: Date, pinned: Bool = false) -> ClipSection {
        ClipGrouping.section(for: summary(1, date, pinned: pinned), now: now, calendar: calendar)
    }

    func testSections() {
        XCTAssertEqual(section(date(12, 20, 9, 0)), .today)
        XCTAssertEqual(section(date(12, 20, 0, 0)), .today)
        XCTAssertEqual(section(date(12, 19, 23, 59)), .yesterday)
        XCTAssertEqual(section(date(12, 19, 0, 0)), .yesterday)
        XCTAssertEqual(section(date(12, 18, 23, 59)), .last7Days)
        XCTAssertEqual(section(date(12, 14, 0, 0)), .last7Days)
        XCTAssertEqual(section(date(12, 13, 23, 59)), .older)
        XCTAssertEqual(section(date(1, 1, 0, 0), pinned: true), .pinned)
    }

    func testFutureDateIsToday() {
        XCTAssertEqual(section(date(12, 21, 10, 0)), .today)
    }

    func testGroupSkipsEmptySectionsAndKeepsOrder() {
        let items = [
            summary(1, date(12, 1, 0, 0), pinned: true),
            summary(2, date(12, 20, 16, 0)),
            summary(3, date(12, 20, 10, 0)),
            summary(4, date(11, 1, 0, 0)),
        ]
        let groups = ClipGrouping.group(items, now: now, calendar: calendar)
        XCTAssertEqual(groups.map(\.section), [.pinned, .today, .older])
        XCTAssertEqual(groups.map { $0.items.map(\.id.rawValue) }, [[1], [2, 3], [4]])
    }
}
