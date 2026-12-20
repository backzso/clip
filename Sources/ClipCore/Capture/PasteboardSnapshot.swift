import Foundation

/// Pasteboard type identifiers Clip looks at.
public enum PasteboardTypes {
    public static let plainText = "public.utf8-plain-text"
    public static let rtf = "public.rtf"
    public static let html = "public.html"
    public static let fileURL = "public.file-url"
    public static let png = "public.png"
    public static let tiff = "public.tiff"
    /// Bundle identifier of the app that wrote the copy (nspasteboard.org convention).
    public static let source = "org.nspasteboard.source"
    /// Set on copies that arrived through Universal Clipboard.
    public static let remote = "com.apple.is-remote-clipboard"
    public static let imageTypes: Set<String> = [png, tiff, "public.jpeg", "public.heic"]
    /// Image formats much smaller than TIFF; when one of them is there, the TIFF next to it is not read.
    public static let compactImageTypes: Set<String> = [png, "public.jpeg", "public.heic"]
    /// UTF-16 external representation of plain text (with a byte order mark).
    public static let utf16ExternalPlainText = "public.utf16-external-plain-text"
    /// UTF-16 plain text in native byte order.
    public static let utf16PlainText = "public.utf16-plain-text"
    /// Encodings the system derives from UTF-8 plain text on demand; not worth storing next to it.
    public static let derivedTextTypes: Set<String> = [
        utf16ExternalPlainText, utf16PlainText, "com.apple.traditional-mac-plain-text",
    ]
}

/// One type's data inside a pasteboard item.
public struct PasteboardRepresentation: Equatable, Sendable {
    public let type: String
    public let data: Data

    public init(type: String, data: Data) {
        self.type = type
        self.data = data
    }
}

/// One pasteboard item (a copy can hold several, for example several files).
public struct PasteboardSnapshotItem: Equatable, Sendable {
    public let representations: [PasteboardRepresentation]

    public init(representations: [PasteboardRepresentation]) {
        self.representations = representations
    }

    public func data(forType type: String) -> Data? {
        representations.first { $0.type == type }?.data
    }
}

/// Everything one copy put on the pasteboard, read once and kept as plain values.
public struct PasteboardSnapshot: Equatable, Sendable {
    public let items: [PasteboardSnapshotItem]

    public init(items: [PasteboardSnapshotItem]) {
        self.items = items
    }

    public var types: Set<String> {
        Set(items.flatMap { $0.representations.map(\.type) })
    }

    /// The data of the first item that has this type.
    public func data(forType type: String) -> Data? {
        for item in items {
            if let data = item.data(forType: type) { return data }
        }
        return nil
    }

    public var plainText: String? {
        if let data = data(forType: PasteboardTypes.plainText) {
            return String(data: data, encoding: .utf8)
        }
        if let data = data(forType: PasteboardTypes.utf16ExternalPlainText) {
            return String(data: data, encoding: .utf16)
        }
        if let data = data(forType: PasteboardTypes.utf16PlainText) {
            return String(data: data, encoding: .utf16LittleEndian)
        }
        return nil
    }

    public var fileURLs: [URL] {
        items.compactMap { item in
            item.data(forType: PasteboardTypes.fileURL).flatMap { URL(dataRepresentation: $0, relativeTo: nil) }
        }
        .filter(\.isFileURL)
    }

    public var byteCount: Int {
        items.reduce(0) { total, item in
            total + item.representations.reduce(0) { $0 + $1.data.count }
        }
    }
}
