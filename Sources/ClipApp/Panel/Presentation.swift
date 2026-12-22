import AppKit
import ClipCore

/// Words and symbols the panel shows for core values.
extension ClipKind {
    var title: String {
        switch self {
        case .text: String(localized: "Text")
        case .image: String(localized: "Image")
        case .file: String(localized: "File")
        case .link: String(localized: "Link")
        }
    }

    var filterTitle: String {
        switch self {
        case .text: String(localized: "Text")
        case .image: String(localized: "Images")
        case .file: String(localized: "Files")
        case .link: String(localized: "Links")
        }
    }

    var symbolName: String {
        switch self {
        case .text: "doc.text"
        case .image: "photo"
        case .file: "doc"
        case .link: "link"
        }
    }
}

extension ThemeID {
    var title: String {
        switch self {
        case .system: String(localized: "System")
        case .fullDark: String(localized: "Full Dark")
        case .cyberpunk: String(localized: "Cyberpunk")
        case .greenRain: String(localized: "Green Rain")
        case .aubergine: String(localized: "Aubergine")
        }
    }
}

extension ClipSection {
    var title: String {
        switch self {
        case .pinned: String(localized: "Pinned")
        case .today: String(localized: "Today")
        case .yesterday: String(localized: "Yesterday")
        case .last7Days: String(localized: "Last 7 days")
        case .older: String(localized: "Older")
        }
    }
}

extension ClipSummary {
    /// The one-line text of a list row.
    var displayTitle: String {
        if kind == .image, let width = metadata.imageWidth, let height = metadata.imageHeight {
            // As text: a pixel size has no thousands separator.
            return String(localized: "Image (\(String(width))×\(String(height)))")
        }
        return preview.isEmpty ? String(localized: "Empty") : preview
    }

    var sourceTitle: String {
        if source.isRemote { return String(localized: "Other device") }
        return source.name ?? source.bundleIdentifier ?? String(localized: "Unknown")
    }

    var sourceIcon: NSImage? {
        guard let bundleID = source.bundleIdentifier,
              let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)
        else { return nil }
        return NSWorkspace.shared.icon(forFile: url.path)
    }
}
