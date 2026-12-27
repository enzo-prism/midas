import Foundation

enum CostUsageCacheIO {
    /// Earlier parser hashes whose Codex rows are still valid. Claude-only edits to shared
    /// cost-usage files move the hash without changing Codex parsing or pricing.
    /// Caches from before 0.62.0 stay out: they never counted subagent rollouts.
    private static let compatibleCodexProducerKeys: Set<String> = [
        "codex:cu:pc33cff3cfec0338c", // 0.62.0 and 0.62.1
    ]

    private static func artifactVersion(for provider: UsageProvider) -> Int {
        switch provider {
        case .codex:
            8
        case .claude, .vertexai:
            // v6: retained-window union scanning; a clean scan may keep persisted day
            // aggregates, so rebuild the cache once under the new bookkeeping.
            6
        default:
            1
        }
    }

    private static func defaultCacheRoot() -> URL {
        let root = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first!
        return root.appendingPathComponent(MidasIdentity.supportDirectoryName, isDirectory: true)
    }

    static func cacheFileURL(provider: UsageProvider, cacheRoot: URL? = nil) -> URL {
        let root = cacheRoot ?? self.defaultCacheRoot()
        return root
            .appendingPathComponent("cost-usage", isDirectory: true)
            .appendingPathComponent(self.cacheFileName(provider: provider), isDirectory: false)
    }

    static func cacheFileName(provider: UsageProvider) -> String {
        "\(provider.rawValue)-v\(self.artifactVersion(for: provider)).json"
    }

    static func load(
        provider: UsageProvider,
        cacheRoot: URL? = nil,
        producerKey: String? = nil) -> CostUsageCache
    {
        let url = self.cacheFileURL(provider: provider, cacheRoot: cacheRoot)
        let expectedProducerKey = producerKey ?? self.currentProducerKey(provider: provider)
        let compatibleProducerKeys = producerKey == nil && provider == .codex
            ? self.compatibleCodexProducerKeys
            : []
        if let decoded = self.loadCache(
            at: url,
            expectedProducerKey: expectedProducerKey,
            compatibleProducerKeys: compatibleProducerKeys)
        {
            return decoded
        }
        return CostUsageCache()
    }

    private static func loadCache(
        at url: URL,
        expectedProducerKey: String?,
        compatibleProducerKeys: Set<String>) -> CostUsageCache?
    {
        // The Claude cache can exceed 10 MB of JSON; keep the decode transients out of the
        // caller's pool so they drain with this load instead of the surrounding scan.
        let decoded = autoreleasepool { () -> CostUsageCache? in
            guard let data = try? Data(contentsOf: url) else { return nil }
            return try? JSONDecoder().decode(CostUsageCache.self, from: data)
        }
        guard let decoded else { return nil }
        guard decoded.version == 1 else { return nil }
        if let expectedProducerKey {
            guard decoded.producerKey == expectedProducerKey
                || decoded.producerKey.map(compatibleProducerKeys.contains) == true
            else { return nil }
        }
        return decoded
    }

    @discardableResult
    static func save(
        provider: UsageProvider,
        cache: CostUsageCache,
        cacheRoot: URL? = nil,
        producerKey: String? = nil) -> CostUsageCacheSaveResult
    {
        let url = self.cacheFileURL(provider: provider, cacheRoot: cacheRoot)
        let dir = url.deletingLastPathComponent()

        var cache = cache
        cache.producerKey = producerKey ?? self.currentProducerKey(provider: provider)

        let tmp = dir.appendingPathComponent(".tmp-\(UUID().uuidString).json", isDirectory: false)
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let data = try autoreleasepool { try JSONEncoder().encode(cache) }
            try data.write(to: tmp, options: [.atomic])
            if FileManager.default.fileExists(atPath: url.path) {
                _ = try FileManager.default.replaceItemAt(url, withItemAt: tmp)
            } else {
                try FileManager.default.moveItem(at: tmp, to: url)
            }
            return .saved(path: url.path)
        } catch {
            try? FileManager.default.removeItem(at: tmp)
            return .failed(path: url.path, message: error.localizedDescription)
        }
    }

    static func currentProducerKey(
        provider: UsageProvider,
        parserHash: String = CodexParserHash.value) -> String?
    {
        guard provider == .codex else { return nil }
        return "\(provider.rawValue):cu:p\(parserHash)"
    }
}

enum CostUsageCacheSaveResult: Equatable, Sendable {
    case saved(path: String)
    case failed(path: String, message: String)

    var didSave: Bool {
        switch self {
        case .saved:
            true
        case .failed:
            false
        }
    }

    var path: String {
        switch self {
        case let .saved(path),
             let .failed(path, _):
            path
        }
    }

    var message: String? {
        switch self {
        case .saved:
            nil
        case let .failed(_, message):
            message
        }
    }
}

struct CostUsageCache: Codable {
    var version: Int = 1
    var producerKey: String?
    var lastScanUnixMs: Int64 = 0
    var scanSinceKey: String?
    var scanUntilKey: String?
    var codexPricingKey: String?
    /// model -> the rates its cached costs were computed with (`CostUsagePricing.codexPriceKey`).
    var codexModelPriceKeys: [String: String]?
    var codexPriorityMetadataKey: String?
    var codexPriorityTurnKeys: [String: String]?
    var codexPriorityTurnIDsByDay: [String: [String]]?
    /// Compressed rollouts already found to repeat another file's session. Remembering them keeps an
    /// unchanged archive from being inflated on every scan only to be dropped again.
    var codexDuplicateArchives: [String: CodexDuplicateArchive]?

    /// filePath -> file usage
    var files: [String: CostUsageFileUsage] = [:]

    /// dayKey -> model -> packed usage
    var days: [String: [String: [Int]]] = [:]

    /// rootPath -> mtime (for Claude roots)
    var roots: [String: Int64]?
}

struct CodexDuplicateArchive: Codable, Equatable {
    let mtimeUnixMs: Int64
    let size: Int64
    let sessionId: String
}

struct CostUsageFileUsage: Codable {
    var mtimeUnixMs: Int64
    var size: Int64
    var days: [String: [String: [Int]]]
    var parsedBytes: Int64?
    var lastModel: String?
    var lastTotals: CostUsageCodexTotals?
    var lastCountedTotals: CostUsageCodexTotals?
    var lastRawTotalsBaseline: CostUsageCodexTotals?
    var hasDivergentTotals: Bool?
    var lastCodexTurnID: String?
    var lastCodexFast: Bool?
    var sessionId: String?
    var forkedFromId: String?
    /// The session that spawned this rollout, for a Codex subagent.
    var codexTreeSessionId: String?
    var codexCostNanos: [String: [String: Int64]]?
    var codexPrioritySurchargeNanos: [String: [String: Int64]]?
    var codexStandardCostNanos: [String: [String: Int64]]?
    var codexPriorityCostNanos: [String: [String: Int64]]?
    var codexStandardTokens: [String: [String: Int]]?
    var codexPriorityTokens: [String: [String: Int]]?
    var codexTurnIDs: [String]?
    /// Numeric event rows retained only after cross-device sync is enabled.
    var codexSyncRows: [CostUsageScanner.CodexUsageRow]?
    var syncExcludedRecords: Int?
    var codexRows: [CostUsageScanner.CodexUsageRow]?
    var claudeRows: [CostUsageScanner.ClaudeUsageRow]?
}

struct CostUsageCodexTotals: Codable {
    var input: Int
    var cached: Int
    var output: Int
}
