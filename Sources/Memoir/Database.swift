import Foundation
import SQLite3

/// Tiny SQLite wrapper: one table, prepared statements, no dependencies.
@MainActor
final class Database {
    private var db: OpaquePointer?
    private let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

    init() {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Memoir", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let path = dir.appendingPathComponent("history.sqlite").path

        if sqlite3_open(path, &db) != SQLITE_OK {
            NSLog("Memoir: could not open database at \(path)")
        }
        exec("PRAGMA journal_mode=WAL;")
        exec("""
            CREATE TABLE IF NOT EXISTS clips (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                content TEXT NOT NULL UNIQUE,
                category TEXT NOT NULL,
                pinned INTEGER NOT NULL DEFAULT 0,
                updated_at REAL NOT NULL
            );
            CREATE INDEX IF NOT EXISTS clips_order ON clips (pinned DESC, updated_at DESC);
            """)
    }

    // MARK: Queries

    func allItems() -> [ClipItem] {
        var items: [ClipItem] = []
        query("SELECT id, content, category, pinned, updated_at FROM clips ORDER BY pinned DESC, updated_at DESC;") { stmt in
            items.append(ClipItem(
                id: sqlite3_column_int64(stmt, 0),
                content: Self.text(stmt, 1),
                category: ClipCategory(rawValue: Self.text(stmt, 2)) ?? .text,
                pinned: sqlite3_column_int(stmt, 3) != 0,
                updatedAt: Date(timeIntervalSince1970: sqlite3_column_double(stmt, 4))
            ))
        }
        return items
    }

    /// Inserts new text, or moves an existing identical entry to the top (keeping its pin).
    func upsert(_ content: String, category: ClipCategory) {
        run("""
            INSERT INTO clips (content, category, pinned, updated_at) VALUES (?, ?, 0, ?)
            ON CONFLICT(content) DO UPDATE SET updated_at = excluded.updated_at;
            """) { stmt in
            sqlite3_bind_text(stmt, 1, content, -1, transient)
            sqlite3_bind_text(stmt, 2, category.rawValue, -1, transient)
            sqlite3_bind_double(stmt, 3, Date().timeIntervalSince1970)
        }
    }

    func setPinned(_ id: Int64, _ pinned: Bool) {
        run("UPDATE clips SET pinned = ? WHERE id = ?;") { stmt in
            sqlite3_bind_int(stmt, 1, pinned ? 1 : 0)
            sqlite3_bind_int64(stmt, 2, id)
        }
    }

    func delete(_ id: Int64) {
        run("DELETE FROM clips WHERE id = ?;") { sqlite3_bind_int64($0, 1, id) }
    }

    /// Removes everything except pinned snippets.
    func clearUnpinned() {
        exec("DELETE FROM clips WHERE pinned = 0;")
    }

    /// Keeps only the newest `limit` unpinned entries.
    func trim(keeping limit: Int) {
        run("""
            DELETE FROM clips WHERE pinned = 0 AND id NOT IN (
                SELECT id FROM clips WHERE pinned = 0 ORDER BY updated_at DESC LIMIT ?
            );
            """) { sqlite3_bind_int($0, 1, Int32(limit)) }
    }

    // MARK: Helpers

    private static func text(_ stmt: OpaquePointer?, _ column: Int32) -> String {
        guard let ptr = sqlite3_column_text(stmt, column) else { return "" }
        return String(cString: ptr)
    }

    private func exec(_ sql: String) {
        if sqlite3_exec(db, sql, nil, nil, nil) != SQLITE_OK {
            NSLog("Memoir SQL error: \(String(cString: sqlite3_errmsg(db)))")
        }
    }

    private func run(_ sql: String, bind: (OpaquePointer?) -> Void) {
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return }
        defer { sqlite3_finalize(stmt) }
        bind(stmt)
        if sqlite3_step(stmt) != SQLITE_DONE {
            NSLog("Memoir SQL error: \(String(cString: sqlite3_errmsg(db)))")
        }
    }

    private func query(_ sql: String, row: (OpaquePointer?) -> Void) {
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return }
        defer { sqlite3_finalize(stmt) }
        while sqlite3_step(stmt) == SQLITE_ROW { row(stmt) }
    }
}
