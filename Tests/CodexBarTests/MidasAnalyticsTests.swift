import AppKit
import Foundation
import SwiftUI
import Testing
@testable import CodexBar
@testable import CodexBarCore

struct MidasAnalyticsTests {
    typealias Row = MidasDayRecord
    static let scope = String(repeating: "a", count: 64)
    func date(_ key: String) -> Date {
        MidasDayKey(key)!.date!
    }

    func row(
        _ key: String,
        _ tokens: Int,
        provider: UsageProvider = .codex,
        price: Double? = 10,
        updated: TimeInterval = 1000) -> Row
    {
        Row(
            scope: Self.scope,
            provider: provider,
            day: key,
            tokens: tokens,
            estimate: price,
            billed: nil,
            currency: "USD",
            partial: price == nil,
            provenance: "listPriceEstimate",
            updated: Date(timeIntervalSince1970: updated),
            models: [])
    }

    @Test func comparisonDoesNotSkipGapsOrExtrapolateMissingPrices() {
        let start = self.date("2026-03-01")
        let rows = [
            self.row("2026-02-01", 100),
            self.row("2026-02-02", 15),
            self.row("2026-03-01", 300, price: nil),
        ]
        let report = MidasInsights(rows: rows, today: self.date("2026-03-04"))
        let tokens = report.compare(.month, start: start, to: self.date("2026-02-01"), costs: false)
        #expect(tokens.matchedDays == 1)
        #expect(tokens.change == 2)
        #expect(tokens.driver?.0 == .codex)
        #expect(tokens.driver?.1 == 200)
        #expect(report.compare(.month, start: start, to: self.date("2026-02-01"), costs: true).change == nil)
        #expect(report.compare(.month, start: start, to: self.date("2026-01-01"), costs: false).change == nil)
        #expect(report.projection(costs: false) == nil)
        #expect(report.projection(costs: true) == nil)
    }

    @Test func providerFilterRecomputesChartsWithoutChangingCombinedData() {
        let today = self.date("2026-03-02")
        let report = MidasInsights(rows: [
            self.row("2026-02-01", 10),
            self.row("2026-03-01", 20),
            self.row("2026-03-02", 7, provider: .claude, price: nil),
        ], today: today)
        let filtered = report.filtered(to: .codex)
        #expect(filtered.revision != report.revision)
        #expect(filtered.today == report.today)
        #expect(filtered.providers == [.codex])
        #expect(filtered.bucket(.lifetime, filtered.first).total.tokens == 30)
        #expect(filtered.bucket(.day, today).total.tokens == nil)
        #expect(filtered.compare(
            .month,
            start: self.date("2026-03-01"),
            to: self.date("2026-02-01"),
            costs: false).change == 1)
        #expect(report.bucket(.lifetime, report.first).total.tokens == 37)
        #expect(report.bucket(.month, self.date("2026-03-01")).total.partial)
    }

    @Test func missingTokensDoNotBecomeZeroOrDriveForecasts() {
        let today = self.date("2026-03-04")
        var rows = (1...3).map { self.row("2026-03-0\($0)", 10) }
        rows.append(self.row("2026-02-01", 9))
        rows.append(Row(
            scope: Self.scope,
            provider: .codex,
            day: "2026-03-04",
            tokens: nil,
            estimate: 10,
            billed: nil,
            currency: "USD",
            partial: false,
            provenance: "listPriceEstimate",
            updated: today,
            models: []))
        let report = MidasInsights(rows: rows, today: today)
        let comparison = report.compare(
            .month,
            start: self.date("2026-03-01"),
            to: self.date("2026-02-01"),
            costs: false)
        #expect(comparison.left.total.missingTokens)
        #expect(comparison.left.total.tokens == 30)
        #expect(comparison.change == nil)
        #expect(report.projection(costs: false) == nil)
        #expect(report.projection(costs: true) == 310)
    }

    @Test func dailyComparisonHonorsLengthGapsAndZero() {
        let report = MidasInsights(rows: [
            self.row("2026-02-01", 5), self.row("2026-02-03", 7),
            self.row("2026-03-01", 12), self.row("2026-03-02", 0),
            self.row("2026-03-29", 14, price: nil),
        ], today: self.date("2026-04-01"))
        func pairs(_ costs: Bool) -> [MidasInsights.DayPair] {
            report.dayPairs(.month, comparison: report.compare(
                .month,
                start: self.date("2026-03-01"),
                to: self.date("2026-02-01"),
                costs: costs))
        }
        let days = pairs(false)
        #expect(days.count == 31)
        #expect(days[0].amount == 12 && days[0].baseline == 5)
        #expect(days[1].amount == 0 && days[1].baseline == nil)
        #expect(days[2].amount == nil && days[2].baseline == 7)
        #expect(days[28].amount == 14 && days[28].baseline == nil)
        #expect(pairs(true)[28].amount == nil)
    }

    @Test func calendarAndLifetime() {
        let now = self.date("2026-01-01")
        let report = MidasInsights(rows: [
            self.row("2024-02-29", 30), self.row("2025-12-31", 100), self.row("2026-01-01", 0),
            self.row("2026-01-02", 200),
        ], today: now)
        #expect(report.bucket(.lifetime, report.first).total.tokens == 130)
        #expect(report.bucket(.week, self.date("2025-12-29")).total.tokens == 100)
        #expect(report.bucket(.month, now).total.tokens == 0)
        #expect(report.bucket(.quarter, self.date("2025-10-01")).total.tokens == 100)
        #expect(report.bucket(.year, self.date("2024-01-01")).total.tokens == 30)
        #expect(report.bucket(.day, self.date("2025-12-30")).total.tokens == nil)
        #expect(report.dates[.month]?.count == 24)
    }

    @Test func inputHintsNoticeFilesBeingAppendedAndRemoved() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let log = root.appendingPathComponent("fixture.jsonl")
        let before = MidasSyncInputs.inventory(roots: [root])
        try Data("{}".utf8).write(to: log)
        let first = try #require(MidasSyncInputs.inventory(roots: [root]))
        #expect(first != before)
        #expect(MidasSyncInputs.inventory(roots: [root]) == first)
        try Data("{}\n{}".utf8).write(to: log)
        #expect(MidasSyncInputs.inventory(roots: [root]) != first)
        try FileManager.default.removeItem(at: log)
        #expect(MidasSyncInputs.inventory(roots: [root]) == before)
    }

    @Test func projectionDoesNotMixBillsAndEstimates() {
        let day = self.date("2026-12-10")
        let billed = Row(
            scope: Self.scope,
            provider: .anthropic,
            day: "2026-12-10",
            tokens: nil,
            estimate: nil,
            billed: 1000,
            currency: "USD",
            partial: false,
            provenance: "vendorBilled",
            updated: day,
            models: [])
        let report = MidasInsights(rows: [billed, self.row("2026-12-10", 500)], today: day)
        #expect(report.bills == [billed])
        #expect(report.bucket(.day, day).total.usd == 10)
        #expect(report.bucket(.day, day).total.tokens == 500)
    }

    @Test func evidenceRequiredForSpikesAndForecasts() {
        let today = self.date("2026-12-11")
        var rows = (1...11).map { self.row(String(format: "2026-12-%02d", $0), $0 == 10 ? 500 : 100) }
        let report = MidasInsights(rows: rows, today: today)
        #expect(report.spike(costs: false)?.multiple == 5)
        #expect(report.projection(costs: true) == 310)
        #expect(report.bestDay[false]?.id == self.date("2026-12-10"))
        rows.removeFirst()
        #expect(MidasInsights(rows: rows, today: today).projection(costs: true) == nil)
    }

    @Test func priceRevisionsRetainOriginalForSameUsage() {
        let first = self.row("2026-11-12", 20, price: 4)
        var updated = self.row("2026-11-12", 20, price: 6)
        updated.retainPricing(from: first)
        #expect(updated.originalEstimate == 4)
        var changed = self.row("2026-11-12", 25, price: 7)
        changed.retainPricing(from: updated)
        #expect(changed.originalEstimate == nil)
    }

    @Test func localSessionEstimatesDeduplicateCopies() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let row = CostUsageScanner.CodexUsageRow(
            day: "2026-11-12",
            model: "gpt-5",
            turnID: "one",
            input: 10000,
            cached: 0,
            output: 1000,
            timestamp: "2026-11-12T10:45:00Z")
        let file = CostUsageFileUsage(
            mtimeUnixMs: 1,
            size: 100,
            days: [:],
            sessionId: "sample",
            codexSyncRows: [row])
        let cache = CostUsageCache(files: ["first": file, "second": file])
        _ = CostUsageCacheIO.save(provider: .codex, cache: cache, cacheRoot: dir)
        let usage = try MidasSessionActivity.read(
            provider: .codex,
            shared: true,
            days: ["2026-11-12"],
            zone: .gmt,
            includeProjects: false,
            root: dir)
        #expect(usage.tokens.values.first == 11000)
        #expect(usage.tokens.keys.first?.hour == 10)
        #expect(usage.exceeds(0.001))
        #expect(!usage.exceeds(1000))
        #expect(!usage.exceeds(0))
    }

    @Test func subagentUsageBelongsToTheSessionThatStartedIt() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        func file(_ session: String, tree: String?, input: Int) -> CostUsageFileUsage {
            CostUsageFileUsage(
                mtimeUnixMs: 1,
                size: 100,
                days: [:],
                sessionId: session,
                codexTreeSessionId: tree,
                codexSyncRows: [CostUsageScanner.CodexUsageRow(
                    day: "2026-11-12",
                    model: "gpt-5",
                    turnID: "one",
                    input: input,
                    cached: 0,
                    output: 0,
                    timestamp: "2026-11-12T10:45:00Z")])
        }
        let cache = CostUsageCache(files: [
            "parent": file("parent", tree: nil, input: 100),
            "child": file("child", tree: "parent", input: 20),
        ])
        _ = CostUsageCacheIO.save(provider: .codex, cache: cache, cacheRoot: dir)
        let usage = try MidasSessionActivity.read(
            provider: .codex, shared: true, days: ["2026-11-12"], zone: .gmt, includeProjects: false, root: dir)
        #expect(Set(usage.tokens.keys.map(\.session)).count == 1)
        #expect(Dictionary(uniqueKeysWithValues: usage.tokens.map { ($0.key.agent, $0.value) })
            == ["Codex": 100, "Codex subagent": 20])
    }

    @Test func archiveRejectsDatabaseSymlinks() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let file = dir.appendingPathComponent("real")
        try Data().write(to: file)
        let link = dir.appendingPathComponent("link")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: file)
        do {
            try await MidasArchive(url: link).merge([self.row("2026-12-01", 10)])
            Issue.record("Followed a database symlink")
        } catch MidasArchiveError.storage {}
        #expect(try Data(contentsOf: file).isEmpty)
    }

    @Test func scopedTransactionalArchive() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let archive = MidasArchive(url: dir.appendingPathComponent("history.sqlite"))
        let scopes = [UsageProvider.codex: Self.scope]
        let first = self.row("2024-09-01", 100)
        let corrected = self.row("2024-09-01", 40, updated: 1001)
        try await archive.merge([first, first, corrected, first])
        try await archive.merge([self.row("2024-09-01", 500, updated: 5000)], restoring: true)
        let old = try await archive.load(scopes: scopes)
        #expect(old == [corrected])
        let empty = try await archive.load(scopes: [.codex: "different"])
        #expect(empty.isEmpty)
        do {
            try await archive.merge([self.row("2026-10-11", 1), self.row("2026-02-30", 2)])
            Issue.record("Invalid day should roll back the transaction")
        } catch MidasArchiveError.damaged {}
        let rolledBack = try await archive.load(scopes: scopes)
        #expect(rolledBack == [corrected])
        try await archive.merge([], cutoff: "2026-01-01")
        let pruned = try await archive.load(scopes: scopes)
        #expect(pruned.isEmpty)
    }

    @Test func backupAuthenticationAndReports() throws {
        let rows = [self.row("2026-12-10", 100)]
        let secret = UUID().uuidString
        let box = try MidasArchiveTransfer.export(rows, format: .backup, password: secret)
        #expect(try MidasArchiveTransfer.decrypt(box, password: secret) == rows)
        #expect(throws: MidasArchiveError.self) { try MidasArchiveTransfer.decrypt(box, password: secret + "x") }
        var tampered = box
        tampered[tampered.endIndex - 1] ^= 1
        #expect(throws: MidasArchiveError.self) { try MidasArchiveTransfer.decrypt(tampered, password: secret) }
        let csv = try MidasArchiveTransfer.export(rows, format: .csv)
        #expect(String(data: csv, encoding: .utf8)?.contains("2026-12-10") == true)
        #expect(try JSONSerialization.jsonObject(with: MidasArchiveTransfer.export(rows, format: .json)) is [Any])
    }

    @Test @MainActor func automaticSyncHasBreathingRoom() {
        #expect(MidasUsageSyncCoordinator.cooldown(duration: 0.2) == 15)
        #expect(MidasUsageSyncCoordinator.cooldown(duration: 25) == 75)
        #expect(MidasUsageSyncCoordinator.cooldown(duration: 300) == 180)
    }

    @Test func repeatedLookupsStayWithinInteractiveBudget() {
        let now = self.date("2026-12-11")
        let rows = (0..<1826)
            .map { self.row(MidasInsights.key(now.addingTimeInterval(Double($0 - 1825) * 86400)), 100) }
        let report = MidasInsights(rows: rows, today: now)
        let started = ContinuousClock.now
        var total = 0
        for _ in 0..<1000 {
            total += report.bucket(.day, now).total.tokens ?? 0
        }
        #expect(total == 100_000)
        #expect(started.duration(to: .now) < .milliseconds(250))
    }

    @Test @MainActor func renderAnalyticsWhenRequested() async throws {
        guard let output = ProcessInfo.processInfo.environment["MIDAS_ANALYTICS_PREVIEW"] else { return }
        try FileManager.default.createDirectory(atPath: output, withIntermediateDirectories: true)
        let suite = "analytics-\(UUID().uuidString)"
        let defaults = try #require(TestUserDefaults.suite(suite))
        defer { defaults.removePersistentDomain(forName: TestUserDefaults.domain(suite)) }
        let settings = SettingsStore(
            userDefaults: defaults,
            configStore: testConfigStore(suiteName: suite),
            zaiTokenStore: NoopZaiTokenStore(),
            syntheticTokenStore: NoopSyntheticTokenStore(),
            tokenAccountStore: InMemoryTokenAccountStore())
        settings._test_managedCodexAccountStoreURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
        settings._test_liveSystemCodexAccount = nil
        settings.refreshFrequency = .manual
        settings.statusChecksEnabled = false
        settings.costUsageEnabled = false
        settings.midasSpendPeriodSelection = "rolling30Days"
        let providers: [UsageProvider] = [.claude, .codex, .cursor, .gemini, .localInference, .meta]
        settings.mergedOverviewSelectedProviders = providers
        let store = UsageStore(
            fetcher: UsageFetcher(environment: [:]),
            browserDetection: BrowserDetection(cacheTTL: 0),
            settings: settings,
            planUtilizationHistoryStore: testPlanUtilizationHistoryStore(suiteName: suite),
            startupBehavior: .testing,
            environmentBase: [:])
        let today = self.date("2026-12-11")
        var rows: [Row] = []
        for offset in 0..<480 {
            let key = MidasInsights.key(today.addingTimeInterval(Double(offset - 479) * 86400))
            for (i, provider) in providers.enumerated() {
                let growth = offset * offset * [140, 84, 46, 32, 21, 12][i]
                let tokens = (offset * 928_433 + i * 423) % 3_188_622 + growth
                rows.append(self.row(key, tokens, provider: provider, price: Double(tokens) * 0.00000125))
            }
        }
        let report = MidasInsights(rows: rows, today: today)
        for (name, width, dark) in [
            ("narrow", 490, false),
            ("explorer", 760, false),
            ("quarter-light", 830, false),
            ("quarter-dark", 830, true),
            ("focused", 490, true),
            ("dark", 805, true),
            ("light", 760, false),
            ("table", 470, false),
            ("value", 480, false),
            ("settings", 480, true),
        ] {
            let size = NSSize(width: width + 48, height: name.hasPrefix("quarter-") ? 1170 : 1420)
            let view = Group {
                switch name {
                case "explorer", "focused":
                    MidasHistoryExplorer(
                        report: report,
                        store: store,
                        scope: "Provider calendars",
                        inspect: { _ in },
                        table: .constant(false),
                        selectedMonth: .constant(nil),
                        provider: name == "focused" ? .codex : nil)
                case "quarter-light", "quarter-dark":
                    MidasDashboard(
                        report: report,
                        store: store,
                        inspect: { _ in },
                        period: .quarter,
                        costs: .constant(false))
                case "table": MidasArchiveTable(report: report, select: { _ in }, costs: .constant(false))
                case "value": MidasValueView(report: report, store: store)
                case "settings": MidasHistorySettings(store: store)
                default: MidasDashboard(report: report, store: store, inspect: { _ in }, costs: .constant(dark))
                }
            }
            .environment(\.midasDetailed, true)
            .defaultAppStorage(defaults)
            .padding(24)
            .frame(width: size.width, height: size.height, alignment: .topLeading)
            .background(MidasTheme.background)
            .environment(\.colorScheme, dark ? .dark : .light)
            let hosting = NSHostingView(rootView: view)
            let window = NSWindow(
                contentRect: NSRect(origin: .zero, size: size),
                styleMask: .borderless,
                backing: .buffered,
                defer: false)
            window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
            window.contentView = hosting
            hosting.frame = NSRect(origin: .zero, size: size)
            hosting.layoutSubtreeIfNeeded()
            try await Task.sleep(for: .milliseconds(name == "focused" ? 600 : 100))
            hosting.layoutSubtreeIfNeeded()
            let bitmap = try #require(hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds))
            hosting.cacheDisplay(in: hosting.bounds, to: bitmap)
            let png = try #require(bitmap.representation(using: .png, properties: [:]))
            try png.write(to: URL(fileURLWithPath: output).appendingPathComponent("analytics-\(name).png"))
        }
    }
}
