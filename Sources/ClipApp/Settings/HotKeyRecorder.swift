import AppKit
import ClipCore
import SwiftUI

/// Shows the global shortcut; click it, then press a new one. Escape cancels.
struct HotKeyRecorder: View {
    @ObservedObject var environment: AppEnvironment
    @State private var recording = false
    @State private var monitor: Any?

    var body: some View {
        HStack(spacing: 8) {
            Button(recording ? String(localized: "Type shortcut…") : environment.hotKeyDisplay) {
                recording ? stop() : start()
            }
            .frame(minWidth: 110)
            if environment.current.customHotKey != nil, !recording {
                Button(String(localized: "Reset")) { save(nil) }
            }
        }
        .onDisappear { stop() }
    }

    private func start() {
        recording = true
        environment.setHotKeyPaused?(true)
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == 53 { // Escape
                stop()
            } else if let combo = HotKeyCombo.from(keyCode: event.keyCode, modifiers: event.modifierFlags) {
                save(combo)
                stop()
            } else {
                NSSound.beep()
            }
            return nil
        }
    }

    private func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        guard recording else { return }
        recording = false
        environment.setHotKeyPaused?(false)
    }

    /// nil, or the default combination itself, means "use the default".
    private func save(_ combo: HotKeyCombo?) {
        var updated = environment.current
        let defaultCombo = HotKeyCombo.defaultCombo(vKeyCode: UInt32(KeyCodeResolver.currentKeyCode(for: "v")))
        updated.customHotKey = combo == defaultCombo ? nil : combo
        environment.apply(updated)
    }
}
