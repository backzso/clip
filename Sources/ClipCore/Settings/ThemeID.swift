/// The look of the panel. Stored by its raw value, so the names never change.
public enum ThemeID: String, CaseIterable, Sendable {
    case system
    case fullDark
    case cyberpunk
    case greenRain
    case aubergine

    /// The theme stored under this name. A missing or unknown name (such as a theme that was removed) is the system theme.
    public init(storedValue: String?) {
        self = storedValue.flatMap(ThemeID.init(rawValue:)) ?? .system
    }
}
