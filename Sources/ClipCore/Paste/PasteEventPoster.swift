#if !CLIP_APP_STORE
import CoreGraphics
import Foundation

/// Sends Command-V to the app the user is in. macOS must allow Clip to control that app.
/// Not part of the App Store build.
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

    /// Where the key presses go.
    public enum Route: Equatable, Sendable {
        /// To the frontmost app, like the keyboard.
        case session
        /// Straight to one process.
        case process(pid_t)
    }

    /// Since macOS 27.3 the user can allow Clip to control only chosen apps. macOS then drops events posted
    /// to the session, but delivers those posted to the process of a chosen app.
    public static func route(allAppsAllowed: Bool, processID: pid_t?) -> Route {
        guard !allAppsAllowed, let processID else { return .session }
        return .process(processID)
    }

    /// Waits briefly for Shift, Option and Control to be released, then pastes with the layout's "V" key.
    @MainActor
    public static func postPaste(_ route: Route) {
        waitForModifierRelease(timeout: ClipLimits.modifierReleaseTimeout)
        guard let events = makePasteEvents(keyCode: KeyCodeResolver.currentKeyCode(for: "v")) else { return }
        switch route {
        case .session:
            events.down.post(tap: .cgSessionEventTap)
            events.up.post(tap: .cgSessionEventTap)
        case .process(let processID):
            events.down.postToPid(processID)
            events.up.postToPid(processID)
        }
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
