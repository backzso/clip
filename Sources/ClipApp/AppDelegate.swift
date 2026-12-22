import AppKit
import ClipCore
import Combine
import OSLog
import SwiftUI

let log = Logger(subsystem: "dev.backz.clip", category: "app")

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var environment: AppEnvironment!
    private var statusItem: StatusItemController!
    private var panel: PanelController!
    private var model: HistoryViewModel!
    private var appearance: PanelAppearance!
    private var recognition: RecognitionQueue!
    private var coordinator: PasteCoordinator!
    private var settings: SettingsWindowController!
    private var onboarding: OnboardingWindowController!
    private let hotKey = GlobalHotKey()
    private var retentionTimer: Timer?
    private var imageObserver: AnyCancellable?
    #if DEBUG
    private var debugHooks: DebugHooks?
    #endif

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        NSApp.mainMenu = MainMenu.make()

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

        statusItem = StatusItemController(
            onOpenHistory: { [weak self] in self?.panel.show() },
            onOpenSettings: { [weak self] in self?.settings.show() },
            onCheckForUpdates: { if let url = Bundle.main.releasesURL { NSWorkspace.shared.open(url) } }
        )
        statusItem.isVisible = environment.current.showMenuBarIcon
        onboarding = OnboardingWindowController(environment: environment)
        settings = SettingsWindowController(environment: environment, onShowGuide: { [weak self] in self?.onboarding.show() })

        FontRegistry.registerFonts(in: Bundle.main.resourceURL?.appendingPathComponent("Fonts"))
        model = HistoryViewModel(store: environment.store)
        appearance = PanelAppearance(preferences: environment.current)
        panel = PanelController(rootView: ThemedPanelRoot(appearance: appearance, content: HistoryView(
            model: model,
            onActivate: { [weak self] item in self?.coordinator.paste(item, mode: .original) },
            onShowActions: { [weak self] in self?.showActions() },
            onAction: { [weak self] action, item in self?.coordinator.perform(action, on: item) },
            onPasteSelected: { [weak self] in _ = self?.handle(.paste(.original)) },
            onCopySelected: { [weak self] in _ = self?.handle(.copyOnly) },
            onAllowPasting: { [weak self] in
                self?.panel.hide()
                self?.showPermissionGuide()
            },
            onOpenSettings: { [weak self] in _ = self?.handle(.openSettings) }
        )))
        panel.apply(appearance.theme, opacity: appearance.backgroundOpacity)
        coordinator = PasteCoordinator(environment: environment, panel: panel, model: model,
                                       showPermissionGuide: { [weak self] in self?.showPermissionGuide() })
        panel.onWillShow = { [weak self] in
            guard let self else { return }
            self.model.targetAppName = self.panel.previousApp?.localizedName
            #if CLIP_APP_STORE
            self.model.pasteAbility = .copiesOnly
            #else
            self.model.pasteAbility = PasteAbility(autoPaste: self.environment.current.autoPaste,
                                                   isTrusted: AccessibilityPermission.isTrusted(
                                                       for: self.panel.previousApp?.bundleIdentifier))
            #endif
            self.model.prepareForShow()
            self.onboarding.historyOpened()
        }
        // Reset on closing rather than on opening, so the panel never shows the last search for a frame.
        panel.onDidHide = { [weak self] in self?.model.reset() }
        imageObserver = model.$enlargedImage.removeDuplicates().dropFirst().sink { [weak self] image in
            self?.panel.showImage(image) { [weak self] in self?.model.closeImage() }
        }
        panel.onCommand = { [weak self] command in
            self?.handle(command) ?? false
        }

        // Vision runs in a helper process, so its memory is given back after each image.
        recognition = RecognitionQueue(store: environment.store,
                                       recognizer: ProcessTextRecognizer.clipHelper() ?? VisionTextRecognizer())
        recognition.onRecognized = { [weak self] in self?.refreshList() }
        environment.capture.onStored = { [weak self] in
            self?.refreshList()
            self?.recognition.wake()
        }
        environment.onHistoryChanged = { [weak self] in self?.refreshList() }
        environment.onChange = { [weak self] old, new in
            self?.preferencesChanged(from: old, to: new)
        }
        environment.setHotKeyPaused = { [weak self] paused in
            guard let self else { return }
            if paused {
                self.hotKey.unregister()
            } else {
                self.registerHotKey()
            }
        }

        environment.capture.start()
        applyRetention()
        retentionTimer = Timer.scheduledTimer(withTimeInterval: 3_600, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.applyRetention() }
        }
        registerHotKey()
        recognition.wake()
        // Load the list and order the panel in once, invisibly, so the first opening is quick too.
        model.reload()
        Task { [weak self] in
            await self?.model.listTask?.value
            self?.panel.prewarm()
        }
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(inputSourceChanged),
            name: .init("com.apple.Carbon.TISNotifySelectedKeyboardInputSourceChanged"),
            object: nil, suspensionBehavior: .deliverImmediately
        )
        #if DEBUG
        DemoSeeder.seedIfRequested(into: environment.store)
        DemoSeeder.seedImageIfRequested(into: environment.store) { [weak self] in
            self?.refreshList()
            self?.recognition.wake()
        }
        if let token = DebugHooks.launchToken() {
            debugHooks = DebugHooks(token: token, panel: panel, model: model, settings: settings, onboarding: onboarding,
                                    perform: { [weak self] in _ = self?.handle($0) })
        }
        #endif

        onboarding.showIfNeeded()
        if environment.hotKeyStatus == .taken {
            warnAboutTakenShortcut()
        }
    }

    /// Opening Clip again (Finder, Spotlight) shows Settings, so a hidden menu bar icon never locks the user out.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        settings.show()
        return false
    }

    // MARK: Panel commands

    private func handle(_ command: PanelCommand) -> Bool {
        switch command {
        case .moveSelection(let delta):
            model.moveSelection(by: delta)
            return true
        case .extendSelection(let delta):
            model.extendSelection(by: delta)
            return true
        case .cycleKindFilter:
            model.cycleKindFilter()
            return true
        case .escape:
            if model.enlargedImage != nil {
                model.closeImage()
            } else if model.transformPreview != nil {
                model.closeTransform()
            } else if model.query.isEmpty {
                panel.hide()
            } else {
                model.query = ""
            }
            return true
        case .showActions:
            showActions()
            return true
        case .toggleImage:
            model.toggleImage()
            return true
        case .openSettings:
            panel.hide()
            settings.show()
            return true
        default:
            return coordinator.handle(command)
        }
    }

    private func showActions() {
        guard let item = model.selectedItem else { return }
        let menu = ActionsMenu.make(
            for: item,
            actions: ClipAction.actions(for: item, transforms: model.transforms(for: item.id),
                                        hasRecognizedText: model.loadedDetail(for: item.id)?.recognizedText != nil),
            targetAppName: model.targetAppName,
            perform: { [weak self] action in self?.coordinator.perform(action, on: item) }
        )
        panel.popUpMenu(menu)
    }

    /// The setup guide for the permission to paste into the app the user was in.
    private func showPermissionGuide() {
        let app = panel.previousApp
        onboarding.show(target: app?.localizedName.map { .init(bundleID: app?.bundleIdentifier, name: $0) })
    }

    // MARK: Preferences

    private func preferencesChanged(from old: ClipPreferences, to new: ClipPreferences) {
        if old.customHotKey != new.customHotKey {
            registerHotKey()
        }
        if old.showMenuBarIcon != new.showMenuBarIcon {
            statusItem.isVisible = new.showMenuBarIcon
        }
        if old.theme != new.theme || old.backgroundOpacity != new.backgroundOpacity {
            appearance.update(from: new)
            panel.apply(appearance.theme, opacity: appearance.backgroundOpacity)
        }
        if old.retentionDays != new.retentionDays || old.maxItems != new.maxItems {
            applyRetention()
        }
    }

    // MARK: Hotkey

    private func registerHotKey() {
        let combo = environment.effectiveHotKey
        do {
            try hotKey.register(combo) { [weak self] in
                MainActor.assumeIsolated { self?.panel.toggle() }
            }
            environment.hotKeyStatus = .registered
            statusItem.showShortcut(combo)
            log.info("Hotkey registered: key \(combo.keyCode, privacy: .public) modifiers \(combo.modifiers, privacy: .public)")
        } catch GlobalHotKey.RegistrationError.alreadyTaken {
            environment.hotKeyStatus = .taken
            log.error("Hotkey is taken by another app")
        } catch {
            environment.hotKeyStatus = .failed
            log.error("Hotkey registration failed: \(String(describing: error), privacy: .public)")
        }
    }

    /// The default shortcut follows the layout's "V" key, so it is registered again when the layout changes.
    @objc private func inputSourceChanged() {
        guard environment.current.customHotKey == nil else { return }
        registerHotKey()
    }

    private func warnAboutTakenShortcut() {
        let alert = NSAlert()
        alert.messageText = String(localized: "\(environment.hotKeyDisplay) is used by another app.")
        alert.informativeText = String(localized: "Choose a different shortcut in Settings.")
        alert.addButton(withTitle: String(localized: "Open Settings"))
        alert.addButton(withTitle: String(localized: "OK"))
        NSApp.activate()
        if alert.runModal() == .alertFirstButtonReturn {
            settings.show()
        }
    }

    // MARK: Retention

    private func applyRetention() {
        let environment = environment!
        Task(priority: .background) { await environment.applyRetention() }
    }

    /// Keeps the list current. While the panel is closed it stays as the next opening should show it:
    /// no search, newest entry selected.
    private func refreshList() {
        model.reload(selectFirst: !panel.isVisible)
    }
}
