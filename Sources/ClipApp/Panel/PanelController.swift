import AppKit
import ClipCore
import SwiftUI

/// Owns the history panel: created once and kept, then shown centred on the screen under the pointer.
@MainActor
final class PanelController {
    static let size = NSSize(width: 780, height: 480)
    static let cornerRadius: CGFloat = 14

    private let panel: HistoryPanel
    /// The app that was frontmost when the panel opened; it receives the paste.
    private(set) var previousApp: NSRunningApplication?
    var onWillShow: (() -> Void)?
    /// Called after the panel closes.
    var onDidHide: (() -> Void)?
    var onCommand: ((PanelCommand) -> Bool)? {
        didSet { panel.onCommand = onCommand }
    }

    var isVisible: Bool { panel.isVisible }

    init<Content: View>(rootView: Content) {
        panel = HistoryPanel(size: Self.size)
        let background = NSVisualEffectView(frame: NSRect(origin: .zero, size: Self.size))
        background.material = .popover
        background.blendingMode = .behindWindow
        background.state = .active
        background.maskImage = Self.roundedMask(radius: Self.cornerRadius)
        let hosting = NSHostingView(rootView: rootView)
        hosting.frame = background.bounds
        hosting.autoresizingMask = [.width, .height]
        background.addSubview(hosting)
        panel.contentView = background
        panel.onResignKey = { [weak self] in self?.hide() }
    }

    func toggle() {
        isVisible ? hide() : show()
    }

    func show() {
        let start = ContinuousClock.now
        defer { PerfLog.measure("panel.show", since: start) }
        let frontmost = NSWorkspace.shared.frontmostApplication
        if frontmost?.processIdentifier != ProcessInfo.processInfo.processIdentifier {
            previousApp = frontmost
        }
        onWillShow?()
        placeOnScreenUnderPointer()
        panel.makeKeyAndOrderFront(nil)
        panel.invalidateShadow()
        panel.displayIfNeeded()
    }

    func hide() {
        guard panel.isVisible else { return }
        panel.orderOut(nil)
        onDidHide?()
    }

    /// Orders the panel in once, fully transparent and without focus, so the first real opening
    /// is as quick as the later ones: the first ordering builds the window's layers and draws every view.
    func prewarm() {
        guard !panel.isVisible else { return }
        let alpha = panel.alphaValue
        let animation = panel.animationBehavior
        // No fade: a fade-out would still be running when the alpha comes back.
        panel.animationBehavior = .none
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        panel.displayIfNeeded()
        panel.orderOut(nil)
        panel.alphaValue = alpha
        panel.animationBehavior = animation
    }

    /// Opens a menu above the footer, at the right edge of the panel.
    func popUpMenu(_ menu: NSMenu) {
        guard let view = panel.contentView else { return }
        let location = NSPoint(x: Self.size.width - menu.size.width - 16, y: 44 + menu.size.height)
        menu.popUp(positioning: nil, at: location, in: view)
    }

    /// A stretchable rounded rectangle that clips the blurred background to the panel's shape.
    private static func roundedMask(radius: CGFloat) -> NSImage {
        let edge = radius * 2 + 1
        let image = NSImage(size: NSSize(width: edge, height: edge), flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
        image.resizingMode = .stretch
        return image
    }

    private func placeOnScreenUnderPointer() {
        let pointer = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(pointer, $0.frame, false) } ?? NSScreen.main
        guard let area = screen?.visibleFrame else { return }
        panel.setFrameOrigin(NSPoint(x: area.midX - Self.size.width / 2, y: area.midY - Self.size.height / 2))
    }

    #if DEBUG
    /// The panel window, for the debug hooks.
    var debugWindow: NSWindow { panel }
    #endif
}
