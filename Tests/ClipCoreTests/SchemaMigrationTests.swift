import XCTest
@testable import ClipCore

final class SchemaMigrationTests: StoreTestCase {
    func testVersionOneDatabaseKeepsItsOrderAndPutsNewCopiesFirst() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("clip-v1-\(UUID().uuidString)")
        directories.append(directory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        do {
            let db = try SQLiteDatabase(url: directory.appendingPathComponent("clip.sqlite"))
            try db.execute(Self.versionOneSchema)
            for (index, text) in ["eski", "orta", "yeni"].enumerated() {
                try db.run("""
                    INSERT INTO items(kind, content_hash, preview, search_text, byte_count, first_copied_at, last_copied_at)
                    VALUES (0, ?, ?, ?, 1, ?, ?)
                    """, [.text("hash-\(text)"), .text(text), .text(text), .double(Double(index)), .double(Double(index))])
            }
        }

        let store = try ClipStore(directory: directory)
        let migrated = try await store.list(ClipQuery()).map(\.preview)
        XCTAssertEqual(migrated, ["yeni", "orta", "eski"])
        try await store.record(textClip("en yeni"), source: source("a"), at: Date(timeIntervalSince1970: 0))
        let first = try await store.list(ClipQuery()).first?.preview
        XCTAssertEqual(first, "en yeni")
    }

    func testOlderDatabaseQueuesOnlyItsImagesForRecognition() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("clip-v1-\(UUID().uuidString)")
        directories.append(directory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        do {
            let db = try SQLiteDatabase(url: directory.appendingPathComponent("clip.sqlite"))
            try db.execute(Self.versionOneSchema)
            for (index, kind) in [0, 1].enumerated() {
                try db.run("""
                    INSERT INTO items(kind, content_hash, preview, search_text, byte_count, first_copied_at, last_copied_at)
                    VALUES (?, ?, 'x', '', 1, ?, ?)
                    """, [.int(Int64(kind)), .text("hash-\(index)"), .double(Double(index)), .double(Double(index))])
            }
        }

        let store = try ClipStore(directory: directory)
        let waiting = try await store.imagesAwaitingRecognition(limit: 10)
        XCTAssertEqual(waiting, [ClipID(rawValue: 2)])
    }

    /// The schema as version 1 created it.
    static let versionOneSchema = """
        CREATE TABLE items(
          id INTEGER PRIMARY KEY, kind INTEGER NOT NULL, content_hash TEXT NOT NULL UNIQUE,
          preview TEXT NOT NULL, search_text TEXT NOT NULL,
          char_count INTEGER, word_count INTEGER, image_width INTEGER, image_height INTEGER,
          file_count INTEGER, byte_count INTEGER NOT NULL,
          source_bundle_id TEXT, source_name TEXT, source_is_remote INTEGER NOT NULL DEFAULT 0,
          first_copied_at REAL NOT NULL, last_copied_at REAL NOT NULL,
          copy_count INTEGER NOT NULL DEFAULT 1, pinned_at REAL);
        CREATE INDEX items_last_copied ON items(last_copied_at DESC);
        CREATE TABLE representations(
          item_id INTEGER NOT NULL REFERENCES items(id) ON DELETE CASCADE,
          item_index INTEGER NOT NULL, ordinal INTEGER NOT NULL, type TEXT NOT NULL,
          data BLOB, blob_name TEXT, byte_count INTEGER NOT NULL,
          PRIMARY KEY(item_id, item_index, ordinal));
        CREATE INDEX representations_blob ON representations(blob_name) WHERE blob_name IS NOT NULL;
        PRAGMA user_version = 1;
        """
}
