import Foundation
import Testing
@testable import CodexBar
@testable import CodexBarCore

struct CursorUnifiedWeeklyPlanTests {
    private static let weekMinutes = 7 * 24 * 60
    private static let weeklyReset = Date(timeIntervalSince1970: 1_794_900_000)
    private static let cycleEnd = Date(timeIntervalSince1970: 1_796_083_200)

    private static func snapshot(
        membershipType: String,
        unified: Bool,
        weeklyUsed: Double?,
        planName: String? = nil,
        unavailable: String? = nil) -> CursorStatusSnapshot
    {
        CursorStatusSnapshot(
            planPercentUsed: 0,
            planUsedUSD: 0,
            planLimitUSD: 553.95,
            onDemandUsedUSD: 0,
            onDemandLimitUSD: nil,
            teamOnDemandUsedUSD: nil,
            teamOnDemandLimitUSD: nil,
            billingCycleStart: self.cycleEnd.addingTimeInterval(-30 * 86400),
            billingCycleEnd: self.cycleEnd,
            membershipType: membershipType,
            accountEmail: "person@example.com",
            accountName: nil,
            rawJSON: nil,
            cursorModelsUsedPercent: weeklyUsed,
            grokBotWeeklyUsedPercent: weeklyUsed,
            grokBotWeeklyReset: weeklyUsed == nil ? nil : self.weeklyReset,
            grokBotUnavailableReason: unavailable,
            isUnifiedWeeklyPlan: unified,
            unifiedPlanName: planName)
    }

    @Test
    func `unified plan headlines the weekly pool instead of the empty monthly plan`() throws {
        let usage = Self.snapshot(membershipType: "unified_ultra", unified: true, weeklyUsed: 11, planName: "Ultra")
            .toUsageSnapshot()

        let primary = try #require(usage.primary)
        #expect(primary.usedPercent == 11)
        #expect(primary.windowMinutes == Self.weekMinutes)
        #expect(primary.resetsAt == Self.weeklyReset)
        // The duplicate pool row (monthly reset) and the separate Grok Bot row are gone.
        #expect(usage.extraRateWindows?.contains { $0.id == "cursor-pool-models" } != true)
        #expect(usage.extraRateWindows?.contains { $0.id == "cursor-grok-bot" } != true)
        #expect(usage.identity?.loginMethod == "Cursor Ultra")

        let orbit = try #require(MidasOrbitQuota.make(provider: .cursor, snapshot: usage))
        #expect(orbit.title == "Weekly limit")
        #expect(orbit.remainingPercent == 89)
        #expect(orbit.resetsAt == Self.weeklyReset)
    }

    @Test
    func `unified plan without a weekly reading is unknown, not a full allowance`() {
        let usage = Self.snapshot(
            membershipType: "unified_ultra",
            unified: true,
            weeklyUsed: nil,
            unavailable: "timeout").toUsageSnapshot()

        #expect(usage.primary == nil)
        #expect(MidasOrbitQuota.make(provider: .cursor, snapshot: usage) == nil)
        // The unavailable Grok Bot row stays so the last known weekly reading can be kept.
        #expect(usage.extraRateWindows?.first { $0.id == "cursor-grok-bot" }?.usageKnown == false)
        #expect(usage.identity?.loginMethod == "Cursor Ultra")
    }

    @Test
    func `legacy monthly plans keep the monthly total and their pool rows`() throws {
        let usage = Self.snapshot(membershipType: "pro", unified: false, weeklyUsed: 40).toUsageSnapshot()

        let primary = try #require(usage.primary)
        #expect(primary.usedPercent == 0)
        #expect(primary.resetsAt == Self.cycleEnd)
        #expect(usage.extraRateWindows?.contains { $0.id == "cursor-pool-models" } == true)
        #expect(usage.extraRateWindows?.contains { $0.id == "cursor-grok-bot" } == true)
        #expect(MidasOrbitQuota.make(provider: .cursor, snapshot: usage)?.title == "Monthly limit")
    }

    @Test
    func `unified detection prefers the dashboard flag and falls back to the membership type`() throws {
        let json = #"{"usagePercent":11.07,"hasNonZeroIncludedLimit":true,"isUnified":true,"cursorPlanName":"Ultra"}"#
        let status = try JSONDecoder().decode(CursorSandUsageStatus.self, from: Data(json.utf8))
        #expect(status.isUnified == true)
        #expect(status.cursorPlanName == "Ultra")

        #expect(CursorStatusProbe.isUnifiedPlan(membershipType: "pro", sandStatus: status))
        #expect(CursorStatusProbe.isUnifiedPlan(membershipType: "unified_ultra", sandStatus: nil))
        #expect(!CursorStatusProbe.isUnifiedPlan(membershipType: "pro", sandStatus: nil))
        #expect(!CursorStatusProbe.isUnifiedPlan(
            membershipType: "unified_ultra",
            sandStatus: CursorSandUsageStatus(isUnified: false)))
    }

    @Test
    func `unified plan retains last known weekly primary when sand usage fails transiently`() throws {
        let previous = Self.snapshot(
            membershipType: "unified_ultra",
            unified: true,
            weeklyUsed: 34,
            planName: "Ultra").toUsageSnapshot()
        let failed = Self.snapshot(
            membershipType: "unified_ultra",
            unified: true,
            weeklyUsed: nil,
            planName: "Ultra",
            unavailable: "HTTP 503").toUsageSnapshot()

        let retained = UsageStore.retainingCursorGrokBot(
            failed,
            previous: previous,
            now: Self.weeklyReset.addingTimeInterval(-3600))
        let primary = try #require(retained.primary)
        #expect(primary.usedPercent == 34)
        #expect(primary.resetsAt == Self.weeklyReset)
        #expect(retained.cursorWeeklyUsage?.isLastKnown == true)
        #expect(retained.extraRateWindows?.contains { $0.id == "cursor-grok-bot" } != true)

        // Once the weekly reset has passed, stale usage is not carried forward.
        let expired = UsageStore.retainingCursorGrokBot(
            failed,
            previous: previous,
            now: Self.weeklyReset.addingTimeInterval(60))
        #expect(expired.primary == nil)
        #expect(expired.extraRateWindows?.first { $0.id == "cursor-grok-bot" }?.usageKnown == false)
    }

    @Test
    func `expected account email matching is case-insensitive and rejects mismatches`() {
        #expect(CursorStatusProbe.matchesExpectedAccountEmail("Person@Example.com", expected: "person@example.com"))
        #expect(!CursorStatusProbe.matchesExpectedAccountEmail("other@example.com", expected: "person@example.com"))
        #expect(!CursorStatusProbe.matchesExpectedAccountEmail(nil, expected: "person@example.com"))
        #expect(CursorStatusProbe.matchesExpectedAccountEmail("person@example.com", expected: nil))
    }

    private static let dashboard = """
    {"availability":"available","monthlyUsage":{"usedCents":11,"limitCents":null,"resetsAt":"2099-02-01T00:00:00Z"},
     "weeklyIncludedUsage":{"usedCents":"4191","budgetCents":55395,"resetsAt":"2099-01-05T03:19:37.658Z"},
     "weeklyIncludedUsageByProduct":[{"product":"cursor","cents":"2130"},
       {"product":"grok-bot","cents":1705},{"product":"bugbot","cents":356}]}
    """

    private static func probe(dashboard: String = Self.dashboard) -> CursorStatusProbe {
        let stub = ProviderHTTPTransportHandler { request in
            let url = try #require(request.url)
            let cookie = request.value(forHTTPHeaderField: "Cookie") ?? ""
            let valid = cookie == "WorkosCursorSessionToken=fresh"
            let body: String
            let status: Int
            if url.path == "/api/auth/me" {
                status = 200
                body = valid ? #"{"email":"Person@example.com"}"# :
                    (cookie.contains("other") ? #"{"email":"other@example.com"}"# : "{}")
            } else if !valid {
                #expect(cookie.contains("expired"))
                status = 401
                body = "{}"
            } else {
                status = 200
                switch url.path {
                case "/api/usage-summary":
                    body = #"{"membershipType":"unified_ultra","individualUsage":{"plan":{"used":0,"limit":55395}}}"#
                case "/api/dashboard/v2/usage-status":
                    #expect(url.query == "scope=user")
                    body = dashboard
                case "/api/dashboard/v2/query-daily-usage":
                    body = #"{"availability":"available","series":[]}"#
                case "/api/dashboard/get-sand-usage-status":
                    body = #"{"usagePercent":22,"includedLimitZero":false,"isUnified":true,"cursorPlanName":"Plus"}"#
                default:
                    body = "{}"
                }
            }
            let response = try #require(HTTPURLResponse(
                url: url, statusCode: status, httpVersion: nil, headerFields: nil))
            return (Data(body.utf8), response)
        }
        var probe = CursorStatusProbe(browserDetection: BrowserDetection(), urlSession: stub)
        probe.recoveryHeaders = {
            [
                "WorkosCursorSessionToken=other",
                "WorkosCursorSessionToken=unknown",
                "WorkosCursorSessionToken=fresh; analytics=ignored; WorkosCursorRefreshToken=excluded",
            ]
        }
        return probe
    }

    private actor Accepted {
        var header: String?
        func record(_ header: String) {
            self.header = header
        }
    }

    @Test
    func recoversVerifiedAccountAndProjectsSharedWeeklyUsage() async throws {
        let accepted = Accepted()
        let snap = try await Self.probe().fetch(
            cookieHeaderOverride: "WorkosCursorSessionToken=expired",
            fallbackToBrowserOnAuthFailure: true,
            expectedAccountEmail: "person@example.com",
            onAcceptedCookieHeader: { await accepted.record($0) })
        #expect(await accepted.header == "WorkosCursorSessionToken=fresh")
        let usage = snap.toUsageSnapshot()
        let primary = try #require(usage.primary)
        #expect(abs(primary.usedPercent - 7.5657) < 0.001)
        #expect(primary.windowMinutes == Self.weekMinutes)
        #expect(usage.extraRateWindows == nil)
        #expect(usage.providerCost?.used == 0.11)
        #expect(usage.providerCost?.resetsAt != primary.resetsAt)
        let weekly = try #require(usage.cursorWeeklyUsage)
        #expect(weekly.products.map(\.name) == ["Grok Build", "Grok Bot", "Bugbot"])
        #expect(abs(weekly.products.reduce(0) { $0 + $1.usedPercent } - primary.usedPercent) < 1e-8)
        let decoded = try JSONDecoder().decode(UsageSnapshot.self, from: JSONEncoder().encode(usage))
        #expect(decoded.withIdentity(usage.identity).cursorWeeklyUsage == weekly)
        let item = MidasProviderPresentation.make(
            provider: .cursor,
            card: nil,
            snapshot: usage,
            tokenSnapshot: nil,
            isRefreshing: false,
            isStale: false)
        #expect(item.cursorWeeklyBreakdown?.contains("Grok Build") == true)
        #expect(item.cursorWeeklyBreakdown?.contains("Grok Bot") == true)
        #expect(item.orbitQuota?.remainingPercent == primary.remainingPercent)
    }

    @Test
    func insufficientDashboardDataFallsBackToWeeklyAllowance() async throws {
        for json in [
            "{}",
            Self.dashboard.replacingOccurrences(of: "55395", with: "0"),
            Self.dashboard.replacingOccurrences(of: "2099-01-05", with: "2000-01-05"),
        ] {
            let snap = try await Self.probe(dashboard: json).fetchWithManualCookies("WorkosCursorSessionToken=fresh")
            #expect(snap.grokBotWeeklyUsedPercent == 22)
            #expect(snap.weeklyUsage == nil)
        }
        let badSplit = Self.dashboard.replacingOccurrences(of: "1705", with: "500")
        let snap = try await Self.probe(dashboard: badSplit).fetchWithManualCookies("WorkosCursorSessionToken=fresh")
        #expect(snap.planPercentUsed > 7)
        #expect(snap.weeklyUsage?.breakdown == nil)
    }

    @Test
    func recoveryRequiresVerifiedOwnershipForUsageAndHistory() async throws {
        let probe = Self.probe()
        let report = try await probe.fetchCostReport(
            since: Date(),
            until: Date(),
            cookieHeaderOverride: "WorkosCursorSessionToken=expired",
            fallbackToBrowserOnAuthFailure: true,
            expectedAccountEmail: "person@example.com")
        #expect(report.accountEmail == "Person@example.com")
        for email in [nil, "unrelated@example.com"] {
            await #expect(throws: CursorStatusProbeError.self) {
                try await probe.fetch(
                    cookieHeaderOverride: "WorkosCursorSessionToken=expired",
                    fallbackToBrowserOnAuthFailure: true,
                    expectedAccountEmail: email)
            }
            await #expect(throws: CursorStatusProbeError.self) {
                try await probe.fetchCostReport(
                    since: Date(),
                    until: Date(),
                    cookieHeaderOverride: "WorkosCursorSessionToken=expired",
                    fallbackToBrowserOnAuthFailure: true,
                    expectedAccountEmail: email)
            }
        }
    }
}
