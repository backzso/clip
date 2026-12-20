import AppKit
import ClipCore
import SwiftUI

extension ClipAction {
    /// The menu title of the action for this entry.
    func title(for item: ClipSummary, targetAppName: String?) -> String {
        switch self {
        case .paste: targetAppName.map { String(localized: "Paste to \($0)") } ?? String(localized: "Paste")
        case .pastePlainText: String(localized: "Paste as Plain Text")
        case .copy: String(localized: "Copy")
        case .togglePin: item.isPinned ? String(localized: "Unpin") : String(localized: "Pin")
        case .openLink: String(localized: "Open Link")
        case .revealInFinder: String(localized: "Show in Finder")
        case .delete: String(localized: "Delete")
        }
    }

    /// The panel shortcut that does the same for the selected entry, if there is one.
    var shortcut: (key: String, modifiers: NSEvent.ModifierFlags)? {
        switch self {
        case .paste: ("\r", [])
        case .pastePlainText: ("\r", .shift)
        case .copy: ("\r", .command)
        case .togglePin: ("p", .command)
        case .delete: ("\u{8}", .command)
        case .openLink, .revealInFinder: nil
        }
    }
}

/// The ⌘K menu: every action for the selected entry, with its shortcut.
@MainActor
enum ActionsMenu {
    static func make(
        for item: ClipSummary,
        actions: [[ClipAction]],
        targetAppName: String?,
        perform: @escaping (ClipAction) -> Void
    ) -> NSMenu {
        let menu = NSMenu()
        for (index, section) in actions.enumerated() {
            if index > 0 { menu.addItem(.separator()) }
            for action in section {
                let shortcut = action.shortcut
                menu.addItem(ClosureMenuItem(
                    action.title(for: item, targetAppName: targetAppName),
                    key: shortcut?.key ?? "",
                    modifiers: shortcut?.modifiers ?? []
                ) { perform(action) })
            }
        }
        return menu
    }
}

/// The right-click menu of a row: the actions of the ⌘K menu for the row that was clicked.
struct RowActionsMenu: View {
    let item: ClipSummary
    let actions: [[ClipAction]]
    let targetAppName: String?
    let perform: (ClipAction) -> Void

    var body: some View {
        ForEach(Array(actions.enumerated()), id: \.offset) { index, section in
            if index > 0 { Divider() }
            ForEach(section, id: \.self) { action in
                Button(action.title(for: item, targetAppName: targetAppName)) { perform(action) }
            }
        }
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
