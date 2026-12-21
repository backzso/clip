import AppKit

public enum PasteMode: Equatable, Sendable {
    /// Every stored format, so the target app keeps the formatting.
    case original
    /// Plain text only. Images are pasted as they are.
    case plainText
}

/// Puts a stored entry back on the pasteboard.
public enum PasteboardWriter {
    public static func write(_ items: [PasteboardSnapshotItem], kind: ClipKind, mode: PasteMode, to pasteboard: NSPasteboard) {
        pasteboard.clearContents()
        if mode == .plainText, kind != .image, let text = plainText(of: items, kind: kind) {
            let item = NSPasteboardItem()
            item.setString(text, forType: .string)
            pasteboard.writeObjects([item])
            return
        }
        let objects = items.map { item -> NSPasteboardItem in
            let output = NSPasteboardItem()
            for representation in item.representations {
                output.setData(representation.data, forType: NSPasteboard.PasteboardType(representation.type))
            }
            // Images are stored as PNG; some apps only read TIFF.
            if kind == .image,
               let png = item.data(forType: PasteboardTypes.png),
               item.data(forType: PasteboardTypes.tiff) == nil,
               let tiff = ImageNormalizer.tiffData(fromPNG: png) {
                output.setData(tiff, forType: .tiff)
            }
            return output
        }
        pasteboard.writeObjects(objects)
    }

    /// Several entries pasted together: their plain texts, one after another on separate lines.
    public static func writeJoined(_ texts: [String], to pasteboard: NSPasteboard) {
        pasteboard.clearContents()
        pasteboard.setString(texts.joined(separator: "\n"), forType: .string)
    }

    /// Several files pasted together, as Finder copies them.
    public static func writeFiles(_ urls: [URL], to pasteboard: NSPasteboard) {
        pasteboard.clearContents()
        pasteboard.writeObjects(urls.map { $0 as NSURL })
    }

    /// The entry as plain text: its text, or the paths of its files one per line.
    public static func plainText(of items: [PasteboardSnapshotItem], kind: ClipKind) -> String? {
        let snapshot = PasteboardSnapshot(items: items)
        if kind == .file {
            return snapshot.fileURLs.map(\.path).joined(separator: "\n")
        }
        return Classifier.plainText(of: snapshot)
    }
}
