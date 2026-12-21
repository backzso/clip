import Foundation

/// One row of the history list.
public struct ClipSummary: Identifiable, Equatable, Sendable {
    public let id: ClipID
    public let kind: ClipKind
    public let preview: String
    public let source: ClipSource
    public let firstCopiedAt: Date
    public let lastCopiedAt: Date
    public let copyCount: Int
    public let isPinned: Bool
    public let metadata: ClipMetadata
    /// Small PNG for image entries; nil for other kinds.
    public let thumbnailURL: URL?

    public init(id: ClipID, kind: ClipKind, preview: String, source: ClipSource, firstCopiedAt: Date,
                lastCopiedAt: Date, copyCount: Int, isPinned: Bool, metadata: ClipMetadata, thumbnailURL: URL?) {
        self.id = id
        self.kind = kind
        self.preview = preview
        self.source = source
        self.firstCopiedAt = firstCopiedAt
        self.lastCopiedAt = lastCopiedAt
        self.copyCount = copyCount
        self.isPinned = isPinned
        self.metadata = metadata
        self.thumbnailURL = thumbnailURL
    }
}

/// What the preview pane shows for the selected entry.
public struct ClipDetail: Equatable, Sendable {
    public let summary: ClipSummary
    /// The first ClipLimits.previewCharacters characters of a text or link entry.
    public let text: String?
    /// Characters of the text that are not in `text`.
    public let remainingCharacters: Int
    public let fileURLs: [URL]
    public let imageFileURL: URL?
    /// The text read from an image entry; nil until it is read, or when the image has none.
    public let recognizedText: String?

    public init(summary: ClipSummary, text: String?, remainingCharacters: Int, fileURLs: [URL], imageFileURL: URL?,
                recognizedText: String? = nil) {
        self.summary = summary
        self.text = text
        self.remainingCharacters = remainingCharacters
        self.fileURLs = fileURLs
        self.imageFileURL = imageFileURL
        self.recognizedText = recognizedText
    }
}

/// The clipboard history on disk: a SQLite database plus files for images and large data.
public actor ClipStore {
    private let db: SQLiteDatabase
    private let blobs: BlobStore
    private let thumbnails: URL

    /// ~/Library/Application Support/<appName>
    public static func defaultDirectory(appName: String) -> URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(appName, isDirectory: true)
    }

    public init(directory: URL) throws {
        let fileManager = FileManager.default
        try fileManager.createPrivateDirectory(at: directory)
        let databaseURL = directory.appendingPathComponent("clip.sqlite")
        if fileManager.fileExists(atPath: databaseURL.path) {
            try fileManager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: databaseURL.path)
        } else {
            // Created before SQLite opens it so it never exists with wider permissions.
            try fileManager.writePrivateFile(Data(), to: databaseURL)
        }
        let db = try SQLiteDatabase(url: databaseURL)
        try Schema.migrate(db)
        self.db = db
        blobs = try BlobStore(directory: directory.appendingPathComponent("blobs", isDirectory: true))
        thumbnails = directory.appendingPathComponent("thumbs", isDirectory: true)
        try fileManager.createPrivateDirectory(at: thumbnails)
    }

    // MARK: Writing

    /// Stores a copy. If the same content is already stored, that entry moves to the top instead,
    /// its count goes up and it keeps the newest formats and source.
    @discardableResult
    public func record(_ clip: ClassifiedClip, source: ClipSource, at date: Date) throws -> ClipID {
        var replacedBlobs: [String] = []
        let id = try db.transaction { try upsert(clip, source: source, at: date, replacedBlobs: &replacedBlobs) }
        removeUnreferencedBlobs(replacedBlobs)
        try makeThumbnailIfNeeded(clip)
        return id
    }

    /// Stores many copies in one transaction.
    public func record(contentsOf clips: [(ClassifiedClip, ClipSource, Date)]) throws {
        var replacedBlobs: [String] = []
        try db.transaction {
            for (clip, source, date) in clips {
                _ = try upsert(clip, source: source, at: date, replacedBlobs: &replacedBlobs)
            }
        }
        removeUnreferencedBlobs(replacedBlobs)
        for (clip, _, _) in clips {
            try makeThumbnailIfNeeded(clip)
        }
    }

    /// The entry was pasted or copied again from the history: it moves to the top.
    public func markUsed(_ id: ClipID, at date: Date) throws {
        try db.run("""
            UPDATE items SET last_copied_at = ?, copy_count = copy_count + 1, use_order = \(Self.nextUseOrder)
            WHERE id = ?
            """, [.double(date.timeIntervalSince1970), .int(id.rawValue)])
    }

    /// Pinned entries stay at the top in the order they were pinned and are never removed automatically.
    public func setPinned(_ id: ClipID, _ pinned: Bool, at date: Date) throws {
        try db.run("UPDATE items SET pinned_at = ? WHERE id = ?",
                   [pinned ? .double(date.timeIntervalSince1970) : .null, .int(id.rawValue)])
    }

    public func delete(_ id: ClipID) throws {
        try deleteItems(where: "id = ?", [.int(id.rawValue)])
    }

    /// "Clear History": removes every entry that is not pinned.
    public func clearUnpinned() throws {
        try deleteItems(where: "pinned_at IS NULL", [])
    }

    /// Removes unpinned entries older than `maxAge`, then the oldest unpinned entries beyond `maxItems`.
    /// Returns how many entries were removed.
    @discardableResult
    public func applyRetention(maxAge: TimeInterval, maxItems: Int, now: Date) throws -> Int {
        let byAge = try deleteItems(where: "pinned_at IS NULL AND last_copied_at < ?",
                                    [.double(now.timeIntervalSince1970 - maxAge)])
        let byCount = try deleteItems(
            where: """
                pinned_at IS NULL AND id NOT IN (
                  SELECT id FROM items WHERE pinned_at IS NULL ORDER BY use_order DESC LIMIT ?)
                """,
            [.int(Int64(max(0, maxItems)))]
        )
        return byAge + byCount
    }

    // MARK: Reading

    /// Pinned entries first (in pin order), then the rest from the one copied or pasted last.
    public func list(_ query: ClipQuery) throws -> [ClipSummary] {
        var sql = "SELECT \(Self.summaryColumns) FROM items WHERE 1 = 1"
        var values: [SQLiteValue] = []
        if let kind = query.kind {
            sql += " AND kind = ?"
            values.append(.int(Int64(kind.rawValue)))
        }
        for token in query.tokens {
            sql += " AND instr(search_text, ?) > 0"
            values.append(.text(token))
        }
        sql += " ORDER BY pinned_at IS NULL, pinned_at ASC, use_order DESC"
        if let limit = query.limit {
            sql += " LIMIT ?"
            values.append(.int(Int64(limit)))
        }
        let statement = try db.prepare(sql)
        try statement.bind(values)
        var result: [ClipSummary] = []
        while try statement.step() {
            result.append(summary(from: statement))
        }
        return result
    }

    public func detail(_ id: ClipID) throws -> ClipDetail? {
        let statement = try db.prepare("SELECT \(Self.summaryColumns) FROM items WHERE id = ?")
        try statement.bind([.int(id.rawValue)])
        guard try statement.step() else { return nil }
        let summary = summary(from: statement)

        switch summary.kind {
        case .text, .link:
            let snapshot = PasteboardSnapshot(items: try representations(id))
            let full = Classifier.plainText(of: snapshot) ?? ""
            let shown = String(full.prefix(ClipLimits.previewCharacters))
            let total = summary.kind == .text ? (summary.metadata.characterCount ?? full.count) : full.count
            return ClipDetail(summary: summary, text: shown, remainingCharacters: max(0, total - shown.count),
                              fileURLs: [], imageFileURL: nil)
        case .file:
            let snapshot = PasteboardSnapshot(items: try representations(id))
            return ClipDetail(summary: summary, text: nil, remainingCharacters: 0,
                              fileURLs: snapshot.fileURLs, imageFileURL: nil)
        case .image:
            let blob = try scalarString(
                "SELECT blob_name FROM representations WHERE item_id = ? AND type = ? AND blob_name IS NOT NULL LIMIT 1",
                [.int(id.rawValue), .text(PasteboardTypes.png)]
            )
            let recognized = try scalarString("SELECT recognized_text FROM items WHERE id = ?", [.int(id.rawValue)])
            return ClipDetail(summary: summary, text: nil, remainingCharacters: 0,
                              fileURLs: [], imageFileURL: blob.map { blobs.url(for: $0) }, recognizedText: recognized)
        }
    }

    /// The stored formats of an entry, as they go back onto the pasteboard.
    public func representations(_ id: ClipID) throws -> [PasteboardSnapshotItem] {
        let statement = try db.prepare(
            "SELECT item_index, type, data, blob_name FROM representations WHERE item_id = ? ORDER BY item_index, ordinal"
        )
        try statement.bind([.int(id.rawValue)])
        var items: [[PasteboardRepresentation]] = []
        var currentIndex = -1
        while try statement.step() {
            let index = statement.int(0)
            let data: Data
            if let name = statement.string(3) {
                data = try blobs.read(name)
            } else {
                data = statement.data(2) ?? Data()
            }
            if index != currentIndex {
                items.append([])
                currentIndex = index
            }
            items[items.count - 1].append(PasteboardRepresentation(type: statement.string(1) ?? "", data: data))
        }
        return items.map { PasteboardSnapshotItem(representations: $0) }
    }

    // MARK: Text in images

    /// Images whose text has not been read yet, the most recently used first.
    public func imagesAwaitingRecognition(limit: Int) throws -> [ClipID] {
        let statement = try db.prepare("SELECT id FROM items WHERE recognition_done = 0 ORDER BY use_order DESC LIMIT ?")
        try statement.bind([.int(Int64(limit))])
        var ids: [ClipID] = []
        while try statement.step() {
            ids.append(ClipID(rawValue: statement.int64(0)))
        }
        return ids
    }

    /// Keeps the text read from an image and makes the image findable by it. Empty text only marks
    /// the image as read. An entry deleted in the meantime is left alone.
    public func setRecognizedText(_ text: String, for id: ClipID) throws {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            try db.run("UPDATE items SET recognition_done = 1 WHERE id = ?", [.int(id.rawValue)])
            return
        }
        let folded = String(SearchFolding.fold(trimmed).prefix(ClipLimits.searchCharacters))
        try db.run("""
            UPDATE items SET recognized_text = ?, recognized_search = ?, recognition_done = 1,
              search_text = substr(search_text || ' ' || ?, 1, \(ClipLimits.searchCharacters))
            WHERE id = ?
            """, [.text(trimmed), .text(folded), .text(folded), .int(id.rawValue)])
    }

    public func count() throws -> Int {
        try scalarInt("SELECT COUNT(*) FROM items", []) ?? 0
    }

    // MARK: Internals

    /// One more than the highest order so far: the entry copied or pasted last comes first.
    private static let nextUseOrder = "(SELECT COALESCE(MAX(use_order), 0) + 1 FROM items)"

    private static let summaryColumns = """
        id, kind, preview, char_count, word_count, image_width, image_height, file_count, byte_count, \
        source_bundle_id, source_name, source_is_remote, first_copied_at, last_copied_at, copy_count, \
        pinned_at, content_hash
        """

    private func summary(from row: Statement) -> ClipSummary {
        let kind = ClipKind(rawValue: row.int(1)) ?? .text
        return ClipSummary(
            id: ClipID(rawValue: row.int64(0)),
            kind: kind,
            preview: row.string(2) ?? "",
            source: ClipSource(bundleIdentifier: row.string(9), name: row.string(10), isRemote: row.int(11) != 0),
            firstCopiedAt: Date(timeIntervalSince1970: row.double(12)),
            lastCopiedAt: Date(timeIntervalSince1970: row.double(13)),
            copyCount: row.int(14),
            isPinned: !row.isNull(15),
            metadata: ClipMetadata(
                characterCount: row.optionalInt(3), wordCount: row.optionalInt(4),
                imageWidth: row.optionalInt(5), imageHeight: row.optionalInt(6),
                fileCount: row.optionalInt(7), byteCount: row.int(8)
            ),
            thumbnailURL: kind == .image ? thumbnailURL(forHash: row.string(16) ?? "") : nil
        )
    }

    private func upsert(_ clip: ClassifiedClip, source: ClipSource, at date: Date,
                        replacedBlobs: inout [String]) throws -> ClipID {
        let meta = clip.metadata
        let values: [SQLiteValue] = [
            .int(Int64(clip.kind.rawValue)), .text(clip.preview), .text(clip.searchText),
            .optionalInt(meta.characterCount), .optionalInt(meta.wordCount),
            .optionalInt(meta.imageWidth), .optionalInt(meta.imageHeight), .optionalInt(meta.fileCount),
            .int(Int64(meta.byteCount)),
            .optionalText(source.bundleIdentifier), .optionalText(source.name), .int(source.isRemote ? 1 : 0),
        ]
        let time = SQLiteValue.double(date.timeIntervalSince1970)
        let id: Int64
        if let existing = try scalarInt64("SELECT id FROM items WHERE content_hash = ?", [.text(clip.contentHash)]) {
            id = existing
            try db.run("""
                UPDATE items SET kind = ?, preview = ?,
                  search_text = substr(? || COALESCE(' ' || recognized_search, ''), 1, \(ClipLimits.searchCharacters)),
                  char_count = ?, word_count = ?,
                  image_width = ?, image_height = ?, file_count = ?, byte_count = ?,
                  source_bundle_id = ?, source_name = ?, source_is_remote = ?,
                  last_copied_at = ?, copy_count = copy_count + 1, use_order = \(Self.nextUseOrder)
                WHERE id = ?
                """, values + [time, .int(id)])
            replacedBlobs += try blobNames(itemID: id)
            try db.run("DELETE FROM representations WHERE item_id = ?", [.int(id)])
        } else {
            try db.run("""
                INSERT INTO items(kind, preview, search_text, char_count, word_count, image_width, image_height,
                  file_count, byte_count, source_bundle_id, source_name, source_is_remote,
                  first_copied_at, last_copied_at, content_hash, recognition_done, use_order)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, \(Self.nextUseOrder))
                """, values + [time, time, .text(clip.contentHash), .int(clip.kind == .image ? 0 : 1)])
            id = db.lastInsertRowID
        }
        try insertRepresentations(of: clip, itemID: id)
        return ClipID(rawValue: id)
    }

    private func insertRepresentations(of clip: ClassifiedClip, itemID: Int64) throws {
        let insert = try db.prepare("""
            INSERT INTO representations(item_id, item_index, ordinal, type, data, blob_name, byte_count)
            VALUES (?, ?, ?, ?, ?, ?, ?)
            """)
        for (itemIndex, item) in clip.items.enumerated() {
            for (ordinal, representation) in item.representations.enumerated() {
                let toFile = representation.data.count > ClipLimits.inlineDataThreshold
                    || (clip.kind == .image && representation.type == PasteboardTypes.png)
                let blobName = toFile ? try blobs.write(representation.data) : nil
                try insert.bind([
                    .int(itemID), .int(Int64(itemIndex)), .int(Int64(ordinal)), .text(representation.type),
                    toFile ? .null : .blob(representation.data), .optionalText(blobName),
                    .int(Int64(representation.data.count)),
                ])
                while try insert.step() {}
            }
        }
    }

    private func blobNames(itemID: Int64) throws -> [String] {
        let statement = try db.prepare("SELECT blob_name FROM representations WHERE item_id = ? AND blob_name IS NOT NULL")
        try statement.bind([.int(itemID)])
        var names: [String] = []
        while try statement.step() {
            if let name = statement.string(0) { names.append(name) }
        }
        return names
    }

    /// Deletes the matching entries with their representations, then their files.
    @discardableResult
    private func deleteItems(where condition: String, _ values: [SQLiteValue]) throws -> Int {
        var blobNames: [String] = []
        var imageHashes: [String] = []
        let deleted = try db.transaction { () -> Int in
            let blobs = try db.prepare("""
                SELECT blob_name FROM representations
                WHERE blob_name IS NOT NULL AND item_id IN (SELECT id FROM items WHERE \(condition))
                """)
            try blobs.bind(values)
            while try blobs.step() {
                if let name = blobs.string(0) { blobNames.append(name) }
            }
            let images = try db.prepare(
                "SELECT content_hash FROM items WHERE kind = \(ClipKind.image.rawValue) AND (\(condition))"
            )
            try images.bind(values)
            while try images.step() {
                if let hash = images.string(0) { imageHashes.append(hash) }
            }
            try db.run("DELETE FROM items WHERE \(condition)", values)
            return db.changes
        }
        removeUnreferencedBlobs(blobNames)
        for hash in imageHashes {
            try? FileManager.default.removeItem(at: thumbnailURL(forHash: hash))
        }
        return deleted
    }

    /// Deletes blob files that no representation points to anymore.
    private func removeUnreferencedBlobs(_ names: [String]) {
        for name in Set(names) {
            let referenced: Bool
            do {
                referenced = try scalarInt("SELECT 1 FROM representations WHERE blob_name = ? LIMIT 1", [.text(name)]) != nil
            } catch {
                referenced = true // When unsure, keep the file.
            }
            if !referenced { blobs.remove(name) }
        }
    }

    private func makeThumbnailIfNeeded(_ clip: ClassifiedClip) throws {
        guard clip.kind == .image else { return }
        let url = thumbnailURL(forHash: clip.contentHash)
        guard !FileManager.default.fileExists(atPath: url.path),
              let png = clip.items.first?.data(forType: PasteboardTypes.png),
              let thumbnail = ImageNormalizer.thumbnailPNG(from: png, maxPixel: ClipLimits.thumbnailMaxPixel)
        else { return }
        try FileManager.default.writePrivateFile(thumbnail, to: url)
    }

    private func thumbnailURL(forHash hash: String) -> URL {
        thumbnails.appendingPathComponent("\(hash).png", isDirectory: false)
    }

    private func scalarInt64(_ sql: String, _ values: [SQLiteValue]) throws -> Int64? {
        let statement = try db.prepare(sql)
        try statement.bind(values)
        return try statement.step() ? statement.int64(0) : nil
    }

    private func scalarInt(_ sql: String, _ values: [SQLiteValue]) throws -> Int? {
        try scalarInt64(sql, values).map { Int($0) }
    }

    private func scalarString(_ sql: String, _ values: [SQLiteValue]) throws -> String? {
        let statement = try db.prepare(sql)
        try statement.bind(values)
        return try statement.step() ? statement.string(0) : nil
    }
}
