#if DEBUG
import AppKit
import ClipCore
import OSLog

/// Development-only remote control, so the panel can be checked without a person at the keyboard.
/// Off unless the app is launched with `-debugHooksToken <token>` (16 characters or more). Then it
/// listens for the distributed notification "dev.backz.clip.debug" whose object is "<token> <command>":
///   show, hide, toggle, state, filter, reload, query:<text>, type:<text>, move:<delta>,
///   ax-prompt, paste, paste-plain, copy, pin, delete, settings, snapshot-settings:<path>,
///   snapshot:<absolute path of a PNG to write>
/// Notifications without the token are ignored. Results go to the unified log
/// (subsystem dev.backz.clip, category debug).
@MainActor
final class DebugHooks: NSObject {
    private let panel: PanelController
    private let model: HistoryViewModel
    private let perform: (PanelCommand) -> Void
    private let settings: SettingsWindowController
    private let onboarding: OnboardingWindowController
    private let debugLog = Logger(subsystem: "dev.backz.clip", category: "debug")
    private let token: String

    /// The token given at launch, or nil (hooks stay off) when there is none or it is shorter than 16 characters.
    static func launchToken(from defaults: UserDefaults = .standard) -> String? {
        guard let token = defaults.string(forKey: "debugHooksToken"), token.count >= 16 else { return nil }
        return token
    }

    /// The command in a notification's object, or nil unless the object starts with the token and a space.
    static func command(in object: String, token: String) -> String? {
        let prefix = token + " "
        guard object.hasPrefix(prefix) else { return nil }
        return String(object.dropFirst(prefix.count))
    }

    init(token: String, panel: PanelController, model: HistoryViewModel, settings: SettingsWindowController,
         onboarding: OnboardingWindowController, perform: @escaping (PanelCommand) -> Void) {
        self.token = token
        self.panel = panel
        self.model = model
        self.settings = settings
        self.onboarding = onboarding
        self.perform = perform
        super.init()
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(handle(_:)), name: .init("dev.backz.clip.debug"),
            object: nil, suspensionBehavior: .deliverImmediately
        )
    }

    @objc private func handle(_ notification: Notification) {
        guard let object = notification.object as? String,
              let command = Self.command(in: object, token: token) else { return }
        debugLog.info("command \(command, privacy: .public)")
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
        case "image": model.toggleImage()
        case "light": NSApp.appearance = NSAppearance(named: .aqua)
        case "guide": onboarding.show()
        case "guide-target": onboarding.show(target: .init(bundleID: "com.apple.Notes", name: "Notes"))
        case "guide-skip": onboarding.debugGuide?.skip()
        default:
            if command.hasPrefix("snapshot:") {
                snapshot(panel.debugWindow, to: String(command.dropFirst("snapshot:".count)))
            } else if command.hasPrefix("snapshot-settings:"), let window = settings.debugWindow {
                snapshot(window, to: String(command.dropFirst("snapshot-settings:".count)))
            } else if command.hasPrefix("snapshot-image:"), let window = panel.debugImageWindow {
                snapshot(window, to: String(command.dropFirst("snapshot-image:".count)))
            } else if command.hasPrefix("snapshot-guide:"), let window = onboarding.debugWindow {
                snapshot(window, to: String(command.dropFirst("snapshot-guide:".count)))
            } else if command.hasPrefix("query:") {
                model.query = String(command.dropFirst("query:".count))
            } else if command.hasPrefix("type:") {
                type(String(command.dropFirst("type:".count)))
            } else if command.hasPrefix("click:") {
                click(String(command.dropFirst("click:".count)), in: panel.debugWindow)
            } else if command.hasPrefix("click-image:"), let window = panel.debugImageWindow {
                click(String(command.dropFirst("click-image:".count)), in: window)
            } else if command.hasPrefix("cmd:") {
                type(String(command.dropFirst("cmd:".count)), modifiers: .command)
            } else if command.hasPrefix("move:"), let delta = Int(command.dropFirst("move:".count)) {
                model.moveSelection(by: delta)
            } else if command.hasPrefix("transform:"), let index = Int(command.dropFirst("transform:".count)),
                      let id = model.selectedID, model.transforms(for: id).indices.contains(index) {
                model.showTransform(model.transforms(for: id)[index], for: id)
            } else if command.hasPrefix("extend:"), let delta = Int(command.dropFirst("extend:".count)) {
                model.extendSelection(by: delta)
            } else if command.hasPrefix("hover:"), let index = Int(command.dropFirst("hover:".count)),
                      model.flatItems.indices.contains(index) {
                model.setHovered(model.flatItems[index].id, true)
            }
        }
    }

    /// Sends the text to the panel as one key press, through the normal event path.
    private func type(_ text: String, modifiers: NSEvent.ModifierFlags = []) {
        let window = panel.debugWindow
        guard let event = NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: modifiers, timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber, context: nil, characters: text, charactersIgnoringModifiers: text,
            isARepeat: false, keyCode: 0
        ) else { return }
        NSApp.postEvent(event, atStart: false)
    }

    /// Clicks a window at "x,y" from its top left corner, through the normal event path.
    private func click(_ position: String, in window: NSWindow) {
        let numbers = position.split(separator: ",").compactMap { Double($0) }
        guard numbers.count == 2 else { return }
        let location = NSPoint(x: numbers[0], y: window.frame.height - numbers[1])
        func post(_ type: NSEvent.EventType) {
            guard let event = NSEvent.mouseEvent(
                with: type, location: location, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1
            ) else { return }
            NSApp.postEvent(event, atStart: false)
        }
        post(.leftMouseDown)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { post(.leftMouseUp) }
    }

    private func logState() {
        let window = panel.debugWindow
        let frontmost = NSWorkspace.shared.frontmostApplication?.localizedName ?? "?"
        let screen = window.screen?.visibleFrame ?? .zero
        debugLog.info("""
            state visible=\(window.isVisible, privacy: .public) key=\(window.isKeyWindow, privacy: .public) \
            frame=\(NSStringFromRect(window.frame), privacy: .public) screen=\(NSStringFromRect(screen), privacy: .public) \
            frontmost=\(frontmost, privacy: .public) previous=\(self.panel.previousApp?.localizedName ?? "-", privacy: .public) \
            image=\(self.panel.debugImageWindow.map { NSStringFromRect($0.frame) } ?? "-", privacy: .public) \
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
