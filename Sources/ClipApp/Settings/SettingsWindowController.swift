import AppKit
import SwiftUI

@MainActor
final class SettingsWindowController {
    private let environment: AppEnvironment
    private let onShowGuide: () -> Void
    private var window: NSWindow?

    init(environment: AppEnvironment, onShowGuide: @escaping () -> Void) {
        self.environment = environment
        self.onShowGuide = onShowGuide
    }

    /// Opens Settings in front of other apps.
    func show() {
        let window = window ?? makeWindow()
        self.window = window
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    private func makeWindow() -> NSWindow {
        let window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(environment: environment, onShowGuide: onShowGuide)))
        window.title = String(localized: "Clip Settings")
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.center()
        return window
    }

    #if DEBUG
    var debugWindow: NSWindow? { window }
    #endif
}
