import Foundation

/// Everything the user can change in Settings.
public struct ClipPreferences: Equatable, Sendable {
    public var retentionDays: Int
    public var maxItems: Int
    public var excludedBundleIDs: [String]
    public var autoPaste: Bool
    public var showMenuBarIcon: Bool
    /// nil means the default Shift-Command-V, resolved for the current keyboard layout.
    public var customHotKey: HotKeyCombo?
    public var hasCompletedOnboarding: Bool

    public init(
        retentionDays: Int,
        maxItems: Int,
        excludedBundleIDs: [String],
        autoPaste: Bool,
        showMenuBarIcon: Bool,
        customHotKey: HotKeyCombo?,
        hasCompletedOnboarding: Bool
    ) {
        self.retentionDays = retentionDays
        self.maxItems = maxItems
        self.excludedBundleIDs = excludedBundleIDs
        self.autoPaste = autoPaste
        self.showMenuBarIcon = showMenuBarIcon
        self.customHotKey = customHotKey
        self.hasCompletedOnboarding = hasCompletedOnboarding
    }

    /// Password managers and the system keychain. Copies from these apps are never stored.
    public static let defaultExcludedBundleIDs = [
        "com.apple.keychainaccess",
        "com.apple.Passwords",
        "com.1password.1password",
        "com.agilebits.onepassword7",
        "com.bitwarden.desktop",
        "com.kaspersky.kpm",
    ]

    /// The same preferences with copies from this app ignored. Adding an app twice keeps one entry.
    public func excludingApp(_ bundleID: String) -> ClipPreferences {
        var copy = self
        if !copy.excludedBundleIDs.contains(bundleID) {
            copy.excludedBundleIDs.append(bundleID)
        }
        return copy
    }

    public static let retentionChoices = [1, 7, 30, 90, 365]
    public static let maxItemChoices = [500, 1_000, 5_000, 10_000]

    /// How long an unpinned entry is kept, in seconds.
    public var maxAge: TimeInterval { TimeInterval(retentionDays) * 86_400 }

    public static let standard = ClipPreferences(
        retentionDays: 30,
        maxItems: 5_000,
        excludedBundleIDs: defaultExcludedBundleIDs,
        autoPaste: true,
        showMenuBarIcon: true,
        customHotKey: nil,
        hasCompletedOnboarding: false
    )
}

/// Reads and writes ClipPreferences in UserDefaults. A missing key falls back to the standard value.
public final class PreferencesStore {
    private enum Key {
        static let retentionDays = "retentionDays"
        static let maxItems = "maxItems"
        static let excludedBundleIDs = "excludedBundleIDs"
        static let autoPaste = "autoPaste"
        static let showMenuBarIcon = "showMenuBarIcon"
        static let customHotKey = "customHotKey"
        static let hasCompletedOnboarding = "hasCompletedOnboarding"
    }

    private let defaults: UserDefaults

    public init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    public func load() -> ClipPreferences {
        let standard = ClipPreferences.standard
        return ClipPreferences(
            retentionDays: defaults.object(forKey: Key.retentionDays) as? Int ?? standard.retentionDays,
            maxItems: defaults.object(forKey: Key.maxItems) as? Int ?? standard.maxItems,
            excludedBundleIDs: defaults.stringArray(forKey: Key.excludedBundleIDs) ?? standard.excludedBundleIDs,
            autoPaste: defaults.object(forKey: Key.autoPaste) as? Bool ?? standard.autoPaste,
            showMenuBarIcon: defaults.object(forKey: Key.showMenuBarIcon) as? Bool ?? standard.showMenuBarIcon,
            customHotKey: defaults.data(forKey: Key.customHotKey).flatMap {
                try? JSONDecoder().decode(HotKeyCombo.self, from: $0)
            },
            hasCompletedOnboarding: defaults.object(forKey: Key.hasCompletedOnboarding) as? Bool
                ?? standard.hasCompletedOnboarding
        )
    }

    public func save(_ preferences: ClipPreferences) {
        defaults.set(preferences.retentionDays, forKey: Key.retentionDays)
        defaults.set(preferences.maxItems, forKey: Key.maxItems)
        defaults.set(preferences.excludedBundleIDs, forKey: Key.excludedBundleIDs)
        defaults.set(preferences.autoPaste, forKey: Key.autoPaste)
        defaults.set(preferences.showMenuBarIcon, forKey: Key.showMenuBarIcon)
        if let combo = preferences.customHotKey, let data = try? JSONEncoder().encode(combo) {
            defaults.set(data, forKey: Key.customHotKey)
        } else {
            defaults.removeObject(forKey: Key.customHotKey)
        }
        defaults.set(preferences.hasCompletedOnboarding, forKey: Key.hasCompletedOnboarding)
    }
}
