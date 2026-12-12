import CodexBarCore
import Darwin
import Foundation
import SQLite3

struct MidasDayRecord: Codable, Sendable, Equatable, Identifiable {
    struct Model: Codable, Sendable, Equatable {
        let name: String
        let tokens: Int?
        let usd: Double?
    }

    let scope: String
    let provider: UsageProvider
    let day: String
    let tokens: Int?
    let estimate: Double?
    let billed: Double?
    let currency: String
    let partial: Bool
    let provenance: String
    var updated: Date
    let models: [Model]
    var originalEstimate: Double?

    mutating func retainPricing(from old: Self) {
        guard self.tokens != nil, self.tokens == old.tokens,
              self.provenance == old.provenance, !old.partial,
              self.models.map(\.name) == old.models.map(\.name),
              self.models.map(\.tokens) == old.models.map(\.tokens) else { return }
        self.originalEstimate = old.originalEstimate ?? (self.estimate == old.estimate ? nil : old.estimate)
    }

    var id: String {
        "\(self.scope)/\(self.provider.rawValue)/\(self.day)"
    }

    var valid: Bool {
        self.scope.count == 64 && self.scope.allSatisfy(\.isHexDigit) && MidasDayKey(self.day) != nil &&
            (self.tokens ?? 0) >= 0 && Self.valid(self.estimate) && Self.valid(self.originalEstimate) &&
            Self.valid(self.billed) &&
            (self.estimate == nil || (self.billed == nil && self.currency == "USD")) &&
            (self.billed == nil || self.tokens == nil) && self.currency.count <= 12 &&
            self.models.allSatisfy { ($0.tokens ?? 0) >= 0 && Self.valid($0.usd) }
    }

    private static func valid(_ amount: Double?) -> Bool {
        (amount ?? 0).isFinite && (amount ?? 0) >= 0
    }

    static func rows(_ source: MidasCombinedHistory.Source, scope: String, now: Date) -> [Self] {
        guard let snapshot = source.snapshot else { return [] }
        let billed = snapshot.costProvenance == .vendorBilled
        let estimate = source.includesEstimates && snapshot.currencyCode == "USD" && !billed
        let entries = MidasMonthlySpend.validEntries(snapshot, now: now, timeZone: source.timeZone)
        return Dictionary(grouping: entries, by: \.date).compactMap { key, group in
            guard group.count == 1, let entry = group.first else { return nil }
            let row = Self(
                scope: scope,
                provider: source.provider,
                day: key,
                tokens: billed ? nil : entry.totalTokens,
                estimate: estimate ? entry.costUSD : nil,
                billed: billed ? entry.costUSD : nil,
                currency: snapshot.currencyCode,
                partial: !billed && (!estimate || entry.costUSD == nil || (entry.unpricedRequestCount ?? 0) > 0),
                provenance: snapshot.costProvenance.rawValue,
                updated: snapshot.updatedAt,
                models: (entry.modelBreakdowns ?? []).map {
                    Model(name: $0.modelName, tokens: billed ? nil : $0.totalTokens, usd: estimate ? $0.costUSD : nil)
                })
            return row.valid && (row.tokens != nil || row.estimate != nil || row.billed != nil) ? row : nil
        }
    }
}

enum MidasArchiveError: LocalizedError {
    case storage, damaged, passphrase
    var errorDescription: String? {
        switch self {
        case .storage: "Couldn’t update local history. Check your available disk space."
        case .damaged: "Couldn’t read this backup. Check the file and passphrase."
        case .passphrase: "Use a passphrase of at least 12 characters."
        }
    }
}

/// One private, transactional index of daily facts. A provider refresh replaces a day, never adds to it.
actor MidasArchive {
    let url: URL
    init(url: URL) {
        self.url = url
    }

    private func database<T>(_ body: (OpaquePointer) throws -> T) throws -> T {
        try FileManager.default.createDirectory(
            at: self.url.deletingLastPathComponent(),
            withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700])
        // macOS aliases /var to /private/var. Resolve the directory, keep NOFOLLOW on the database.
        guard let resolved = realpath(self.url.deletingLastPathComponent().path, nil) else {
            throw MidasArchiveError.storage
        }
        defer { free(resolved) }
        let parent = URL(fileURLWithPath: String(cString: resolved))
        var handle: OpaquePointer?
        let status = sqlite3_open_v2(
            parent.appendingPathComponent(self.url.lastPathComponent).path,
            &handle,
            SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_NOFOLLOW,
            nil)
        defer { sqlite3_close(handle) }
        guard status == SQLITE_OK, let db = handle else { throw MidasArchiveError.storage }
        sqlite3_busy_timeout(db, 3000)
        try Self.execute(db, """
        CREATE TABLE IF NOT EXISTS history(
        scope TEXT NOT NULL, provider TEXT NOT NULL, day TEXT NOT NULL,
        updated REAL NOT NULL, payload BLOB NOT NULL, PRIMARY KEY(scope,provider,day)) WITHOUT ROWID
        """)
        try Self.execute(db, "BEGIN IMMEDIATE")
        let value = try body(db)
        try Self.execute(db, "COMMIT")
        return value
    }

    private static func execute(_ db: OpaquePointer, _ sql: String) throws {
        guard sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK else { throw MidasArchiveError.storage }
    }

    private static func prepare(_ db: OpaquePointer, _ sql: String) throws -> OpaquePointer {
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK,
              let stmt else { throw MidasArchiveError.storage }
        return stmt
    }

    func merge(_ rows: [MidasDayRecord], restoring: Bool = false, cutoff: String? = nil) throws {
        try self.database { db in
            let sql = """
            INSERT INTO history VALUES (?,?,?,?,?) ON CONFLICT(scope,provider,day)
            """ + (restoring ? " DO NOTHING" :
                " DO UPDATE SET payload=excluded.payload, updated=excluded.updated"
                + " WHERE excluded.updated>history.updated")
            let statement = try Self.prepare(db, sql)
            defer { sqlite3_finalize(statement) }
            let copy = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
            let encoder = JSONEncoder()
            for row in rows {
                try Task.checkCancellation()
                guard row.valid else { throw MidasArchiveError.damaged }
                let data = try encoder.encode(row)
                sqlite3_reset(statement)
                guard sqlite3_bind_text(statement, 1, row.scope, -1, copy) == SQLITE_OK,
                      sqlite3_bind_text(statement, 2, row.provider.rawValue, -1, copy) == SQLITE_OK,
                      sqlite3_bind_text(statement, 3, row.day, -1, copy) == SQLITE_OK,
                      sqlite3_bind_double(statement, 4, row.updated.timeIntervalSince1970) == SQLITE_OK,
                      data
                          .withUnsafeBytes({ sqlite3_bind_blob(statement, 5, $0.baseAddress, Int32($0.count), copy)
                          }) ==
                          SQLITE_OK,
                          sqlite3_step(statement) == SQLITE_DONE else { throw MidasArchiveError.storage }
            }
            if let cutoff, MidasDayKey(cutoff) != nil {
                let prune = try Self.prepare(db, "DELETE FROM history WHERE day < ?")
                defer { sqlite3_finalize(prune) }
                guard sqlite3_bind_text(prune, 1, cutoff, -1, copy) == SQLITE_OK,
                      sqlite3_step(prune) == SQLITE_DONE else { throw MidasArchiveError.storage }
            }
        }
    }

    func load(scopes: [UsageProvider: String]) throws -> [MidasDayRecord] {
        try self.database { db in
            let query = try Self.prepare(
                db,
                "SELECT payload,day FROM history WHERE scope=? AND provider=? ORDER BY day")
            defer { sqlite3_finalize(query) }
            let copy = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
            var rows: [MidasDayRecord] = []
            let decoder = JSONDecoder()
            for (provider, scope) in scopes {
                sqlite3_reset(query)
                guard sqlite3_bind_text(query, 1, scope, -1, copy) == SQLITE_OK,
                      sqlite3_bind_text(query, 2, provider.rawValue, -1, copy) == SQLITE_OK
                else {
                    throw MidasArchiveError.storage
                }
                while true {
                    let result = sqlite3_step(query)
                    if result == SQLITE_DONE { break }
                    guard result == SQLITE_ROW, let bytes = sqlite3_column_blob(query, 0) else {
                        throw MidasArchiveError.storage
                    }
                    let row = try decoder.decode(
                        MidasDayRecord.self,
                        from: Data(bytes: bytes, count: Int(sqlite3_column_bytes(query, 0))))
                    guard row.valid, row.scope == scope,
                          row.provider == provider, let key = sqlite3_column_text(query, 1),
                          row.day == String(cString: key) else { throw MidasArchiveError.damaged }
                    rows.append(row)
                }
            }
            return rows.sorted { $0.day == $1.day ? $0.provider.rawValue < $1.provider.rawValue : $0.day < $1.day }
        }
    }

    func refresh(
        _ sources: [MidasCombinedHistory.Source],
        scopes: [UsageProvider: String],
        now: Date,
        cutoff: String?) throws -> [MidasDayRecord]
    {
        let existing = try self.load(scopes: scopes)
        let index = Dictionary(uniqueKeysWithValues: existing.map { ($0.id, $0) })
        var changes: [MidasDayRecord] = []
        var conflicts = Set<String>()
        for source in sources {
            guard let scope = scopes[source.provider] else { continue }
            let grouped = Dictionary(grouping: source.snapshot?.daily ?? [], by: \.date)
            for (day, items) in grouped where items.count > 1 {
                conflicts.insert("\(scope)/\(source.provider.rawValue)/\(day)")
            }
            for var row in MidasDayRecord.rows(source, scope: scope, now: now) {
                if let old = index[row.id] {
                    row.retainPricing(from: old)
                    let time = row.updated
                    row.updated = old.updated
                    if row == old { continue }
                    row.updated = time
                }
                changes.append(row)
            }
        }
        if !changes.isEmpty || cutoff != nil { try self.merge(changes, cutoff: cutoff) }
        let merged = changes.isEmpty && cutoff == nil ? existing : try self.load(scopes: scopes)
        return merged.filter { !conflicts.contains($0.id) }
    }
}
