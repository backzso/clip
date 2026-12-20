#if !CLIP_APP_STORE
import CoreGraphics
import Foundation

/// Sends Command-V to the frontmost app. Needs the Accessibility permission. Not part of the App Store build.
public enum PasteEventPoster {
    /// Key down and key up for `keyCode` with exactly the Command flag. A private event source keeps keys the
    /// user is still holding (for example Shift after Shift-Return) out of the events.
    public static func makePasteEvents(keyCode: CGKeyCode) -> (down: CGEvent, up: CGEvent)? {
        let source = CGEventSource(stateID: .privateState)
        guard let down = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true),
              let up = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false)
        else { return nil }
        down.flags = .maskCommand
        up.flags = .maskCommand
        return (down, up)
    }

    /// Waits briefly for Shift, Option and Control to be released, then pastes with the layout's "V" key.
    @MainActor
    public static func postPaste() {
        waitForModifierRelease(timeout: ClipLimits.modifierReleaseTimeout)
        guard let events = makePasteEvents(keyCode: KeyCodeResolver.currentKeyCode(for: "v")) else { return }
        events.down.post(tap: .cgSessionEventTap)
        events.up.post(tap: .cgSessionEventTap)
    }

    private static func waitForModifierRelease(timeout: TimeInterval) {
        let others: CGEventFlags = [.maskShift, .maskAlternate, .maskControl]
        let deadline = Date().addingTimeInterval(timeout)
        while !CGEventSource.flagsState(.combinedSessionState).intersection(others).isEmpty, Date() < deadline {
            usleep(10_000)
        }
    }
}
#endif
