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
    public static func read(_ pasteboard: NSPasteboard, maxBytes: Int = ClipLimits.maxItemBytes) -> SnapshotReadResult {
        var total = 0
        var items: [PasteboardSnapshotItem] = []
        for item in pasteboard.pasteboardItems ?? [] {
            var representations: [PasteboardRepresentation] = []
            let hasUTF8 = item.types.contains(.init(PasteboardTypes.plainText))
            for type in item.types {
                if hasUTF8 && PasteboardTypes.derivedTextTypes.contains(type.rawValue) { continue }
                guard let data = item.data(forType: type) else { continue }
                total += data.count
                if total > maxBytes { return .tooLarge }
                representations.append(PasteboardRepresentation(type: type.rawValue, data: data))
            }
            if !representations.isEmpty {
                items.append(PasteboardSnapshotItem(representations: representations))
            }
        }
        return items.isEmpty ? .empty : .snapshot(PasteboardSnapshot(items: items))
    }
}
