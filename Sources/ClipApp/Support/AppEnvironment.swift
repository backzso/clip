import AppKit
import ClipCore

/// The long-lived services the app is built from, and the current preferences.
@MainActor
final class AppEnvironment: ObservableObject {
    enum HotKeyStatus: Equatable {
        case registered
        case taken
        case failed
    }

    let store: ClipStore
    let preferences: PreferencesStore
    private(set) var capture: CaptureService!
    @Published private(set) var current: ClipPreferences
    @Published var hotKeyStatus: HotKeyStatus = .registered
    /// Called after a change is saved, with the old and the new preferences.
    var onChange: ((ClipPreferences, ClipPreferences) -> Void)?
    /// Turns the global shortcut off while Settings records a new one, and back on.
    var setHotKeyPaused: ((Bool) -> Void)?
    /// Called after entries were removed outside the panel (Clear History, the history limits).
    var onHistoryChanged: (() -> Void)?

    init(store: ClipStore, preferences: PreferencesStore) {
        self.store = store
        self.preferences = preferences
        current = preferences.load()
        capture = CaptureService(store: store, preferences: { [unowned self] in
            // The capture timer runs on the main run loop.
            MainActor.assumeIsolated { self.current }
        })
    }

    convenience init(appName: String) throws {
        var directory = ClipStore.defaultDirectory(appName: appName)
        #if DEBUG
        // -storePath <dir> keeps test and demo data out of the real history.
        if let path = UserDefaults.standard.string(forKey: "storePath") {
            directory = URL(fileURLWithPath: path, isDirectory: true)
        }
        #endif
        self.init(store: try ClipStore(directory: directory), preferences: PreferencesStore(defaults: .standard))
    }

    /// Saves new preferences and tells the app what changed. Identical preferences do nothing.
    func apply(_ new: ClipPreferences) {
        guard new != current else { return }
        let old = current
        current = new
        preferences.save(new)
        onChange?(old, new)
    }

    /// "Clear History": removes every entry that is not pinned.
    func clearHistory() async {
        try? await store.clearUnpinned()
        onHistoryChanged?()
    }

    /// Removes what the history limits no longer allow, and tells the app when anything was removed.
    func applyRetention(now: Date = Date()) async {
        let preferences = current
        let removed = (try? await store.applyRetention(
            maxAge: TimeInterval(preferences.retentionDays) * 86_400,
            maxItems: preferences.maxItems,
            now: now
        )) ?? 0
        if removed > 0 { onHistoryChanged?() }
    }

    /// The shortcut in use: the custom one, or Shift-Command and the layout's "V" key.
    var effectiveHotKey: HotKeyCombo {
        current.customHotKey ?? HotKeyCombo.defaultCombo(vKeyCode: UInt32(KeyCodeResolver.currentKeyCode(for: "v")))
    }

    var hotKeyDisplay: String {
        let combo = effectiveHotKey
        return combo.displayString(keyName: KeyCodeResolver.keyName(for: CGKeyCode(combo.keyCode)))
    }
}

extension Bundle {
    var appName: String {
        object(forInfoDictionaryKey: "CFBundleName") as? String ?? "Clip"
    }

    var appVersion: String {
        object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    }

    var releasesURL: URL? {
        (object(forInfoDictionaryKey: "ClipReleasesURL") as? String).flatMap(URL.init(string:))
    }
}
