import Foundation

/// Numbers fixed by the design spec. Everything that caps size or time reads them from here.
public enum ClipLimits {
    /// Largest single clipboard item that is stored (50 MB).
    public static let maxItemBytes = 52_428_800
    /// A TIFF that is the only picture in a copy may be read up to this size (128 MB): it is stored
    /// as PNG, and only the PNG has to fit maxItemBytes.
    public static let maxImageReadBytes = 134_217_728
    /// Characters of text shown in the preview pane.
    public static let previewCharacters = 20_000
    /// Texts longer than this, in UTF-8 bytes, are not offered transforms: checking them would slow the menu down.
    public static let maxTransformBytes = 1_000_000
    /// Characters of text that are searchable.
    public static let searchCharacters = 100_000
    /// Characters of the single-line preview shown in a list row.
    public static let listPreviewCharacters = 300
    /// How often the pasteboard change count is checked.
    public static let pollInterval: TimeInterval = 0.3
    /// Representations larger than this are stored as files instead of database blobs.
    public static let inlineDataThreshold = 262_144
    /// Longest side of a list thumbnail, in pixels.
    public static let thumbnailMaxPixel = 128
    /// Pause between closing the panel and sending Command-V.
    public static let pasteDelay: TimeInterval = 0.05
    /// Longest wait for Shift/Option/Control to be released before sending Command-V.
    public static let modifierReleaseTimeout: TimeInterval = 0.25
    /// Entries the history list loads at a time; more load when the end of the list comes into view.
    public static let listPageSize = 200
}
