import ClipCore
import SwiftUI

struct KindFilterMenu: View {
    @Binding var selection: ClipKind?
    @Environment(\.theme) private var theme

    var body: some View {
        Menu {
            Picker(selection: $selection) {
                Label(String(localized: "All Types"), systemImage: "square.grid.2x2").tag(ClipKind?.none)
                ForEach(ClipKind.allCases, id: \.self) { kind in
                    Label(kind.filterTitle, systemImage: kind.symbolName).tag(ClipKind?.some(kind))
                }
            } label: {
                EmptyView()
            }
            .pickerStyle(.inline)
        } label: {
            Text(selection?.filterTitle ?? String(localized: "All Types"))
                .font(theme.fonts.ui.font(size: 12))
                .foregroundStyle(theme.text.color)
        }
        .menuStyle(.borderlessButton)
        .tint(theme.text.color)
        .fixedSize()
    }
}
