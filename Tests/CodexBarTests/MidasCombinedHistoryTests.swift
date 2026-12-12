import AppKit
import CodexBarCore
import Foundation
import SwiftUI
import Testing
@testable import CodexBar

struct MidasCombinedHistoryTests {
    typealias History = MidasCombinedHistory
    typealias Entry = CostUsageDailyReport.Entry
    let now = Date(timeIntervalSince1970: 1_789_171_200)

    private func day(_ date: String, _ tokens: Int?, _ cost: Double?) -> Entry {
        Entry(
            date: date,
            inputTokens: nil,
            outputTokens: nil,
            totalTokens: tokens,
            costUSD: cost,
            modelsUsed: nil,
            modelBreakdowns: nil)
    }

    private func source(
        _ provider: UsageProvider,
        _ rows: [Entry],
        provenance: CostProvenance = .listPriceEstimate,
        currency: String = "USD",
        zone: TimeZone = .gmt) -> History.Source
    {
        let snapshot = CostUsageTokenSnapshot(
            sessionTokens: nil,
            sessionCostUSD: nil,
            last30DaysTokens: 9999,
            last30DaysCostUSD: 8888,
            currencyCode: currency,
            meteredCostUSD: 7777,
            costProvenance: provenance,
            daily: rows,
            updatedAt: self.now)
        return History.Source(
            provider: provider,
            snapshot: snapshot,
            timeZone: zone,
            includesEstimates: provenance == .listPriceEstimate)
    }

    @Test func monthlyTotalsMatchOverviewWithoutOverlaps() throws {
        let rows = [self.day("2026-09-01", 500, 5), self.day("2026-08-03", 100, 1)]
        let codex = self.source(.codex, rows)
        let claude = self.source(.claude, rows)
        let sources = [
            codex, claude, self.source(.anthropic, rows, provenance: .vendorBilled),
            self.source(.cursor, rows, provenance: .vendorMetered), self.source(.meta, rows, currency: "EUR"),
        ]
        let history = History(sources: sources + [codex], now: self.now, displayTimeZone: .gmt)
        let snapshots = Dictionary(uniqueKeysWithValues: sources.map { ($0.provider, $0.snapshot!) })
        let zones = Dictionary(uniqueKeysWithValues: sources.map { ($0.provider, $0.timeZone) })
        for month in history.months {
            let expected = MidasRecordedTokenTotal(
                providers: sources.map(\.provider),
                snapshots: snapshots,
                period: MidasSpendPeriod(selection: month.id),
                reportingTimeZones: zones,
                now: self.now)
            #expect(month.total.tokens == expected.tokens)
        }
        let latest = try #require(history.months.first)
        #expect(latest.total.tokens == 2000)
        #expect(latest.total.estimate == 10)
        #expect(latest.total.days(costs: false) == [1])
        #expect(latest.total.providers(costs: true) == [.codex, .claude])
        #expect(latest.total.contributions.count == 4)
    }

    @Test func monthToDateComparesEqualWindowsAndRetainsFullPreviousMonth() throws {
        let history = History(
            sources: [self.source(.codex, [
                self.day("2026-09-12", 150, 15), self.day("2026-09-13", 9999, 99),
                self.day("2026-08-12", 100, 20), self.day("2026-08-13", 1000, 70),
            ])],
            now: self.now,
            displayTimeZone: .gmt)
        let month = try #require(history.months.first)
        #expect(month.throughDay == 12)
        #expect(month.total.tokens == 150)
        #expect(month.baseline.tokens == 100)
        #expect(month.change(costs: false)?.percent == 50)
        #expect(month.change(costs: true)?.percent == -25)
        #expect(history.months.last?.total.tokens == 1100)
    }

    @Test func cappedFebruaryLeapDayAndYearBoundary() throws {
        let now = try #require(MidasDayKey("2024-03-31")?.date)
        let history = History(
            sources: [self.source(.codex, [
                self.day("2024-03-31", 900, nil), self.day("2024-03-29", 15, nil),
                self.day("2024-02-29", 10, nil), self.day("2024-02-30", 1, nil),
                self.day("2024-01-01", 12, nil), self.day("2023-12-01", 11, nil),
                self.day("2023-03-31", 4, nil),
            ])],
            now: now,
            displayTimeZone: .gmt)
        let month = try #require(history.months.first)
        #expect(month.throughDay == 29)
        #expect(month.total.tokens == 915)
        #expect(month.change(costs: false)?.tokenDelta == 5)
        #expect(history.months[2].change(costs: false)?.tokenDelta == 1)
        #expect(history.months.count == 13)
        #expect(history.months.last?.id == "2023-03")
    }

    @Test func conflictsGapsZeroAndChangingCoverageAreDistinct() throws {
        let row = self.day("2026-09-01", 100, 1)
        let history = History(
            sources: [
                self.source(.codex, [row, row, self.day("2026-08-01", 0, 0), self.day("2026-06-01", 5, 1)]),
                self.source(.claude, [self.day("2026-09-01", 17, nil)]),
            ],
            now: self.now,
            displayTimeZone: .gmt)
        let month = try #require(history.months.first)
        #expect(month.total.tokens == 17)
        #expect(month.total.estimate == nil)
        #expect(month.change(costs: false)?.tokenDelta == 17)
        #expect(month.change(costs: false)?.varyingCoverage == true)
        #expect(month.change(costs: false)?.percent == nil)
        #expect(history.months[1].total.tokens == 0)
        #expect(history.months[1].change(costs: false) == nil)
        #expect(history.months[2].total.tokens == nil)
        #expect(history.months[2].total.estimate == nil)
    }

    @Test func recentSyncComparesThroughNewestRecordedDayAndFiltersDailyDetails() {
        let source = self.source(.codex, [
            self.day("2026-09-11", 10, 1), self.day("2026-08-11", 5, 2), self.day("2026-08-12", 6, 3),
        ])
        let history = History(sources: [source], now: self.now, displayTimeZone: .gmt)
        #expect(history.months.first?.throughDay == 11)
        #expect(history.months.first?.baseline.tokens == 5)
        let august = MidasCostPresentation(snapshot: source.snapshot, period: .calendarMonth("2026-08"), now: self.now)
        #expect(august.totalTokens == history.months.last?.total.tokens)
        #expect(august.totalCost == 5)
        #expect(august.days.count == 2)
    }

    @Test func partialPricingNeverProducesSpuriousSpendGrowth() throws {
        let source = self.source(.codex, [
            self.day("2026-08-01", 2000, nil), self.day("2026-08-02", 100, 1),
            self.day("2026-09-01", 2000, 20), self.day("2026-09-02", 100, 1),
        ])
        let history = History(sources: [source], now: self.now, displayTimeZone: .gmt)
        let latest = try #require(history.months.first)
        #expect(latest.baseline.estimate == 1)
        #expect(latest.total.estimate == 21)
        #expect(latest.pricingGap)
        #expect(latest.change(costs: true) == nil)
        #expect(latest.change(costs: false)?.percent == 0)
    }

    @Test func eachSourceUsesItsOwnDateBoundary() throws {
        let pacific = try #require(TimeZone(identifier: "America/Los_Angeles"))
        let now = try #require(ISO8601DateFormatter().date(from: "2026-10-01T01:00:00Z"))
        let rows = [self.day("2026-09-30", 1, 2), self.day("2026-10-01", 2, 3)]
        let history = History(
            sources: [self.source(.claude, rows, zone: pacific), self.source(.cursor, rows)],
            now: now,
            displayTimeZone: .gmt)
        #expect(history.months.first?.total.tokens == 2)
        #expect(history.months.last?.total.tokens == 2)
    }

    @Test func invalidDaysAndOverflowCannotFabricateTotals() {
        for key in ["2026-1-000", "1900-02-29", "2026-04-31", "2026-00-01", "0000-01-01", "2026-09-+1"] {
            #expect(MidasDayKey(key) == nil)
        }
        #expect(MidasDayKey("2000-02-29") != nil)
        let a = self.source(.codex, [self.day("2026-09-01", .max, .greatestFiniteMagnitude)])
        let b = self.source(.claude, [self.day("2026-09-01", 1, .greatestFiniteMagnitude)])
        let history = History(sources: [a, b], now: self.now, displayTimeZone: .gmt)
        #expect(history.months.first?.total.tokens == nil)
        #expect(history.months.first?.total.estimate == nil)
        let rows = [self.day("2026-09-01", .max, 1), self.day("2026-09-02", 1, 2)]
        let daily = MidasCostPresentation(snapshot: self.source(.codex, rows).snapshot, period: .all, now: self.now)
        #expect(daily.totalTokens == nil)
        let duplicate = MidasCostPresentation(
            snapshot: self.source(.codex, rows + [rows[0]]).snapshot, period: .all, now: self.now)
        #expect(duplicate.days.count == 1)
        #expect(duplicate.totalTokens == 1)
    }

    @Test @MainActor func panelOpensHistoryAndProviderLinksRemainScoped() {
        let navigation = MidasNavigationState()
        navigation.showUsage(nil)
        #expect(navigation.showsHistory)
        navigation.showUsage(.codex)
        #expect(!navigation.showsHistory)
        #expect(navigation.provider == .codex)
    }

    @Test @MainActor func renderCombinedHistoryWhenRequested() throws {
        guard let output = ProcessInfo.processInfo.environment["MIDAS_HISTORY_PREVIEW"] else { return }
        try FileManager.default.createDirectory(atPath: output, withIntermediateDirectories: true)
        let providers: [UsageProvider] = [.codex, .claude, .cursor, .gemini, .meta, .localInference]
        let sources = providers.enumerated().map { index, provider in
            var rows: [Entry] = []
            for month in 1...9 {
                for day in 1...(month == 9 ? 12 : 28) {
                    let base = [5, 4, 7, 8, 6, 11, 10, 14, 17][month - 1]
                    let tokens = base * (112_000_000 / (index + 1)) + day * 37231
                    rows.append(self.day(
                        String(format: "2026-%02d-%02d", month, day),
                        tokens,
                        Double(tokens) * 0.00000085))
                }
            }
            return self.source(provider, rows)
        }
        let history = History(sources: sources, now: self.now, displayTimeZone: .gmt)
        for (name, width, dark, expanded) in [
            ("light", 690, false, false),
            ("dark", 690, true, true),
            ("estimates", 690, false, true),
            ("narrow", 450, false, true),
        ] {
            let size = NSSize(width: width + 48, height: expanded ? 940 : 770)
            let view = MidasCombinedHistoryView(
                history: history,
                scope: "Across devices · UTC",
                costs: name == "estimates",
                expandedID: expanded ? "2026-09" : nil)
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
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
            let bitmap = try #require(hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds))
            hosting.cacheDisplay(in: hosting.bounds, to: bitmap)
            let png = try #require(bitmap.representation(using: .png, properties: [:]))
            try png.write(to: URL(fileURLWithPath: output).appendingPathComponent("monthly-\(name).png"))
        }
    }
}
