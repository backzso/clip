/// What the history list shows: entries whose text contains every word of `text`,
/// limited to one kind when `kind` is set.
public struct ClipQuery: Equatable, Sendable {
    public var text: String
    public var kind: ClipKind?

    public init(text: String = "", kind: ClipKind? = nil) {
        self.text = text
        self.kind = kind
    }

    public var tokens: [String] {
        SearchFolding.tokens(from: text)
    }
}
