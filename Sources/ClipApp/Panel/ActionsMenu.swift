import AppKit
import ClipCore

/// The ⌘K menu: every action for the selected entry, with its shortcut.
@MainActor
enum ActionsMenu {
    static func make(
        for item: ClipSummary,
        targetAppName: String?,
        perform: @escaping (PanelCommand) -> Void,
        openLink: @escaping () -> Void,
        revealFiles: @escaping () -> Void
    ) -> NSMenu {
        let menu = NSMenu()
        let pasteTitle = targetAppName.map { String(localized: "Paste to \($0)") } ?? String(localized: "Paste")
        menu.addItem(ClosureMenuItem(pasteTitle, key: "\r", modifiers: []) { perform(.paste(.original)) })
        if item.kind != .image {
            menu.addItem(ClosureMenuItem(String(localized: "Paste as Plain Text"), key: "\r", modifiers: .shift) {
                perform(.paste(.plainText))
            })
        }
        menu.addItem(ClosureMenuItem(String(localized: "Copy"), key: "\r", modifiers: .command) { perform(.copyOnly) })
        menu.addItem(.separator())
        let pinTitle = item.isPinned ? String(localized: "Unpin") : String(localized: "Pin")
        menu.addItem(ClosureMenuItem(pinTitle, key: "p", modifiers: .command) { perform(.togglePin) })
        if item.kind == .link {
            menu.addItem(ClosureMenuItem(String(localized: "Open Link"), key: "", modifiers: []) { openLink() })
        }
        if item.kind == .file {
            menu.addItem(ClosureMenuItem(String(localized: "Show in Finder"), key: "", modifiers: []) { revealFiles() })
        }
        menu.addItem(.separator())
        menu.addItem(ClosureMenuItem(String(localized: "Delete"), key: "\u{8}", modifiers: .command) { perform(.delete) })
        return menu
    }
}

/// A menu item that runs a closure. Its shortcut shows exactly as written: macOS does not move it
/// to another key for the current keyboard layout, so ⌘, stays ⌘, on Turkish layouts.
final class ClosureMenuItem: NSMenuItem {
    private let handler: () -> Void

    init(_ title: String, key: String, modifiers: NSEvent.ModifierFlags, handler: @escaping () -> Void) {
        self.handler = handler
        super.init(title: title, action: #selector(run), keyEquivalent: key)
        keyEquivalentModifierMask = modifiers
        allowsAutomaticKeyEquivalentLocalization = false
        target = self
    }

    @available(*, unavailable)
    required init(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    @objc private func run() {
        handler()
    }
}
