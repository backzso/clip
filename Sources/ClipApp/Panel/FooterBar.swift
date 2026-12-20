import AppKit
import SwiftUI

struct FooterBar: View {
    let targetAppName: String?
    let canPaste: Bool
    var onPaste: () -> Void
    var onShowActions: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 16, height: 16)
            Text("Clip")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
            Spacer()
            Button(action: onPaste) {
                HStack(spacing: 6) {
                    Text(pasteTitle)
                    KeyCap("↵")
                }
            }
            .buttonStyle(.plain)
            .disabled(!canPaste)
            Divider()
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
        .font(.system(size: 12))
        .padding(.horizontal, 14)
        .frame(height: 40)
    }

    private var pasteTitle: String {
        if let targetAppName {
            return String(localized: "Paste to \(targetAppName)")
        }
        return String(localized: "Paste")
    }
}

struct KeyCap: View {
    let symbol: String

    init(_ symbol: String) {
        self.symbol = symbol
    }

    var body: some View {
        Text(symbol)
            .font(.system(size: 11, weight: .medium))
            .frame(minWidth: 18, minHeight: 18)
            .background(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(Color.primary.opacity(0.08))
            )
    }
}
