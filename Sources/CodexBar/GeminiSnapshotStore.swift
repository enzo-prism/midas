import CodexBarCore
import Foundation

protocol GeminiSnapshotStoring: Sendable {
    func load() -> UsageSnapshot?
    func store(_ snapshot: UsageSnapshot?)
}

/// On-disk hydration cache for the last successful Gemini quota snapshot.
///
/// Gemini's rolling 5-hour and weekly pool limits come primarily from the local Antigravity
/// desktop language server. Persisting the last successful snapshot (mode 0600) lets cold
/// launches and periods while Antigravity is closed keep showing last-known rolling usage
/// instead of starting blank or dropping to model-only 100% bars.
struct FileGeminiSnapshotStore: GeminiSnapshotStoring, @unchecked Sendable {
    private static let currentVersion = 1

    private struct Payload: Codable {
        let version: Int
        let snapshot: UsageSnapshot
    }

    private let fileURL: URL
    private let fileManager: FileManager

    init(fileURL: URL = Self.defaultURL(), fileManager: FileManager = .default) {
        self.fileURL = fileURL
        self.fileManager = fileManager
    }

    func load() -> UsageSnapshot? {
        guard self.fileManager.fileExists(atPath: self.fileURL.path),
              let data = try? Data(contentsOf: self.fileURL)
        else {
            return nil
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let payload = try? decoder.decode(Payload.self, from: data),
              payload.version == Self.currentVersion
        else {
            return nil
        }
        return payload.snapshot
    }

    func store(_ snapshot: UsageSnapshot?) {
        guard let snapshot else {
            try? self.fileManager.removeItem(at: self.fileURL)
            return
        }
        let payload = Payload(version: Self.currentVersion, snapshot: snapshot)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(payload) else { return }

        let directory = self.fileURL.deletingLastPathComponent()
        do {
            if !self.fileManager.fileExists(atPath: directory.path) {
                try self.fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
            }
            try data.write(to: self.fileURL, options: [.atomic])
            #if os(macOS)
            try? self.fileManager.setAttributes([
                .posixPermissions: NSNumber(value: Int16(0o600)),
            ], ofItemAtPath: self.fileURL.path)
            #endif
        } catch {
            // Snapshot hydration is best-effort; never make menu refresh fail because disk cache failed.
        }
    }

    static func defaultURL() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser
        return base
            .appendingPathComponent(MidasIdentity.supportDirectoryName, isDirectory: true)
            .appendingPathComponent("gemini-snapshot.json", isDirectory: false)
    }
}
