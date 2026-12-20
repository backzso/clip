/// What a clipboard entry holds. The raw values are stored in the database, so never renumber them.
public enum ClipKind: Int, CaseIterable, Sendable {
    case text = 0
    case image = 1
    case file = 2
    case link = 3
}
