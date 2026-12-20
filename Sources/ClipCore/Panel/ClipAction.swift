/// Something the user can do with one history entry, from the ⌘K menu or a right click on its row.
public enum ClipAction: Hashable, Sendable {
    case paste
    case pastePlainText
    case copy
    case togglePin
    case openLink
    case revealInFinder
    case delete
    /// Pastes the entry's text converted, as plain text.
    case transform(TextTransform)

    /// The actions for an entry, grouped into menu sections. `transforms` are those that apply to
    /// the entry's text; they are offered for text and link entries only.
    public static func actions(for item: ClipSummary, transforms: [TextTransform] = []) -> [[ClipAction]] {
        var use: [ClipAction] = [.paste]
        if item.kind != .image { use.append(.pastePlainText) }
        use.append(.copy)
        var manage: [ClipAction] = [.togglePin]
        if item.kind == .link { manage.append(.openLink) }
        if item.kind == .file { manage.append(.revealInFinder) }
        var sections = [use]
        if item.kind == .text || item.kind == .link, !transforms.isEmpty {
            sections.append(transforms.map(ClipAction.transform))
        }
        return sections + [manage, [.delete]]
    }

    public var isTransform: Bool {
        if case .transform = self { return true }
        return false
    }
}
