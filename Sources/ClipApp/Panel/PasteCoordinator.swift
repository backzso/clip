import AppKit
import ClipCore

/// Carries out what the user picks in the panel: paste, copy, pin, delete, open.
@MainActor
final class PasteCoordinator {
    private let store: ClipStore
    private let model: HistoryViewModel
    private let pasteboard: NSPasteboard
    private let preferences: () -> ClipPreferences
    private let ignoreCurrentChange: () -> Void
    private let hidePanel: () -> Void
    private let targetBundleID: () -> String?
    private let isTrusted: () -> Bool
    private let postPaste: () -> Void
    private let requestPermission: () -> Void
    /// Apps the permission was asked for since launch.
    private var requestedTargets: Set<String?> = []
    private let toast: (String) -> Void
    private let openURL: (URL) -> Void
    private let revealInFinder: ([URL]) -> Void
    /// The action in progress, if any.
    var pending: Task<Void, Never>?

    init(
        store: ClipStore,
        model: HistoryViewModel,
        pasteboard: NSPasteboard,
        preferences: @escaping () -> ClipPreferences,
        ignoreCurrentChange: @escaping () -> Void,
        hidePanel: @escaping () -> Void,
        targetBundleID: @escaping () -> String?,
        isTrusted: @escaping () -> Bool,
        postPaste: @escaping () -> Void,
        requestPermission: @escaping () -> Void,
        toast: @escaping (String) -> Void,
        openURL: @escaping (URL) -> Void,
        revealInFinder: @escaping ([URL]) -> Void
    ) {
        self.store = store
        self.model = model
        self.pasteboard = pasteboard
        self.preferences = preferences
        self.ignoreCurrentChange = ignoreCurrentChange
        self.hidePanel = hidePanel
        self.targetBundleID = targetBundleID
        self.isTrusted = isTrusted
        self.postPaste = postPaste
        self.requestPermission = requestPermission
        self.toast = toast
        self.openURL = openURL
        self.revealInFinder = revealInFinder
    }

    /// `showPermissionGuide` opens Clip's own guide for the app the user pastes into. The system dialog is not
    /// shown here: the user has just pressed Return, and a second Return would dismiss it unread.
    convenience init(environment: AppEnvironment, panel: PanelController, model: HistoryViewModel,
                     showPermissionGuide: @escaping () -> Void) {
        #if CLIP_APP_STORE
        let isTrusted: () -> Bool = { false }
        let postPaste: () -> Void = {}
        let requestPermission: () -> Void = {}
        #else
        let isTrusted: () -> Bool = { [unowned panel] in
            AccessibilityPermission.isTrusted(for: panel.previousApp?.bundleIdentifier)
        }
        let postPaste: () -> Void = { [unowned panel] in
            let route = PasteEventPoster.route(allAppsAllowed: AccessibilityPermission.isTrustedForAllApps,
                                               processID: panel.previousApp?.processIdentifier)
            log.info("Paste through the \(route == .session ? "session" : "app's process", privacy: .public)")
            PasteEventPoster.postPaste(route)
        }
        let requestPermission = showPermissionGuide
        #endif
        self.init(
            store: environment.store,
            model: model,
            pasteboard: .general,
            preferences: { [unowned environment] in environment.current },
            ignoreCurrentChange: { [unowned environment] in environment.capture.ignoreCurrentChange() },
            hidePanel: { [unowned panel] in panel.hide() },
            targetBundleID: { [unowned panel] in panel.previousApp?.bundleIdentifier },
            isTrusted: isTrusted,
            postPaste: postPaste,
            requestPermission: requestPermission,
            toast: { Toast.show($0) },
            openURL: { NSWorkspace.shared.open($0) },
            revealInFinder: { NSWorkspace.shared.activateFileViewerSelecting($0) }
        )
    }

    /// Returns false for commands the panel itself handles (moving, filtering, Escape, Settings, the menu).
    func handle(_ command: PanelCommand) -> Bool {
        switch command {
        case .paste(let mode):
            if model.isMultiSelecting {
                pasteSelection(model.selectedItems)
            } else if let item = model.selectedItem {
                paste(item, mode: mode)
            }
            return true
        case .copyOnly:
            if model.isMultiSelecting {
                copySelection(model.selectedItems)
            } else if let item = model.selectedItem {
                copy(item)
            }
            return true
        case .pasteIndex(let index):
            if model.flatItems.indices.contains(index) { paste(model.flatItems[index], mode: .original) }
            return true
        case .togglePin:
            if let item = model.selectedItem { togglePin(item) }
            return true
        case .delete:
            if let item = model.selectedItem { delete(item) }
            return true
        case .moveSelection, .extendSelection, .cycleKindFilter, .openSettings, .escape, .showActions:
            return false
        }
    }

    /// Puts the entry on the pasteboard, closes the panel and sends Command-V to the app the user was in.
    func paste(_ item: ClipSummary, mode: PasteMode) {
        pending = Task {
            guard await self.writeToPasteboard(item, mode: mode) else { return }
            await self.deliver([item])
        }
    }

    /// Pastes several entries at once: their texts joined with line breaks or, when all are files, every file.
    func pasteSelection(_ items: [ClipSummary]) {
        pending = Task {
            guard await self.writeSelection(items) else { return }
            await self.deliver(items)
        }
    }

    /// Copies several entries at once, as they would be pasted.
    func copySelection(_ items: [ClipSummary]) {
        pending = Task {
            guard await self.writeSelection(items) else { return }
            self.hidePanel()
            self.toast(String(localized: "Copied"))
            for item in items { try? await self.store.markUsed(item.id, at: Date()) }
            self.model.reload(selectFirst: true)
        }
    }

    private func writeSelection(_ items: [ClipSummary]) async -> Bool {
        var texts: [String] = []
        var files: [URL] = []
        for item in items {
            guard let representations = try? await store.representations(item.id) else { continue }
            if item.kind == .file, let detail = try? await store.detail(item.id) { files += detail.fileURLs }
            if let text = PasteboardWriter.plainText(of: representations, kind: item.kind) { texts.append(text) }
        }
        if !files.isEmpty, items.allSatisfy({ $0.kind == .file }) {
            PasteboardWriter.writeFiles(files, to: pasteboard)
        } else if !texts.isEmpty {
            PasteboardWriter.writeJoined(texts, to: pasteboard)
        } else {
            return false
        }
        ignoreCurrentChange()
        return true
    }

    /// Copies the text read from an image entry, as plain text. It is not stored as a new entry.
    func copyRecognizedText(_ item: ClipSummary) {
        pending = Task {
            guard let text = try? await self.store.detail(item.id)?.recognizedText else { return }
            self.pasteboard.clearContents()
            self.pasteboard.setString(text, forType: .string)
            self.ignoreCurrentChange()
            self.hidePanel()
            self.toast(String(localized: "Copied"))
        }
    }

    /// Pastes the entry's text converted, as plain text. The result is not stored as a new entry.
    func pasteTransformed(_ item: ClipSummary, _ transform: TextTransform) {
        pending = Task {
            guard let text = await self.plainText(of: item), let result = transform.apply(to: text) else { return }
            self.pasteboard.clearContents()
            self.pasteboard.setString(result, forType: .string)
            self.ignoreCurrentChange()
            await self.deliver([item])
        }
    }

    /// After the pasteboard holds what is pasted: closes the panel, sends Command-V (or shows how to paste)
    /// and moves the entry to the top for the next opening.
    private func deliver(_ items: [ClipSummary]) async {
        hidePanel()
        if preferences().autoPaste && isTrusted() {
            try? await Task.sleep(for: .seconds(ClipLimits.pasteDelay))
            postPaste()
        } else {
            toast(String(localized: "Copied. Press ⌘V to paste."))
            // Return should have pasted: ask for the permission it needs, once per app and launch.
            if preferences().autoPaste && requestedTargets.insert(targetBundleID()).inserted {
                requestPermission()
            }
        }
        // In the order they were pasted, so the last one comes first next time.
        for item in items { try? await store.markUsed(item.id, at: Date()) }
        model.reload(selectFirst: true)
    }

    /// The entry's whole plain text, from its stored formats.
    private func plainText(of item: ClipSummary) async -> String? {
        guard let items = try? await store.representations(item.id) else { return nil }
        for representation in items.flatMap(\.representations)
        where representation.type == "public.utf8-plain-text" {
            return String(data: representation.data, encoding: .utf8)
        }
        return nil
    }

    func copy(_ item: ClipSummary) {
        pending = Task {
            guard await self.writeToPasteboard(item, mode: .original) else { return }
            self.hidePanel()
            self.toast(String(localized: "Copied"))
            try? await self.store.markUsed(item.id, at: Date())
            self.model.reload(selectFirst: true)
        }
    }

    /// Carries out a menu action on the given entry, which need not be the selected one.
    func perform(_ action: ClipAction, on item: ClipSummary) {
        switch action {
        case .paste: paste(item, mode: .original)
        case .pastePlainText: paste(item, mode: .plainText)
        case .copy: copy(item)
        case .copyRecognizedText: copyRecognizedText(item)
        case .togglePin: togglePin(item)
        case .openLink: openLink(item)
        case .revealInFinder: revealFiles(item)
        case .delete: delete(item)
        case .transform(let transform): pasteTransformed(item, transform)
        }
    }

    private func openLink(_ item: ClipSummary) {
        guard item.kind == .link, let url = URL(string: item.preview) else { return }
        hidePanel()
        openURL(url)
    }

    private func revealFiles(_ item: ClipSummary) {
        pending = Task {
            guard let detail = try? await store.detail(item.id), !detail.fileURLs.isEmpty else { return }
            self.hidePanel()
            self.revealInFinder(detail.fileURLs)
        }
    }

    private func writeToPasteboard(_ item: ClipSummary, mode: PasteMode) async -> Bool {
        guard let items = try? await store.representations(item.id), !items.isEmpty else { return false }
        PasteboardWriter.write(items, kind: item.kind, mode: mode, to: pasteboard)
        // After the write, so the monitor does not store the paste as a new copy.
        ignoreCurrentChange()
        return true
    }

    private func togglePin(_ item: ClipSummary) {
        pending = Task {
            try? await store.setPinned(item.id, !item.isPinned, at: Date())
            model.reload()
            await model.listTask?.value
        }
    }

    /// Deletes the entry. When it was the selected one, selects the one below it (or above, for the last row).
    private func delete(_ item: ClipSummary) {
        var next = model.selectedID
        if item.id == model.selectedID {
            let items = model.flatItems
            let index = items.firstIndex { $0.id == item.id } ?? 0
            next = items.indices.contains(index + 1) ? items[index + 1].id : (index > 0 ? items[index - 1].id : nil)
        }
        pending = Task {
            try? await store.delete(item.id)
            model.selectedID = next
            model.reload()
            await model.listTask?.value
        }
    }
}
