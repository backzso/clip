import AppKit
import ClipCore

/// A floating panel that takes keyboard focus without activating Clip, so the app the user was in
/// stays frontmost and receives the paste.
final class HistoryPanel: NSPanel {
    /// Handles a routed key press; returning true swallows the event.
    var onCommand: ((PanelCommand) -> Bool)?
    var onResignKey: (() -> Void)?

    init(size: NSSize) {
        super.init(
            contentRect: NSRect(origin: .zero, size: size),
            // Borderless: no title bar to take space or swallow clicks above the search field.
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isMovable = false
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = false
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        animationBehavior = .utilityWindow
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown,
           let command = KeyRouter.command(keyCode: event.keyCode, modifiers: event.modifierFlags,
                                           characters: event.charactersIgnoringModifiers),
           onCommand?(command) == true {
            return
        }
        super.sendEvent(event)
    }

    override func resignKey() {
        super.resignKey()
        onResignKey?()
    }
}
