import CodexBarCore
import Foundation
import Testing
@testable import CodexBar

struct MidasCrownMotionTests {
    private let fixture = MidasAnalyticsTests()

    @Test @MainActor func pointerExitFromAnotherSourceCannotEraseHoverOrPin() {
        let focus = MidasCrownFocus()
        focus.toggle(.codex)
        focus.pinnedDay = self.fixture.date("2026-12-02")
        focus.point(.legend, .claude, inside: true)
        focus.point(.card, .claude, inside: true)
        focus.point(.legend, .claude, inside: false)
        #expect(focus.selected == .claude)
        focus.point(.card, .claude, inside: false)
        #expect(focus.selected == .codex)
        focus.point(.sidebar, .gemini, inside: true)
        focus.leave()
        #expect(focus.selected == .codex)
        #expect(focus.pinnedDay != nil)
        focus.toggle(.codex)
        #expect(focus.selected == nil)
        focus.clear()
        #expect(focus.pinnedDay == nil)
    }

    @Test func monthKeepsGapsIndependentZerosAndAccountCoverage() throws {
        let rows = [
            self.fixture.row("2026-02-28", 800),
            self.fixture.row("2026-03-01", 0, price: 0),
            self.fixture.row("2026-03-03", 14, provider: .claude, price: nil),
            self.fixture.row("2026-03-04", 22, price: 1.25),
            self.fixture.row("2026-03-04", 38, provider: .claude, price: 2),
            self.fixture.row("2026-03-05", 900),
        ]
        let report = MidasInsights(rows: rows, today: self.fixture.date("2026-03-04"))
        let series = try #require(MidasCrownSeries(report: report, period: .currentMonth))
        #expect(series.days.count == 4)
        #expect(series.peakUSD == 3.25)
        #expect(series.peakTokens == 60)
        #expect(series.days[0].total.usd == 0)
        #expect(series.days[1].total.usd == nil)
        #expect(series.value(series.days[2], provider: .codex, costs: false) == "No record")
        #expect(series.value(series.days[2], provider: .claude, costs: false) == "14 tokens")
        #expect(series.value(series.days[2], provider: nil, costs: false).contains("partial"))
        #expect(series.value(series.days[2], provider: nil, costs: true) == "No record")
        #expect(series.value(series.days[3], provider: nil, costs: false) == "60 tokens")
        #expect(series.spark(.codex) == [0, nil, nil, 1])
        #expect(series.spark(.gemini).allSatisfy { $0 == nil })
    }

    @Test func dailyHistoryExcludesBilledRowsAndNeverMixesCurrencies() throws {
        let date = "2026-10-01"
        let row = self.fixture.row(date, 17)
        let other = MidasDayRecord(
            scope: row.scope,
            provider: .claude,
            day: date,
            tokens: 4,
            estimate: 15,
            billed: nil,
            currency: "EUR",
            partial: false,
            provenance: "test",
            updated: row.updated,
            models: [])
        let bill = MidasDayRecord(
            scope: row.scope,
            provider: .gemini,
            day: date,
            tokens: 12,
            estimate: nil,
            billed: 40,
            currency: "USD",
            partial: false,
            provenance: "test",
            updated: row.updated,
            models: [])
        let report = MidasInsights(rows: [row, other, bill], today: self.fixture.date(date))
        let series = try #require(MidasCrownSeries(report: report, period: .rolling30Days))
        #expect(!series.hasCosts)
        #expect(series.hasTokens)
        #expect(!series.providers.contains(.gemini))
        #expect(series.peakTokens == 21)
        #expect(series.days.count == 30)
        #expect(series.value(series.days[29], provider: nil, costs: true) == "Unavailable")
        #expect(MidasCrownSeries(report: report, period: .month(year: 2026, month: 8)) == nil)
        #expect(MidasCrownSeries(report: report, period: .month(year: 2026, month: 12)) == nil)
    }

    @Test func cursorStaysInsideLeapMonth() throws {
        let report = MidasInsights(
            rows: [self.fixture.row("2024-02-29", 12)], today: self.fixture.date("2024-03-02"))
        let series = try #require(MidasCrownSeries(report: report, period: .month(year: 2024, month: 2)))
        #expect(series.days.count == 29)
        #expect(series.index(nil, moving: -1) == 28)
        #expect(series.index(nil, moving: 1) == 0)
        #expect(series.index(series.days[0].id, moving: -1) == 0)
        #expect(series.index(series.days[28].id, moving: 1) == 28)
        #expect(series.index(series.days[27].id, moving: 1) == 28)
    }

    @Test func refillNeedsTwoReadingsAcrossTheSameReset() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        func reading(
            _ percent: Double,
            at time: Double,
            reset: Double?,
            stale: Bool = false,
            account: String = "one",
            window: String = "week",
            provider: UsageProvider = .codex)
            -> MidasMeterReading
        {
            MidasMeterReading(
                id: .init(provider: provider, account: account, window: window),
                updated: now.addingTimeInterval(time),
                reset: reset.map(now.addingTimeInterval),
                percent: percent,
                stale: stale)
        }
        let old = reading(4, at: -180, reset: -30)
        let new = reading(98, at: -10, reset: 300)
        #expect(new.confirmsRefill(from: old, now: now))
        #expect(!new.confirmsRefill(from: new, now: now))
        #expect(!new.confirmsRefill(from: reading(4, at: -180, reset: nil), now: now))
        #expect(!new.confirmsRefill(from: reading(4, at: -180, reset: 30), now: now))
        #expect(!new.confirmsRefill(from: reading(4, at: -180, reset: -30, stale: true), now: now))
        let invalid = [
            reading(98, at: -10, reset: 300, stale: true),
            reading(98, at: -10, reset: 300, account: "two"),
            reading(98, at: -10, reset: 300, window: "session"),
            reading(98, at: -10, reset: 300, provider: .claude),
            reading(98, at: -10, reset: nil),
            reading(98, at: -10, reset: -30),
            reading(98, at: -31, reset: 300),
            reading(98, at: 1, reset: 300),
            reading(4, at: -10, reset: 300),
            reading(0, at: -10, reset: 300),
            reading(.nan, at: -10, reset: 300),
        ]
        for item in invalid {
            #expect(!item.confirmsRefill(from: old, now: now))
        }
        #expect(!reading(98, at: -10, reset: 3000).confirmsRefill(from: old, now: now.addingTimeInterval(1000)))
    }
}
