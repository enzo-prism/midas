import Foundation

/// Usage already read from append-only session logs, kept per file until that file changes. Refreshes
/// used to parse every log again although only the session in use ever grows.
final class ParsedLogCache<Row: Sendable>: @unchecked Sendable {
    private struct Stamp: Equatable {
        let device: Int
        let inode: UInt64
        let size: UInt64
        let modified: Date
    }

    private struct Entry {
        let stamp: Stamp
        let rows: [Row]
    }

    private let maximumRows: Int
    private let lock = NSLock()
    private var entries: [String: Entry] = [:]
    private var count = 0

    init(maximumRows: Int = 200_000) {
        self.maximumRows = maximumRows
    }

    /// `keep` returns what later reads may reuse, or nil when the file must be parsed again next time.
    func rows(for url: URL, parse: () throws -> [Row], keep: ([Row]) -> [Row]?) rethrows -> [Row] {
        // Stamp first: a write during parsing then leaves a stale stamp and is read again next time.
        guard let stamp = Self.stamp(url) else { return try parse() }
        if let cached = self.entry(url.path), cached.stamp == stamp { return cached.rows }
        let rows = try parse()
        if let kept = keep(rows) {
            self.store(Entry(stamp: stamp, rows: kept), path: url.path)
        }
        return rows
    }

    func removeAll() {
        self.lock.lock()
        defer { self.lock.unlock() }
        self.entries.removeAll()
        self.count = 0
    }

    private func entry(_ path: String) -> Entry? {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.entries[path]
    }

    private func store(_ entry: Entry, path: String) {
        self.lock.lock()
        defer { self.lock.unlock() }
        // Files without usage still cost a dictionary slot.
        self.count -= self.entries.removeValue(forKey: path).map { $0.rows.count + 1 } ?? 0
        if self.count + entry.rows.count + 1 > self.maximumRows {
            self.entries.removeAll()
            self.count = 0
        }
        guard entry.rows.count < self.maximumRows else { return }
        self.entries[path] = entry
        self.count += entry.rows.count + 1
    }

    private static func stamp(_ url: URL) -> Stamp? {
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: url.path),
              let device = attributes[.systemNumber] as? Int,
              let inode = (attributes[.systemFileNumber] as? NSNumber)?.uint64Value,
              let size = (attributes[.size] as? NSNumber)?.uint64Value,
              let modified = attributes[.modificationDate] as? Date
        else { return nil }
        return Stamp(device: device, inode: inode, size: size, modified: modified)
    }
}
