import AppKit
import ClipCore

/// The long-lived services the app is built from.
@MainActor
final class AppEnvironment {
    let store: ClipStore
    let preferences: PreferencesStore
    private(set) var capture: CaptureService!
    var current: ClipPreferences

    init(appName: String) throws {
        preferences = PreferencesStore(defaults: .standard)
        current = preferences.load()
        store = try ClipStore(directory: ClipStore.defaultDirectory(appName: appName))
        capture = CaptureService(store: store, preferences: { [unowned self] in
            // The capture timer runs on the main run loop.
            MainActor.assumeIsolated { self.current }
        })
    }
}

extension Bundle {
    var appName: String {
        object(forInfoDictionaryKey: "CFBundleName") as? String ?? "Clip"
    }
}
