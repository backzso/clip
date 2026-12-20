import AppKit

/// The panel's background: the macOS glass and, over it, the theme's color at the chosen opacity,
/// both cut to the theme's shape. The panel's content sits on top and stays fully opaque.
final class PanelBackgroundView: NSView {
    let glass = NSVisualEffectView()
    let fill = PanelFillView()

    override init(frame: NSRect) {
        super.init(frame: frame)
        glass.blendingMode = .behindWindow
        glass.state = .active
        for view in [glass, fill] as [NSView] {
            view.frame = bounds
            view.autoresizingMask = [.width, .height]
            addSubview(view)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func apply(_ theme: Theme, opacity: Int) {
        let alpha = CGFloat(opacity) / 100
        glass.maskImage = Self.mask(for: theme.shape)
        fill.shape = theme.shape
        switch theme.background {
        case .material:
            glass.material = .popover
            glass.appearance = nil
            glass.isHidden = false
            glass.alphaValue = alpha
            fill.color = nil
        case .solid(let color):
            // Behind a see-through color the glass blurs what is under the panel; an opaque color hides it.
            glass.material = .hudWindow
            glass.appearance = NSAppearance(named: .darkAqua)
            glass.alphaValue = 1
            glass.isHidden = opacity >= 100
            fill.color = color.nsColor.withAlphaComponent(alpha)
        }
    }

    /// A stretchable image of the shape that clips the glass.
    static func mask(for shape: PanelShape) -> NSImage {
        let corner = shape.corner
        let edge = corner * 2 + 1
        let image = NSImage(size: NSSize(width: edge, height: edge), flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(cgPath: shape.path(in: rect, flipped: false)).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: corner, left: corner, bottom: corner, right: corner)
        image.resizingMode = .stretch
        return image
    }
}

/// The theme's background color, drawn in the panel's shape.
final class PanelFillView: NSView {
    var color: NSColor? {
        didSet { needsDisplay = true }
    }
    var shape = PanelShape.rounded(PanelController.cornerRadius) {
        didSet { needsDisplay = true }
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let color else { return }
        color.setFill()
        NSBezierPath(cgPath: shape.path(in: bounds, flipped: isFlipped)).fill()
    }
}
