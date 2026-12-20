import AppKit
import ClipCore
import SwiftUI

/// The whole panel: search bar, list, preview and footer.
struct HistoryView: View {
    @ObservedObject var model: HistoryViewModel
    var onActivate: (ClipSummary) -> Void = { _ in }
    var onShowActions: () -> Void = {}
    /// A menu action picked for a row with a right click.
    var onAction: (ClipAction, ClipSummary) -> Void = { _, _ in }
    @FocusState private var searchFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            searchBar
            Divider()
            HStack(spacing: 0) {
                HistoryList(model: model, onActivate: onActivate, onAction: onAction)
                    .frame(width: 312)
                Divider()
                PreviewPane(detail: model.detail)
            }
            Divider()
            FooterBar(
                targetAppName: model.targetAppName,
                canPaste: model.selectedItem != nil,
                onPaste: { if let item = model.selectedItem { onActivate(item) } },
                onShowActions: onShowActions
            )
        }
        .overlay(
            RoundedRectangle(cornerRadius: PanelController.cornerRadius, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
        )
        .onAppear { searchFocused = true }
        .onChange(of: model.focusRequest) { searchFocused = true }
    }

    private var searchBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15))
                .foregroundStyle(.secondary)
            TextField(String(localized: "Type to filter…"), text: $model.query)
                .textFieldStyle(.plain)
                .font(.system(size: 17))
                .focused($searchFocused)
            KindFilterMenu(selection: $model.kindFilter)
        }
        .padding(.horizontal, 16)
        .frame(height: 52)
    }
}

private struct HistoryList: View {
    @ObservedObject var model: HistoryViewModel
    var onActivate: (ClipSummary) -> Void
    var onAction: (ClipAction, ClipSummary) -> Void
    @State private var lastClick: (id: ClipID, time: TimeInterval)?

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    ForEach(model.sections) { group in
                        Text(group.section.title)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 8)
                            .padding(.top, 10)
                            .padding(.bottom, 2)
                        ForEach(group.items) { item in
                            ItemRow(item: item, isSelected: item.id == model.selectedID)
                                .id(item.id)
                                .onTapGesture { click(item) }
                                .contextMenu {
                                    RowActionsMenu(item: item, actions: ClipAction.actions(for: item),
                                                   targetAppName: model.targetAppName) { onAction($0, item) }
                                }
                        }
                    }
                    if model.hasMore {
                        // Comes into view at the end of the loaded entries and loads the next page.
                        Color.clear
                            .frame(height: 1)
                            .id(model.flatItems.count)
                            .onAppear { model.loadMore() }
                    }
                }
                .padding(8)
            }
            .onChange(of: model.selectedID) { _, id in
                if let id { proxy.scrollTo(id) }
            }
            .overlay {
                if model.flatItems.isEmpty {
                    Text(model.isHistoryEmpty
                         ? String(localized: "Copy something and it shows up here.")
                         : String(localized: "No matches"))
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(24)
                }
            }
        }
    }

    /// Selects on the first click right away; a second click within the double-click interval pastes.
    private func click(_ item: ClipSummary) {
        let now = ProcessInfo.processInfo.systemUptime
        if let lastClick, lastClick.id == item.id, now - lastClick.time < NSEvent.doubleClickInterval {
            self.lastClick = nil
            onActivate(item)
        } else {
            lastClick = (item.id, now)
            model.selectedID = item.id
        }
    }
}
