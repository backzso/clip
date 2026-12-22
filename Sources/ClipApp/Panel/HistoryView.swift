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
    /// The footer's paste button: pastes the selected entry, or the entries selected together.
    var onPasteSelected: () -> Void = {}
    var onCopySelected: () -> Void = {}
    /// Opens the setting that lets Clip paste.
    var onAllowPasting: () -> Void = {}
    @FocusState private var searchFocused: Bool
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(spacing: 0) {
            searchBar
            ThemeDivider()
            HStack(spacing: 0) {
                HistoryList(model: model, onActivate: onActivate, onAction: onAction)
                    .frame(width: 312)
                ThemeDivider(vertical: true)
                if let result = model.transformPreview {
                    TransformResultView(result: result, onCopy: onCopySelected, onClose: model.closeTransform)
                } else if model.isMultiSelecting {
                    SelectionPreview(items: model.selectedItems)
                } else {
                    PreviewPane(detail: model.detail, suggestions: suggestions) { action in
                        if let item = model.detail?.summary { onAction(action, item) }
                    }
                }
            }
            ThemeDivider()
            FooterBar(
                targetAppName: model.targetAppName,
                canPaste: model.selectedItem != nil,
                pastesResult: model.transformPreview != nil,
                count: model.isMultiSelecting ? model.selection.count : 1,
                ability: model.pasteAbility,
                onPaste: onPasteSelected,
                onCopy: onCopySelected,
                onAllowPasting: onAllowPasting,
                onShowActions: onShowActions
            )
        }
        .overlay(ThemeOverlay(decorations: theme.decorations, tick: theme.secondaryAccent.color).equatable())
        .overlay(
            PanelOutline(shape: theme.shape)
                .stroke(theme.outline.color, lineWidth: theme.outlineWidth)
                .padding(theme.outlineWidth / 2)
        )
        .onAppear { searchFocused = true }
        .onChange(of: model.focusRequest) { searchFocused = true }
    }

    private var suggestions: [ClipAction] {
        guard let detail = model.detail else { return [] }
        return ClipAction.suggested(for: detail.summary.kind, transforms: model.transforms(for: detail.summary.id),
                                    hasRecognizedText: detail.recognizedText != nil)
    }

    private var searchBar: some View {
        HStack(spacing: 10) {
            SearchLeadView(lead: theme.searchLead, color: theme.searchIcon.color, font: theme.fonts.search.font())
            ZStack(alignment: .leading) {
                if model.query.isEmpty {
                    // Drawn here because the text field dims its own prompt below a readable contrast.
                    Text("Type to filter…")
                        .font(theme.fonts.search.font())
                        .foregroundStyle(theme.placeholder.color)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                TextField("", text: $model.query)
                    .textFieldStyle(.plain)
                    .font(theme.fonts.search.font())
                    .foregroundStyle(theme.text.color)
                    .focused($searchFocused)
                    .accessibilityLabel(String(localized: "Type to filter…"))
            }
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
    @Environment(\.theme) private var theme
    @State private var lastClick: (id: ClipID, time: TimeInterval)?

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    // One flat list of headings and entries, so an entry that moves to another section
                    // (pinning) is a move within the list and its row is drawn again.
                    ForEach(rows) { row in
                        switch row {
                        case .header(let section):
                            Text(theme.sectionPrefix + section.title)
                                .font(theme.fonts.heading.font())
                                .foregroundStyle(theme.section.color)
                                .padding(.horizontal, 8)
                                .padding(.top, 10)
                                .padding(.bottom, 2)
                        case .item(let item):
                            ItemRow(item: item,
                                    isSelected: item.id == model.selectedID || model.selection.contains(item.id),
                                    isHovered: item.id == model.hoveredID,
                                    order: model.isMultiSelecting ? model.selection.firstIndex(of: item.id).map { $0 + 1 } : nil,
                                    onTogglePin: { onAction(.togglePin, item) })
                                .onHover { model.setHovered(item.id, $0) }
                                .onTapGesture { click(item) }
                                .contextMenu {
                                    RowActionsMenu(item: item,
                                                   actions: ClipAction.actions(
                                                       for: item, transforms: model.transforms(for: item.id),
                                                       hasRecognizedText: model.loadedDetail(for: item.id)?.recognizedText != nil),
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
                if let id { proxy.scrollTo(HistoryRow.ID.item(id)) }
            }
            .overlay {
                if model.flatItems.isEmpty {
                    Text(model.isHistoryEmpty
                         ? String(localized: "Copy something and it shows up here.")
                         : String(localized: "No matches"))
                        .font(theme.fonts.ui.font())
                        .foregroundStyle(theme.secondary.color)
                        .multilineTextAlignment(.center)
                        .padding(24)
                }
            }
        }
    }

    private var rows: [HistoryRow] {
        model.sections.flatMap { group in [HistoryRow.header(group.section)] + group.items.map(HistoryRow.item) }
    }

    /// Selects on the first click right away; a second click within the double-click interval pastes.
    /// Command-click adds the entry to the ones pasted together.
    private func click(_ item: ClipSummary) {
        if NSEvent.modifierFlags.contains(.command) {
            lastClick = nil
            if !model.toggleInSelection(item.id) { NSSound.beep() }
            return
        }
        let now = ProcessInfo.processInfo.systemUptime
        if let lastClick, lastClick.id == item.id, now - lastClick.time < NSEvent.doubleClickInterval {
            self.lastClick = nil
            onActivate(item)
        } else {
            lastClick = (item.id, now)
            model.select(item.id)
        }
    }
}

/// One line of the history list: a section heading or an entry.
enum HistoryRow: Identifiable {
    case header(ClipSection)
    case item(ClipSummary)

    enum ID: Hashable {
        case header(ClipSection)
        case item(ClipID)
    }

    var id: ID {
        switch self {
        case .header(let section): .header(section)
        case .item(let item): .item(item.id)
        }
    }
}

/// A one-point line in the theme's divider color.
struct ThemeDivider: View {
    var vertical = false
    @Environment(\.theme) private var theme

    var body: some View {
        Rectangle()
            .fill(theme.divider.color)
            .frame(width: vertical ? 1 : nil, height: vertical ? nil : 1)
    }
}

/// What is pasted when several entries are selected: how many, and their lines in order.
private struct SelectionPreview: View {
    let items: [ClipSummary]
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(String(localized: "\(items.count) items selected"))
                .font(theme.fonts.heading.font(size: 12))
                .foregroundStyle(theme.section.color)
            ScrollView {
                Text(items.map(\.displayTitle).joined(separator: "\n"))
                    .font(theme.fonts.preview.font())
                    .foregroundStyle(theme.previewText.color)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

/// The converted text of an entry, shown before it is pasted.
private struct TransformResultView: View {
    let result: TransformPreview
    let onCopy: () -> Void
    let onClose: () -> Void
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(result.transform.title)
                    .font(theme.fonts.heading.font(size: 12))
                    .foregroundStyle(theme.section.color)
                Spacer()
                Button(action: onClose) {
                    HStack(spacing: 6) {
                        Text("Back")
                        KeyCap("esc")
                    }
                }
                .buttonStyle(.plain)
                .font(theme.fonts.ui.font(size: 12))
                .foregroundStyle(theme.secondary.color)
            }
            .padding(.horizontal, 16)
            .frame(height: 40)
            ThemeDivider()
            ScrollView {
                Text(result.text)
                    .font(theme.fonts.preview.font())
                    .foregroundStyle(theme.previewText.color)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                    .padding(16)
            }
            ThemeDivider()
            SuggestionButton(title: String(localized: "Copy result"), action: onCopy)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
