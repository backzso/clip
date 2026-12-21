import AppKit
import SwiftUI

struct FooterBar: View {
    let targetAppName: String?
    let canPaste: Bool
    /// How many entries the paste button pastes.
    var count = 1
    var onPaste: () -> Void
    var onShowActions: () -> Void
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: 12) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 16, height: 16)
            Text("Clip")
                .font(theme.fonts.ui.font(size: 12, weight: .medium))
                .foregroundStyle(theme.secondary.color)
            Spacer()
            Button(action: onPaste) {
                HStack(spacing: 6) {
                    Text(pasteTitle)
                    KeyCap("↵")
                }
            }
            .buttonStyle(.plain)
            .disabled(!canPaste)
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

    private var pasteTitle: String {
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
            .frame(minWidth: 18, minHeight: 18)
            .background(PanelOutline(shape: style.shape).fill(style.fill.color))
            .overlay {
                if let border = style.border {
                    PanelOutline(shape: style.shape).stroke(border.color, lineWidth: 1).padding(0.5)
                }
            }
    }
}
