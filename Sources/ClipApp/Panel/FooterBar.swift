import AppKit
import SwiftUI

struct FooterBar: View {
    let targetAppName: String?
    let canPaste: Bool
    /// True while the preview shows a converted text; the paste button pastes that.
    var pastesResult = false
    /// How many entries the paste button pastes.
    var count = 1
    var ability = PasteAbility.pastes
    var onPaste: () -> Void
    var onCopy: () -> Void = {}
    var onAllowPasting: () -> Void = {}
    var onShowActions: () -> Void
    var onOpenSettings: () -> Void = {}
    @State private var isSettingsHovered = false
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: 12) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 16, height: 16)
            Text("Clip")
                .font(theme.fonts.ui.font(size: 12, weight: .medium))
                .foregroundStyle(theme.secondary.color)
            Button(action: onOpenSettings) {
                Image(systemName: "gearshape")
                    .font(.system(size: 13))
                    .foregroundStyle(isSettingsHovered ? theme.text.color : theme.secondary.color)
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onHover { isSettingsHovered = $0 }
            .help(String(localized: "Settings…") + " (⌘,)")
            .accessibilityLabel(String(localized: "Settings…"))
            .padding(.horizontal, -6)
            if ability == .needsPermission {
                Button(Self.allowTitle(targetAppName: targetAppName), action: onAllowPasting)
                    .buttonStyle(.plain)
                    .underline()
                    .help(String(localized: "macOS asks for your permission before Clip can paste."))
            }
            Spacer()
            Button(action: onPaste) {
                HStack(spacing: 6) {
                    Text(Self.returnTitle(ability: ability, pastesResult: pastesResult, count: count,
                                          targetAppName: targetAppName))
                    KeyCap("↵")
                }
            }
            .buttonStyle(.plain)
            .disabled(!canPaste)
            if ability == .pastes && (count > 1 || pastesResult) {
                Button(action: onCopy) {
                    HStack(spacing: 6) {
                        Text("Copy")
                        KeyCap("⌘")
                        KeyCap("↵")
                    }
                }
                .buttonStyle(.plain)
            }
            ThemeDivider(vertical: true)
                .frame(height: 16)
            Button(action: onShowActions) {
                HStack(spacing: 6) {
                    Text("Actions")
                    KeyCap("⌘")
                    KeyCap("K")
                }
            }
            .buttonStyle(.plain)
            .disabled(!canPaste)
        }
        .font(theme.fonts.ui.font(size: 12))
        .foregroundStyle(theme.text.color)
        .padding(.horizontal, 14)
        .frame(height: 40)
    }

    static func allowTitle(targetAppName: String?) -> String {
        targetAppName.map { String(localized: "Allow pasting into \($0)…") } ?? String(localized: "Allow Clip to paste…")
    }

    /// The title of the Return button. It says "Copy" whenever Return can't paste.
    static func returnTitle(ability: PasteAbility, pastesResult: Bool = false, count: Int, targetAppName: String?) -> String {
        if pastesResult {
            return ability == .pastes ? String(localized: "Paste result") : String(localized: "Copy result")
        }
        guard ability == .pastes else {
            return count > 1 ? String(localized: "Copy \(count) items") : String(localized: "Copy")
        }
        if count > 1 {
            if let targetAppName {
                return String(localized: "Paste \(count) items to \(targetAppName)")
            }
            return String(localized: "Paste \(count) items")
        }
        if let targetAppName {
            return String(localized: "Paste to \(targetAppName)")
        }
        return String(localized: "Paste")
    }
}

struct KeyCap: View {
    let symbol: String
    @Environment(\.theme) private var theme

    init(_ symbol: String) {
        self.symbol = symbol
    }

    var body: some View {
        let style = theme.keycap
        Text(symbol)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(style.text.color)
            .padding(.horizontal, symbol.count > 1 ? 5 : 0)
            .frame(minWidth: 18, minHeight: 18)
            .background(PanelOutline(shape: style.shape).fill(style.fill.color))
            .overlay {
                if let border = style.border {
                    PanelOutline(shape: style.shape).stroke(border.color, lineWidth: 1).padding(0.5)
                }
            }
    }
}
