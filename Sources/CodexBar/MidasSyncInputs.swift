import CodexBarCore
import Foundation

/// A short-lived local change hint. Always reconcile on manual sync, workspace changes,
/// uncertain filesystem reads and periodic audits (including catalog or trace-only changes).
struct MidasSyncInputs: Sendable, Equatable {
    let signature: Int
    let cursor: [MidasUsageSyncAccountDay]
    let day: String

    static func inventory(roots: [URL]) -> Int? {
        var fingerprint = Hasher()
        for root in roots {
            if Task.isCancelled { return nil }
            fingerprint.combine(root.path)
            if !FileManager.default.fileExists(atPath: root.path) { continue }
            let keys: [URLResourceKey] = [.fileSizeKey, .contentModificationDateKey, .isRegularFileKey]
            var failed = false
            guard let iterator = FileManager.default.enumerator(
                at: root,
                includingPropertiesForKeys: keys,
                errorHandler: { _, _ in failed = true; return false })
            else { return nil }
            var count = 0
            var combined = 0
            for case let file as URL in iterator {
                if Task.isCancelled { return nil }
                guard file.pathExtension == "jsonl" || file.pathExtension == "zst" else { continue }
                guard let values = try? file.resourceValues(forKeys: Set(keys)), values.isRegularFile == true,
                      let date = values.contentModificationDate, let size = values.fileSize else { return nil }
                var entry = Hasher()
                entry.combine(file.path)
                entry.combine(date)
                entry.combine(size)
                count += 1
                combined ^= entry.finalize()
            }
            if failed { return nil }
            fingerprint.combine(count)
            fingerprint.combine(combined)
        }
        return fingerprint.finalize()
    }

    static func roots(extra: [URL]) -> [URL] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let env = ProcessInfo.processInfo.environment
        let codex = env["CODEX_HOME"]?.trimmingCharacters(in: .whitespacesAndNewlines)
        let base = codex.flatMap { $0.isEmpty ? nil : URL(fileURLWithPath: $0) } ??
            home.appendingPathComponent(".codex")
        let sessions = [base.appendingPathComponent("sessions")] + extra
        let archives = sessions.map { $0.deletingLastPathComponent().appendingPathComponent("archived_sessions") }
        var claude = [".config/claude/projects", ".claude/projects"].map { home.appendingPathComponent($0) }
        if let config = env["CLAUDE_CONFIG_DIR"], !config.isEmpty {
            claude = config.split(separator: ",").compactMap {
                let raw = $0.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !raw.isEmpty else { return nil }
                let root = URL(fileURLWithPath: raw)
                return root.lastPathComponent == "projects" ? root : root.appendingPathComponent("projects")
            }
        }
        return sessions + archives + claude + GeminiTranscriptLogScanner.defaultBrainRoots()
            + [MuseSessionLogScanner.defaultSessionsRoot()]
    }
}
