/// Database schema, versioned with PRAGMA user_version.
enum Schema {
    static let version = 1

    static func migrate(_ db: SQLiteDatabase) throws {
        try db.execute("PRAGMA journal_mode = WAL")
        try db.execute("PRAGMA synchronous = NORMAL")
        try db.execute("PRAGMA foreign_keys = ON")

        let statement = try db.prepare("PRAGMA user_version")
        let current = try statement.step() ? statement.int(0) : 0
        guard current < version else { return }

        try db.transaction {
            try db.execute("""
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
                """)
        }
    }
}
