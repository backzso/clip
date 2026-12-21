import ClipCore
import SwiftUI

struct ItemRow: View {
    let item: ClipSummary
    let isSelected: Bool
    var isHovered = false
    /// The entry's place among the entries pasted together.
    var order: Int?
    var onTogglePin: () -> Void = {}
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: 10) {
            icon
                .frame(width: 22, height: 22)
            ThemedTitle(text: item.displayTitle,
                        font: theme.fonts.ui.font(weight: isSelected ? theme.selectedTitleWeight : nil),
                        color: (isSelected ? theme.selectedText : theme.text).color,
                        effect: isSelected ? theme.titleEffect : .none)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: 4)
            if let order {
                OrderBadge(number: order, color: theme.accent)
            }
            if isHovered || item.isPinned {
                PinButton(isPinned: item.isPinned, color: theme.secondary.color, action: onTogglePin)
            }
        }
        .padding(.horizontal, 8)
        .frame(height: 34)
        .background {
            if isSelected { SelectionBackground(style: theme.selection) }
        }
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private var icon: some View {
        if let url = item.thumbnailURL, let thumbnail = ThumbnailCache.shared.image(for: url) {
            Image(nsImage: thumbnail)
                .resizable()
                .scaledToFill()
                .frame(width: 22, height: 22)
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
        } else {
            KindIcon(kind: item.kind, set: theme.icons, color: (isSelected ? theme.selectedIcon : theme.icon).color)
        }
    }
}

/// Pins or unpins the row without selecting it. Shown on the row under the pointer and on pinned rows.
private struct PinButton: View {
    let isPinned: Bool
    let color: Color
    let action: () -> Void

    var body: some View {
        let title = isPinned ? String(localized: "Unpin") : String(localized: "Pin")
        Button(action: action) {
            Image(systemName: isPinned ? "pin.fill" : "pin")
                .font(.system(size: 11))
                .foregroundStyle(color)
                .frame(width: 22, height: 22)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(title)
        .accessibilityLabel(title)
    }
}

/// The place of an entry among the entries pasted together.
private struct OrderBadge: View {
    let number: Int
    let color: ThemeColor

    var body: some View {
        // Dark text on a light accent, white text on a dark one.
        let text: Color = (color.rgb?.luminance ?? 0) > 0.4 ? .black : .white
        Text("\(number)")
            .font(.system(size: 10, weight: .bold).monospacedDigit())
            .foregroundStyle(text)
            .frame(minWidth: 16, minHeight: 16)
            .background(Capsule().fill(color.color))
    }
}
