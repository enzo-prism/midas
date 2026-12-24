import Foundation
import Testing
@testable import CodexBarCore

struct CodexSubagentUsageTests {
    private typealias Usage = (input: Int, cached: Int, output: Int)

    private static let day = "2026-11-03"
    private static let model = "gpt-6.1-sol"

    private static func meta(
        id: String,
        session: String,
        fork: String? = nil,
        ownHistoryStart: Int? = nil,
        ordinal: Int = 0) -> [String: Any]
    {
        var payload: [String: Any] = ["id": id, "session_id": session, "timestamp": "\(self.day)T12:00:00.000Z"]
        payload["forked_from_id"] = fork
        payload["subagent_history_start_ordinal"] = ownHistoryStart
        return [
            "type": "session_meta",
            "timestamp": "\(self.day)T12:00:00.000Z",
            "ordinal": ordinal,
            "payload": payload,
        ]
    }

    private static func tokens(_ second: Int, total: Usage, last: Usage?, ordinal: Int) -> [String: Any] {
        func usage(_ value: Usage) -> [String: Any] {
            [
                "input_tokens": value.input,
                "cached_input_tokens": value.cached,
                "output_tokens": value.output,
            ]
        }
        var info: [String: Any] = ["model": self.model, "total_token_usage": usage(total)]
        info["last_token_usage"] = last.map(usage)
        return [
            "type": "event_msg",
            "timestamp": String(format: "%@T12:00:%02d.000Z", self.day, second),
            "ordinal": ordinal,
            "payload": ["type": "token_count", "turn_id": "turn-\(second)", "info": info],
        ]
    }

    private static func parse(
        _ env: CostUsageTestEnvironment,
        _ lines: [[String: Any]]) throws -> CostUsageScanner.CodexParseResult
    {
        let url = env.root.appendingPathComponent("rollout-\(UUID().uuidString).jsonl")
        try env.jsonl(lines).write(to: url, atomically: true, encoding: .utf8)
        let noon = try env.makeLocalNoon(year: 2026, month: 11, day: 3)
        return CostUsageScanner.parseCodexFile(
            fileURL: url,
            range: .init(since: noon.addingTimeInterval(-86400), until: noon.addingTimeInterval(86400)),
            inheritedTotalsResolver: { _, _ in
                Issue.record("A subagent that marks its own history never needs the parent's totals")
                return .unresolved
            })
    }

    @Test
    func `subagent is identified by its own thread and keeps its parent for grouping`() throws {
        let env = try CostUsageTestEnvironment()
        defer { env.cleanup() }
        let parsed = try Self.parse(env, [
            Self.meta(id: "child", session: "parent"),
            Self.tokens(1, total: (100, 40, 10), last: (100, 40, 10), ordinal: 1),
        ])
        #expect(parsed.sessionId == "child")
        #expect(parsed.treeSessionId == "parent")
        #expect(parsed.rows.map(\.input) == [100])

        let root = try Self.parse(env, [
            Self.meta(id: "parent", session: "parent"),
            Self.tokens(1, total: (100, 40, 10), last: (100, 40, 10), ordinal: 1),
        ])
        #expect(root.sessionId == "parent")
        #expect(root.treeSessionId == nil)
    }

    @Test
    func `forked subagent whose counter starts at zero is not reduced by its parent`() throws {
        let env = try CostUsageTestEnvironment()
        defer { env.cleanup() }
        let parsed = try Self.parse(env, [
            Self.meta(id: "child", session: "parent", fork: "parent", ownHistoryStart: 5),
            Self.meta(id: "parent", session: "parent", fork: "grandparent", ordinal: 1),
            Self.tokens(1, total: (100, 40, 10), last: (100, 40, 10), ordinal: 5),
            Self.tokens(2, total: (250, 90, 30), last: (150, 50, 20), ordinal: 9),
        ])
        #expect(parsed.forkedFromId == nil)
        #expect(parsed.rows.map(\.input) == [100, 150])
        #expect(parsed.rows.map(\.cached) == [40, 50])
        #expect(parsed.rows.map(\.output) == [10, 20])
    }

    @Test
    func `history copied from the parent is not counted again`() throws {
        let env = try CostUsageTestEnvironment()
        defer { env.cleanup() }
        let parsed = try Self.parse(env, [
            Self.meta(id: "child", session: "parent", ownHistoryStart: 5),
            Self.tokens(1, total: (1000, 900, 50), last: (1000, 900, 50), ordinal: 2),
            Self.tokens(2, total: (3000, 2800, 90), last: (2000, 1900, 40), ordinal: 4),
            // The counter re-announces the inherited total before any new work.
            Self.tokens(3, total: (3000, 2800, 90), last: (2000, 1900, 40), ordinal: 5),
            Self.tokens(4, total: (3500, 3200, 100), last: (500, 400, 10), ordinal: 6),
            // A repeated event adds nothing.
            Self.tokens(5, total: (3500, 3200, 100), last: (500, 400, 10), ordinal: 7),
            Self.tokens(6, total: (3700, 3300, 120), last: (200, 100, 20), ordinal: 8),
        ])
        #expect(parsed.rows.map(\.input) == [500, 200])
        #expect(parsed.rows.map(\.cached) == [400, 100])
        #expect(parsed.rows.map(\.output) == [10, 20])
    }

    @Test
    func `own usage without a last value starts from the copied total`() throws {
        let env = try CostUsageTestEnvironment()
        defer { env.cleanup() }
        let parsed = try Self.parse(env, [
            Self.meta(id: "child", session: "parent", ownHistoryStart: 5),
            Self.tokens(1, total: (1000, 900, 50), last: nil, ordinal: 2),
            Self.tokens(2, total: (1200, 1000, 60), last: nil, ordinal: 6),
        ])
        #expect(parsed.rows.map(\.input) == [200])
        #expect(parsed.rows.map(\.cached) == [100])
        #expect(parsed.rows.map(\.output) == [10])
    }

    @Test
    func `counter that restarts below the copied history counts from zero`() throws {
        let env = try CostUsageTestEnvironment()
        defer { env.cleanup() }
        let parsed = try Self.parse(env, [
            Self.meta(id: "child", session: "parent", ownHistoryStart: 5),
            Self.tokens(1, total: (1000, 900, 50), last: (1000, 900, 50), ordinal: 2),
            Self.tokens(2, total: (300, 100, 20), last: (300, 100, 20), ordinal: 5),
            Self.tokens(3, total: (700, 300, 50), last: (400, 200, 30), ordinal: 6),
        ])
        #expect(parsed.rows.map(\.input) == [300, 400])
        #expect(parsed.rows.map(\.output) == [20, 30])
    }

    @Test
    func `counter that restarts above the copied history counts from zero`() throws {
        let env = try CostUsageTestEnvironment()
        defer { env.cleanup() }
        let restarted = try Self.parse(env, [
            Self.meta(id: "child", session: "parent", ownHistoryStart: 5),
            Self.tokens(1, total: (1000, 0, 100), last: (1000, 0, 100), ordinal: 2),
            Self.tokens(2, total: (1500, 0, 150), last: (1500, 0, 150), ordinal: 5),
            Self.tokens(3, total: (1700, 0, 160), last: (200, 0, 10), ordinal: 6),
        ])
        #expect(restarted.rows.map(\.input) == [1500, 200])
        #expect(restarted.rows.map(\.output) == [150, 10])

        // The same shape is a repeat when the total has not moved past the copied one.
        let repeated = try Self.parse(env, [
            Self.meta(id: "child", session: "parent", ownHistoryStart: 5),
            Self.tokens(1, total: (1000, 0, 100), last: (1000, 0, 100), ordinal: 2),
            Self.tokens(2, total: (1000, 0, 100), last: (1000, 0, 100), ordinal: 5),
            Self.tokens(3, total: (1200, 0, 110), last: (200, 0, 10), ordinal: 6),
        ])
        #expect(repeated.rows.map(\.input) == [200])
    }

    @Test
    func `daily report adds subagents, drops true copies and follows a growing rollout`() throws {
        let env = try CostUsageTestEnvironment()
        defer { env.cleanup() }
        let day = try env.makeLocalNoon(year: 2026, month: 11, day: 3)
        let childLines = [
            Self.meta(id: "child", session: "parent", ownHistoryStart: 5),
            Self.tokens(1, total: (1000, 0, 100), last: (1000, 0, 100), ordinal: 1),
            Self.tokens(2, total: (1300, 0, 120), last: (300, 0, 20), ordinal: 5),
        ]
        _ = try env.writeCodexSessionFile(
            day: day,
            filename: "rollout-a.jsonl",
            contents: env.jsonl([
                Self.meta(id: "parent", session: "parent"),
                Self.tokens(1, total: (1000, 0, 100), last: (1000, 0, 100), ordinal: 1),
            ]))
        let child = try env.writeCodexSessionFile(
            day: day, filename: "rollout-b.jsonl", contents: env.jsonl(childLines))
        _ = try env.writeCodexSessionFile(
            day: day, filename: "rollout-c.jsonl", contents: env.jsonl(childLines))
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
        #expect(scan(after: 0) == 1100 + 320)
        let cache = CostUsageCacheIO.load(provider: .codex, cacheRoot: env.cacheRoot)
        #expect(Set(cache.files.values.compactMap(\.sessionId)) == ["parent", "child"])
        #expect(cache.files.values.compactMap(\.codexTreeSessionId) == ["parent"])

        let grown = childLines + [Self.tokens(3, total: (1400, 0, 150), last: (100, 0, 30), ordinal: 6)]
        // Both copies grow so the result does not depend on which one was listed first.
        for name in ["rollout-b.jsonl", "rollout-c.jsonl"] {
            try env.jsonl(grown).write(
                to: child.deletingLastPathComponent().appendingPathComponent(name),
                atomically: true,
                encoding: .utf8)
        }
        #expect(scan(after: 120) == 1100 + 450)
    }
}
