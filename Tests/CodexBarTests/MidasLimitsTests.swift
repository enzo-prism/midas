import CodexBarCore
import Foundation
import Testing
@testable import CodexBar

struct MidasLimitsTests {
    let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func window(_ used: Double, _ minutes: Int, _ seconds: Double?) -> RateWindow {
        RateWindow(
            usedPercent: used,
            windowMinutes: minutes,
            resetsAt: seconds.map(self.now.addingTimeInterval),
            resetDescription: "Tomorrow")
    }

    private func item(_ primary: RateWindow?, _ secondary: RateWindow? = nil, stale: Bool = false)
        -> MidasProviderPresentation
    {
        MidasProviderPresentation.make(
            provider: .codex,
            card: nil,
            snapshot: UsageSnapshot(primary: primary, secondary: secondary, updatedAt: self.now),
            tokenSnapshot: nil,
            isRefreshing: false,
            isStale: stale)
    }

    private func limits(_ item: MidasProviderPresentation) -> MidasLimits {
        MidasLimits(providers: [.codex], presentation: { _ in item }, accounts: { _ in [] }, hidePersonalInfo: false)
    }

    @Test func realWindowsOnlyAndIndependentSorting() throws {
        let item = self.item(self.window(20, 300, 7200), self.window(88, 10080, 172_800))
        let limits = self.limits(item)
        let byTime = limits.schedule(at: self.now, order: .reset)
        #expect(byTime.current.map(\.id.window) == ["primary", "secondary"])
        let low = limits.schedule(at: self.now, order: .low)
        #expect(low.current.map(\.metric.remainingPercent) == [12, 80])
        #expect(low.next?.id.window == "primary")
        #expect(limits.schedule(at: self.now, order: .high).current.map(\.metric.remainingPercent) == [80, 12])
        let session = try #require(byTime.current.first)
        #expect(session.budget(self.now) == "40% / hour")
        #expect(byTime.current.last?.budget(self.now) == "6% / day")
        #expect(session.countdown(self.now.addingTimeInterval(60)) == "in 1h 59m")
        #expect(self.limits(self.item(nil)).entries.isEmpty)
    }

    @Test func lastKnownLimitsFollowTheChosenOrder() {
        let limits = self.limits(self.item(
            self.window(88, 300, 7200), self.window(20, 10080, 172_800), stale: true))
        func order(_ order: MidasLimits.Order) -> [String] {
            limits.schedule(at: self.now, order: order).outdated.map(\.id.window)
        }
        #expect(order(.reset) == ["primary", "secondary"])
        #expect(order(.low) == ["primary", "secondary"])
        #expect(order(.high) == ["secondary", "primary"])
    }

    @Test func expiredStaleAndUnknownAreNeverRecommended() throws {
        let item = self.item(self.window(99.9, 300, 60), self.window(100, 10080, nil))
        let limits = self.limits(item)
        let first = try #require(limits.schedule(at: self.now, order: .reset).next)
        #expect(first.metric.valueText == "<1% left")
        #expect(first.budget(self.now) == nil)
        let expired = limits.schedule(at: self.now.addingTimeInterval(60), order: .reset)
        #expect(expired.next == nil)
        #expect(expired.outdated.first?.id.window == "primary")
        #expect(expired.current.first?.metric.isExhausted == true)
        #expect(expired.current.first?.countdown(self.now) == "No reset time")
        #expect(limits.schedule(at: self.now.addingTimeInterval(901), order: .low).current.isEmpty)
        let stale = self.limits(self.item(nil, self.window(22, 10080, 86400), stale: true))
        #expect(stale.schedule(at: self.now, order: .reset).next == nil)
        #expect(stale.entries.first?.budget(self.now) == nil)
    }

    @Test func accountRowsAreScopedDeduplicatedAndSearchRespectsPrivacy() {
        let accounts = [
            MidasAccountPresentation(
                id: "a",
                isPrimary: true,
                presentation: self.item(nil, self.window(5, 10080, 86400)),
                displayName: "Home"),
            MidasAccountPresentation(
                id: "b",
                isPrimary: false,
                presentation: self.item(nil, self.window(6, 10080, 86400)),
                displayName: "Work"),
        ]
        func make(_ hidden: Bool) -> MidasLimits {
            MidasLimits(
                providers: [.codex, .codex],
                presentation: { _ in
                    Issue.record("Must not read provider-wide usage when Codex accounts exist")
                    return self.item(nil)
                },
                accounts: { _ in accounts },
                hidePersonalInfo: hidden)
        }
        let visible = make(false)
        #expect(visible.entries.count == 2)
        #expect(visible.schedule(at: self.now, order: .reset, search: "woRK").next?.metric.remainingPercent == 94)
        let hidden = make(true)
        #expect(hidden.entries.map(\.account) == ["Account 1", "Account 2"])
        #expect(hidden.schedule(at: self.now, order: .reset, search: "work").current.isEmpty)
        #expect(hidden.schedule(at: self.now, order: .reset, search: "account 2").next?.id.account == "b")
    }

    @Test func weeklyInPrimaryAndMonthlyInSecondaryRetainTheirOwnTiming() {
        let weekly = self.limits(self.item(self.window(10, 10080, 86400)))
        #expect(weekly.entries.count == 1)
        #expect(weekly.entries.first?.budget(self.now) == "90% / day")
        let monthly = self.limits(self.item(nil, self.window(20, 43200, 864_000)))
        #expect(monthly.entries.map(\.id.window) == [MidasOrbitQuota.codexMonthlyID])
        #expect(monthly.entries.first?.budget(self.now) == "8% / day")
    }

    @Test @MainActor func limitsNavigationResetsPreviousHistoryAndProvider() {
        let navigation = MidasNavigationState()
        navigation.showUsage(.claude)
        navigation.showLimits()
        #expect(navigation.provider == nil && navigation.section == .limits && !navigation.showsHistory)
        navigation.showUsage(nil)
        #expect(navigation.showsHistory && navigation.section == .analytics)
    }
}

extension MidasLimitsTests {
    @Test func filterCannotTurnAStaleReadingIntoCurrentCapacity() {
        let item = self.item(self.window(100, 300, 97), self.window(90, 10080, nil))
        let limits = self.limits(item)
        let active = limits.schedule(at: self.now, order: .high)
        #expect(active.low.map(\.metric.remainingPercent) == [10, 0])
        #expect(active.week(at: self.now).map(\.count).reduce(0, +) == 1)
        let expired = limits.schedule(at: self.now.addingTimeInterval(97), order: .low)
        #expect(expired.matching(.low).current.map(\.id.window) == ["secondary"])
        #expect(expired.matching(.low).outdated.isEmpty)
        #expect(expired.matching(.lastKnown).outdated.map(\.id.window) == ["primary"])
        #expect(expired.matching(.lastKnown).current.isEmpty)
        #expect(expired.week(at: self.now).flatMap(\.segments).isEmpty)
        #expect(expired.next == nil)
        let old = limits.schedule(at: self.now.addingTimeInterval(901), order: .low)
        #expect(old.low.isEmpty)
        #expect(old.matching(.all).outdated.count == 2)
    }

    @Test func resetWeekUsesLocalCalendarDaysAcrossBothClockChanges() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/Los_Angeles"))
        for (month, day, hours) in [(3, 8, 23), (11, 1, 25)] {
            let today = try #require(calendar.date(from: DateComponents(year: 2026, month: month, day: day)))
            let midnight = today.addingTimeInterval(Double(hours * 3600))
            let item = self.item(
                self.window(75, 300, midnight.timeIntervalSince(self.now) - 1),
                self.window(85, 10080, midnight.timeIntervalSince(self.now)))
            let schedule = MidasLimits.Schedule(current: self.limits(item).entries, outdated: [])
            let days = schedule.week(at: today, calendar: calendar)
            #expect(days.map(\.count) == [1, 1, 0, 0, 0, 0, 0])
            #expect(days[1].id == midnight)
            #expect(schedule.matching(.day(midnight), calendar: calendar).current.map(\.id.window) == ["secondary"])
        }
    }

    @Test func aResetBelongsToOneDayAndOnlyTheChosenAccountsOtherWindowsAppear() throws {
        let item = self.item(self.window(5, 300, 120), self.window(100, 10080, 8 * 86400))
        let accounts = ["one", "two"].map { id in
            MidasAccountPresentation(id: id, isPrimary: id == "one", presentation: item, displayName: "Personal")
        }
        let limits = MidasLimits(
            providers: [.codex],
            presentation: { _ in item },
            accounts: { _ in accounts },
            hidePersonalInfo: true)
        let schedule = limits.schedule(at: self.now, order: .high)
        let days = schedule.week(at: self.now)
        #expect(days.map(\.count).reduce(0, +) == 2)
        let day = try #require(days.first { !$0.segments.isEmpty })
        #expect(day.segments.map(\.count) == [2])
        #expect(day.segments.map(\.id) == [.codex])
        let filtered = schedule.matching(.day(day.id))
        #expect(filtered.current.count == 2)
        let entry = try #require(filtered.current.first)
        let related = limits.related(to: entry.id)
        #expect(related.map(\.id.account) == [entry.id.account])
        #expect(related.map(\.id.window) == ["secondary"])
        #expect(related.first?.metric.isExhausted == true)
        #expect(limits.related(to: .init(provider: .claude, account: entry.id.account, window: "primary")).isEmpty)
        #expect(limits.related(to: .init(provider: .codex, account: nil, window: "primary")).isEmpty)
    }

    @Test func ticksIncludeResetAndAgeBoundariesWithoutSecondPolling() throws {
        let limits = self.limits(self.item(self.window(99, 300, 13), self.window(50, 10080, 600)))
        let clock = MidasLimitClock(limits)
        let ticks = Array(clock.entries(from: self.now, mode: .normal).prefix(20))
        #expect(ticks.contains(self.now.addingTimeInterval(13)))
        #expect(ticks.contains(self.now.addingTimeInterval(901)))
        #expect(ticks == Array(Set(ticks)).sorted())
        #expect(try #require(ticks.last) > self.now.addingTimeInterval(960))
    }
}

extension MidasLimitsTests {
    @Test func comparisonRequiresTheSameProviderWindowAndCurrentReadings() throws {
        func account(_ id: String, _ used: Double, _ minutes: Int, stale: Bool = false) -> MidasAccountPresentation {
            MidasAccountPresentation(
                id: id,
                isPrimary: id == "selected",
                presentation: self.item(self.window(used, minutes, 60), stale: stale),
                displayName: id)
        }
        let accounts = [
            account("selected", 80, 300),
            account("stale", 0, 300, stale: true),
            account("different", 0, 120),
            account("lower", 99, 300),
            account("higher", 10, 300),
        ]
        let limits = MidasLimits(
            providers: [.codex],
            presentation: { _ in self.item(nil) },
            accounts: { _ in accounts },
            hidePersonalInfo: false)
        let first = try #require(limits.entries.first)
        #expect(limits.comparable(to: first, at: self.now).map(\.account) == ["higher", "lower"])
        #expect(limits.comparable(to: first, at: self.now.addingTimeInterval(60)).isEmpty)
        let unscoped = try #require(self.limits(self.item(self.window(10, 300, 120))).entries.first)
        #expect(limits.comparable(to: unscoped, at: self.now).isEmpty)
    }
}
