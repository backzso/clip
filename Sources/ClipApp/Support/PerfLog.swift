import Foundation
import OSLog

/// Timings for the speed goals (panel opens under 50 ms, search under 16 ms).
/// Read with: log show --info --predicate 'subsystem == "dev.backz.clip" AND category == "perf"'
enum PerfLog {
    private static let logger = Logger(subsystem: "dev.backz.clip", category: "perf")

    static func measure(_ name: StaticString, since start: ContinuousClock.Instant) {
        let elapsed = ContinuousClock.now - start
        let milliseconds = Double(elapsed.components.seconds) * 1_000 + Double(elapsed.components.attoseconds) / 1e15
        logger.info("\(String(describing: name), privacy: .public) \(milliseconds, format: .fixed(precision: 2), privacy: .public) ms")
    }
}
