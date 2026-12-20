/// Something the user can do with one history entry, from the ⌘K menu or a right click on its row.
public enum ClipAction: Hashable, Sendable {
    case paste
    case pastePlainText
    case copy
    case togglePin
    case openLink
    case revealInFinder
    case delete

    /// The actions for an entry, grouped into menu sections.
    public static func actions(for item: ClipSummary) -> [[ClipAction]] {
        var use: [ClipAction] = [.paste]
        if item.kind != .image { use.append(.pastePlainText) }
        use.append(.copy)
        var manage: [ClipAction] = [.togglePin]
        if item.kind == .link { manage.append(.openLink) }
        if item.kind == .file { manage.append(.revealInFinder) }
        return [use, manage, [.delete]]
    }
}
