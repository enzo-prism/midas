import CodexBarCore
import CryptoKit
import Foundation
import Observation

@MainActor
@Observable
final class MidasAnalytics {
    let archive: MidasArchive
    var report: MidasInsights?
    var issue: String?
    private(set) var scopes: [UsageProvider: String] = [:]
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var lastSources: [MidasCombinedHistory.Source] = []
    @ObservationIgnored private var lastRetention = -1
    @ObservationIgnored private var generation = UUID()

    @ObservationIgnored private var lastSessionCheck: Date?

    init() {
        let root = URL.applicationSupportDirectory.appendingPathComponent(MidasIdentity.supportDirectoryName)
        self.archive = MidasArchive(url: root.appendingPathComponent("analytics/history.sqlite"))
    }

    static func scope(_ parts: [String]) -> String {
        let bytes = (try? JSONEncoder().encode(parts)) ?? Data()
        return SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
    }

    func update(store: UsageStore, force: Bool = false) {
        guard !UsageStore.isRunningTestsProcess(), store.startupBehavior != .testing else { return }
        var providers = store.midasProvidersForTotalDisplay()
        // During launch the validated hub metadata is available before large publication pages.
        if providers.isEmpty, store.midasUsesCombinedTotals, store.midasUsageSync.analyticsWorkspace != nil {
            providers = UsageStore.midasSyncProviders.filter { store.usesSyncedUsage(for: $0) }
                .sorted { $0.rawValue < $1.rawValue }
        }
        var sources = providers.map(store.midasHistorySource)
        let extras = store.enabledProvidersForDisplay().filter { !providers.contains($0) }
        sources += extras.map(store.midasHistorySource).filter { $0.snapshot?.costProvenance == .vendorBilled }
        let scopes = Dictionary(uniqueKeysWithValues: sources.compactMap { source -> (UsageProvider, String)? in
            let id = source.provider
            if store.usesSyncedUsage(for: id) {
                guard let workspace = store.midasUsageSync.analyticsWorkspace else { return nil }
                return (id, Self.scope(["shared", workspace.uuidString, id.rawValue]))
            }
            let owner = source.snapshot?.accountEmail ?? store.snapshot(for: id)?.accountEmail(for: id)
            let filter = id == .codex ? store.settings.midasCodexAccountEmailFilter : nil
            let origin = id == .codex && store.settings.midasCloudUsageEnabled ? "cloud" : "local"
            guard source.snapshot != nil || owner != nil else { return nil }
            if origin == "cloud", store.lastTokenFetchScope[id]?.hasPrefix("cloud:") != true { return nil }
            let account = origin == "cloud" ? store.lastTokenFetchScope[id] : owner
            return (id, Self.scope([
                origin,
                id.rawValue,
                filter ?? "",
                account?.lowercased() ?? "",
                source.timeZone.identifier,
                source.snapshot?.costProvenance.rawValue ?? "",
            ]))
        })
        let now = Date()
        guard let key = MidasSpendPeriod.currentMonth.range(now: now, timeZone: store.midasDisplayTimeZone)?.end,
              let today = MidasDayKey(key)?.date else { return }
        let defaults = store.settings.userDefaults
        let retention = defaults.integer(forKey: "midasHistoryKeepDays")
        if self.scopes != scopes {
            self.report = nil
            self.scopes = scopes
        } else if !force, self.lastSources == sources, self.lastRetention == retention, self.report?.today == today {
            if let report { self.checkAlerts(report, store: store) }
            return
        }
        self.task?.cancel()
        self.lastRetention = retention
        self.lastSources = sources
        let id = UUID()
        self.generation = id
        let cutoff = [365, 730].contains(retention) ?
            MidasInsights.key(today.addingTimeInterval(Double(1 - retention) * 86400)) : nil
        self.task = Task { [weak self, weak store, archive] in
            do {
                if !force { try await Task.sleep(for: .milliseconds(350)) }
                let data = try await archive.refresh(sources, scopes: scopes, now: now, cutoff: cutoff)
                try Task.checkCancellation()
                let report = await Task.detached(priority: .utility) { MidasInsights(rows: data, today: today) }.value
                guard let self, let store, self.generation == id, !Task.isCancelled else { return }
                self.report = report
                self.issue = nil
                self.checkAlerts(report, store: store)
            } catch {
                if !Task.isCancelled { self?.issue = error.localizedDescription }
            }
        }
    }

    private func checkAlerts(_ report: MidasInsights, store: UsageStore) {
        let defaults = store.settings.userDefaults
        let key = MidasInsights.key(report.today)
        func post(_ kind: String, _ title: String, _ text: String, stamp: String? = nil) {
            let name = "midasNotify" + kind
            let mark = stamp ?? key
            guard defaults.bool(forKey: name), defaults.string(forKey: name + "Sent") != mark else { return }
            defaults.set(mark, forKey: name + "Sent")
            AppNotifications.shared.post(idPrefix: kind, title: title, body: text, soundEnabled: false)
        }
        if defaults.bool(forKey: "midasNotifySession"), defaults.string(forKey: "midasNotifySessionSent") != key {
            self.checkSessionBudget(store, day: key)
        }
        guard ["Weekly", "Budget", "Limit", "Connection", "Spike"].contains(where: {
            defaults.bool(forKey: "midasNotify" + $0)
        }) else { return }
        if defaults.bool(forKey: "midasNotifySpike"), let spike = report.spike(costs: false) {
            post(
                "Spike",
                "Unusual token activity",
                "Yesterday reached \(spike.multiple.formatted(.number.precision(.fractionLength(1))))× average.")
        }
        let budget = defaults.double(forKey: "midasDailyBudget")
        let daily = report.bucket(.day, report.today).total
        if budget > 0, (daily.usd ?? 0) >= budget {
            post("Budget", "Daily estimate reached your threshold", "Review the provider breakdown in Midas.")
        }
        if store.midasUsageSync.issue != nil || !store.tokenErrors.isEmpty || !store.errors.isEmpty {
            post("Connection", "Usage refresh needs attention", "Open Midas to check the affected source.")
        }
        let providers = store.enabledProvidersForDisplay()
        if providers.contains(where: { (store.snapshot(for: $0)?.primary?.remainingPercent ?? 100) <= 10 }) {
            post("Limit", "Approaching a usage limit", "A primary usage window has 10% or less remaining.")
        }
        let monday = MidasInsights.Period.week.start(report.today)
        let previous = report.bucket(.week, MidasInsights.Period.week.advance(monday, by: -1))
        if let tokens = previous.total.tokens {
            post(
                "Weekly",
                "Last week in Midas",
                "\(tokens.formatted()) tokens across \(previous.total.days) recorded days.",
                stamp: MidasInsights.key(monday))
        }
    }

    private func checkSessionBudget(_ store: UsageStore, day: String) {
        let defaults = store.settings.userDefaults
        let threshold = defaults.double(forKey: "midasSessionBudget")
        guard threshold > 0, (self.lastSessionCheck?.timeIntervalSinceNow ?? -301) <= -300 else { return }
        let sources = [UsageProvider.codex, .claude].compactMap { id -> (UsageProvider, Bool)? in
            guard self.scopes[id] != nil else { return nil }
            let shared = store.usesSyncedUsage(for: id)
            if id == .codex, store.settings.midasCodexAccountEmailFilter != nil ||
                (store.settings.midasCloudUsageEnabled && !shared) { return nil }
            return (id, shared)
        }
        guard !sources.isEmpty else { return }
        self.lastSessionCheck = Date()
        let scopes = self.scopes
        Task { [weak self] in
            let reached = await Task.detached(priority: .utility) {
                sources.contains { id, shared in
                    let usage = try? MidasSessionActivity.read(
                        provider: id,
                        shared: shared,
                        days: [day],
                        zone: shared ? .gmt : .current,
                        includeProjects: false)
                    return usage?.exceeds(threshold) == true
                }
            }.value
            guard reached, let self, self.scopes == scopes,
                  defaults.bool(forKey: "midasNotifySession"),
                  defaults.double(forKey: "midasSessionBudget") == threshold,
                  defaults.string(forKey: "midasNotifySessionSent") != day else { return }
            defaults.set(day, forKey: "midasNotifySessionSent")
            AppNotifications.shared.post(
                idPrefix: "Session",
                title: "A local session reached your estimate threshold",
                body: "Open today’s estimated usage to review local sessions.",
                soundEnabled: false)
        }
    }
}
