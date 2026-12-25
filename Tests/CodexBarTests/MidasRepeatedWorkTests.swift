import Foundation
import Testing
@testable import CodexBar
@testable import CodexBarCore

struct MidasRepeatedWorkTests {
    private static func formatterDate(_ text: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: text) { return date }
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: text)
    }

    @Test
    func `timestamps match the system formatter exactly`() {
        var samples = [
            "2026-12-24T12:35:07Z", "2026-12-24T12:35:07.001Z", "2026-12-24T12:35:07.999Z",
            "2024-02-29T23:59:59.500Z", "2025-02-29T00:00:00Z", "2000-02-29T00:00:00Z", "1900-02-29T00:00:00Z",
            "1969-12-31T23:59:59.250Z", "1970-01-01T00:00:00Z", "2026-03-08T02:30:00-08:00",
            "2026-12-24T12:35:07+05:30", "2026-12-24T12:35:07.123-11:45", "2026-12-24T12:35:07+0530",
            "2026-12-24T12:35:07.1Z", "2026-12-24T12:35:07.123456Z", "2026-12-24T12:35:60Z",
            "2026-12-24T24:00:00Z", "2026-12-24t12:35:07z", "2026-12-24 12:35:07Z", "2026-12-24T12:35:07",
            "2026-13-01T00:00:00Z", "2026-00-10T00:00:00Z", "2026-04-31T00:00:00Z", "2026-12-24", "", "garbage",
            "2026-12-24T12:35:07.12éZ",
        ]
        for step in 0..<2000 {
            let date = Date(timeIntervalSince1970: Double(step) * 1_734_567.891 - 200_000_000)
            samples.append(date.formatted(.iso8601.time(includingFractionalSeconds: step.isMultiple(of: 2))))
        }
        for sample in samples {
            #expect(MidasTimestamp.date(fromISO8601: sample) == Self.formatterDate(sample), "\(sample)")
        }
        #expect(MidasTimestamp.plainDate("2026-12-24T12:35:07.123Z") != nil)
        #expect(MidasTimestamp.plainDate("2026-12-24T12:35:07+05:30") != nil)
    }

    @Test
    func `calendar days must exist`() {
        #expect(MidasTimestamp.isCalendarDay("2024-02-29"))
        for text in ["2025-02-29", "2026-1-01", "2026-04-31", "2026-12-24T", "2026/12/24", ""] {
            #expect(!MidasTimestamp.isCalendarDay(text), "\(text)")
        }
    }

    @Test
    func `process list filter keeps every command the matcher accepts`() {
        let commands = [
            "/Applications/Antigravity.app/Contents/Resources/bin/language_server_macos --csrf_token a",
            "/opt/language-server --app_data_dir antigravity-ide", "/usr/local/bin/AGY", "agy --serve",
            "/home/me/antigravity_cli/run", "/usr/bin/antigravity-cli serve",
        ]
        for command in commands {
            #expect(AntigravityStatusProbe.isAntigravityLanguageServerCommandLine(command), "\(command)")
            #expect(AntigravityStatusProbe.mayBeAntigravity(Substring(command).utf8), "\(command)")
        }
        #expect(!AntigravityStatusProbe.mayBeAntigravity(Substring("/usr/bin/swift-frontend -c gravity.swift").utf8))
    }

    @Test
    func `muse logs are parsed again only after they change`() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("muse-\(UUID().uuidString).jsonl")
        defer { try? FileManager.default.removeItem(at: url) }
        try Data("one\n".utf8).write(to: url)
        let cache = MuseSessionLogCache()
        var parses = 0
        func read(timed: Bool = true) -> Int {
            cache.responses(for: url) {
                parses += 1
                return [MetaCompletedResponse(
                    at: Date(timeIntervalSince1970: 1),
                    model: "fictional-muse",
                    usage: MetaTokenUsage(),
                    sourceIDComponents: ["id"],
                    hasRecordedTimestamp: timed)]
            }.count
        }
        #expect(read() == 1)
        #expect(read() == 1)
        #expect(parses == 1)

        let handle = try FileHandle(forWritingTo: url)
        try handle.seekToEnd()
        try handle.write(contentsOf: Data("two\n".utf8))
        try handle.close()
        _ = read()
        #expect(parses == 2)

        cache.removeAll()
        _ = read(timed: false)
        _ = read(timed: false)
        #expect(parses == 4)
    }

    @Test
    func `gemini transcripts are parsed again only after they change`() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("brain-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let logs = root.appendingPathComponent("conversation-1/.system_generated/logs", isDirectory: true)
        try FileManager.default.createDirectory(at: logs, withIntermediateDirectories: true)
        let url = logs.appendingPathComponent("transcript.jsonl")
        func line(_ step: Int, type: String = "PLANNER_RESPONSE") -> String {
            #"{"step_index":\#(step),"type":"\#(type)","created_at":"2026-11-19T19:01:00Z","#
                + #""model":"gemini-2.5-flash","input_tokens":100,"cache_read_tokens":20,"output_tokens":3}"#
        }
        // The last line has no newline yet, as when the agent is still writing.
        let contents = [line(0, type: "USER_INPUT"), "PLANNER_RESPONSE not json", "", line(1), line(2)]
            .joined(separator: "\n")
        try Data(contents.utf8).write(to: url)
        let modified = Date(timeIntervalSince1970: 1_795_000_000)
        try FileManager.default.setAttributes([.modificationDate: modified], ofItemAtPath: url.path)

        let cache = ParsedLogCache<GeminiTranscriptSyncRecord>()
        func read() throws -> [GeminiTranscriptSyncRecord] {
            try GeminiTranscriptLogScanner.syncRecords(from: url, cache: cache)
        }
        let first = try read()
        #expect(first.map(\.stepIndex) == [1, 2])
        #expect(first.map(\.conversationID) == ["conversation-1", "conversation-1"])
        #expect(first.map(\.step.totalTokens) == [123, 123])

        // Same file, size and time but other bytes: only reading it again would notice.
        let handle = try FileHandle(forWritingTo: url)
        try handle.write(contentsOf: Data(repeating: 0x20, count: contents.utf8.count))
        try handle.close()
        try FileManager.default.setAttributes([.modificationDate: modified], ofItemAtPath: url.path)
        #expect(try read() == first)

        try Data((contents + "\n" + line(3)).utf8).write(to: url)
        #expect(try read().map(\.stepIndex) == [1, 2, 3])
        try FileManager.default.removeItem(at: url)
        #expect(try read().isEmpty)
    }

    @Test
    func `a cancelled gemini read is not remembered`() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("gemini-\(UUID().uuidString).jsonl")
        defer { try? FileManager.default.removeItem(at: url) }
        let line = #"{"step_index":1,"type":"PLANNER_RESPONSE","created_at":"2026-11-19T19:01:00Z","#
            + #""model":"gemini-2.5-flash","input_tokens":1,"cache_read_tokens":0,"output_tokens":1}"#
        try Data(line.utf8).write(to: url)
        let cache = ParsedLogCache<GeminiTranscriptSyncRecord>()
        #expect(throws: CancellationError.self) {
            try GeminiTranscriptLogScanner.syncRecords(from: url, cache: cache) { throw CancellationError() }
        }
        #expect(try GeminiTranscriptLogScanner.syncRecords(from: url, cache: cache).count == 1)
    }

    @Test
    func `parsed logs stay within their limit`() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("logs-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let cache = ParsedLogCache<Int>(maximumRows: 4)
        var parses = 0
        func read(_ name: String, rows: Int) throws -> Int {
            let url = folder.appendingPathComponent(name)
            if !FileManager.default.fileExists(atPath: url.path) { try Data(name.utf8).write(to: url) }
            return cache.rows(
                for: url,
                parse: {
                    parses += 1
                    return Array(repeating: 0, count: rows)
                },
                keep: { $0 }).count
        }
        #expect(try read("a", rows: 2) == 2)
        #expect(try read("a", rows: 2) == 2)
        #expect(parses == 1)
        // "b" does not fit beside "a", and "c" does not fit at all.
        _ = try read("b", rows: 2)
        _ = try read("a", rows: 2)
        #expect(parses == 3)
        #expect(try read("c", rows: 9) == 9)
        #expect(try read("c", rows: 9) == 9)
        #expect(parses == 5)
    }

    @Test
    func `plan history rewrites only the provider that changed`() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("plan-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = PlanUtilizationHistoryStore(directoryURL: directory)
        func buckets(_ percent: Double) -> PlanUtilizationHistoryBuckets {
            PlanUtilizationHistoryBuckets(unscoped: [PlanUtilizationSeriesHistory(
                name: .weekly, windowMinutes: 10080, entries: [PlanUtilizationHistoryEntry(
                    capturedAt: Date(timeIntervalSince1970: 1000), usedPercent: percent, resetsAt: nil)])])
        }
        func inode(_ provider: UsageProvider) throws -> Int? {
            let path = directory.appendingPathComponent("\(provider.rawValue).json").path
            return try FileManager.default.attributesOfItem(atPath: path)[.systemFileNumber] as? Int
        }
        store.save([.claude: buckets(10), .codex: buckets(20)])
        let claude = try inode(.claude)
        let codex = try inode(.codex)
        store.save([.claude: buckets(10), .codex: buckets(30)])
        #expect(try inode(.claude) == claude)
        #expect(try inode(.codex) != codex)

        try FileManager.default.removeItem(at: directory.appendingPathComponent("claude.json"))
        store.save([.claude: buckets(10), .codex: buckets(30)])
        #expect(store.load()[.claude] == buckets(10))
        store.save([.codex: buckets(30)])
        #expect(store.load()[.claude] == nil)
        #expect(store.load()[.codex] == buckets(30))
    }
}
