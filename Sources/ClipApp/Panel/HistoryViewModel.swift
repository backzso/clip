import ClipCore
import Foundation

/// One heading of the list and the entries under it.
struct ClipGroup: Identifiable {
    let section: ClipSection
    let items: [ClipSummary]
    var id: ClipSection { section }
}

/// The result of a transform, waiting to be pasted or copied.
struct TransformPreview: Equatable {
    let itemID: ClipID
    let transform: TextTransform
    let text: String
}

/// The image shown large over the panel.
struct EnlargedImage: Equatable {
    let itemID: ClipID
    let title: String
    let url: URL
    let pixels: CGSize
}

/// State of the history panel: search, filter, list, selection and the selected entry's details.
@MainActor
final class HistoryViewModel: ObservableObject {
    @Published var query = "" {
        didSet {
            guard query != oldValue else { return }
            enlargedImage = nil
            reload(selectFirst: true)
        }
    }
    @Published var kindFilter: ClipKind? {
        didSet {
            guard kindFilter != oldValue else { return }
            enlargedImage = nil
            reload(selectFirst: true)
        }
    }
    @Published private(set) var sections: [ClipGroup] = []
    /// True when the store may hold more matches than the list has loaded.
    @Published private(set) var hasMore = false
    /// The row the keyboard and the preview follow.
    @Published var selectedID: ClipID? {
        didSet {
            guard selectedID != oldValue else { return }
            transformPreview = nil
            enlargedImage = nil
            loadDetail()
        }
    }
    /// The entries chosen to be pasted together, in the order they are pasted. Empty when one entry is selected.
    @Published private(set) var selection: [ClipID] = []
    /// The converted text shown instead of the selected entry's own, if any.
    @Published private(set) var transformPreview: TransformPreview?
    /// The selected image shown large, if any.
    @Published private(set) var enlargedImage: EnlargedImage?
    /// Where a Shift-arrow selection starts.
    private var anchorID: ClipID?
    @Published private(set) var detail: ClipDetail?
    /// Changes every time the panel opens, so the view puts the cursor back in the search field.
    @Published private(set) var focusRequest = 0
    /// Name of the app that will receive the paste.
    @Published var targetAppName: String?
    /// What Return does; checked each time the panel opens.
    @Published var pasteAbility = PasteAbility.pastes
    /// The row under the pointer, if any.
    @Published private(set) var hoveredID: ClipID?
    /// Details of the row under the pointer, for its right-click menu.
    @Published private(set) var hoverDetail: ClipDetail?
    private var detailTransforms: [TextTransform] = []
    private var hoverTransforms: [TextTransform] = []
    var hoverTask: Task<Void, Never>?

    private(set) var flatItems: [ClipSummary] = []
    let store: ClipStore
    let pageSize: Int
    private var limit: Int
    var listTask: Task<Void, Never>?
    var detailTask: Task<Void, Never>?
    private var generation = 0
    private static let filterOrder: [ClipKind?] = [nil, .text, .image, .file, .link]

    init(store: ClipStore, pageSize: Int = ClipLimits.listPageSize) {
        self.store = store
        self.pageSize = pageSize
        self.limit = pageSize
    }

    var selectedItem: ClipSummary? {
        guard let selectedID else { return nil }
        return flatItems.first { $0.id == selectedID }
    }

    var isMultiSelecting: Bool { selection.count > 1 }

    /// Converts the entry's text and shows the result in the preview; Return then pastes it.
    /// Does nothing when the transform does not apply. The entry's details must be loaded.
    func showTransform(_ transform: TextTransform, for id: ClipID) {
        guard let text = loadedDetail(for: id)?.text, let result = transform.apply(to: text) else { return }
        select(id)
        transformPreview = TransformPreview(itemID: id, transform: transform, text: result)
    }

    /// Goes back from a transform's result to the entry itself.
    func closeTransform() {
        transformPreview = nil
    }

    /// Shows the selected image large, or closes it. Does nothing for other entries.
    func toggleImage() {
        if enlargedImage != nil {
            enlargedImage = nil
        } else if !isMultiSelecting, let detail, detail.summary.id == selectedID, detail.summary.kind == .image,
                  let url = detail.imageFileURL {
            let metadata = detail.summary.metadata
            enlargedImage = EnlargedImage(
                itemID: detail.summary.id, title: detail.summary.displayTitle, url: url,
                pixels: CGSize(width: metadata.imageWidth ?? 0, height: metadata.imageHeight ?? 0)
            )
        }
    }

    func closeImage() {
        enlargedImage = nil
    }

    /// The entries to paste: the chosen ones in their order, or the selected one.
    var selectedItems: [ClipSummary] {
        guard isMultiSelecting else { return selectedItem.map { [$0] } ?? [] }
        return selection.compactMap { id in flatItems.first { $0.id == id } }
    }

    /// Selects one entry, leaving any selection of several.
    func select(_ id: ClipID) {
        transformPreview = nil
        selection = []
        anchorID = id
        selectedID = id
    }

    /// Command-click: adds the entry to the entries pasted together, or takes it out. Images can't be
    /// pasted with others, so they are refused (returns false).
    @discardableResult
    func toggleInSelection(_ id: ClipID) -> Bool {
        guard let item = flatItems.first(where: { $0.id == id }), item.kind != .image else { return false }
        var ids = isMultiSelecting ? selection : selectedItem.flatMap { $0.kind == .image ? nil : [$0.id] } ?? []
        if let index = ids.firstIndex(of: id) {
            ids.remove(at: index)
            setSelection(ids, cursor: ids.last ?? id)
        } else {
            ids.append(id)
            setSelection(ids, cursor: id)
        }
        anchorID = selectedID
        return true
    }

    /// Shift-arrow: selects every entry from where the selection started to the next row, in list order.
    /// Images are skipped.
    func extendSelection(by delta: Int) {
        guard let cursor = selectedID, let cursorIndex = flatItems.firstIndex(where: { $0.id == cursor }) else { return }
        var target = cursorIndex + delta
        while flatItems.indices.contains(target), flatItems[target].kind == .image { target += delta }
        guard flatItems.indices.contains(target) else { return }
        let anchor = anchorID ?? cursor
        let anchorIndex = flatItems.firstIndex { $0.id == anchor } ?? cursorIndex
        let range = min(anchorIndex, target)...max(anchorIndex, target)
        setSelection(flatItems[range].filter { $0.kind != .image }.map(\.id), cursor: flatItems[target].id)
        anchorID = anchor
    }

    private func setSelection(_ ids: [ClipID], cursor: ClipID) {
        transformPreview = nil
        selection = ids.count > 1 ? ids : []
        selectedID = cursor
    }

    /// True when nothing is stored at all (as opposed to a search with no matches).
    var isHistoryEmpty: Bool {
        flatItems.isEmpty && query.isEmpty && kindFilter == nil
    }

    /// Called when the panel opens. The list was reset when the panel closed and kept current since,
    /// so this only puts the cursor back in the search field and refreshes the list in place.
    func prepareForShow() {
        focusRequest += 1
        reload()
    }

    /// Empty search, no filter, newest entry selected. Called when the panel closes, so it opens like this.
    func reset() {
        query = ""
        kindFilter = nil
        hoveredID = nil
        transformPreview = nil
        enlargedImage = nil
        focusRequest += 1
        reload(selectFirst: true)
    }

    /// Loads the list again. Only the newest request is applied; older ones are cancelled.
    /// With `selectFirst` the list also starts over from the first page, as for a new search.
    func reload(selectFirst: Bool = false) {
        listTask?.cancel()
        generation += 1
        let generation = generation
        if selectFirst { limit = pageSize }
        let limit = limit
        let query = ClipQuery(text: query, kind: kindFilter, limit: limit)
        let start = ContinuousClock.now
        // Starts right away, off the main thread, while the view is still drawing the new search text.
        let fetch = Task.detached(priority: .userInitiated) { [store] in try await store.list(query) }
        listTask = Task { [weak self] in
            let items = (try? await fetch.value) ?? []
            guard let self, !Task.isCancelled, generation == self.generation else { return }
            self.apply(items, selectFirst: selectFirst, limit: limit)
            PerfLog.measure("list.applied", since: start)
            DispatchQueue.main.async { PerfLog.measure("list.rendered", since: start) }
        }
    }

    /// Loads the next page. Called when the end of the list comes into view; does nothing
    /// while a page is already loading or when everything is loaded.
    func loadMore() {
        guard hasMore else { return }
        hasMore = false
        limit += pageSize
        reload()
    }

    /// Called when the pointer enters or leaves a row. A row's exit can arrive after the next row's entry,
    /// so an exit only clears the row it belongs to.
    func setHovered(_ id: ClipID, _ hovering: Bool) {
        if hovering {
            hoveredID = id
        } else if hoveredID == id {
            hoveredID = nil
        }
        loadHoverDetail()
    }

    /// The details of an entry, when they are loaded: the selected one's or the one under the pointer.
    func loadedDetail(for id: ClipID) -> ClipDetail? {
        if detail?.summary.id == id { return detail }
        if hoverDetail?.summary.id == id { return hoverDetail }
        return nil
    }

    /// The transforms that apply to an entry whose details are loaded (the selected one or the one under
    /// the pointer); none for other entries.
    func transforms(for id: ClipID) -> [TextTransform] {
        if detail?.summary.id == id { return detailTransforms }
        if hoverDetail?.summary.id == id { return hoverTransforms }
        return []
    }

    private func loadHoverDetail() {
        guard let id = hoveredID, id != selectedID, hoverDetail?.summary.id != id else { return }
        hoverTask?.cancel()
        hoverTask = Task { [weak self, store] in
            let detail = try? await store.detail(id)
            guard let self, !Task.isCancelled, self.hoveredID == id else { return }
            self.hoverTransforms = Self.transforms(in: detail)
            self.hoverDetail = detail
        }
    }

    /// Transforms are offered for text and link entries whose details hold the whole text.
    private static func transforms(in detail: ClipDetail?) -> [TextTransform] {
        guard let detail, detail.summary.kind == .text || detail.summary.kind == .link,
              detail.remainingCharacters == 0, let text = detail.text else { return [] }
        return TextTransform.available(for: text)
    }

    func moveSelection(by delta: Int) {
        guard !flatItems.isEmpty else { return }
        let current = flatItems.firstIndex { $0.id == selectedID } ?? 0
        let target = min(max(current + delta, 0), flatItems.count - 1)
        select(flatItems[target].id)
    }

    func cycleKindFilter() {
        let index = Self.filterOrder.firstIndex(of: kindFilter) ?? 0
        kindFilter = Self.filterOrder[(index + 1) % Self.filterOrder.count]
    }

    private func apply(_ items: [ClipSummary], selectFirst: Bool, limit: Int) {
        flatItems = items
        hasMore = items.count >= limit
        sections = ClipGrouping.group(items, now: Date(), calendar: .current)
            .map { ClipGroup(section: $0.section, items: $0.items) }
        // A selection of several keeps the entries that are still listed, in order.
        let remaining = selectFirst ? [] : selection.filter { id in items.contains { $0.id == id } }
        selection = remaining.count > 1 ? remaining : []
        if selectFirst { anchorID = nil }
        let keep = !selectFirst && items.contains { $0.id == selectedID }
        let newSelection = keep ? selectedID : (selection.last ?? remaining.first ?? items.first?.id)
        if newSelection == selectedID {
            loadDetail() // same entry, but its counts or formats may have changed
        } else {
            selectedID = newSelection
        }
    }

    private func loadDetail() {
        detailTask?.cancel()
        guard let id = selectedID else {
            detail = nil
            return
        }
        detailTask = Task { [weak self, store] in
            let detail = try? await store.detail(id)
            guard let self, !Task.isCancelled, self.selectedID == id else { return }
            self.detailTransforms = Self.transforms(in: detail)
            self.detail = detail
        }
    }
}
