import AppKit
import CodexBarCore
import Foundation
import Testing
@testable import CodexBar

struct MidasCursorPresentationTests {
    private let now = Date(timeIntervalSince1970: 1_788_523_200)

    @Test func dashboardPoolsRemainIndependentQuotaRows() throws {
        let snapshot = self.cursorSnapshot().toUsageSnapshot()
        let model = try self.presentation(snapshot)
        #expect(model.name == "Grok Bot")
        #expect(model.provider.rawValue == "cursor")
        #expect(model.plan?.contains("Cursor") != true)
        #expect(model.hero?.remainingPercent == 70)
        #expect(model.metrics.first { $0.id == "cursor-pool-models" }?.remainingPercent == 80)
        #expect(model.metrics.first { $0.id == "cursor-pool-other" }?.remainingPercent == 55)
        #expect(model.metrics.first { $0.id == "cursor-grok-bot" }?.remainingPercent == 20)
        #expect(model.metrics.first { $0.id == "cursor-grok-bot" }?.resetText != nil)
    }

    @Test func overviewPinsTheDashboardTrioLikeClaude() throws {
        let model = try self.presentation(self.cursorSnapshot().toUsageSnapshot())
        let overview = MidasAccountQuotaLayout.overviewMetrics(model)

        #expect(overview.map(\.id) == [
            MidasCursorLimits.cursorModelsID,
            MidasCursorLimits.otherModelsID,
            MidasCursorLimits.grokBotID,
        ])
        #expect(overview.map(\.title) == ["First-party models", "Other Models", "Grok Bot weekly"])
        #expect(overview.map(\.valueText) == ["80% left", "55% left", "20% left"])
        #expect(overview[0].resetsAt == self.now.addingTimeInterval(20 * 86400))
        #expect(overview[2].resetsAt == self.now.addingTimeInterval(86400))
        #expect(overview[2].helpText?.contains("weekly") == true)
        // Total stays the headline (menu-bar ring) and remains available in details.
        #expect(model.hero?.id == "primary")
        #expect(model.name == "Grok Bot")
        #expect(model.provider.rawValue == "cursor")
        #expect(model.plan?.contains("Cursor") != true)
        #expect(model.hero?.remainingPercent == 70)
        #expect(MidasAccountQuotaLayout.allMetrics(model).contains { $0.id == "primary" })
    }

    @Test func overviewFallsBackToTotalWhenPoolsAreUnreported() throws {
        var status = self.cursorSnapshot(cursorModels: nil, otherModels: nil)
        var overview = try MidasAccountQuotaLayout.overviewMetrics(self.presentation(status.toUsageSnapshot()))
        #expect(overview.map(\.id) == ["primary", MidasCursorLimits.grokBotID])
        #expect(overview.last?.title == "Grok Bot weekly")

        status = self.cursorSnapshot(grokUsed: nil)
        overview = try MidasAccountQuotaLayout.overviewMetrics(self.presentation(status.toUsageSnapshot()))
        #expect(overview.map(\.id) == [MidasCursorLimits.cursorModelsID, MidasCursorLimits.otherModelsID])
    }

    @Test func grokBotTrialIsLabeledAsATrial() throws {
        let status = self.cursorSnapshot(grokTrialEndsAt: self.now.addingTimeInterval(5 * 86400))
        let overview = try MidasAccountQuotaLayout.overviewMetrics(self.presentation(status.toUsageSnapshot()))
        let grok = try #require(overview.last)
        #expect(grok.title == "Grok Bot trial")
        #expect(grok.resetsAt == nil)
        #expect(grok.resetText?.hasPrefix("Trial ends") == true)
        #expect(MidasAccountQuotaLayout.resetLine(grok, includesWindow: false).hasPrefix("Trial ends"))
    }

    @Test func exhaustedOtherModelsAndGrokBotAllStayOnTheOverview() throws {
        // The reported layout: Other Models used up, First-party models mostly free, Grok Bot partly used.
        let status = self.cursorSnapshot(cursorModels: 5, otherModels: 100, grokUsed: 30)
        let overview = try MidasAccountQuotaLayout.overviewMetrics(self.presentation(status.toUsageSnapshot()))
        #expect(overview.map(\.title) == ["First-party models", "Other Models", "Grok Bot weekly"])
        #expect(overview.map(\.valueText) == ["95% left", "0% left", "70% left"])
        #expect(overview.last?.iconAssetName == MidasCursorLimits.grokBotIconAssetName)
    }

    @Test func unavailableGrokBotStaysPinnedWithoutInventingUsage() throws {
        let status = self.cursorSnapshot(grokUsed: nil, grokUnavailable: "HTTP 500")
        let model = try self.presentation(status.toUsageSnapshot())
        let overview = MidasAccountQuotaLayout.overviewMetrics(model)

        #expect(overview.map(\.id) == [
            MidasCursorLimits.cursorModelsID,
            MidasCursorLimits.otherModelsID,
            MidasCursorLimits.grokBotID,
        ])
        let grok = try #require(overview.last)
        #expect(grok.title == "Grok Bot weekly")
        #expect(grok.valueText == "Unavailable")
        #expect(!grok.isExhausted)
        #expect(grok.iconAssetName == MidasCursorLimits.grokBotIconAssetName)
        #expect(MidasAccountQuotaLayout.resetLine(grok, includesWindow: false).contains("retrying"))
        #expect(grok.helpText?.contains("didn't return") == true)
        // An unavailable reading never becomes Cursor's headline.
        #expect(model.hero?.id == "primary")
    }

    @Test func otherUnavailableRowsAreStillHidden() throws {
        let snapshot = UsageSnapshot(
            primary: RateWindow(usedPercent: 30, windowMinutes: nil, resetsAt: nil, resetDescription: nil),
            secondary: nil,
            extraRateWindows: [NamedRateWindow(
                id: MidasCursorLimits.otherModelsID,
                title: "Other Models",
                window: RateWindow(usedPercent: 0, windowMinutes: nil, resetsAt: nil, resetDescription: nil),
                usageKnown: false)],
            updatedAt: self.now)
        let model = try self.presentation(snapshot)
        #expect(!model.metrics.contains { $0.id == MidasCursorLimits.otherModelsID })
    }

    @Test func lastKnownGrokBotIsKeptUntilItsWeeklyReset() throws {
        let previous = self.cursorSnapshot().toUsageSnapshot()
        let failed = self.cursorSnapshot(grokUsed: nil, grokUnavailable: "timed out").toUsageSnapshot()

        let retained = UsageStore.retainingCursorGrokBot(failed, previous: previous, now: self.now)
        let grok = try #require(MidasAccountQuotaLayout.overviewMetrics(self.presentation(retained)).last)
        #expect(grok.title == "Grok Bot weekly")
        #expect(grok.valueText == "20% left")
        #expect(grok.isLastKnown)
        #expect(MidasAccountQuotaLayout.resetLine(grok, includesWindow: false, now: self.now).hasSuffix("last known"))

        // Retaining again keeps a single marker.
        let again = UsageStore.retainingCursorGrokBot(failed, previous: retained, now: self.now)
        #expect(again.extraRateWindows?.first { $0.id == MidasCursorLimits.grokBotID }?.title
            == "Grok Bot (last known)")
    }

    @Test func lastKnownGrokBotIsNotCarriedAcrossResetsAccountsOrPlans() {
        let previous = self.cursorSnapshot().toUsageSnapshot()
        let failed = self.cursorSnapshot(grokUsed: nil, grokUnavailable: "timed out").toUsageSnapshot()
        func grok(_ snapshot: UsageSnapshot) -> NamedRateWindow? {
            snapshot.extraRateWindows?.first { $0.id == MidasCursorLimits.grokBotID }
        }

        // The week rolled over.
        let afterReset = UsageStore.retainingCursorGrokBot(
            failed, previous: previous, now: self.now.addingTimeInterval(2 * 86400))
        #expect(grok(afterReset)?.usageKnown == false)

        // Another Cursor account.
        let otherAccount = self.cursorSnapshot(grokUsed: nil, grokUnavailable: "timed out", email: "other@example.com")
        #expect(grok(UsageStore.retainingCursorGrokBot(
            otherAccount.toUsageSnapshot(), previous: previous, now: self.now))?.usageKnown == false)

        // A fresh reading or a plan without Grok Bot is never replaced.
        let fresh = self.cursorSnapshot(grokUsed: 50).toUsageSnapshot()
        #expect(grok(UsageStore.retainingCursorGrokBot(fresh, previous: previous, now: self.now))?
            .window.usedPercent == 50)
        let notIncluded = self.cursorSnapshot(grokUsed: nil).toUsageSnapshot()
        #expect(grok(UsageStore.retainingCursorGrokBot(notIncluded, previous: previous, now: self.now)) == nil)

        // Trials have no weekly reset to bound them.
        let trial = self.cursorSnapshot(grokTrialEndsAt: self.now.addingTimeInterval(5 * 86400)).toUsageSnapshot()
        #expect(grok(UsageStore.retainingCursorGrokBot(failed, previous: trial, now: self.now))?.usageKnown == false)
    }

    @MainActor @Test func grokBotMarkRendersAsAVisibleTemplateImage() throws {
        let image = try #require(MidasProviderLogoLoader.templateImage(
            named: MidasCursorLimits.grokBotIconAssetName,
            size: 64))
        #expect(image.isTemplate)
        let bitmap = try #require(image.tiffRepresentation.flatMap(NSBitmapImageRep.init(data:)))
        var occupied = 0
        for y in 0..<bitmap.pixelsHigh {
            for x in 0..<bitmap.pixelsWide {
                let alpha = bitmap.colorAt(x: x, y: y)?.alphaComponent ?? 0
                if alpha > 0.01 { occupied += 1 }
                if x == 0 || y == 0 || x == bitmap.pixelsWide - 1 || y == bitmap.pixelsHigh - 1 {
                    #expect(alpha < 0.01, "Grok mark has a clipped edge")
                }
            }
        }
        // The bot's circular face has two transparent eyes, distinct from the generic Grok slash.
        #expect(occupied > bitmap.pixelsWide * bitmap.pixelsHigh / 3)
        for (x, y) in [(0.54, 0.375), (0.72, 0.29)] {
            let eye = bitmap.colorAt(x: Int(x * Double(bitmap.pixelsWide)), y: Int(y * Double(bitmap.pixelsHigh)))
            #expect((eye?.alphaComponent ?? 1) < 0.1)
        }
        #expect(MidasProviderLogoLoader.templateImage(named: "MidasLogo-missing", size: 13) == nil)
    }

    @Test func modelSpendShareNeverMasqueradesAsRemainingQuota() throws {
        let model = try self.presentation(self.cursorSnapshot().toUsageSnapshot())
        #expect(model.metrics.contains { $0.id == "cursor-models" } == false)
        #expect(model.notes.contains { $0.contains("68% First-party models") && $0.contains("32% Other Models") })
    }

    @Test func modelMixOnlySnapshotHasAnInformativeSummaryWithoutInventingQuota() throws {
        let snapshot = UsageSnapshot(
            primary: nil,
            secondary: nil,
            extraRateWindows: [
                NamedRateWindow(
                    id: "cursor-models",
                    title: "Models",
                    window: RateWindow(
                        usedPercent: 68,
                        windowMinutes: nil,
                        resetsAt: nil,
                        resetDescription: nil)),
            ],
            updatedAt: self.now)
        let model = try self.presentation(snapshot)
        #expect(model.hero == nil)
        #expect(model.metrics.isEmpty)
        #expect(model.summary.contains("68% First-party models"))
    }

    @Test func legacyRequestQuotaKeepsTheActualCount() throws {
        let snapshot = UsageSnapshot(
            primary: RateWindow(
                usedPercent: 69.4,
                windowMinutes: 43200,
                resetsAt: nil,
                resetDescription: nil),
            secondary: nil,
            cursorRequests: CursorRequestUsage(
                used: 347,
                limit: 500),
            updatedAt: self.now)
        let model = try self.presentation(snapshot)
        #expect(model.hero?.title == "Requests")
        #expect(model.notes.contains { $0.contains("347 / 500") })
    }

    @Test func cursorDailyEstimatesAndMeteredConsumptionStaySeparate() {
        let snapshot = self.costSnapshot(
            rows: [self.costDay(
                "2026-09-04",
                cost: 1.25)],
            metered: 0.40)
        let model = MidasCostPresentation(
            snapshot: snapshot,
            period: .week,
            now: self.now)
        #expect(model.costLabel == "API-equivalent value")
        #expect(model.totalCost == 1.25)
        #expect(model.meteredTotal == 0.40)
        #expect(model.models.first?.cost == 1.25)
        #expect(model.currency == "USD")
        #expect(model.explanation.contains("not a bill"))
    }

    @Test func meteredOnlySnapshotCannotFillTheDailyEstimateTotal() {
        let model = MidasCostPresentation(
            snapshot: self.costSnapshot(
                rows: [],
                metered: 0.40),
            period: .week,
            now: self.now)
        #expect(model.totalCost == nil)
        #expect(model.meteredTotal == 0.40)
        #expect(model.days.isEmpty)
    }

    @Test func missingModelPricesRemainUnavailable() {
        let model = MidasCostPresentation(
            snapshot: self.costSnapshot(
                rows: [self.costDay(
                    "2026-09-04",
                    cost: nil)],
                metered: nil),
            period: .all,
            now: self.now)
        #expect(model.models.first?.cost == nil)
        #expect(model.totalCost == nil)
        #expect(model.models.first?.tokens == 120)
    }

    private func presentation(_ snapshot: UsageSnapshot) throws -> MidasProviderPresentation {
        let card = try UsageMenuCardView.Model.make(.init(
            provider: .cursor,
            metadata: #require(ProviderDefaults.metadata[.cursor]),
            snapshot: snapshot,
            credits: nil,
            creditsError: nil,
            dashboard: nil,
            dashboardError: nil,
            tokenSnapshot: nil,
            tokenError: nil,
            account: AccountInfo(
                email: nil,
                plan: nil),
            isRefreshing: false,
            lastError: nil,
            usageBarsShowUsed: false,
            resetTimeDisplayStyle: .countdown,
            tokenCostUsageEnabled: false,
            showOptionalCreditsAndExtraUsage: true,
            hidePersonalInfo: false,
            now: self.now))
        return .make(
            provider: .cursor,
            card: card,
            snapshot: snapshot,
            tokenSnapshot: nil,
            isRefreshing: false,
            isStale: false)
    }

    private func cursorSnapshot(
        cursorModels: Double? = 20,
        otherModels: Double? = 45,
        grokUsed: Double? = 80,
        grokTrialEndsAt: Date? = nil,
        grokUnavailable: String? = nil,
        email: String = "fixture@example.com") -> CursorStatusSnapshot
    {
        CursorStatusSnapshot(
            planPercentUsed: 30,
            planUsedUSD: 15,
            planLimitUSD: 50,
            onDemandUsedUSD: 0,
            onDemandLimitUSD: nil,
            teamOnDemandUsedUSD: nil,
            teamOnDemandLimitUSD: nil,
            billingCycleStart: self.now.addingTimeInterval(-10 * 86400),
            billingCycleEnd: self.now.addingTimeInterval(20 * 86400),
            membershipType: "pro",
            accountEmail: email,
            accountName: nil,
            rawJSON: nil,
            cursorModelUsedUSD: 68,
            nonCursorModelUsedUSD: 32,
            cursorModelsUsedPercent: cursorModels,
            otherModelsUsedPercent: otherModels,
            grokBotWeeklyUsedPercent: grokUsed,
            grokBotWeeklyReset: grokTrialEndsAt == nil ? self.now.addingTimeInterval(86400) : nil,
            grokBotTrialEndsAt: grokTrialEndsAt,
            grokBotUnavailableReason: grokUnavailable)
    }

    private func costDay(
        _ date: String,
        cost: Double?) -> CostUsageDailyReport.Entry
    {
        .init(
            date: date,
            inputTokens: 100,
            outputTokens: 20,
            totalTokens: 120,
            requestCount: 1,
            costUSD: cost,
            modelsUsed: ["example-model"],
            modelBreakdowns: [
                .init(
                    modelName: "example-model",
                    costUSD: cost,
                    totalTokens: 120,
                    requestCount: 1),
            ])
    }

    private func costSnapshot(
        rows: [CostUsageDailyReport.Entry],
        metered: Double?) -> CostUsageTokenSnapshot
    {
        .init(
            sessionTokens: nil,
            sessionCostUSD: nil,
            last30DaysTokens: nil,
            last30DaysCostUSD: nil,
            historyDays: 30,
            meteredCostUSD: metered,
            costProvenance: .mixed,
            daily: rows,
            updatedAt: self.now)
    }
}
