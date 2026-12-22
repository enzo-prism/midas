import Foundation
import Testing
@testable import CodexBarCore

struct CodexRolloutArchiveTests {
    /// zstd of five rollout lines: session meta, turn context (gpt-6.1-sol), a Fast tier setting, and
    /// two cumulative token counts (1200/200/80, then 2000/500/140) on 2026-11-03.
    private static let archiveBase64 = """
    KLUv/WDpAa0HAKLOKx9QaasDQFKIVvDttWMk/uTz6UVUtWrFxlYejzmqqhX2hRhjzIAjkAjFHOjFKaaIYx03MtFJ515eW0UWLypZ7do\
    ZtG2LHrgTr+iFbuF7OtRtpccmoPINppu8txQjbbuVFVsKEQgrqpsmNHFsjuFg+iFPT5Q5pRG0mztUg0sXYvwxpjnh6Wy/SGfLJYr1br\
    wgMw2ZEhEApDnHHFCipz9lNauyfeOrVVHNLbPy0/Up+osaACARYEGAiRFoTneTvWdr+ZQLoMZp9c+UzAep2sBXKxgI74PZORUjqxs2e\
    gSwkHXqX6CgnScZjiA4dAwNaULm0XJ7
    """

    private static func makeDirectory() throws -> URL {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("midas-archive-tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        return root
    }

    private static func writeArchive(in directory: URL, name: String = "rollout-2026-11-03.jsonl.zst") throws -> URL {
        let data = try #require(Data(base64Encoded: Self.archiveBase64))
        let url = directory.appendingPathComponent(name)
        try data.write(to: url)
        return url
    }

    @Test
    func `compressed rollout parses to the same usage as its plain form`() throws {
        let directory = try Self.makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let archive = try Self.writeArchive(in: directory)
        let range = CostUsageScanner.CostUsageDayRange(
            since: Date(timeIntervalSince1970: 1_794_000_000 - 30 * 86400),
            until: Date(timeIntervalSince1970: 1_794_000_000 + 30 * 86400))

        let parsed = CostUsageScanner.parseCodexFile(fileURL: archive, range: range)

        #expect(parsed.sessionId == "zst-session-1")
        #expect(parsed.rows.map(\.input) == [1200, 800])
        #expect(parsed.rows.map(\.cached) == [200, 300])
        #expect(parsed.rows.map(\.output) == [80, 60])
        #expect(parsed.rows.map(\.model) == ["gpt-6.1-sol", "gpt-6.1-sol"])
        // The tier recorded inside the archive still applies.
        #expect(parsed.rows.map(\.fast) == [true, true])
    }

    @Test
    func `decompression leaves no plain copy behind and can stop at a prefix`() throws {
        let directory = try Self.makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let archive = try Self.writeArchive(in: directory)

        var temporaryPath: String?
        let text = try CodexRolloutArchive.withPlainFile(archive) { plain -> String in
            temporaryPath = plain.path
            return try String(contentsOf: plain, encoding: .utf8)
        }
        #expect(text.utf8.count == 745)
        #expect(text.hasPrefix(#"{"type":"session_meta""#))
        #expect(try !FileManager.default.fileExists(atPath: #require(temporaryPath)))

        let prefix = try CodexRolloutArchive.withPlainFile(archive, maxOutputBytes: 40) {
            try Data(contentsOf: $0)
        }
        #expect(prefix.count == 40)
    }

    @Test
    func `corrupt or truncated archives are rejected instead of half read`() throws {
        let directory = try Self.makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let data = try #require(Data(base64Encoded: Self.archiveBase64))

        let truncated = directory.appendingPathComponent("truncated.jsonl.zst")
        try data.prefix(120).write(to: truncated)
        #expect(throws: CodexRolloutArchive.ArchiveError.corrupt) {
            try CodexRolloutArchive.withPlainFile(truncated) { _ in () }
        }

        let garbage = directory.appendingPathComponent("garbage.jsonl.zst")
        try Data("not zstd at all".utf8).write(to: garbage)
        #expect(throws: CodexRolloutArchive.ArchiveError.corrupt) {
            try CodexRolloutArchive.withPlainFile(garbage) { _ in () }
        }
        // The scanner reports no usage for an unreadable archive rather than failing the scan.
        let range = CostUsageScanner.CostUsageDayRange(since: Date(), until: Date())
        #expect(CostUsageScanner.parseCodexFile(fileURL: garbage, range: range).rows.isEmpty)
    }

    @Test
    func `an archive repeating a counted session is inflated once, not on every scan`() throws {
        let env = try CostUsageTestEnvironment()
        defer { env.cleanup() }
        let day = try env.makeLocalNoon(year: 2026, month: 11, day: 3)
        let folder = env.codexSessionsRoot.appendingPathComponent("2026/11/03", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let counted = try Self.writeArchive(in: folder, name: "rollout-2026-11-03-a.jsonl.zst")
        let repeated = try Self.writeArchive(in: folder, name: "rollout-2026-11-03-b.jsonl.zst")
        var options = CostUsageScanner.Options(
            codexSessionsRoot: env.codexSessionsRoot,
            cacheRoot: env.cacheRoot,
            codexTraceDatabaseURL: env.root.appendingPathComponent("missing.sqlite"))
        options.refreshMinIntervalSeconds = 0
        func scan(after seconds: TimeInterval) -> Int? {
            CostUsageScanner.loadDailyReport(
                provider: .codex,
                since: day.addingTimeInterval(-86400),
                until: day.addingTimeInterval(86400),
                now: day.addingTimeInterval(seconds),
                options: options).summary?.totalTokens
        }

        #expect(scan(after: 0) == 2140)
        let first = CostUsageCacheIO.load(provider: .codex, cacheRoot: env.cacheRoot)
        #expect(first.files.count == 1)
        #expect(first.codexDuplicateArchives?.values.map(\.sessionId) == ["zst-session-1"])

        // An unchanged corpus leaves the saved cache alone, which reparsing the repeat never did.
        let cacheURL = CostUsageCacheIO.cacheFileURL(provider: .codex, cacheRoot: env.cacheRoot)
        let saved = try Data(contentsOf: cacheURL)
        #expect(scan(after: 120) == 2140)
        #expect(try Data(contentsOf: cacheURL) == saved)

        // Once the counted copy is gone, the other one supplies the same usage.
        try FileManager.default.removeItem(at: counted)
        #expect(scan(after: 240) == 2140)
        #expect(FileManager.default.fileExists(atPath: repeated.path))
    }

    @Test
    func `a rollout present in both forms is listed once, as the plain file`() throws {
        let directory = try Self.makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let both = try Self.writeArchive(in: directory, name: "both.jsonl.zst")
        let plain = CodexRolloutArchive.plainSibling(of: both)
        try Data("{}\n".utf8).write(to: plain)
        let onlyArchive = try Self.writeArchive(in: directory, name: "only.jsonl.zst")

        #expect(plain.lastPathComponent == "both.jsonl")
        #expect(CodexRolloutArchive.preferringPlainFiles([both, plain, onlyArchive]) == [plain, onlyArchive])
        // The plain file wins even when only the archive was listed.
        #expect(CodexRolloutArchive.preferringPlainFiles([both, onlyArchive]) == [onlyArchive])
        #expect(CodexRolloutArchive.isRollout(plain))
        #expect(CodexRolloutArchive.isRollout(onlyArchive))
        #expect(!CodexRolloutArchive.isRollout(directory.appendingPathComponent("notes.zst")))
    }
}
