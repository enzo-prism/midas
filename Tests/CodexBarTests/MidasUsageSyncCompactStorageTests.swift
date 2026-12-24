import Foundation
import Testing
@testable import CodexBarCore

struct MidasUsageSyncCompactStorageTests {
    private static let digest = "00ff" + String(repeating: "7a", count: 28) + "beef"

    private static func event(_ id: String, _ values: MidasUsageSyncValues) -> MidasUsageSyncEvent {
        MidasUsageSyncEvent(
            id: id,
            provider: .codex,
            day: "2026-11-03",
            observedAt: Date(timeIntervalSince1970: 1_793_750_400),
            values: values)
    }

    @Test
    func `row identity round trips every kind of text`() {
        let texts = [
            Self.digest,
            String(repeating: "0", count: 64),
            String(repeating: "f", count: 64),
            Self.digest.uppercased(),
            String(Self.digest.dropLast()),
            Self.digest + "0",
            String(repeating: "g", count: 64),
            "short",
            "",
            String(repeating: "é", count: 32),
        ]
        for text in texts {
            let id = MidasUsageRowID(text)
            #expect(id.text == text)
            #expect(id.bucket == String(text.prefix(2)))
            #expect(id.utf8Count == text.utf8.count)
        }
        #expect(texts.map { MidasUsageRowID($0).isDigest } == [true, true, true] + Array(repeating: false, count: 7))
        #expect(Set(texts.map(MidasUsageRowID.init)).count == texts.count)
    }

    @Test
    func `row identities sort exactly like their text`() {
        var generator = SystemRandomNumberGenerator()
        var texts = (0..<400).map { _ in
            (0..<64).map { _ in String(UInt8.random(in: 0...15, using: &generator), radix: 16) }.joined()
        }
        // Shared prefixes exercise every word, and other text mixes with digests.
        texts += (0..<64).map { position in
            String(repeating: "a", count: position) + "b" + String(repeating: "a", count: 63 - position)
        }
        texts += ["", "zz", "0", "legacy-row"]
        #expect(texts.map(MidasUsageRowID.init).sorted().map(\.text) == texts.sorted())
    }

    @Test
    func `values keep missing, zero and rejected numbers apart`() throws {
        let missing = MidasUsageSyncValues(tokens: nil, costUSD: nil)
        #expect(missing.tokens == nil)
        #expect(missing.costUSD == nil)
        #expect(missing.tokenMix == .init())
        #expect(missing.pricingRevision == nil)
        try missing.validate()

        let zero = MidasUsageSyncValues(
            tokens: 0,
            requests: 0,
            costUSD: 0,
            apiEquivalentCostUSD: 0,
            tokenMix: .init(inputTokens: 0),
            pricingRevision: 0)
        #expect(zero.tokens == 0)
        #expect(zero.costUSD == 0)
        #expect(zero.tokenMix.inputTokens == 0)
        #expect(zero.tokenMix.outputTokens == nil)
        #expect(zero != missing)
        try zero.validate()

        let rejected: [MidasUsageSyncValues] = [
            .init(tokens: Int.min, costUSD: nil),
            .init(tokens: Int.max, costUSD: nil),
            .init(tokens: -1, costUSD: nil),
            .init(tokens: nil, costUSD: .nan),
            .init(tokens: nil, costUSD: .infinity),
            .init(tokens: nil, costUSD: nil, apiEquivalentCostUSD: -1),
            .init(tokens: nil, costUSD: nil, pricingRevision: Int.min),
        ]
        for values in rejected {
            #expect(throws: MidasUsageSyncError.self) { try values.validate() }
        }
        // A negative count hidden in shared JSON still reaches validation.
        let json = #"{"tokenMix":{"inputTokens":-5},"provenance":"unknown","unpricedRequests":0,"estimatedRequests":0}"#
        let decoded = try JSONDecoder().decode(MidasUsageSyncValues.self, from: Data(json.utf8))
        #expect(throws: MidasUsageSyncError.self) { try decoded.validate() }
    }

    @Test
    func `shared JSON is unchanged by the compact layout`() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let full = Self.event(Self.digest, .init(
            tokens: 12,
            requests: 2,
            costUSD: 0.5,
            apiEquivalentCostUSD: 0.25,
            tokenMix: .init(
                inputTokens: 1, outputTokens: 2, cacheReadTokens: 3, cacheCreationTokens: 4, reasoningTokens: 5),
            provenance: .mixed,
            model: "gpt-6.1-sol",
            unpricedRequests: 1,
            estimatedRequests: 3,
            pricingRevision: 7))
        let head = #""day":"2026-11-03","id":"\#(Self.digest)","observedAt":815443200,"provider":"codex","values":"#
        let json = try #require(String(data: encoder.encode(full), encoding: .utf8))
        #expect(json == "{" + head
            + #"{"apiEquivalentCostUSD":0.25,"costUSD":0.5,"estimatedRequests":3,"model":"gpt-6.1-sol","#
            + #""pricingRevision":7,"provenance":"mixed","requests":2,"tokenMix":{"cacheCreationTokens":4,"#
            + #""cacheReadTokens":3,"inputTokens":1,"outputTokens":2,"reasoningTokens":5},"tokens":12,"#
            + #""unpricedRequests":1}}"#)
        #expect(try JSONDecoder().decode(MidasUsageSyncEvent.self, from: Data(json.utf8)) == full)

        let sparse = Self.event(Self.digest, .init(tokens: nil, costUSD: nil, provenance: .unknown))
        let sparseJSON = try #require(String(data: encoder.encode(sparse), encoding: .utf8))
        #expect(sparseJSON == "{" + head
            + #"{"estimatedRequests":0,"provenance":"unknown","tokenMix":{},"unpricedRequests":0}}"#)
        #expect(try JSONDecoder().decode(MidasUsageSyncEvent.self, from: Data(sparseJSON.utf8)) == sparse)
    }

    @Test
    func `a stored row stays small`() {
        // Every byte here is multiplied by several copies of a few hundred thousand rows.
        #expect(MemoryLayout<MidasUsageSyncEvent>.stride <= 184)
    }
}
