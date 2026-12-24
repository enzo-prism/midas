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
