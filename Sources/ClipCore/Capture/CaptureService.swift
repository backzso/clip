import AppKit

/// Holds the "stored" callback for the background consumer. Set and called on the main thread only.
private final class StoredCallback: @unchecked Sendable {
    var action: (() -> Void)?
}

/// A copy waiting to be stored, with the history limits in force when it was made.
private struct PendingCopy: Sendable {
    let captured: CapturedSnapshot
    let maxAge: TimeInterval
    let maxItems: Int
}

/// Connects the pasteboard monitor to the store: copies are classified and stored one at a time, in order.
/// Use it from the main thread.
public final class CaptureService {
    /// Called on the main thread after each stored copy.
    public var onStored: (() -> Void)? {
        get { callback.action }
        set { callback.action = newValue }
    }

    private let callback = StoredCallback()

    private var monitor: PasteboardMonitor!
    private let continuation: AsyncStream<PendingCopy>.Continuation
    private var consumer: Task<Void, Never>?

    public init(
        store: ClipStore,
        preferences: @escaping () -> ClipPreferences,
        pasteboard: PasteboardSource = NSPasteboard.general,
        frontmostApp: @escaping () -> ClipSource = CaptureService.frontmostApplication,
        nameForBundleID: @escaping (String) -> String? = CaptureService.applicationName(forBundleID:),
        interval: TimeInterval = ClipLimits.pollInterval
    ) {
        let (stream, continuation) = AsyncStream.makeStream(of: PendingCopy.self)
        self.continuation = continuation
        monitor = PasteboardMonitor(
            pasteboard: pasteboard,
            interval: interval,
            filter: { CaptureFilter(excludedBundleIDs: Set(preferences().excludedBundleIDs)) },
            frontmostApp: frontmostApp,
            nameForBundleID: nameForBundleID,
            onCapture: { captured in
                let limits = preferences()
                continuation.yield(PendingCopy(captured: captured, maxAge: limits.maxAge, maxItems: limits.maxItems))
            }
        )
        consumer = Task.detached(priority: .utility) { [callback] in
            for await copy in stream {
                let captured = copy.captured
                guard let clip = Classifier.classify(captured.snapshot) else { continue }
                do {
                    try await store.record(clip, source: captured.source, at: captured.date)
                    // The history limits hold after every copy, not only at the hourly cleanup.
                    try await store.applyRetention(maxAge: copy.maxAge, maxItems: copy.maxItems, now: captured.date)
                } catch {
                    continue
                }
                await MainActor.run { callback.action?() }
            }
        }
    }

    deinit {
        continuation.finish()
        consumer?.cancel()
    }

    public func start() { monitor.start() }

    public func stop() { monitor.stop() }

    /// Call right after writing to the pasteboard (pasting from the history), so that write is not stored again.
    public func ignoreCurrentChange() { monitor.ignoreCurrentChange() }

    public static func frontmostApplication() -> ClipSource {
        guard let app = NSWorkspace.shared.frontmostApplication else { return .unknown }
        return ClipSource(bundleIdentifier: app.bundleIdentifier, name: app.localizedName)
    }

    public static func applicationName(forBundleID bundleID: String) -> String? {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return nil }
        return FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
    }
}
