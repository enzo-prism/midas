import Foundation

/// On-demand local details. The optional budget check skips project lookups.
/// Labels never enter publications or backups.
public struct MidasSessionActivity: Sendable {
    public struct Key: Hashable, Sendable {
        public let day: String
        public let model: String
        public let project: String
        public let session: String
        public let agent: String
        public let hour: Int?
    }

    public private(set) var tokens: [Key: Int] = [:]

    public private(set) var estimates: [Key: Double] = [:]
    public private(set) var unpriced: Set<Key> = []

    public func exceeds(_ budget: Double) -> Bool {
        guard budget > 0, budget.isFinite else { return false }
        var totals: [String: Double] = [:]
        for (key, cost) in self.estimates {
            totals[key.session, default: 0] += cost
            if (totals[key.session] ?? 0) >= budget { return true }
        }
        return false
    }

    public static func read(
        provider: UsageProvider,
        shared: Bool,
        days: Set<String>,
        zone: TimeZone,
        includeProjects: Bool = true,
        root: URL? = nil) throws -> Self
    {
        guard provider == .codex || provider == .claude else { return Self() }
        let cacheRoot = root ?? (shared ? MidasUsageSyncExporter.resolvingCacheRoot(.init()).cacheRoot : nil)
        let cache = CostUsageCacheIO.load(provider: provider, cacheRoot: cacheRoot)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let catalog = provider == .codex ? CostUsagePricing.modelsDevCatalog(cacheRoot: cacheRoot) : nil
        let priority = provider == .codex && root == nil ? CostUsageScanner.codexPriorityTurns(
            sinceDayKey: days.min(), untilDayKey: days.max()) : [:]
        var result = Self()
        var seen = Set<String>()
        for (path, file) in cache.files.sorted(by: { $0.key < $1.key }) {
            try Task.checkCancellation()
            var project: String?
            func add(
                source: (String, Date?, String),
                ids: (String, String),
                agent: String,
                counts: [Int],
                cost: @autoclosure () -> Double?)
            {
                let (day, time, model) = source
                let (session, identity) = ids
                let keyDay = shared ? time.map(MidasUsageSyncPublication.day) : day
                guard let keyDay, days.contains(keyDay), !session.isEmpty,
                      seen.insert(identity).inserted else { return }
                if includeProjects, project == nil { project = Self.projectLabel(path, provider: provider) }
                let key = Key(
                    day: keyDay,
                    model: model,
                    project: project ?? "Unknown project",
                    session: session,
                    agent: agent,
                    hour: time.map { calendar.component(
                        .hour,
                        from: $0) })
                var total = result.tokens[key] ?? 0
                for count in counts {
                    let sum = total.addingReportingOverflow(count)
                    guard count >= 0, !sum.overflow else { return }
                    total = sum.partialValue
                }
                result.tokens[key] = total
                if let usd = cost(), usd.isFinite, usd >= 0 {
                    result.estimates[key, default: 0] += usd
                } else {
                    result.unpriced.insert(key)
                }
            }
            if provider == .codex, let session = file.sessionId {
                let rows = shared ? file.codexSyncRows : file.codexRows
                for row in rows ?? [] where row.unsafeNumericSource != true {
                    guard let stamp = row.timestamp, let turn = row.turnID else { continue }
                    add(
                        source: (row.day, CostUsageScanner.dateFromTimestamp(stamp), row.model),
                        // A subagent belongs to the session that spawned it, as Claude subagents already do.
                        ids: (file.codexTreeSessionId ?? session, "\(session)/\(turn)/\(stamp)"),
                        agent: file.codexTreeSessionId != nil
                            ? "Codex subagent"
                            : file.forkedFromId == nil ? "Codex" : "Codex fork",
                        counts: [row.input, row.output],
                        cost: CostUsageScanner.codexRowCostBreakdown(
                            rows: [row],
                            priorityTurns: priority,
                            modelsDevCatalog: catalog,
                            modelsDevCacheRoot: cacheRoot).totalCostUSD)
                }
            } else if provider == .claude {
                for row in file.claudeRows ?? [] {
                    guard let session = row.sessionId, let message = row.messageId,
                          let request = row.requestId else { continue }
                    add(
                        source: (
                            row.dayKey,
                            row.timestampUnixMs.map { Date(timeIntervalSince1970: Double($0) / 1000) },
                            row.model),
                        ids: (session, "\(message)/\(request)"),
                        agent: row.pathRole == .subagent || row.isSidechain ? "Claude subagent" : "Claude Code",
                        counts: [row.input, row.output, row.cacheRead, row.cacheCreate],
                        cost: (row.costPriced ?? (row.costNanos > 0)) ?
                            Double(row.costNanos) / CostUsageScanner.costScale : nil)
                }
            }
        }
        return result
    }

    private static func projectLabel(_ path: String, provider: UsageProvider) -> String? {
        let url = URL(fileURLWithPath: path).resolvingSymlinksInPath()
        if provider == .claude {
            let parts = url.pathComponents
            guard let index = parts.lastIndex(of: "projects"), index + 2 < parts.count else { return nil }
            let name = parts[index + 1]
            guard !name.isEmpty else { return nil }
            return String(name.suffix(38))
        }
        let sessions = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".codex/sessions").resolvingSymlinksInPath()
        guard url.path.hasPrefix(sessions.path + "/"), url.pathExtension == "jsonl",
              (try? url.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true,
              let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        guard let prefix = try? handle.read(upToCount: 65536),
              let first = prefix.split(separator: 10, maxSplits: 1).first,
              let json = try? JSONSerialization.jsonObject(with: Data(first)) as? [String: Any],
              json["type"] as? String == "session_meta", let payload = json["payload"] as? [String: Any],
              let cwd = payload["cwd"] as? String, cwd.hasPrefix("/") else { return nil }
        return String(URL(fileURLWithPath: cwd).lastPathComponent.prefix(64))
    }
}
