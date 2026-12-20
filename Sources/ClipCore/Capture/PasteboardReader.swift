import AppKit

public enum SnapshotReadResult: Equatable, Sendable {
    case snapshot(PasteboardSnapshot)
    case empty
    case tooLarge
}

/// Copies the current pasteboard contents into a PasteboardSnapshot.
public enum PasteboardReader {
    /// Stops reading as soon as the total size passes `maxBytes`, so a huge copy is never held in full.
    /// Text encodings the system derives from UTF-8 plain text are skipped; it derives them again on paste.
    /// A TIFF next to PNG, JPEG or HEIC is skipped too: images are stored as PNG and TIFF is written
    /// again on paste, and the TIFF of a large screenshot alone can pass the size limit.
    /// A TIFF that is the item's only picture counts toward `maxImageBytes` instead of `maxBytes`.
    public static func read(_ pasteboard: NSPasteboard, maxBytes: Int = ClipLimits.maxItemBytes,
                            maxImageBytes: Int = ClipLimits.maxImageReadBytes) -> SnapshotReadResult {
        var total = 0
        var imageTotal = 0
        var items: [PasteboardSnapshotItem] = []
        for item in pasteboard.pasteboardItems ?? [] {
            var representations: [PasteboardRepresentation] = []
            let types = Set(item.types.map(\.rawValue))
            let hasUTF8 = types.contains(PasteboardTypes.plainText)
            let hasCompactImage = !types.isDisjoint(with: PasteboardTypes.compactImageTypes)
            for type in item.types {
                if hasUTF8 && PasteboardTypes.derivedTextTypes.contains(type.rawValue) { continue }
                if hasCompactImage && type.rawValue == PasteboardTypes.tiff { continue }
                guard let data = item.data(forType: type) else { continue }
                if type.rawValue == PasteboardTypes.tiff {
                    imageTotal += data.count
                    if imageTotal > maxImageBytes { return .tooLarge }
                } else {
                    total += data.count
                    if total > maxBytes { return .tooLarge }
                }
                representations.append(PasteboardRepresentation(type: type.rawValue, data: data))
            }
            if !representations.isEmpty {
                items.append(PasteboardSnapshotItem(representations: representations))
            }
        }
        return items.isEmpty ? .empty : .snapshot(PasteboardSnapshot(items: items))
    }
}
