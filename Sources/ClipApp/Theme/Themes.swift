import AppKit
import ClipCore

/// The five themes. Colors, fonts and icons follow the "Clip temaları" canvas.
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
        icon: .system(.secondaryLabelColor),
        selectedIcon: .system(.secondaryLabelColor),
        searchIcon: .system(.secondaryLabelColor),
        previewText: .system(.labelColor),
        keycap: KeycapStyle(fill: .system(NSColor.labelColor.withAlphaComponent(0.08)), border: nil,
                            text: .system(.labelColor), shape: .rounded(4)),
        selection: .fill(.system(NSColor.labelColor.withAlphaComponent(0.1)), radius: 8),
        selectedText: .system(.labelColor),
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
        divider: .hex(0x1C1C1F),
        outline: .hex(0x2C2C2E),
        accent: .hex(0xFFFFFF),
        secondaryAccent: .hex(0x9A9AA0),
        icon: .hex(0x9A9AA0),
        selectedIcon: .hex(0xFFFFFF),
        searchIcon: .hex(0x8C8C92),
        previewText: .hex(0xE8E8ED),
        keycap: KeycapStyle(fill: .hex(0x000000, alpha: 0), border: .hex(0x3A3A3C), text: .hex(0xC7C7CC),
                            shape: .rounded(4)),
        selection: .outline(.hex(0xFFFFFF, alpha: 0.9), radius: 8),
        selectedText: .hex(0xFFFFFF),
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
        section: .hex(0xFF2E88),
        placeholder: .hex(0x6F78AA),
        divider: .hex(0x00E5FF, alpha: 0.16),
        outline: .hex(0xFF2E88),
        outlineWidth: 1.5,
        accent: .hex(0xFF2E88),
        secondaryAccent: .hex(0x00E5FF),
        icon: .hex(0x00E5FF),
        selectedIcon: .hex(0xFFFFFF),
        searchIcon: .hex(0x00E5FF),
        previewText: .hex(0xD9FBFF),
        keycap: KeycapStyle(fill: .hex(0x00E5FF, alpha: 0.08), border: .hex(0x00E5FF, alpha: 0.7),
                            text: .hex(0x00E5FF), shape: .chamfered(4)),
        selection: .brackets(.hex(0xFF2E88), fill: .hex(0xFF2E88, alpha: 0.10)),
        selectedText: .hex(0xFFFFFF),
        titleEffect: .glitch(.hex(0x00E5FF, alpha: 0.8), .hex(0xFF2E88, alpha: 0.8)),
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
        section: .hex(0x00FF41),
        placeholder: .hex(0x2E8B4A),
        divider: .hex(0x00FF41, alpha: 0.16),
        outline: .hex(0x00FF41, alpha: 0.32),
        accent: .hex(0x00FF41),
        secondaryAccent: .hex(0x3FBF66),
        icon: .hex(0x2FD15A),
        selectedIcon: .hex(0xD9FFE3),
        searchIcon: .hex(0x00FF41),
        previewText: .hex(0xB9FFCA),
        keycap: KeycapStyle(fill: .hex(0x000000, alpha: 0.7), border: .hex(0x00FF41, alpha: 0.55),
                            text: .hex(0x00FF41), shape: .rounded(2)),
        selection: .leftBar(.hex(0x00FF41), fill: .hex(0x00FF41, alpha: 0.13)),
        selectedText: .hex(0xE6FFEC),
        titleEffect: .glow(.hex(0x00FF41, alpha: 0.6)),
        fonts: monoFonts,
        icons: .glyphs,
        searchLead: .prompt(">"),
        shape: .rounded(8),
        decorations: [.rain],
        sectionPrefix: ""
    )

    /// Aubergine purple and orange, with the Ubuntu fonts when they are bundled.
    static let aubergine = Theme(
        id: .aubergine,
        background: .solid(.hex(0x300A24)),
        text: .hex(0xFFFFFF),
        secondary: .hex(0xC9B1C1),
        section: .hex(0xF0794A),
        placeholder: .hex(0xA3879A),
        divider: .hex(0xFFFFFF, alpha: 0.09),
        outline: .hex(0xFFFFFF, alpha: 0.09),
        accent: .hex(0xE95420),
        secondaryAccent: .hex(0xF0794A),
        icon: .hex(0xC9B1C1),
        selectedIcon: .hex(0xFFFFFF),
        searchIcon: .hex(0xE95420),
        previewText: .hex(0xF2E6EE),
        keycap: KeycapStyle(fill: .hex(0xFFFFFF, alpha: 0.1), border: .hex(0xFFFFFF, alpha: 0.18),
                            text: .hex(0xF2E6EE), shape: .rounded(4)),
        selection: .fill(.hex(0xC7461A), radius: 8),
        selectedText: .hex(0xFFFFFF),
        selectedTitleWeight: .medium,
        fonts: ThemeFonts(
            ui: .named("Ubuntu-Regular", size: 13),
            search: .named("UbuntuMono-Regular", size: 16, fallbackDesign: .monospaced),
            preview: .named("UbuntuMono-Regular", size: 13.5, fallbackDesign: .monospaced),
            heading: .named("Ubuntu-Bold", size: 11, fallbackWeight: .bold)
        ),
        icons: .ubuntu,
        searchLead: .prompt("~$"),
        shape: .rounded(12),
        decorations: [],
        sectionPrefix: ""
    )
}
