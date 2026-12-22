import AppKit
import SwiftUI

/// How large an image is shown, in points.
struct ImageLayout: Equatable {
    /// The size the image is drawn at.
    let image: CGSize
    /// The part of it that is visible at once.
    let viewport: CGSize

    var scrolls: Bool { image.height > viewport.height }

    /// At its own size when that fits into `limit`, scaled down otherwise. A very tall image, such as a
    /// screenshot of a whole page, keeps a readable width and scrolls.
    init(pixels: CGSize, scale: CGFloat, limit: CGSize) {
        guard pixels.width > 0, pixels.height > 0 else {
            image = limit
            viewport = limit
            return
        }
        let natural = CGSize(width: pixels.width / scale, height: pixels.height / scale)
        let widthFactor = min(1, limit.width / natural.width)
        let fitFactor = min(widthFactor, limit.height / natural.height)
        let factor = fitFactor < widthFactor / 2 ? widthFactor : fitFactor
        image = CGSize(width: natural.width * factor, height: natural.height * factor)
        viewport = CGSize(width: image.width, height: min(image.height, limit.height))
    }
}

/// Shows an image large in a window over the panel. The window never takes the keyboard, so Return, Escape
/// and typing keep working in the panel.
@MainActor
final class ImageViewer {
    private static let header: CGFloat = 40
    private static let padding: CGFloat = 16
    private static let minimumWidth: CGFloat = 320

    private final class Window: NSPanel {
        override var canBecomeKey: Bool { false }
        override var canBecomeMain: Bool { false }
    }

    /// Takes the first click even though its window is never key.
    private final class HostingView: NSHostingView<AnyView> {
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    }

    private var window: Window?

    /// Opens the window centred on the panel's screen.
    func show(_ image: EnlargedImage, over panel: NSWindow, theme: Theme, onClose: @escaping () -> Void) {
        hide()
        guard let screen = panel.screen ?? NSScreen.main else { return }
        let area = screen.visibleFrame
        let layout = ImageLayout(pixels: image.pixels, scale: screen.backingScaleFactor, limit: CGSize(
            width: area.width * 0.92 - Self.padding * 2,
            height: area.height * 0.92 - Self.padding - Self.header
        ))
        let size = NSSize(width: max(layout.viewport.width + Self.padding * 2, Self.minimumWidth).rounded(.up),
                          height: (layout.viewport.height + Self.padding + Self.header).rounded(.up))
        let frame = NSRect(x: (area.midX - size.width / 2).rounded(), y: (area.midY - size.height / 2).rounded(),
                           width: size.width, height: size.height)

        let window = Window(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        window.level = panel.level
        window.collectionBehavior = panel.collectionBehavior
        window.hidesOnDeactivate = false
        window.isReleasedWhenClosed = false
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.animationBehavior = .none

        let background = PanelBackgroundView(frame: NSRect(origin: .zero, size: size))
        // Always opaque, so nothing shows through next to the picture.
        background.apply(theme, opacity: 100)
        let view = EnlargedImageView(image: image, layout: layout, scale: screen.backingScaleFactor,
                                     header: Self.header, padding: Self.padding, onClose: onClose)
        let hosting = HostingView(rootView: AnyView(view.environment(\.theme, theme)))
        hosting.sizingOptions = []
        hosting.frame = background.bounds
        hosting.autoresizingMask = [.width, .height]
        background.addSubview(hosting)
        window.contentView = background
        // A child window stays above the panel and closes with it.
        panel.addChildWindow(window, ordered: .above)
        self.window = window
    }

    func hide() {
        guard let window else { return }
        window.parent?.removeChildWindow(window)
        window.orderOut(nil)
        self.window = nil
    }

    #if DEBUG
    var debugWindow: NSWindow? { window }
    #endif
}

private struct EnlargedImageView: View {
    let image: EnlargedImage
    let layout: ImageLayout
    let scale: CGFloat
    let header: CGFloat
    let padding: CGFloat
    let onClose: () -> Void
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(image.title)
                    .font(theme.fonts.heading.font(size: 12))
                    .foregroundStyle(theme.section.color)
                Spacer()
                BackButton(action: onClose)
            }
            .padding(.horizontal, padding)
            .frame(height: header)
            Group {
                if layout.scrolls {
                    ScrollView { picture }
                } else {
                    picture
                }
            }
            .frame(width: layout.viewport.width, height: layout.viewport.height)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture(perform: onClose)
        .overlay(
            PanelOutline(shape: theme.shape)
                .stroke(theme.outline.color, lineWidth: theme.outlineWidth)
                .padding(theme.outlineWidth / 2)
                .allowsHitTesting(false)
        )
    }

    private var picture: some View {
        // Enough pixels for the size it is drawn at, up to a limit that keeps very tall images in check.
        LoadedImage(url: image.url, maxPixel: Int(min(max(layout.image.width, layout.image.height) * scale, 12_000).rounded(.up)))
            .frame(width: layout.image.width, height: layout.image.height)
    }
}

/// "Back esc", for views that Escape closes.
struct BackButton: View {
    let action: () -> Void
    @Environment(\.theme) private var theme

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text("Back")
                KeyCap("esc")
            }
        }
        .buttonStyle(.plain)
        .font(theme.fonts.ui.font(size: 12))
        .foregroundStyle(theme.secondary.color)
    }
}
