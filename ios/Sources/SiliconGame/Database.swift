import Foundation
import SQLite3

/// A small SQLite wrapper. One actor owns each instance.
final class Database {
    struct Failure: Error { var code: Int32, message: String }
    private var handle: OpaquePointer?
    let url: URL

    /// Write-ahead logging with a full sync on every commit, so a saved decision survives a crash or power loss.
    init(_ url: URL) throws {
        self.url = url
        let code = sqlite3_open_v2(url.path, &handle, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX, nil)
        do {
            guard code == SQLITE_OK else { throw failure(code) }
            sqlite3_busy_timeout(handle, 2000)
            for p in ["journal_mode = wal", "synchronous = full", "foreign_keys = on"] { try rows("pragma \(p)") }
        } catch { sqlite3_close_v2(handle); handle = nil; throw error }
    }
    deinit { sqlite3_close_v2(handle) }
    private func failure(_ code: Int32) -> Failure { Failure(code: code, message: handle.map { String(cString: sqlite3_errmsg($0)) } ?? "closed") }

    @discardableResult func rows(_ sql: String, _ values: (any Sendable)?...) throws -> [[String: any Sendable]] {
        var statement: OpaquePointer?, out: [[String: any Sendable]] = []
        let ready = sqlite3_prepare_v2(handle, sql, -1, &statement, nil)
        guard ready == SQLITE_OK else { throw failure(ready) }
        defer { sqlite3_finalize(statement) }
        let copy = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        for (i, value) in values.enumerated() {
            let n = Int32(i + 1)
            switch value {
            case let v as Int: sqlite3_bind_int64(statement, n, Int64(v))
            case let v as String: sqlite3_bind_text(statement, n, v, -1, copy)
            case let v as Data: _ = v.withUnsafeBytes { sqlite3_bind_blob(statement, n, $0.baseAddress, Int32($0.count), copy) }
            default: sqlite3_bind_null(statement, n)
            }
        }
        while true {
            let code = sqlite3_step(statement)
            if code == SQLITE_DONE { return out }
            guard code == SQLITE_ROW else { throw failure(code) }
            var row: [String: any Sendable] = [:]
            for c in 0..<sqlite3_column_count(statement) {
                let name = String(cString: sqlite3_column_name(statement, c))
                switch sqlite3_column_type(statement, c) {
                case SQLITE_INTEGER: row[name] = Int(sqlite3_column_int64(statement, c))
                case SQLITE_TEXT: row[name] = String(cString: sqlite3_column_text(statement, c))
                case SQLITE_BLOB: row[name] = sqlite3_column_blob(statement, c).map { Data(bytes: $0, count: Int(sqlite3_column_bytes(statement, c))) } ?? Data()
                default: break
                }
            }
            out.append(row)
        }
    }
    /// Everything inside happens, or none of it.
    func transaction(_ work: () throws -> Void) throws {
        try rows("begin immediate")
        do { try work(); try rows("commit") } catch { _ = try? rows("rollback"); throw error }
    }
}

public enum SaveStore {
    /// Changes the local format. Keeps a recoverable copy until `rebuild` has succeeded.
    // @spec CLI-SAVE-008
    public static func upgrade(_ save: URL, rebuild: (URL) throws -> Void) throws {
        let copy = recoverableCopy(of: save), files = FileManager.default
        if files.fileExists(atPath: copy.path) { try putBack(save) } // The last upgrade was interrupted.
        try files.copyItem(at: save, to: copy)
        do { try rebuild(save) } catch { try putBack(save); throw error }
        try files.removeItem(at: copy)
    }
    /// Where the recoverable copy of a save is kept during an upgrade.
    public static func recoverableCopy(of save: URL) -> URL { save.appendingPathExtension("before-upgrade") }
    private static func putBack(_ save: URL) throws {
        // The new file and its log belong to the failed attempt.
        for end in ["", "-wal", "-shm"] { try? FileManager.default.removeItem(atPath: save.path + end) }
        try FileManager.default.moveItem(at: recoverableCopy(of: save), to: save)
    }

    /// The number is the format of the files this app writes.
    static let format = 1
    /// Opens a save, creates it, or throws when the file is damaged.
    static func open(_ url: URL) throws -> Database {
        if FileManager.default.fileExists(atPath: recoverableCopy(of: url).path) { try putBack(url) }
        let db = try Database(url)
        guard try db.rows("pragma quick_check(1)").first?["quick_check"] as? String == "ok" else { throw Database.Failure(code: SQLITE_CORRUPT, message: "damaged") }
        guard (try db.rows("pragma user_version").first?["user_version"] as? Int ?? 0) < format else { return db }
        try db.transaction {
            for sql in [
                "create table record(id integer primary key check (id = 1), body text not null)",
                "create table journal(n integer primary key autoincrement, id text not null unique, seconds integer not null, away integer not null, action text not null, upload text, frozen integer not null default 0)",
                "create table upload(id text primary key, base text not null, status text not null, last integer not null, next integer not null default 0)",
                "create table chunk(upload text not null references upload on delete cascade, ordinal integer not null, key text not null, body blob not null, primary key (upload, ordinal))",
                "create table request(kind text primary key, path text not null, key text not null, body blob not null)",
                "create table receipt(upload text primary key, status text not null, position text)",
                "create table catalog(id text primary key, body blob not null)",
                "create table checkpoint(name text primary key, body blob not null)",
                "create table aside(id text primary key, body blob not null)",
                "pragma user_version = \(format)"
            ] { try db.rows(sql) }
        }
        return db
    }
}
