/// Something the user can do with one history entry, from the ⌘K menu or a right click on its row.
public enum ClipAction: Hashable, Sendable {
    case paste
    case pastePlainText
    case copy
    /// Copies the text read from an image entry.
    case copyRecognizedText
    case togglePin
    case openLink
    case revealInFinder
    case delete
    /// Converts the entry's text and shows the result, to be pasted or copied.
    case transform(TextTransform)

    /// The actions for an entry, grouped into menu sections. `transforms` are those that apply to
    /// the entry's text; they are offered for text and link entries only. `hasRecognizedText` tells
    /// whether text was read from an image entry.
    public static func actions(for item: ClipSummary, transforms: [TextTransform] = [],
                               hasRecognizedText: Bool = false) -> [[ClipAction]] {
        var use: [ClipAction] = [.paste]
        if item.kind != .image { use.append(.pastePlainText) }
        use.append(.copy)
        if item.kind == .image && hasRecognizedText { use.append(.copyRecognizedText) }
        var manage: [ClipAction] = [.togglePin]
        if item.kind == .link { manage.append(.openLink) }
        if item.kind == .file { manage.append(.revealInFinder) }
        var sections = [use]
        if item.kind == .text || item.kind == .link, !transforms.isEmpty {
            sections.append(transforms.map(ClipAction.transform))
        }
        return sections + [manage, [.delete]]
    }

    /// A button in the preview.
    public struct Suggestion: Hashable, Sendable {
        public let action: ClipAction
        /// False for an action that would change nothing; its button is shown dimmed.
        public let isEnabled: Bool

        public init(_ action: ClipAction, isEnabled: Bool = true) {
            self.action = action
            self.isEnabled = isEnabled
        }
    }

    /// The actions worth a button in the preview: those the content itself calls for. Encoding fits any text,
    /// so it stays in the menus. JSON always shows both of its layouts, so neither seems to be missing.
    public static func suggested(for kind: ClipKind, transforms: [TextTransform],
                                 hasRecognizedText: Bool = false) -> [Suggestion] {
        switch kind {
        case .text, .link:
            let layouts: [TextTransform] = [.formatJSON, .minifyJSON]
            let json = transforms.contains(where: layouts.contains)
                ? layouts.map { Suggestion(.transform($0), isEnabled: transforms.contains($0)) } : []
            let others = transforms.filter { !layouts.contains($0) && $0 != .encodeBase64 && $0 != .encodeURL }
            return json + others.map { Suggestion(.transform($0)) }
        case .image:
            return hasRecognizedText ? [Suggestion(.copyRecognizedText)] : []
        case .file:
            return []
        }
    }

    public var isTransform: Bool {
        if case .transform = self { return true }
        return false
    }
}
