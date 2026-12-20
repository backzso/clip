import AppKit
import ClipCore

/// The menu bar icon and its menu.
@MainActor
final class StatusItemController {
    private let item: NSStatusItem
    private let openHistoryItem: ClosureMenuItem

    init(onOpenHistory: @escaping () -> Void, onOpenSettings: @escaping () -> Void, onCheckForUpdates: @escaping () -> Void) {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "doc.on.clipboard", accessibilityDescription: "Clip")
        openHistoryItem = ClosureMenuItem(String(localized: "Open History"), key: "", modifiers: []) { onOpenHistory() }

        let menu = NSMenu()
        menu.addItem(openHistoryItem)
        menu.addItem(ClosureMenuItem(String(localized: "Settings…"), key: ",", modifiers: .command) { onOpenSettings() })
        menu.addItem(ClosureMenuItem(String(localized: "Check for Updates…"), key: "", modifiers: []) { onCheckForUpdates() })
        menu.addItem(.separator())
        menu.addItem(withTitle: String(localized: "Quit Clip"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        item.menu = menu
    }

    var isVisible: Bool {
        get { item.isVisible }
        set { item.isVisible = newValue }
    }

    /// Shows the global shortcut next to "Open History".
    func showShortcut(_ combo: HotKeyCombo) {
        openHistoryItem.keyEquivalent = KeyCodeResolver.keyName(for: CGKeyCode(combo.keyCode)).lowercased()
        openHistoryItem.keyEquivalentModifierMask = combo.modifierFlags
    }
}
