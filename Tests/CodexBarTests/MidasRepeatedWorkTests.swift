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
