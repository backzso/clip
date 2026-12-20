import AppKit

/// What PasteboardMonitor needs from a pasteboard. NSPasteboard conforms; tests use a double.
public protocol PasteboardSource: AnyObject {
    var changeCount: Int { get }
    /// Types of every item on the pasteboard. Reading them does not read any data.
    func currentTypeIdentifiers() -> [String]
    func string(forTypeIdentifier type: String) -> String?
    func readSnapshot(maxBytes: Int) -> SnapshotReadResult
}

extension NSPasteboard: PasteboardSource {
    public func currentTypeIdentifiers() -> [String] {
        (pasteboardItems ?? []).flatMap { $0.types.map(\.rawValue) }
    }

    public func string(forTypeIdentifier type: String) -> String? {
        string(forType: NSPasteboard.PasteboardType(type))
    }

    public func readSnapshot(maxBytes: Int) -> SnapshotReadResult {
        PasteboardReader.read(self, maxBytes: maxBytes)
    }
}

/// A copy that passed the filter, with where and when it happened.
public struct CapturedSnapshot: Sendable {
    public let snapshot: PasteboardSnapshot
    public let source: ClipSource
    public let date: Date
}

/// Polls the pasteboard's change count (macOS sends no change notification) and reports new copies.
/// Private copies are recognized from their types and source app and are never read.
public final class PasteboardMonitor {
    private let pasteboard: PasteboardSource
    private let interval: TimeInterval
    private let filter: () -> CaptureFilter
    private let frontmostApp: () -> ClipSource
    private let nameForBundleID: (String) -> String?
    private let now: () -> Date
    private let onCapture: (CapturedSnapshot) -> Void
    private var lastChangeCount: Int
    private var timer: Timer?

    public init(
        pasteboard: PasteboardSource,
        interval: TimeInterval = ClipLimits.pollInterval,
        filter: @escaping () -> CaptureFilter,
        frontmostApp: @escaping () -> ClipSource,
        nameForBundleID: @escaping (String) -> String?,
        now: @escaping () -> Date = Date.init,
        onCapture: @escaping (CapturedSnapshot) -> Void
    ) {
        self.pasteboard = pasteboard
        self.interval = interval
        self.filter = filter
        self.frontmostApp = frontmostApp
        self.nameForBundleID = nameForBundleID
        self.now = now
        self.onCapture = onCapture
        lastChangeCount = pasteboard.changeCount
    }

    /// Starts polling on the main run loop. Whatever is on the pasteboard now is not captured.
    public func start() {
        stop()
        lastChangeCount = pasteboard.changeCount
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in self?.poll() }
        timer.tolerance = 0.1
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    public func stop() {
        timer?.invalidate()
        timer = nil
    }

    /// Checks once for a new copy.
    public func poll() {
        let changeCount = pasteboard.changeCount
        guard changeCount != lastChangeCount else { return }
        lastChangeCount = changeCount

        let types = pasteboard.currentTypeIdentifiers()
        let filter = filter()
        // Types alone first: a private copy is left before anything on it is read, even its source marker.
        guard filter.skipReason(types: types, sourceBundleID: nil) == nil else { return }
        let source = source(for: types)
        guard filter.skipReason(types: types, sourceBundleID: source.bundleIdentifier) == nil else { return }
        guard case .snapshot(let snapshot) = pasteboard.readSnapshot(maxBytes: ClipLimits.maxItemBytes) else { return }
        onCapture(CapturedSnapshot(snapshot: snapshot, source: source, date: now()))
    }

    /// Call right after the app writes to the pasteboard itself, so that write is not captured as a new copy.
    public func ignoreCurrentChange() {
        lastChangeCount = pasteboard.changeCount
    }

    private func source(for types: [String]) -> ClipSource {
        if types.contains(PasteboardTypes.remote) {
            return .remote
        }
        if types.contains(PasteboardTypes.source),
           let bundleID = pasteboard.string(forTypeIdentifier: PasteboardTypes.source), !bundleID.isEmpty {
            return ClipSource(bundleIdentifier: bundleID, name: nameForBundleID(bundleID))
        }
        return frontmostApp()
    }
}
