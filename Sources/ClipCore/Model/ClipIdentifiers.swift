/// Identifies a stored clipboard entry (its database row id).
public struct ClipID: Hashable, Sendable {
    public let rawValue: Int64

    public init(rawValue: Int64) {
        self.rawValue = rawValue
    }
}

/// Where a copy came from: an app on this Mac, or another device through Universal Clipboard.
public struct ClipSource: Equatable, Sendable {
    public let bundleIdentifier: String?
    public let name: String?
    public let isRemote: Bool

    public init(bundleIdentifier: String?, name: String?, isRemote: Bool = false) {
        self.bundleIdentifier = bundleIdentifier
        self.name = name
        self.isRemote = isRemote
    }

    /// A copy that arrived from an iPhone, iPad or another Mac.
    public static let remote = ClipSource(bundleIdentifier: nil, name: nil, isRemote: true)
    /// A copy whose app could not be determined.
    public static let unknown = ClipSource(bundleIdentifier: nil, name: nil)
}
