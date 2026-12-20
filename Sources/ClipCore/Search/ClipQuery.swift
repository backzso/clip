/// What the history list shows: entries whose text contains every word of `text`,
/// limited to one kind when `kind` is set, and to the first `limit` entries when that is set.
public struct ClipQuery: Equatable, Sendable {
    public var text: String
    public var kind: ClipKind?
    public var limit: Int?

    public init(text: String = "", kind: ClipKind? = nil, limit: Int? = nil) {
        self.text = text
        self.kind = kind
        self.limit = limit
    }

    public var tokens: [String] {
        SearchFolding.tokens(from: text)
    }
}
