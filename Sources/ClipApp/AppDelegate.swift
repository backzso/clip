import AppKit
import ClipCore
import OSLog
import SwiftUI

let log = Logger(subsystem: "dev.backz.clip", category: "app")

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?
    private var environment: AppEnvironment!
    private var panel: PanelController!
    private var model: HistoryViewModel!
    private var coordinator: PasteCoordinator!
    private let hotKey = GlobalHotKey()
    private var retentionTimer: Timer?
    #if DEBUG
    private var debugHooks: DebugHooks?
    #endif

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        setUpStatusItem()

        do {
            environment = try AppEnvironment(appName: Bundle.main.appName)
        } catch {
            log.error("Cannot open the history store: \(String(describing: error), privacy: .public)")
            let alert = NSAlert()
            alert.messageText = String(localized: "Clip cannot open its history.")
            alert.informativeText = String(describing: error)
            alert.runModal()
            NSApp.terminate(nil)
            return
        }

        model = HistoryViewModel(store: environment.store)
        panel = PanelController(rootView: HistoryView(
            model: model,
            onActivate: { [weak self] item in self?.coordinator.paste(item, mode: .original) },
            onShowActions: { [weak self] in self?.showActions() }
        ))
        coordinator = PasteCoordinator(environment: environment, panel: panel, model: model)
        panel.onWillShow = { [weak self] in
            guard let self else { return }
            self.model.targetAppName = self.panel.previousApp?.localizedName
            self.model.reset()
        }
        panel.onCommand = { [weak self] command in
            self?.handle(command) ?? false
        }
        environment.capture.onStored = { [weak self] in
            guard let self, self.panel.isVisible else { return }
            self.model.reload()
        }

        environment.capture.start()
        applyRetention()
        retentionTimer = Timer.scheduledTimer(withTimeInterval: 3_600, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.applyRetention() }
        }
        registerHotKey()
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(inputSourceChanged),
            name: .init("com.apple.Carbon.TISNotifySelectedKeyboardInputSourceChanged"),
            object: nil, suspensionBehavior: .deliverImmediately
        )
        #if DEBUG
        debugHooks = DebugHooks(panel: panel, model: model, perform: { [weak self] in _ = self?.handle($0) })
        #endif
    }

    // MARK: Panel commands

    private func handle(_ command: PanelCommand) -> Bool {
        switch command {
        case .moveSelection(let delta):
            model.moveSelection(by: delta)
            return true
        case .cycleKindFilter:
            model.cycleKindFilter()
            return true
        case .escape:
            if model.query.isEmpty {
                panel.hide()
            } else {
                model.query = ""
            }
            return true
        case .showActions:
            showActions()
            return true
        case .openSettings:
            return false
        default:
            return coordinator.handle(command)
        }
    }

    private func showActions() {
        guard let item = model.selectedItem else { return }
        let menu = ActionsMenu.make(
            for: item,
            targetAppName: model.targetAppName,
            perform: { [weak self] command in _ = self?.handle(command) },
            openLink: { [weak self] in self?.coordinator.openSelectedLink() },
            revealFiles: { [weak self] in self?.coordinator.revealSelectedFiles() }
        )
        panel.popUpMenu(menu)
    }

    // MARK: Hotkey

    private func registerHotKey() {
        let combo = environment.current.customHotKey
            ?? HotKeyCombo.defaultCombo(vKeyCode: UInt32(KeyCodeResolver.currentKeyCode(for: "v")))
        do {
            try hotKey.register(combo) { [weak self] in
                MainActor.assumeIsolated { self?.panel.toggle() }
            }
            log.info("Hotkey registered: key \(combo.keyCode, privacy: .public) modifiers \(combo.modifiers, privacy: .public)")
        } catch {
            log.error("Hotkey registration failed: \(String(describing: error), privacy: .public)")
        }
    }

    /// The default shortcut follows the layout's "V" key, so it is registered again when the layout changes.
    @objc private func inputSourceChanged() {
        guard environment.current.customHotKey == nil else { return }
        registerHotKey()
    }

    // MARK: Retention

    private func applyRetention() {
        let preferences = environment.current
        let store = environment.store
        Task.detached(priority: .background) {
            _ = try? await store.applyRetention(
                maxAge: TimeInterval(preferences.retentionDays) * 86_400,
                maxItems: preferences.maxItems,
                now: Date()
            )
        }
    }

    // MARK: Status item

    private func setUpStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "doc.on.clipboard", accessibilityDescription: "Clip")
        let menu = NSMenu()
        menu.addItem(withTitle: String(localized: "Quit Clip"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        item.menu = menu
        statusItem = item
    }
}
