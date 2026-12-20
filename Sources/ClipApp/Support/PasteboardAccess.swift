import AppKit

/// Whether macOS lets Clip read what other apps copy: Privacy & Security > Paste from Other Apps,
/// in macOS 15.4 and later.
enum PasteboardAccess {
    /// True when Clip has been denied, so nothing new reaches the history.
    static var isDenied: Bool {
        guard #available(macOS 15.4, *) else { return false }
        return isDenied(NSPasteboard.general.accessBehavior)
    }

    /// Only an explicit denial counts: "ask" is also what macOS reports while it shows no alerts.
    @available(macOS 15.4, *)
    static func isDenied(_ behavior: NSPasteboard.AccessBehavior) -> Bool {
        behavior == .alwaysDeny
    }

    static func openSystemSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Pasteboard") {
            NSWorkspace.shared.open(url)
        }
    }
}
