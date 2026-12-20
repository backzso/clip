import ClipCore
import SwiftUI

struct ItemRow: View {
    let item: ClipSummary
    let isSelected: Bool
    var isHovered = false
    var onTogglePin: () -> Void = {}

    var body: some View {
        HStack(spacing: 10) {
            icon
                .frame(width: 22, height: 22)
            Text(item.displayTitle)
                .font(.system(size: 13))
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: 4)
            if isHovered || item.isPinned {
                PinButton(isPinned: item.isPinned, action: onTogglePin)
            }
        }
        .padding(.horizontal, 8)
        .frame(height: 34)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(isSelected ? Color.primary.opacity(0.1) : Color.clear)
        )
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
            Image(systemName: item.kind.symbolName)
                .font(.system(size: 14))
                .foregroundStyle(.secondary)
        }
    }
}

/// Pins or unpins the row without selecting it. Shown on the row under the pointer and on pinned rows.
private struct PinButton: View {
    let isPinned: Bool
    let action: () -> Void

    var body: some View {
        let title = isPinned ? String(localized: "Unpin") : String(localized: "Pin")
        Button(action: action) {
            Image(systemName: isPinned ? "pin.fill" : "pin")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .frame(width: 22, height: 22)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(title)
        .accessibilityLabel(title)
    }
}
