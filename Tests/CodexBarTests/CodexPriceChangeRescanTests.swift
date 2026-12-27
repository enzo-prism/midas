import Foundation
import Testing
@testable import CodexBarCore

/// Repricing rereads every Codex session, including compressed archives, so it must happen only when a
/// price behind the cached costs moves.
struct CodexPriceChangeRescanTests {
    private static let usedPrice = Price(input: 1, output: 2)

    @Test
    func `prices of models codex never used do not reread sessions`() throws {
        let fixture = try Fixture()
        defer { fixture.env.cleanup() }
        try fixture.savePrices(openAI: ["used-model": Self.usedPrice, "other-model": Price(input: 3, output: 4)])
        #expect(try fixture.scan().totalTokens == 110)

        // A reread would see these tokens; the size and date still match the cached file.
        try fixture.rewriteSessionKeepingMetadata(inputTokens: 900)
        try fixture.savePrices(
            openAI: [
                "used-model": Self.usedPrice,
                "other-model": Price(input: 30, output: 40),
                "new-model": Price(input: 5, output: 6),
            ],
            reseller: ["used-model": Price(input: 7, output: 8)])
        #expect(try fixture.scan().totalTokens == 110)

        try fixture.savePrices(openAI: ["used-model": Price(input: 10, output: 20)])
        let repriced = try fixture.scan()
        #expect(repriced.totalTokens == 910)
        #expect(abs((repriced.costUSD ?? 0) - (900 * 10 + 10 * 20) / 1_000_000) < 1e-12)
    }

    @Test
    func `a model that gains a price is repriced`() throws {
        let fixture = try Fixture()
        defer { fixture.env.cleanup() }
        try fixture.savePrices(openAI: ["other-model": Self.usedPrice])
        #expect(try fixture.scan().costUSD == nil)

        try fixture.savePrices(openAI: ["other-model": Self.usedPrice, "used-model": Self.usedPrice])
        #expect(try abs((fixture.scan().costUSD ?? 0) - (100 * 1 + 10 * 2) / 1_000_000) < 1e-12)
    }

    @Test
    func `a cache without recorded prices rereads only if its whole list changed`() throws {
        let fixture = try Fixture()
        defer { fixture.env.cleanup() }
        try fixture.savePrices(openAI: ["used-model": Self.usedPrice])
        #expect(try fixture.scan().totalTokens == 110)
        try fixture.rewriteSessionKeepingMetadata(inputTokens: 900)

        try fixture.forgetRecordedPrices()
        #expect(try fixture.scan().totalTokens == 110)
        let upgraded = CostUsageCacheIO.load(provider: .codex, cacheRoot: fixture.env.cacheRoot)
        #expect(upgraded.codexModelPriceKeys?.keys.sorted() == ["used-model"])

        try fixture.forgetRecordedPrices()
        try fixture.savePrices(openAI: ["used-model": Self.usedPrice, "new-model": Self.usedPrice])
        #expect(try fixture.scan().totalTokens == 910)
    }

    @Test
    func `price key follows every rate a cost can use`() throws {
        let base = try CostUsagePricing.codexPriceKey(model: "used-model", modelsDevCatalog: Self.catalog("{}"))
        let longContext = try CostUsagePricing.codexPriceKey(
            model: "used-model",
            modelsDevCatalog: Self.catalog(#"{"context_over_200k": {"input": 2, "output": 4}}"#))
        let cacheRead = try CostUsagePricing.codexPriceKey(
            model: "used-model",
            modelsDevCatalog: Self.catalog(#"{"cache_read": 0.5}"#))
        #expect(Set([base, longContext, cacheRead]).count == 3)
        #expect(CostUsagePricing.codexPriceKey(model: "gpt-5.4", modelsDevCatalog: nil)
            != CostUsagePricing.codexPriceKey(model: "gpt-5.5", modelsDevCatalog: nil))
    }

    private static func catalog(_ extraCost: String) throws -> ModelsDevCatalog {
        let extra = try #require(JSONSerialization.jsonObject(with: Data(extraCost.utf8)) as? [String: Any])
        let cost = extra.merging(["input": 1.0, "output": 2.0]) { current, _ in current }
        return try Fixture.decode(["openai": ["used-model": cost]])
    }

    struct Price {
        let input: Double
        let output: Double
    }

    struct Fixture {
        let env: CostUsageTestEnvironment
        let day: Date
        let sessionURL: URL

        init() throws {
            self.env = try CostUsageTestEnvironment()
            self.day = try self.env.makeLocalNoon(year: 2026, month: 5, day: 10)
            self.sessionURL = try self.env.writeCodexSessionFile(
                day: self.day,
                filename: "session.jsonl",
                contents: Self.session(env: self.env, day: self.day, inputTokens: 100))
            try FileManager.default.setAttributes(
                [.modificationDate: self.day],
                ofItemAtPath: self.sessionURL.path)
        }

        func scan() throws -> CostUsageDailyReport.Entry {
            var options = CostUsageScanner.Options(
                codexSessionsRoot: self.env.codexSessionsRoot,
                claudeProjectsRoots: nil,
                cacheRoot: self.env.cacheRoot,
                codexTraceDatabaseURL: self.env.root.appendingPathComponent("missing-traces.sqlite"))
            options.refreshMinIntervalSeconds = 0
            let report = CostUsageScanner.loadDailyReport(
                provider: .codex,
                since: self.day,
                until: self.day,
                now: self.day,
                options: options)
            return try #require(report.data.first)
        }

        func rewriteSessionKeepingMetadata(inputTokens: Int) throws {
            let contents = try Data(Self.session(env: self.env, day: self.day, inputTokens: inputTokens).utf8)
            let size = try FileManager.default.attributesOfItem(atPath: self.sessionURL.path)[.size] as? Int
            #expect(size == contents.count)
            try contents.write(to: self.sessionURL)
            try FileManager.default.setAttributes(
                [.modificationDate: self.day],
                ofItemAtPath: self.sessionURL.path)
        }

        func forgetRecordedPrices() throws {
            var cache = CostUsageCacheIO.load(provider: .codex, cacheRoot: self.env.cacheRoot)
            #expect(cache.codexModelPriceKeys != nil)
            cache.codexModelPriceKeys = nil
            #expect(CostUsageCacheIO.save(provider: .codex, cache: cache, cacheRoot: self.env.cacheRoot).didSave)
        }

        func savePrices(openAI: [String: Price], reseller: [String: Price] = [:]) throws {
            func costs(_ prices: [String: Price]) -> [String: [String: Any]] {
                prices.mapValues { ["input": $0.input, "output": $0.output] }
            }
            let catalog = try Self.decode(["openai": costs(openAI), "reseller": costs(reseller)])
            ModelsDevCache.save(catalog: catalog, fetchedAt: self.day, cacheRoot: self.env.cacheRoot)
        }

        static func decode(_ providers: [String: [String: [String: Any]]]) throws -> ModelsDevCatalog {
            var json: [String: Any] = [:]
            for (provider, models) in providers {
                var entries: [String: Any] = [:]
                for (model, cost) in models {
                    entries[model] = ["id": model, "cost": cost] as [String: Any]
                }
                json[provider] = ["id": provider, "models": entries] as [String: Any]
            }
            return try JSONDecoder().decode(
                ModelsDevCatalog.self,
                from: JSONSerialization.data(withJSONObject: json))
        }

        private static func session(env: CostUsageTestEnvironment, day: Date, inputTokens: Int) throws -> String {
            // Midas rereads a session without an identifier on every scan, whatever its prices.
            let sessionMeta: [String: Any] = [
                "type": "session_meta",
                "timestamp": env.isoString(for: day),
                "payload": ["session_id": "price-change-session"],
            ]
            let usage = ["input_tokens": inputTokens, "cached_input_tokens": 0, "output_tokens": 10]
            let info: [String: Any] = ["last_token_usage": usage, "model": "used-model"]
            let turnContext: [String: Any] = [
                "type": "turn_context",
                "timestamp": env.isoString(for: day),
                "payload": ["model": "used-model"],
            ]
            let tokenCount: [String: Any] = [
                "type": "event_msg",
                "timestamp": env.isoString(for: day.addingTimeInterval(1)),
                "payload": ["type": "token_count", "info": info] as [String: Any],
            ]
            return try env.jsonl([sessionMeta, turnContext, tokenCount])
        }
    }
}
