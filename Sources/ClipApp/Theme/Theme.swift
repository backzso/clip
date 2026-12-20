import AppKit
import ClipCore
import SwiftUI

/// Everything that makes one theme look different from another: colors, fonts, icons, the shape of the
/// panel and its decorations. The values come from the theme canvas Bekir approved.
struct Theme {
    let id: ThemeID
    let background: ThemeBackground
    let text: ThemeColor
    let secondary: ThemeColor
    /// Section headings ("Today", "Pinned").
    let section: ThemeColor
    let placeholder: ThemeColor
    let divider: ThemeColor
    /// The line around the panel.
    let outline: ThemeColor
    var outlineWidth: CGFloat = 1
    let accent: ThemeColor
    let secondaryAccent: ThemeColor
    /// Kind icons in the list.
    let icon: ThemeColor
    let selectedIcon: ThemeColor
    let searchIcon: ThemeColor
    /// The text of a text or link entry in the preview.
    let previewText: ThemeColor
    let keycap: KeycapStyle
    let selection: SelectionStyle
    /// Text on the selected row.
    let selectedText: ThemeColor
    var titleEffect = TitleEffect.none
    /// A heavier weight for the selected row's title, if the theme uses one.
    var selectedTitleWeight: Font.Weight?
    let fonts: ThemeFonts
    let icons: IconSet
    let searchLead: SearchLead
    let shape: PanelShape
    let decorations: Set<Decoration>
    /// Written before each section heading.
    let sectionPrefix: String

    /// The opaque background color; nil for the system glass.
    var solidBackground: RGB? {
        if case .solid(let color) = background { return color.rgb }
        return nil
    }
}

enum ThemeBackground {
    /// The macOS glass the panel had in version 1.
    case material
    case solid(ThemeColor)
}

/// How the selected row is marked.
enum SelectionStyle {
    case fill(ThemeColor, radius: CGFloat)
    /// A thin line inside the row's edge.
    case outline(ThemeColor, radius: CGFloat)
    /// Corner brackets like a heads-up display, over a faint fill.
    case brackets(ThemeColor, fill: ThemeColor)
    /// A bar on the left edge, over a faint fill.
    case leftBar(ThemeColor, fill: ThemeColor)

    /// The color behind the selected row's text, if the style has one.
    var fill: ThemeColor? {
        switch self {
        case .fill(let color, _): color
        case .outline: nil
        case .brackets(_, let fill), .leftBar(_, let fill): fill
        }
    }
}

struct ThemeFonts {
    /// Rows, footer and the preview's info rows.
    let ui: FontSpec
    let search: FontSpec
    /// The text of a text or link entry in the preview.
    let preview: FontSpec
    let heading: FontSpec
}

/// A font a theme asks for. A named font that is not installed falls back to the system font with the same design.
enum FontSpec {
    case system(size: CGFloat, weight: Font.Weight? = nil, design: Font.Design? = nil)
    case named(String, size: CGFloat, fallbackWeight: Font.Weight? = nil, fallbackDesign: Font.Design? = nil)
}

/// The drawings for entry kinds in the list.
enum IconSet {
    case sfSymbols
    case minimal
    case hud
    /// Short text such as >_ and ://
    case glyphs
    case ubuntu
}

/// What sits at the start of the search field.
enum SearchLead: Equatable {
    case magnifier
    case thinMagnifier
    case crosshair
    case prompt(String)
}

enum PanelShape {
    case rounded(CGFloat)
    /// Cut corners at the top left and bottom right.
    case chamfered(CGFloat)
}

enum Decoration {
    case scanlines
    /// Faint, still columns of falling glyphs behind the preview.
    case rain
    /// A neon line along the cut-corner edge.
    case chamferFrame
}

/// The look of the small key symbols in the footer.
struct KeycapStyle {
    let fill: ThemeColor
    let border: ThemeColor?
    let text: ThemeColor
    let shape: PanelShape
}

/// An effect on the selected row's title.
enum TitleEffect {
    case none
    /// Copies shifted one point left and right in two colors.
    case glitch(ThemeColor, ThemeColor)
    case glow(ThemeColor)
}
