import ClipCore
import SwiftUI

/// The theme and background opacity the panel is drawn with. A change applies at once, also while the panel is open.
@MainActor
final class PanelAppearance: ObservableObject {
    @Published private(set) var theme: Theme
    @Published private(set) var backgroundOpacity: Int

    init(preferences: ClipPreferences) {
        theme = Theme.named(preferences.theme)
        backgroundOpacity = preferences.backgroundOpacity
    }

    func update(from preferences: ClipPreferences) {
        if theme.id != preferences.theme { theme = Theme.named(preferences.theme) }
        if backgroundOpacity != preferences.backgroundOpacity { backgroundOpacity = preferences.backgroundOpacity }
    }
}

private struct ThemeKey: EnvironmentKey {
    static let defaultValue = Theme.system
}

extension EnvironmentValues {
    /// The theme of the panel the view is in.
    var theme: Theme {
        get { self[ThemeKey.self] }
        set { self[ThemeKey.self] = newValue }
    }
}

/// Hands the current theme to every view in the panel.
struct ThemedPanelRoot<Content: View>: View {
    @ObservedObject var appearance: PanelAppearance
    let content: Content

    var body: some View {
        content.environment(\.theme, appearance.theme)
    }
}

/// The panel's outline as a SwiftUI shape.
struct PanelOutline: Shape {
    let shape: PanelShape

    func path(in rect: CGRect) -> Path {
        Path(shape.path(in: rect, flipped: true))
    }
}

extension PanelShape {
    /// The outline of the panel in `rect`. With `flipped` the y axis points down, as in SwiftUI.
    func path(in rect: CGRect, flipped: Bool) -> CGPath {
        switch self {
        case .rounded(let radius):
            return CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
        case .chamfered(let cut):
            let top = flipped ? rect.minY : rect.maxY
            let bottom = flipped ? rect.maxY : rect.minY
            let down: CGFloat = flipped ? 1 : -1
            let path = CGMutablePath()
            path.move(to: CGPoint(x: rect.minX + cut, y: top))
            path.addLine(to: CGPoint(x: rect.maxX, y: top))
            path.addLine(to: CGPoint(x: rect.maxX, y: bottom - down * cut))
            path.addLine(to: CGPoint(x: rect.maxX - cut, y: bottom))
            path.addLine(to: CGPoint(x: rect.minX, y: bottom))
            path.addLine(to: CGPoint(x: rect.minX, y: top + down * cut))
            path.closeSubpath()
            return path
        }
    }

    /// The size of a corner: the radius, or the length of the cut.
    var corner: CGFloat {
        switch self {
        case .rounded(let radius): radius
        case .chamfered(let cut): cut
        }
    }
}
