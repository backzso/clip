import AppKit
import ClipCore

extension Theme {
    static func named(_ id: ThemeID) -> Theme {
        switch id {
        case .system: system
        case .fullDark: fullDark
        case .cyberpunk: cyberpunk
        case .greenRain: greenRain
        case .aubergine: aubergine
        }
    }

    private static let systemFonts = ThemeFonts(
        ui: .system(size: 13),
        search: .system(size: 17),
        preview: .system(size: 12, design: .monospaced),
        heading: .system(size: 11, weight: .medium)
    )

    private static let monoFonts = ThemeFonts(
        ui: .system(size: 12.5, design: .monospaced),
        search: .system(size: 16, design: .monospaced),
        preview: .system(size: 12, design: .monospaced),
        heading: .system(size: 11, weight: .medium, design: .monospaced)
    )

    /// Version 1's look: the macOS glass and system colors, light or dark with the Mac.
    static let system = Theme(
        id: .system,
        background: .material,
        text: .system(.labelColor),
        secondary: .system(.secondaryLabelColor),
        section: .system(.secondaryLabelColor),
        placeholder: .system(.placeholderTextColor),
        divider: .system(.separatorColor),
        outline: .system(NSColor.labelColor.withAlphaComponent(0.12)),
        accent: .system(.controlAccentColor),
        secondaryAccent: .system(.controlAccentColor),
        selection: .fill(.system(NSColor.labelColor.withAlphaComponent(0.1)), radius: 8),
        selectedText: .system(.labelColor),
        glitchSelectedTitle: false,
        fonts: systemFonts,
        icons: .sfSymbols,
        searchLead: .magnifier,
        shape: .rounded(PanelController.cornerRadius),
        decorations: [],
        sectionPrefix: ""
    )

    /// Pure black, no color at all; the selected row is outlined.
    static let fullDark = Theme(
        id: .fullDark,
        background: .solid(.hex(0x000000)),
        text: .hex(0xF5F5F7),
        secondary: .hex(0x9A9AA0),
        section: .hex(0x8C8C92),
        placeholder: .hex(0x8C8C92),
        divider: .hex(0xFFFFFF, alpha: 0.14),
        outline: .hex(0xFFFFFF, alpha: 0.16),
        accent: .hex(0xFFFFFF),
        secondaryAccent: .hex(0x9A9AA0),
        selection: .outline(.hex(0xFFFFFF, alpha: 0.9), radius: 8),
        selectedText: .hex(0xFFFFFF),
        glitchSelectedTitle: false,
        fonts: systemFonts,
        icons: .minimal,
        searchLead: .thinMagnifier,
        shape: .rounded(PanelController.cornerRadius),
        decorations: [],
        sectionPrefix: ""
    )

    /// Blue-black with neon pink and cyan, cut corners, scanlines and heads-up display brackets.
    static let cyberpunk = Theme(
        id: .cyberpunk,
        background: .solid(.hex(0x070812)),
        text: .hex(0xEEF0FF),
        secondary: .hex(0x8F98C9),
        section: .hex(0x00E5FF),
        placeholder: .hex(0x8F98C9),
        divider: .hex(0xFF2E88, alpha: 0.28),
        outline: .hex(0xFF2E88, alpha: 0.55),
        accent: .hex(0xFF2E88),
        secondaryAccent: .hex(0x00E5FF),
        selection: .brackets(.hex(0xFF2E88), fill: .hex(0xFF2E88, alpha: 0.10)),
        selectedText: .hex(0xFFFFFF),
        glitchSelectedTitle: true,
        fonts: monoFonts,
        icons: .hud,
        searchLead: .crosshair,
        shape: .chamfered(18),
        decorations: [.scanlines, .chamferFrame],
        sectionPrefix: "// "
    )

    /// Green monospaced text on black with a faint, still rain of glyphs.
    static let greenRain = Theme(
        id: .greenRain,
        background: .solid(.hex(0x000000)),
        text: .hex(0xA8FFBD),
        secondary: .hex(0x3FBF66),
        section: .hex(0x3FBF66),
        placeholder: .hex(0x3FBF66),
        divider: .hex(0x00FF41, alpha: 0.18),
        outline: .hex(0x00FF41, alpha: 0.28),
        accent: .hex(0x00FF41),
        secondaryAccent: .hex(0x3FBF66),
        selection: .leftBar(.hex(0x00FF41), fill: .hex(0x00FF41, alpha: 0.13)),
        selectedText: .hex(0xD9FFE3),
        glitchSelectedTitle: false,
        fonts: monoFonts,
        icons: .glyphs,
        searchLead: .prompt(">"),
        shape: .rounded(PanelController.cornerRadius),
        decorations: [.rain],
        sectionPrefix: ""
    )

    /// Aubergine purple and orange, with the Ubuntu fonts when they are installed.
    static let aubergine = Theme(
        id: .aubergine,
        background: .solid(.hex(0x300A24)),
        text: .hex(0xFFFFFF),
        secondary: .hex(0xCDB8C6),
        section: .hex(0xF0794A),
        placeholder: .hex(0xB89AAE),
        divider: .hex(0xFFFFFF, alpha: 0.12),
        outline: .hex(0xFFFFFF, alpha: 0.14),
        accent: .hex(0xE95420),
        secondaryAccent: .hex(0xF0794A),
        selection: .fill(.hex(0xC7461A), radius: 8),
        selectedText: .hex(0xFFFFFF),
        glitchSelectedTitle: false,
        fonts: ThemeFonts(
            ui: .named("Ubuntu-Regular", size: 13),
            search: .named("Ubuntu-Regular", size: 16),
            preview: .named("UbuntuMono-Regular", size: 13.5, fallbackDesign: .monospaced),
            heading: .named("Ubuntu-Medium", size: 11, fallbackWeight: .medium)
        ),
        icons: .ubuntu,
        searchLead: .prompt("~$"),
        shape: .rounded(10),
        decorations: [],
        sectionPrefix: ""
    )
}
