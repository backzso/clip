import Foundation

/// The headings of the history list.
public enum ClipSection: Int, CaseIterable, Sendable {
    case pinned
    case today
    case yesterday
    case last7Days
    case older
}

public enum ClipGrouping {
    /// Pinned entries are "pinned"; the rest go by the calendar day of their last copy.
    /// "Last 7 days" holds the five days before yesterday. Dates after `now` count as today.
    public static func section(for item: ClipSummary, now: Date, calendar: Calendar) -> ClipSection {
        Boundaries(now: now, calendar: calendar).section(for: item)
    }

    /// Consecutive runs of the same section, in the order given. Empty sections do not appear.
    public static func group(_ items: [ClipSummary], now: Date, calendar: Calendar)
        -> [(section: ClipSection, items: [ClipSummary])] {
        let boundaries = Boundaries(now: now, calendar: calendar)
        var groups: [(section: ClipSection, items: [ClipSummary])] = []
        for item in items {
            let section = boundaries.section(for: item)
            if let last = groups.indices.last, groups[last].section == section {
                groups[last].items.append(item)
            } else {
                groups.append((section: section, items: [item]))
            }
        }
        return groups
    }

    /// Day starts computed once per grouping rather than once per entry.
    private struct Boundaries {
        let startOfToday: Date
        let startOfYesterday: Date
        let startOfWindow: Date

        init(now: Date, calendar: Calendar) {
            startOfToday = calendar.startOfDay(for: now)
            startOfYesterday = calendar.date(byAdding: .day, value: -1, to: startOfToday) ?? startOfToday
            startOfWindow = calendar.date(byAdding: .day, value: -6, to: startOfToday) ?? startOfToday
        }

        func section(for item: ClipSummary) -> ClipSection {
            if item.isPinned { return .pinned }
            let date = item.lastCopiedAt
            if date >= startOfToday { return .today }
            if date >= startOfYesterday { return .yesterday }
            if date >= startOfWindow { return .last7Days }
            return .older
        }
    }
}
