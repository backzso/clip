#if DEBUG
import AppKit
import ClipCore
import OSLog

/// Development-only remote control, so the panel can be checked without a person at the keyboard.
/// Post the distributed notification "dev.backz.clip.debug" with one of these objects:
///   show, hide, toggle, state, filter, reload, query:<text>, type:<text>, move:<delta>,
///   ax-prompt, paste, paste-plain, copy, pin, delete, settings, snapshot-settings:<path>,
///   snapshot:<absolute path of a PNG to write>
/// Results are written to the unified log (subsystem dev.backz.clip, category debug).
@MainActor
final class DebugHooks: NSObject {
    private let panel: PanelController
    private let model: HistoryViewModel
    private let perform: (PanelCommand) -> Void
    private let settings: SettingsWindowController
    private let debugLog = Logger(subsystem: "dev.backz.clip", category: "debug")

    init(panel: PanelController, model: HistoryViewModel, settings: SettingsWindowController,
         perform: @escaping (PanelCommand) -> Void) {
        self.panel = panel
        self.model = model
        self.settings = settings
        self.perform = perform
        super.init()
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(handle(_:)), name: .init("dev.backz.clip.debug"),
            object: nil, suspensionBehavior: .deliverImmediately
        )
    }

    @objc private func handle(_ notification: Notification) {
        guard let command = notification.object as? String else { return }
        switch command {
        case "show": panel.show()
        case "hide": panel.hide()
        case "toggle": panel.toggle()
        case "state": logState()
        case "filter": model.cycleKindFilter()
        case "reload": model.reload()
        case "ax-prompt": AccessibilityPermission.prompt()
        case "paste": perform(.paste(.original))
        case "paste-plain": perform(.paste(.plainText))
        case "copy": perform(.copyOnly)
        case "pin": perform(.togglePin)
        case "delete": perform(.delete)
        case "settings": settings.show()
        default:
            if command.hasPrefix("snapshot:") {
                snapshot(panel.debugWindow, to: String(command.dropFirst("snapshot:".count)))
            } else if command.hasPrefix("snapshot-settings:"), let window = settings.debugWindow {
                snapshot(window, to: String(command.dropFirst("snapshot-settings:".count)))
            } else if command.hasPrefix("query:") {
                model.query = String(command.dropFirst("query:".count))
            } else if command.hasPrefix("type:") {
                type(String(command.dropFirst("type:".count)))
            } else if command.hasPrefix("move:"), let delta = Int(command.dropFirst("move:".count)) {
                model.moveSelection(by: delta)
            }
        }
    }

    /// Sends the text to the panel as one key press, through the normal event path.
    private func type(_ text: String) {
        let window = panel.debugWindow
        guard let event = NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber, context: nil, characters: text, charactersIgnoringModifiers: text,
            isARepeat: false, keyCode: 0
        ) else { return }
        NSApp.postEvent(event, atStart: false)
    }

    private func logState() {
        let window = panel.debugWindow
        let frontmost = NSWorkspace.shared.frontmostApplication?.localizedName ?? "?"
        let screen = window.screen?.visibleFrame ?? .zero
        debugLog.info("""
            state visible=\(window.isVisible, privacy: .public) key=\(window.isKeyWindow, privacy: .public) \
            frame=\(NSStringFromRect(window.frame), privacy: .public) screen=\(NSStringFromRect(screen), privacy: .public) \
            frontmost=\(frontmost, privacy: .public) previous=\(self.panel.previousApp?.localizedName ?? "-", privacy: .public) \
            appActive=\(NSApp.isActive, privacy: .public) query="\(self.model.query, privacy: .public)" \
            items=\(self.model.flatItems.count, privacy: .public) \
            selectedIndex=\(self.model.flatItems.firstIndex { $0.id == self.model.selectedID } ?? -1, privacy: .public)
            """)
    }

    private func snapshot(_ window: NSWindow, to path: String) {
        guard let view = window.contentView,
              let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: rep)
        guard let png = rep.representation(using: .png, properties: [:]) else { return }
        do {
            try png.write(to: URL(fileURLWithPath: path))
            debugLog.info("snapshot written \(path, privacy: .public)")
        } catch {
            debugLog.error("snapshot failed \(String(describing: error), privacy: .public)")
        }
    }
}
#endif
