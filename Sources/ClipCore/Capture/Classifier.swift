import AppKit
import CryptoKit

/// Sizes and counts shown in the info rows.
public struct ClipMetadata: Equatable, Sendable {
    public var characterCount: Int?
    public var wordCount: Int?
    public var imageWidth: Int?
    public var imageHeight: Int?
    public var fileCount: Int?
    public var byteCount: Int

    public init(characterCount: Int? = nil, wordCount: Int? = nil, imageWidth: Int? = nil,
                imageHeight: Int? = nil, fileCount: Int? = nil, byteCount: Int) {
        self.characterCount = characterCount
        self.wordCount = wordCount
        self.imageWidth = imageWidth
        self.imageHeight = imageHeight
        self.fileCount = fileCount
        self.byteCount = byteCount
    }
}

/// A copy ready to be stored: its kind, identity, display text and the data to keep.
public struct ClassifiedClip: Equatable, Sendable {
    public let kind: ClipKind
    /// Lowercase hex SHA-256 of the kind and primary content. Equal content means the same entry.
    public let contentHash: String
    /// One line, at most ClipLimits.listPreviewCharacters long. Empty for images.
    public let preview: String
    /// Folded text that search matches against. Empty for images.
    public let searchText: String
    /// The representations to store and to write back on paste.
    public let items: [PasteboardSnapshotItem]
    public let metadata: ClipMetadata
}

/// Decides what a copy is, in this order: file, image, link, text.
public enum Classifier {
    /// Nil when the copy holds nothing Clip keeps, or when what Clip would store (for an image,
    /// its PNG) is larger than `maxBytes`.
    public static func classify(_ snapshot: PasteboardSnapshot, maxBytes: Int = ClipLimits.maxItemBytes) -> ClassifiedClip? {
        guard let clip = classifyAnySize(snapshot), clip.metadata.byteCount <= maxBytes else { return nil }
        return clip
    }

    private static func classifyAnySize(_ snapshot: PasteboardSnapshot) -> ClassifiedClip? {
        let fileURLs = snapshot.fileURLs
        if !fileURLs.isEmpty {
            return fileClip(snapshot, urls: fileURLs)
        }

        let text = plainText(of: snapshot)
        let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let link = webURL(in: trimmed)

        if trimmed.isEmpty || link != nil, let clip = imageClip(snapshot) {
            return clip
        }
        if let link {
            return linkClip(snapshot, url: link)
        }
        if let text, !trimmed.isEmpty {
            return textClip(snapshot, text: text)
        }
        return nil
    }

    // MARK: Kinds

    private static func fileClip(_ snapshot: PasteboardSnapshot, urls: [URL]) -> ClassifiedClip {
        // Finder adds the file's icon as an image; the file is what was copied, so the icon is dropped.
        let items = snapshot.items
            .map { item in
                PasteboardSnapshotItem(representations: item.representations.filter {
                    !PasteboardTypes.imageTypes.contains($0.type)
                })
            }
            .filter { !$0.representations.isEmpty }
        let names = urls.map(\.lastPathComponent)
        let paths = urls.map(\.path)
        return ClassifiedClip(
            kind: .file,
            contentHash: hash("file:", Data(paths.joined(separator: "\n").utf8)),
            preview: singleLine(names.joined(separator: ", ")),
            searchText: searchable(names.joined(separator: " ") + " " + paths.joined(separator: " ")),
            items: items,
            metadata: ClipMetadata(fileCount: urls.count, byteCount: byteCount(items))
        )
    }

    private static func imageClip(_ snapshot: PasteboardSnapshot) -> ClassifiedClip? {
        let png: Data?
        if let existing = snapshot.data(forType: PasteboardTypes.png) {
            png = existing
        } else if let other = [PasteboardTypes.tiff, "public.jpeg", "public.heic"]
            .lazy.compactMap({ snapshot.data(forType: $0) }).first {
            png = ImageNormalizer.pngData(from: other)
        } else {
            png = nil
        }
        guard let png, let size = ImageNormalizer.pixelSize(of: png) else { return nil }
        let items = [PasteboardSnapshotItem(representations: [PasteboardRepresentation(type: PasteboardTypes.png, data: png)])]
        return ClassifiedClip(
            kind: .image,
            contentHash: hash("image:", png),
            preview: "",
            searchText: "",
            items: items,
            metadata: ClipMetadata(imageWidth: size.width, imageHeight: size.height, byteCount: png.count)
        )
    }

    private static func linkClip(_ snapshot: PasteboardSnapshot, url: String) -> ClassifiedClip {
        ClassifiedClip(
            kind: .link,
            contentHash: hash("link:", Data(url.utf8)),
            preview: singleLine(url),
            searchText: searchable(url),
            items: snapshot.items,
            metadata: ClipMetadata(characterCount: url.count, wordCount: 1, byteCount: snapshot.byteCount)
        )
    }

    private static func textClip(_ snapshot: PasteboardSnapshot, text: String) -> ClassifiedClip {
        ClassifiedClip(
            kind: .text,
            contentHash: hash("text:", Data(text.utf8)),
            preview: singleLine(text),
            searchText: searchable(text),
            items: snapshot.items,
            metadata: ClipMetadata(
                characterCount: text.count,
                wordCount: text.split(whereSeparator: { $0.isWhitespace }).count,
                byteCount: snapshot.byteCount
            )
        )
    }

    // MARK: Text

    /// UTF-8 plain text, else the text of the RTF, else the HTML with its tags removed.
    static func plainText(of snapshot: PasteboardSnapshot) -> String? {
        if let text = snapshot.plainText {
            return text
        }
        if let rtf = snapshot.data(forType: PasteboardTypes.rtf),
           let attributed = NSAttributedString(rtf: rtf, documentAttributes: nil) {
            return attributed.string
        }
        if let html = snapshot.data(forType: PasteboardTypes.html), let source = String(data: html, encoding: .utf8) {
            // NSAttributedString's HTML import needs the main thread, so tags are stripped by hand.
            return decodeEntities(source.replacingOccurrences(of: "<[^>]*>", with: "", options: .regularExpression))
        }
        return nil
    }

    /// The trimmed text when it is exactly one http or https address.
    private static func webURL(in trimmed: String) -> String? {
        guard !trimmed.isEmpty, !trimmed.contains(where: { $0.isWhitespace }),
              let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https",
              url.host != nil
        else { return nil }
        return trimmed
    }

    private static func singleLine(_ text: String) -> String {
        // Only the start of the text can reach the preview, so long texts are not split in full.
        let head = text.prefix(ClipLimits.listPreviewCharacters * 8)
        let line = head.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        return String(line.prefix(ClipLimits.listPreviewCharacters))
    }

    private static func searchable(_ text: String) -> String {
        SearchFolding.fold(String(text.prefix(ClipLimits.searchCharacters)))
    }

    private static func decodeEntities(_ text: String) -> String {
        var result = text
        let named = ["&nbsp;": " ", "&lt;": "<", "&gt;": ">", "&quot;": "\"", "&#39;": "'", "&apos;": "'"]
        for (entity, value) in named {
            result = result.replacingOccurrences(of: entity, with: value)
        }
        if let regex = try? NSRegularExpression(pattern: "&#(x?)([0-9a-fA-F]+);") {
            let matches = regex.matches(in: result, range: NSRange(result.startIndex..., in: result)).reversed()
            for match in matches {
                guard let whole = Range(match.range, in: result),
                      let hexFlag = Range(match.range(at: 1), in: result),
                      let digits = Range(match.range(at: 2), in: result)
                else { continue }
                let radix = result[hexFlag].isEmpty ? 10 : 16
                if let value = UInt32(result[digits], radix: radix), let scalar = Unicode.Scalar(value) {
                    result.replaceSubrange(whole, with: String(Character(scalar)))
                }
            }
        }
        return result.replacingOccurrences(of: "&amp;", with: "&")
    }

    // MARK: Helpers

    private static func hash(_ prefix: String, _ content: Data) -> String {
        var hasher = SHA256()
        hasher.update(data: Data(prefix.utf8))
        hasher.update(data: content)
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    private static func byteCount(_ items: [PasteboardSnapshotItem]) -> Int {
        items.reduce(0) { total, item in total + item.representations.reduce(0) { $0 + $1.data.count } }
    }
}
