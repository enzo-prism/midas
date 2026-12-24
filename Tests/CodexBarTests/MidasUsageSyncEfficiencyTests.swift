import Foundation
import Testing
@testable import CodexBarCore

/// The shortcuts that keep recurring sync cheap must give exactly what the full work would.
struct MidasUsageSyncEfficiencyTests {
    private let now = Date(timeIntervalSince1970: 1_792_065_600)
    private let workspace = UUID()
    private let device = UUID()

    @Test
    func `ordered merge selects the same records as reconciling by identity`() throws {
        var random = SeededGenerator(state: 7)
        for _ in 0..<40 {
            let previous = self.history(&random)
            let fresh = self.history(&random)
            let merged = try MidasUsageSyncLedger.retainingCanonicalHistory(previous: previous, fresh: fresh)
            // Reversed rows are out of order, which forces the identity path.
            let expected = try MidasUsageSyncLedger.retainingCanonicalHistory(
                previous: self.publication(previous.events.reversed(), previous.accountDays.reversed()),
                fresh: self.publication(fresh.events.reversed(), fresh.accountDays.reversed()))
            #expect(merged == expected)
        }
    }

    @Test
    func `ordered merge declines unordered or repeated rows`() {
        func merge(_ previous: [Int], _ fresh: [Int]) -> [Int]? {
            MidasUsageSyncOrderedMerge.merge(previous: previous, fresh: fresh, precedes: <, prefers: { _, _ in false })
        }
        #expect(merge([1, 3], [2, 3, 4]) == [1, 2, 3, 4])
        #expect(merge([], [1, 2]) == [1, 2])
        #expect(merge([2, 1], [3]) == nil)
        #expect(merge([1], [2, 2]) == nil)
    }

    @Test
    func `page fingerprint covers every stored field`() {
        let base = MidasUsageSyncValues(tokens: 10, costUSD: nil)
        let variants: [MidasUsageSyncValues] = [
            base,
            .init(tokens: nil, costUSD: nil),
            .init(tokens: 11, costUSD: nil),
            .init(tokens: 10, requests: 1, costUSD: nil),
            .init(tokens: 10, costUSD: 1),
            .init(tokens: 10, costUSD: nil, apiEquivalentCostUSD: 1),
            .init(tokens: 10, costUSD: nil, tokenMix: .init(inputTokens: 1)),
            .init(tokens: 10, costUSD: nil, tokenMix: .init(outputTokens: 1)),
            .init(tokens: 10, costUSD: nil, tokenMix: .init(cacheReadTokens: 1)),
            .init(tokens: 10, costUSD: nil, tokenMix: .init(cacheCreationTokens: 1)),
            .init(tokens: 10, costUSD: nil, tokenMix: .init(reasoningTokens: 1)),
            .init(tokens: 10, costUSD: nil, provenance: .vendorBilled),
            .init(tokens: 10, costUSD: nil, model: "gpt-5"),
            .init(tokens: 10, costUSD: nil, unpricedRequests: 1),
            .init(tokens: 10, costUSD: nil, estimatedRequests: 1),
            .init(tokens: 10, costUSD: nil, pricingRevision: 1),
        ]
        var events = variants.map { self.event(1, values: $0) }
        events.append(self.event(2, values: base))
        events.append(self.event(1, provider: .claude, values: base))
        events.append(self.event(1, day: "2026-01-01", values: base))
        events.append(self.event(1, observedAt: self.now.addingTimeInterval(1), values: base))
        let digests = Set(events.map {
            MidasUsagePageFingerprint.digest(format: "a", events: [$0], accountDays: [])
        })
        #expect(digests.count == events.count)
        #expect(MidasUsagePageFingerprint.digest(format: "a", events: [events[0]], accountDays: [])
            != MidasUsagePageFingerprint.digest(format: "b", events: [events[0]], accountDays: []))

        // A field added to these types must be added to the fingerprint, then counted here.
        #expect(Mirror(reflecting: events[0]).children.count == 5)
        #expect(Mirror(reflecting: self.account(1, values: base)).children.count == 5)
        #expect(Mirror(reflecting: base).children.count == 14)
        #expect(Mirror(reflecting: base.tokenMix).children.count == 6)
    }

    @Test
    func `a page changed on disk is read again instead of trusted`() throws {
        let root = FileManager.default.temporaryDirectory.resolvingSymlinksInPath()
            .appendingPathComponent("midas-efficiency-" + UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = try MidasUsageCanonicalStore(root: root)
        let first = self.publication([self.event(1, values: .init(tokens: 10, costUSD: nil))])
        let second = self.publication([self.event(2, values: .init(tokens: 20, costUSD: nil))])
        _ = try store.retain(previous: nil, fresh: first, now: self.now)
        #expect(try store.retain(previous: nil, fresh: second, now: self.now).events.count == 2)

        let pages = root.appendingPathComponent("pages", isDirectory: true)
        let names = try FileManager.default.contentsOfDirectory(atPath: pages.path)
        for name in names {
            let url = pages.appendingPathComponent(name)
            let size = try Data(contentsOf: url).count
            let handle = try FileHandle(forWritingTo: url)
            try handle.write(contentsOf: Data(repeating: 0x20, count: size))
            try handle.close()
        }
        #expect(!names.isEmpty)
        #expect(throws: (any Error).self) { try store.retain(previous: nil, fresh: first, now: self.now) }
    }

    @Test
    func `decoded history keeps one checkpoint per device within its limit`() {
        let cache = DecodedPublications(maximumRecords: 3)
        let one = self.publication([self.event(1, values: .init(tokens: 1, costUSD: nil))])
        let two = self.publication([1, 2].map { self.event($0, values: .init(tokens: 1, costUSD: nil)) })
        cache.put(one, scope: "a", key: "1")
        cache.put(one, scope: "a", key: "2")
        #expect(cache.get(scope: "a", key: "1") == nil)
        #expect(cache.get(scope: "a", key: "2") == one)
        cache.put(one, scope: "b", key: "1")
        _ = cache.get(scope: "a", key: "2")
        cache.put(two, scope: "c", key: "1")
        // "b" was used least recently.
        #expect(cache.get(scope: "b", key: "1") == nil)
        #expect(cache.get(scope: "a", key: "2") == one)
        #expect(cache.get(scope: "c", key: "1") == two)
        cache.removeAll()
        #expect(cache.get(scope: "c", key: "1") == nil)
    }

    private struct SeededGenerator: RandomNumberGenerator {
        var state: UInt64

        mutating func next() -> UInt64 {
            self.state = self.state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return self.state ^ (self.state >> 31)
        }
    }

    private func history(_ random: inout SeededGenerator) -> MidasUsageSyncPublication {
        var events: [MidasUsageSyncEvent] = []
        var accounts: [MidasUsageSyncAccountDay] = []
        for provider in [UsageProvider.claude, .codex] {
            for id in 0..<12 where Bool.random(using: &random) {
                let values = MidasUsageSyncValues(
                    tokens: Int.random(in: 1...3, using: &random),
                    costUSD: Bool.random(using: &random) ? 1 : nil)
                let observedAt = self.now.addingTimeInterval(-Double(Int.random(in: 0...2, using: &random)))
                events.append(self.event(id, provider: provider, observedAt: observedAt, values: values))
                // Account days exist only for Cursor; offset the ids so they stay unique and ordered.
                let scope = provider == .claude ? id : id + 12
                accounts.append(self.account(scope, observedAt: observedAt, values: values))
            }
        }
        return self.publication(events, accounts)
    }

    private func publication(
        _ events: [MidasUsageSyncEvent],
        _ accountDays: [MidasUsageSyncAccountDay] = []) -> MidasUsageSyncPublication
    {
        MidasUsageSyncPublication(
            workspaceID: self.workspace,
            deviceID: self.device,
            deviceName: "Synthetic Mac",
            publishedAt: self.now,
            events: events,
            accountDays: accountDays)
    }

    private func event(
        _ id: Int,
        provider: UsageProvider = .codex,
        day: String? = nil,
        observedAt: Date? = nil,
        values: MidasUsageSyncValues) -> MidasUsageSyncEvent
    {
        MidasUsageSyncEvent(
            id: String(format: "%064d", id),
            provider: provider,
            day: day ?? MidasUsageSyncPublication.day(self.now),
            observedAt: observedAt ?? self.now,
            values: values)
    }

    private func account(
        _ id: Int,
        observedAt: Date? = nil,
        values: MidasUsageSyncValues) -> MidasUsageSyncAccountDay
    {
        MidasUsageSyncAccountDay(
            accountScope: String(format: "%064d", id),
            provider: .cursor,
            day: MidasUsageSyncPublication.day(self.now),
            observedAt: observedAt ?? self.now,
            values: values)
    }
}
