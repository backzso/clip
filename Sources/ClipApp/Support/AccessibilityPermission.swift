import AppKit
import ApplicationServices

/// The permission that lets Clip send Command-V to other apps. macOS calls it Accessibility up to macOS 26,
/// Device Control and Data Access in 27.0 to 27.2 and System & App Protection Override since 27.3,
/// where the user can also allow only chosen apps.
enum AccessibilityPermission {
    /// True when Clip may control every app.
    static var isTrustedForAllApps: Bool {
        guard #available(macOS 27.3, *) else { return AXIsProcessTrusted() }
        return check(kAXTrustedCheckTargetAllApplications as String, prompt: false)
    }

    /// True when Clip may control at least one app.
    static var isTrustedForAnyApp: Bool {
        AXIsProcessTrusted()
    }

    /// True when Clip may paste into this app. Without a bundle identifier, true only for all apps.
    static func isTrusted(for bundleID: String?) -> Bool {
        guard #available(macOS 27.3, *), let bundleID else { return isTrustedForAllApps }
        return check(bundleID, prompt: false)
    }

    /// Shows the system dialog. Since macOS 27.3 it asks about this one app only.
    static func prompt(for bundleID: String? = nil) {
        if #available(macOS 27.3, *), let bundleID {
            _ = check(bundleID, prompt: true)
        } else {
            _ = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue(): true] as CFDictionary)
        }
    }

    static func openSystemSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    @available(macOS 27.3, *)
    private static func check(_ target: String, prompt: Bool) -> Bool {
        AXIsProcessTrustedWithOptions([
            kAXTrustedCheckOptionPrompt.takeUnretainedValue(): prompt,
            kAXTrustedCheckOptionTargetBundleIdentifier: target,
        ] as CFDictionary)
    }
}
