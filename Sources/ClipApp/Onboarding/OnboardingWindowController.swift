import AppKit
import ClipCore
import SwiftUI

/// The setup guide: shown step by step on first launch, and for the permission alone when Clip can't paste into an app.
@MainActor
final class OnboardingWindowController: NSObject, NSWindowDelegate {
    private let environment: AppEnvironment
    private var window: NSWindow?
    private var guide: SetupGuide?

    init(environment: AppEnvironment) {
        self.environment = environment
    }

    func showIfNeeded() {
        if !environment.current.hasCompletedOnboarding { show() }
    }

    /// Opens the guide. With a target app, only the permission to paste into that app.
    func show(target: SetupGuide.Target? = nil) {
        window?.close()
        let guide = SetupGuide(
            target: target,
            style: .current,
            isAllowed: {
                target == nil ? AccessibilityPermission.isTrustedForAnyApp : AccessibilityPermission.isTrusted(for: target?.bundleID)
            },
            onFinish: { [weak self] in self?.window?.close() }
        )
        let view = SetupGuideView(guide: guide, shortcut: environment.hotKeyDisplay, onOpenSettings: {
            AccessibilityPermission.prompt(for: target?.bundleID)
            AccessibilityPermission.openSystemSettings()
        })
        let window = NSWindow(contentViewController: NSHostingController(rootView: view))
        window.title = String(localized: "Set Up Clip")
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        // Stays in view next to System Settings while the user follows the steps there.
        window.level = .floating
        window.delegate = self
        self.guide = guide
        self.window = window
        placeAtTrailingEdge(window)
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    /// The user pressed the shortcut and the history opened.
    func historyOpened() {
        guide?.historyOpened()
    }

    func windowWillClose(_ notification: Notification) {
        window = nil
        guide = nil
        guard !environment.current.hasCompletedOnboarding else { return }
        var updated = environment.current
        updated.hasCompletedOnboarding = true
        environment.apply(updated)
    }

    private func placeAtTrailingEdge(_ window: NSWindow) {
        guard let area = (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame else { return window.center() }
        window.setFrameOrigin(NSPoint(x: area.maxX - window.frame.width - 24, y: area.midY - window.frame.height / 2))
    }

    #if DEBUG
    var debugWindow: NSWindow? { window }
    var debugGuide: SetupGuide? { guide }
    #endif
}
