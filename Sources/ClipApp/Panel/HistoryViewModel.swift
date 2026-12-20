import ClipCore
import Foundation

/// One heading of the list and the entries under it.
struct ClipGroup: Identifiable {
    let section: ClipSection
    let items: [ClipSummary]
    var id: ClipSection { section }
}

/// State of the history panel: search, filter, list, selection and the selected entry's details.
@MainActor
final class HistoryViewModel: ObservableObject {
    @Published var query = "" {
        didSet { if query != oldValue { reload(selectFirst: true) } }
    }
    @Published var kindFilter: ClipKind? {
        didSet { if kindFilter != oldValue { reload(selectFirst: true) } }
    }
    @Published private(set) var sections: [ClipGroup] = []
    @Published var selectedID: ClipID? {
        didSet { if selectedID != oldValue { loadDetail() } }
    }
    @Published private(set) var detail: ClipDetail?
    /// Changes every time the panel opens, so the view puts the cursor back in the search field.
    @Published private(set) var focusRequest = 0
    /// Name of the app that will receive the paste.
    @Published var targetAppName: String?

    private(set) var flatItems: [ClipSummary] = []
    let store: ClipStore
    var listTask: Task<Void, Never>?
    var detailTask: Task<Void, Never>?
    private var generation = 0
    private static let filterOrder: [ClipKind?] = [nil, .text, .image, .file, .link]

    init(store: ClipStore) {
        self.store = store
    }

    var selectedItem: ClipSummary? {
        guard let selectedID else { return nil }
        return flatItems.first { $0.id == selectedID }
    }

    /// True when nothing is stored at all (as opposed to a search with no matches).
    var isHistoryEmpty: Bool {
        flatItems.isEmpty && query.isEmpty && kindFilter == nil
    }

    /// Called when the panel opens: empty search, no filter, newest entry selected.
    func reset() {
        query = ""
        kindFilter = nil
        focusRequest += 1
        reload(selectFirst: true)
    }

    /// Loads the list again. Only the newest request is applied; older ones are cancelled.
    func reload(selectFirst: Bool = false) {
        listTask?.cancel()
        generation += 1
        let generation = generation
        let query = ClipQuery(text: query, kind: kindFilter)
        listTask = Task { [weak self, store] in
            let items = (try? await store.list(query)) ?? []
            guard let self, !Task.isCancelled, generation == self.generation else { return }
            self.apply(items, selectFirst: selectFirst)
        }
    }

    func moveSelection(by delta: Int) {
        guard !flatItems.isEmpty else { return }
        let current = flatItems.firstIndex { $0.id == selectedID } ?? 0
        let target = min(max(current + delta, 0), flatItems.count - 1)
        selectedID = flatItems[target].id
    }

    func cycleKindFilter() {
        let index = Self.filterOrder.firstIndex(of: kindFilter) ?? 0
        kindFilter = Self.filterOrder[(index + 1) % Self.filterOrder.count]
    }

    private func apply(_ items: [ClipSummary], selectFirst: Bool) {
        flatItems = items
        sections = ClipGrouping.group(items, now: Date(), calendar: .current)
            .map { ClipGroup(section: $0.section, items: $0.items) }
        let keep = !selectFirst && items.contains { $0.id == selectedID }
        let newSelection = keep ? selectedID : items.first?.id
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
            self.detail = detail
        }
    }
}
