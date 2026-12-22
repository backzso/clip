import AppKit
import ClipCore
import SwiftUI

/// On first launch, explains why Clip asks for the Accessibility permission.
@MainActor
final class OnboardingWindowController {
    private let environment: AppEnvironment
    private var window: NSWindow?

    init(environment: AppEnvironment) {
        self.environment = environment
    }

    func showIfNeeded() {
        guard !environment.current.hasCompletedOnboarding else { return }
        #if CLIP_APP_STORE
        finish()
        #else
        if AccessibilityPermission.isTrustedForAnyApp {
            finish()
            return
        }
        let view = OnboardingView(
            shortcut: environment.hotKeyDisplay,
            onOpenSettings: { [weak self] in
                AccessibilityPermission.prompt()
                AccessibilityPermission.openSystemSettings()
                self?.finish()
            },
            onNotNow: { [weak self] in self?.finish() }
        )
        let window = NSWindow(contentViewController: NSHostingController(rootView: view))
        window.title = "Clip"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.center()
        self.window = window
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        #endif
    }

    private func finish() {
        var updated = environment.current
        updated.hasCompletedOnboarding = true
        environment.apply(updated)
        window?.close()
        window = nil
    }

    #if DEBUG
    var debugWindow: NSWindow? { window }
    #endif
}

private struct OnboardingView: View {
    let shortcut: String
    var onOpenSettings: () -> Void
    var onNotNow: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Let Clip paste for you")
                .font(.title2.weight(.semibold))
            Text("Clip needs your permission only to press ⌘V in the app you were using. If macOS offers Choose Apps, you can allow just the apps you paste into.")
            Text("Without it, Clip copies the item and you press ⌘V yourself.")
                .foregroundStyle(.secondary)
            Text("Open your history any time with \(shortcut).")
                .foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button(String(localized: "Not Now"), action: onNotNow)
                Button(String(localized: "Open System Settings"), action: onOpenSettings)
                    .keyboardShortcut(.defaultAction)
            }
            .padding(.top, 6)
        }
        .padding(24)
        .frame(width: 440)
    }
}
