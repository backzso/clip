import AppKit

/// A short message near the bottom of the screen under the pointer. It never takes focus or clicks.
@MainActor
enum Toast {
    private static var panel: NSPanel?
    private static var hideTask: Task<Void, Never>?

    static func show(_ message: String) {
        let label = NSTextField(labelWithString: message)
        label.font = .systemFont(ofSize: 13, weight: .medium)
        label.textColor = .labelColor
        let textSize = label.fittingSize
        let size = NSSize(width: ceil(textSize.width) + 36, height: ceil(textSize.height) + 20)

        let background = NSVisualEffectView(frame: NSRect(origin: .zero, size: size))
        background.material = .hudWindow
        background.state = .active
        background.wantsLayer = true
        background.layer?.cornerRadius = size.height / 2
        background.layer?.masksToBounds = true
        label.frame = NSRect(x: 18, y: 10, width: ceil(textSize.width), height: ceil(textSize.height))
        background.addSubview(label)

        let window = panel ?? makePanel()
        panel = window
        window.contentView = background
        window.setContentSize(size)
        let pointer = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(pointer, $0.frame, false) } ?? NSScreen.main
        if let area = screen?.visibleFrame {
            window.setFrameOrigin(NSPoint(x: area.midX - size.width / 2, y: area.minY + 120))
        }
        window.alphaValue = 1
        window.orderFrontRegardless()

        hideTask?.cancel()
        hideTask = Task {
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled else { return }
            window.animator().alphaValue = 0
            try? await Task.sleep(for: .seconds(0.25))
            guard !Task.isCancelled else { return }
            window.orderOut(nil)
        }
    }

    private static func makePanel() -> NSPanel {
        let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = .statusBar
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        return panel
    }
}
