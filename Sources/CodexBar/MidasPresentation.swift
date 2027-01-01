import CodexBarCore
import Foundation
import Observation

@MainActor
@Observable
final class MidasNavigationState {
    var provider: UsageProvider?
    enum Section { case analytics, limits, value, data }
    var section: Section = .analytics
    var showsHistory = false

    func showLimits() {
        self.provider = nil
        self.showsHistory = false
        self.section = .limits
    }

    func showUsage(_ provider: UsageProvider?) {
        self.provider = provider
        self.section = .analytics
        self.showsHistory = provider == nil
    }
}

struct MidasActions {
    let refresh: () -> Void
    let settings: () -> Void
    let accounts: (UsageProvider) -> Void
    let openUsage: (UsageProvider?) -> Void
    let legacyMenu: () -> Void
    let quit: () -> Void
    var keepOpen: (Bool) -> Void = { _ in }
    var retryProvider: ((UsageProvider) -> Void)?
    var openOverview: () -> Void = {}
    var openLimits: () -> Void = {}
    var checkForUpdates: () -> Void = {}
    var accountPresentations: (UsageProvider) -> [MidasAccountPresentation] = { _ in [] }
    var menuBarAccountPresentations: (UsageProvider) -> [MidasAccountPresentation] = { _ in [] }
}

struct MidasQuotaMetric: Identifiable {
    let id: String
    let title: String
    let remainingPercent: Double
    let resetText: String?
    let helpText: String?
    var resetsAt: Date?
    /// Replaces the percentage when the reading is unavailable; such a row has no bar.
    var statusText: String?
    /// Bundled template mark shown before the title (for example Grok Bot).
    var iconAssetName: String?
    /// A previous reading kept through a refresh that did not return one.
    var isLastKnown = false
    /// Only actual rate windows participate in the reset schedule.
    var rateWindow: RateWindow?

    var valueText: String {
        if let statusText { return statusText }
        if self.remainingPercent > 0, self.remainingPercent < 0.5 { return "<1% left" }
        return "\(Int(self.remainingPercent.rounded()))% left"
    }

    var isExhausted: Bool {
        self.statusText == nil && self.remainingPercent <= 0
    }

    func retitled(_ title: String, helpText: String? = nil) -> Self {
        var copy = Self(
            id: self.id,
            title: title,
            remainingPercent: self.remainingPercent,
            resetText: self.resetText,
            helpText: helpText ?? self.helpText)
        copy.resetsAt = self.resetsAt
        copy.statusText = self.statusText
        copy.iconAssetName = self.iconAssetName
        copy.isLastKnown = self.isLastKnown
        copy.rateWindow = self.rateWindow
        return copy
    }

    static func make(_ metric: UsageMenuCardView.Model.Metric) -> Self? {
        if metric.statusText != nil {
            // Only Cursor's Grok Bot keeps a row while its reading is unavailable, so it stays in the overview.
            guard metric.id == MidasCursorLimits.grokBotID else { return nil }
            var unavailable = Self(
                id: metric.id,
                title: metric.title,
                remainingPercent: 0,
                resetText: nil,
                helpText: nil)
            unavailable.statusText = "Unavailable"
            return unavailable
        }
        guard metric.percent.isFinite else { return nil }
        let remaining = metric.percentStyle == .left ? metric.percent : 100 - metric.percent
        return Self(
            id: metric.id,
            title: metric.title,
            remainingPercent: min(100, max(0, remaining)),
            resetText: metric.resetText,
            helpText: metric.helpText)
    }
}

/// Claude-style usage bar for a provider with no reported quota (Meta).
/// Meta publishes no plan limit, so the busiest comparable recorded window is
/// the baseline: the fill is how much of it is left, draining as usage grows
/// like every other provider's bar. Copy always names that baseline so the
/// estimate is never mistaken for a provider-reported quota.
struct MidasActivityMetric: Identifiable {
    let id: String
    let title: String
    let tokens: Int
    let requests: Int
    let sharePercent: Double
    let remainingPercent: Double
    let remainingTokens: Int
    let comparisonTokens: Int
    let comparisonLabel: String
    let hasBaseline: Bool

    var valueText: String {
        guard self.hasBaseline else { return "\(UsageFormatter.tokenCountString(self.tokens)) tokens" }
        return "\(Int(self.remainingPercent.rounded()))% left"
    }

    var detailText: String {
        guard self.hasBaseline else {
            var text = "No recorded baseline yet"
            if self.requests > 0 {
                text += " · \(UsageFormatter.tokenCountString(self.requests)) requests"
            }
            return text
        }
        var text = "\(UsageFormatter.tokenCountString(self.tokens)) of "
            + "\(UsageFormatter.tokenCountString(self.comparisonTokens)) tokens used"
            + " · \(UsageFormatter.tokenCountString(self.remainingTokens)) left"
            + " · vs \(self.comparisonLabel)"
        if self.requests > 0 {
            text += " · \(UsageFormatter.tokenCountString(self.requests)) requests"
        }
        return text
    }

    static func make(_ window: MetaActivityWindow) -> Self {
        Self(
            id: window.id,
            title: window.title,
            tokens: window.tokens,
            requests: window.requests,
            sharePercent: window.sharePercent,
            remainingPercent: window.remainingPercent,
            remainingTokens: window.remainingTokens,
            comparisonTokens: window.comparisonTokens,
            comparisonLabel: window.comparisonLabel,
            hasBaseline: window.hasBaseline)
    }
}

/// A value and its accounting meaning travel together, so the UI cannot imply a billing receipt.
struct MidasSpendPresentation {
    let title: String
    let value: String
    let period: String
    var detail: String
    let updatedAt: Date
    let amount: Double
    let currency: String
    let secondaryValue: String?
    let secondaryLabel: String?
    var isEstimate: Bool = false
    var coverageNote: String?
    /// Vendor-billed organization spend. Shown per provider, never added to the estimate total.
    var isBilled: Bool = false

    var isDisplayable: Bool {
        self.isEstimate || self.isBilled
    }

    var accessibilityTitle: String {
        self.isBilled ? "Billed API spend" : "Estimated inference spend"
    }

    static func make(provider: UsageProvider, snapshot: CostUsageTokenSnapshot?) -> Self? {
        guard let snapshot else { return nil }
        let recorded = Self.valid(snapshot.last30DaysCostUSD)
        let metered = Self.valid(snapshot.meteredCostUSD)
        guard let amount = recorded ?? metered else { return nil }
        let onlyMetered = recorded == nil && metered != nil
        let provenance = onlyMetered ? CostProvenance.vendorMetered : CostProvenance.forWindow(
            snapshot: snapshot.costProvenance, hasWindowCosts: true, includesMetered: false)
        let title: String
        var detail: String
        switch provenance {
        case .listPriceEstimate:
            title = provider == .localInference ? "API-equivalent value" : "Token spend (API rates)"
            detail = switch provider {
            case .localInference:
                "Recorded DGX Spark inference at \(DGXSparkPricing.hostedProviderName) API rates "
                    + "for the verified model. "
                    + "A hosted-value comparison, not a bill or hardware operating cost."
            case .meta:
                "Model-tier price estimate from local Muse activity; not a bill."
            case .claude:
                "Claude Code activity on this Mac at Anthropic API rates, including cache writes and reads, "
                    + "fast mode, US-only inference, and web searches; an estimate, not a bill."
            case .gemini:
                "Gemini activity on this Mac at Google Gemini API rates, including cached reads; "
                    + "an estimate, not a bill."
            default:
                "API-rate value of recorded usage; an estimate, not a bill."
            }
        case .vendorMetered:
            title = "Provider-metered usage"
            detail = "Consumption reported by the provider; plan deductions are not necessarily cash charges."
        case .mixed:
            title = "Recorded usage value"
            detail = "Mixed provider metering and API-rate estimates; not billed spend."
        case .vendorBilled:
            title = "Billed API spend"
            detail = "Charges from the provider's organization cost report. Shown separately from estimates."
            if provider == .anthropic {
                detail += " Claude Code sessions billed to this organization can also appear in Claude's usage value."
            }
        case .unknown:
            title = "Recorded usage value"
            detail = "The source does not establish pricing provenance. This value is not a billing receipt."
        }
        let secondaryAmount: Double?
        let secondaryLabel: String?
        if provider == .meta, let equivalent = Self.valid(snapshot.last30DaysAPIEquivalentCostUSD) {
            secondaryAmount = equivalent
            secondaryLabel = "Standard API-equivalent value"
        } else if !onlyMetered, let metered {
            secondaryAmount = metered
            secondaryLabel = "Provider-metered consumption"
        } else {
            secondaryAmount = nil
            secondaryLabel = nil
        }
        let period = snapshot.historyLabel ?? (snapshot.historyDays > 0
            ? "Last \(snapshot.historyDays) days" : "Reported period")
        return Self(
            title: title,
            value: provider == .localInference ? MidasCostPresentation.money(amount, currency: snapshot.currencyCode) :
                amount.formatted(.currency(code: snapshot.currencyCode)),
            period: period,
            detail: detail,
            updatedAt: snapshot.updatedAt,
            amount: amount,
            currency: snapshot.currencyCode,
            secondaryValue: secondaryAmount?.formatted(.currency(code: snapshot.currencyCode)),
            secondaryLabel: secondaryLabel,
            isEstimate: provenance == .listPriceEstimate,
            isBilled: provenance == .vendorBilled)
    }

    private static func valid(_ amount: Double?) -> Double? {
        guard let amount, amount.isFinite, amount >= 0 else { return nil }
        return amount
    }
}

/// Read-only adaptation of the existing, account-sanitized card and semantic quota projection.
struct MidasProviderPresentation {
    /// Each vendor's own name for its saved resets.
    var resetCreditsLabel: String {
        self.provider == .claude ? "Limit resets" : "Reset credits"
    }

    let provider: UsageProvider
    let name: String
    let account: String
    let plan: String?
    let hero: MidasQuotaMetric?
    let metrics: [MidasQuotaMetric]
    /// Recorded-activity bars for providers without a quota (Meta); empty otherwise.
    var activityMetrics: [MidasActivityMetric] = []
    var orbitQuota: MidasQuotaMetric?
    let resetCreditsText: String?
    let resetCreditsHelp: String?
    let freshness: String
    let error: String?
    let placeholder: String?
    let notes: [String]
    let financialSummary: String?
    let financialLabel: String?
    var cursorWeeklyBreakdown: String?
    var compactCreditBalance: String?
    var activitySummary: String?
    var cloudUsage: MidasCloudUsagePresentation?
    var spend: MidasSpendPresentation?
    var spendUnavailableReason: String?
    /// Fixed rolling-window local inference; cloud spend may follow a different selected period.
    var dgxSpark: MidasDGXSparkPresentation?
    let isRefreshing: Bool
    let isStale: Bool
    let updatedAt: Date?

    var creditBalance: String? {
        self.provider == .higgsfield ? self.financialSummary : nil
    }

    var summary: String {
        if let hero { return "\(hero.valueText) · \(hero.title)" }
        if self.provider == .codex { return "Weekly usage unavailable" }
        if self.provider == .cursor, self.financialSummary == nil,
           let mix = self.notes.first(where: { $0.hasPrefix("Model spend mix:") })
        {
            return mix
        }
        return self.activitySummary ?? self.financialSummary ?? self.placeholder ?? "Usage unavailable"
    }

    // Adapter contract keeps the existing sources explicit at the controller boundary.
    // swiftlint:disable:next function_parameter_count
    static func make(
        provider: UsageProvider,
        card: UsageMenuCardView.Model?,
        snapshot: UsageSnapshot?,
        tokenSnapshot: CostUsageTokenSnapshot?,
        isRefreshing: Bool,
        isStale: Bool) -> Self
    {
        if provider == .localInference {
            return self.localInference(tokenSnapshot: tokenSnapshot, isRefreshing: isRefreshing)
        }
        // Meta's card rows are recorded activity, not quota; they surface as activityMetrics below.
        var quotaMetrics = card?.metrics
            .filter { provider != .cursor || $0.id != "cursor-models" }
            .filter { provider != .meta || !$0.id.hasPrefix("meta-activity-") }
            .compactMap(MidasQuotaMetric.make) ?? []
        if provider == .codex, let snapshot {
            let projection = CodexConsumerProjection.make(
                surface: .menuBar,
                context: .init(
                    snapshot: snapshot,
                    rawUsageError: nil,
                    liveCredits: nil,
                    rawCreditsError: nil,
                    liveDashboard: nil,
                    rawDashboardError: nil,
                    dashboardAttachmentAuthorized: false,
                    dashboardRequiresLogin: false,
                    now: snapshot.updatedAt))
            quotaMetrics.removeAll { $0.id == "primary" }
            if let session = projection.rateWindow(for: .session), session.usedPercent.isFinite {
                quotaMetrics.insert(MidasQuotaMetric(
                    id: "primary",
                    title: "Session",
                    remainingPercent: min(100, max(0, session.remainingPercent)),
                    resetText: card?.metrics.first(where: { $0.id == "primary" })?.resetText ?? session.resetsAt.map {
                        "Resets \(UsageFormatter.resetCountdownDescription(from: $0, now: Date()))"
                    } ?? session.resetDescription,
                    helpText: session.resetsAt?.formatted(date: .complete, time: .shortened),
                    resetsAt: session.resetsAt,
                    rateWindow: session), at: 0)
            }
        }
        if provider == .claude {
            quotaMetrics = MidasClaudeLimits.arrange(quotaMetrics, snapshot: snapshot)
        }
        if provider == .gemini {
            quotaMetrics = MidasGeminiLimits.arrange(quotaMetrics, snapshot: snapshot)
        }
        if UsageMenuCardView.Model.countDetailProviders.contains(provider) {
            quotaMetrics = MidasCreditCounts.annotate(quotaMetrics, card: card)
        }
        if provider == .cursor {
            quotaMetrics = MidasCursorLimits.arrange(quotaMetrics, snapshot: snapshot)
        }
        for index in quotaMetrics.indices {
            let id = quotaMetrics[index].id
            let window: RateWindow? = switch id {
            case "primary": provider == .codex ? quotaMetrics[index].rateWindow : snapshot?.primary
            case "secondary": snapshot?.secondary
            case "tertiary": snapshot?.tertiary
            default: snapshot?.extraRateWindows?.first { $0.id == id }?.window
            }
            if let window {
                quotaMetrics[index].resetsAt = window.resetsAt
                quotaMetrics[index].rateWindow = window
            }
        }
        var hero: MidasQuotaMetric?
        if provider == .codex,
           let quota = MidasOrbitQuota.make(provider: provider, snapshot: snapshot)
        {
            let monthly = quota.id == MidasOrbitQuota.codexMonthlyID
            hero = MidasQuotaMetric(
                id: quota.id,
                title: monthly ? "This month" : "This week",
                remainingPercent: quota.remainingPercent,
                resetText: monthly ? quota.resetText
                    : card?.metrics.first(where: { $0.id == "secondary" })?.resetText ?? quota.resetText,
                helpText: quota.helpText,
                resetsAt: quota.resetsAt,
                rateWindow: quota.rateWindow)
            if monthly {
                // The API's monthly primary/secondary window is neither a session nor a weekly quota.
                quotaMetrics.removeAll { $0.id == "primary" || $0.id == "secondary" }
            }
        } else {
            // An unavailable reading (no percentage) never becomes the headline or menu-bar ring.
            hero = provider == .codex ? nil : quotaMetrics.first { $0.statusText == nil }
        }
        // A provider's setup hint is not a measured balance or usage summary.
        let creditsText = card?.creditsText == ProviderDefaults.metadata[provider]?.creditsHint
            ? nil : card?.creditsText
        let financialSummary = provider == .higgsfield
            ? snapshot?.higgsfieldBalanceText : card?.providerCost?.spendLine ?? creditsText
        let resetCredits = card?.metrics.first { $0.id == "codex-reset-credits" }
        let scopedResets = provider == .codex ? snapshot?.codexResetCredits : nil
        let claudeExtras = provider == .claude ? snapshot?.claudeUsageExtras : nil
        let claudeResets = claudeExtras?.limitResets.flatMap { $0.eligible || !$0.grants.isEmpty ? $0 : nil }
        let unknownQuotaNotes: [String] = provider == .codex ? (card?.metrics.compactMap { metric in
            guard metric.id != "codex-reset-credits", let status = metric.statusText else { return nil }
            return "\(metric.title): \(status)"
        } ?? []) : []
        let providerNotes = Self.supplementalNotes(provider: provider, card: card)
        let error: String? = card?.subtitleStyle == .error ? card?.subtitleText : nil
        let freshness: String = if isRefreshing {
            snapshot == nil ? "Refreshing…" : "Refreshing · showing last update"
        } else if isStale {
            "Last known usage · refresh needed"
        } else {
            card?.subtitleText ?? "Waiting for first update"
        }
        let weekly = provider == .cursor ? snapshot?.cursorWeeklyUsage : nil
        let shared = provider == .cursor && snapshot?.primary?.windowMinutes == 7 * 24 * 60
        var result = Self(
            provider: provider,
            name: shared ? "Grok Build & Bot" : card?.providerName ?? ProviderDefaults.metadata[provider]?
                .displayName ?? provider.rawValue,
            account: card?.email ?? "",
            plan: card?.planText,
            hero: hero,
            metrics: quotaMetrics.filter { $0.id != hero?.id },
            orbitQuota: MidasOrbitQuota.make(provider: provider, snapshot: snapshot),
            resetCreditsText: scopedResets
                .map { CodexResetCreditFormatting.countText(snapshot: $0) }
                ?? claudeResets.map { ClaudeUsageExtrasFormatting.limitResetsCountText($0) }
                ?? resetCredits?.statusText,
            resetCreditsHelp: scopedResets.map { CodexResetCreditFormatting.tooltipText(snapshot: $0) }
                ?? claudeResets.map { ClaudeUsageExtrasFormatting.limitResetsHelpText($0) }
                ?? resetCredits?.helpText,
            freshness: freshness,
            error: error,
            placeholder: provider == .codex ? "Weekly usage unavailable" : card?.placeholder,
            notes: (card?.usageNotes ?? []) + unknownQuotaNotes + providerNotes
                + (claudeExtras.map(ClaudeUsageExtrasFormatting.noteLines) ?? []),
            financialSummary: financialSummary,
            financialLabel: card?.providerCost?.title ?? (creditsText == nil ? nil : "Credits"),
            cursorWeeklyBreakdown: weekly?.breakdown,
            activitySummary: provider == .meta
                ? Self.activitySummary(tokenSnapshot) ?? Self.metaSnapshotActivity(snapshot) : nil,
            spend: MidasSpendPresentation.make(provider: provider, snapshot: tokenSnapshot),
            isRefreshing: isRefreshing,
            isStale: isStale || weekly?.isLastKnown == true,
            updatedAt: snapshot?.updatedAt)
        if provider == .higgsfield, financialSummary != nil, let balance = snapshot?.higgsfieldCredits {
            let amount = balance.formatted(.number.notation(.compactName).precision(.significantDigits(1...4)))
            result.compactCreditBalance = "\(amount) cr"
        }
        if provider == .meta, snapshot?.metaUsage == nil {
            // Real plan windows (snapshot.metaUsage) render as quota metrics above;
            // recorded-activity bars are only the fallback when none was observed.
            result.activityMetrics = Self.metaActivityMetrics(snapshot: snapshot, tokenSnapshot: tokenSnapshot)
        }
        return result
    }

    private static func localInference(
        tokenSnapshot: CostUsageTokenSnapshot?,
        isRefreshing: Bool) -> Self
    {
        let spark = MidasDGXSparkPresentation.make(snapshot: tokenSnapshot)
        return Self(
            provider: .localInference,
            name: "DGX Spark",
            account: "",
            plan: nil,
            hero: nil,
            metrics: [],
            resetCreditsText: nil,
            resetCreditsHelp: nil,
            freshness: spark.freshnessText,
            error: nil,
            placeholder: "Waiting for Spark’s first sync",
            notes: [],
            financialSummary: nil,
            financialLabel: nil,
            activitySummary: spark.tokens.map { "\($0.formatted()) recorded tokens · Last 30 days" },
            spend: MidasSpendPresentation.make(provider: .localInference, snapshot: tokenSnapshot),
            dgxSpark: spark,
            isRefreshing: isRefreshing,
            isStale: spark.isStale,
            updatedAt: tokenSnapshot?.updatedAt)
    }

    /// Meta bars come from the recorded-activity snapshot when present, else from the
    /// token history backing the spend estimate (which follows the selected usage scope).
    private static func metaActivityMetrics(
        snapshot: UsageSnapshot?,
        tokenSnapshot: CostUsageTokenSnapshot?) -> [MidasActivityMetric]
    {
        if let tokenSnapshot, !tokenSnapshot.daily.isEmpty,
           let derived = MetaActivitySnapshot(tokenSnapshot: tokenSnapshot)
        {
            return derived.windows.map(MidasActivityMetric.make)
        }
        if let activity = snapshot?.metaActivity, activity.hasActivity {
            return activity.windows.map(MidasActivityMetric.make)
        }
        if let tokenSnapshot, let derived = MetaActivitySnapshot(tokenSnapshot: tokenSnapshot) {
            return derived.windows.map(MidasActivityMetric.make)
        }
        return []
    }

    private static func supplementalNotes(provider: UsageProvider, card: UsageMenuCardView.Model?) -> [String] {
        guard provider == .cursor else { return [] }
        var notes = card?.metrics.compactMap { metric in
            metric.detailText.map { "\(metric.title): \($0)" }
        } ?? []
        if let mix = card?.metrics.first(where: { $0.id == "cursor-models" }),
           mix.statusText == nil, mix.percent.isFinite
        {
            let share = min(100, max(0, mix.percentStyle == .used ? mix.percent : 100 - mix.percent))
            let cursor = Int(share.rounded())
            notes.append("Model spend mix: \(cursor)% First-party models · \(100 - cursor)% Other Models")
        }
        return notes
    }

    private static func activitySummary(_ snapshot: CostUsageTokenSnapshot?) -> String? {
        guard let snapshot else { return nil }
        if let tokens = snapshot.last30DaysTokens, tokens >= 0 {
            let period = snapshot.historyLabel ?? (snapshot.historyDays > 0
                ? "Last \(snapshot.historyDays) days" : "Reported period")
            return "\(UsageFormatter.tokenCountString(tokens)) tokens · \(period)"
        }
        if let tokens = snapshot.sessionTokens, tokens >= 0 {
            return "\(UsageFormatter.tokenCountString(tokens)) tokens · Session"
        }
        return nil
    }

    /// Meta's quota-shaped legacy windows carry token descriptions, never percentages.
    private static func metaSnapshotActivity(_ snapshot: UsageSnapshot?) -> String? {
        if let text = snapshot?.secondary?.resetDescription, text.hasSuffix(" last 7d") {
            return "\(text.dropLast(" last 7d".count)) tokens · Last 7 days"
        }
        if let text = snapshot?.primary?.resetDescription, text.hasSuffix(" today") {
            return "\(text.dropLast(" today".count)) tokens · Today"
        }
        return nil
    }
}

/// Quota is account-owned; provider-level token history must never be repeated per account.
struct MidasAccountPresentation: Identifiable {
    let id: String
    let isPrimary: Bool
    let presentation: MidasProviderPresentation
    var displayName: String?
}

/// Cursor's overview mirrors its usage dashboard (cursor.com/dashboard/usage): the Cursor Models and
/// Other Models monthly pools plus the Grok Bot weekly allowance. Total stays the provider headline
/// (menu-bar ring) and remains in details; accounts without pool data fall back to Total.
enum MidasCursorLimits {
    static let cursorModelsID = "cursor-pool-models"
    static let otherModelsID = "cursor-pool-other"
    static let grokBotID = "cursor-grok-bot"
    static let grokBotWeeklyTitle = "Grok Bot weekly"
    static let grokBotTrialTitle = "Grok Bot trial"
    static let grokBotIconAssetName = "ProviderIcon-cursor"
    static let poolIDs = [cursorModelsID, otherModelsID]

    static func arrange(_ metrics: [MidasQuotaMetric], snapshot: UsageSnapshot? = nil) -> [MidasQuotaMetric] {
        metrics.map { metric in
            if metric.id == "primary", snapshot?.cursorWeeklyUsage?.isLastKnown == true {
                var retained = metric
                retained.isLastKnown = true
                return retained
            }
            if metric.id == self.cursorModelsID { return metric.retitled("First-party models") }
            guard metric.id == self.grokBotID else { return metric }
            let lowered = metric.title.lowercased()
            let isTrial = lowered.contains("trial")
            let helpText = if metric.statusText != nil {
                "The last refresh didn't return Grok Bot usage. Midas will try again automatically."
            } else if lowered.contains("last known") {
                "Showing the last known Grok Bot usage until the weekly reset."
            } else if isTrial {
                "The Grok Bot trial ends on this date."
            } else {
                "The weekly Grok Bot allowance is separate from the monthly model pools."
            }
            var result = metric.retitled(isTrial ? self.grokBotTrialTitle : self.grokBotWeeklyTitle, helpText: helpText)
            result.iconAssetName = self.grokBotIconAssetName
            result.isLastKnown = lowered.contains("last known")
            return result
        }
    }

    /// Pinned overview bars in dashboard order; `nil` when the account reports none of them.
    static func pinned(_ metrics: [MidasQuotaMetric]) -> [MidasQuotaMetric]? {
        let byID = Dictionary(metrics.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let pools = self.poolIDs.compactMap { byID[$0] }
        let monthly = pools.isEmpty ? Array(metrics.prefix(1).filter { $0.id != self.grokBotID }) : pools
        let pinned = monthly + [byID[self.grokBotID]].compactMap(\.self)
        return pinned.isEmpty ? nil : pinned
    }
}

/// Claude's overview shows the 5-hour and all-models weekly limits; model-specific limits stay in details.
/// Accounts without a 5-hour limit (verified Ultra, since 2026-10-30) report no primary window and show the
/// weekly limit alone. Labels still follow window length for older snapshots whose primary slot carried a
/// weekly window.
enum MidasClaudeLimits {
    static let fiveHourTitle = "5-hour limit"
    static let weeklyTitle = "Weekly limit"
    static let noFiveHourLimitHelp = "This Claude plan has no 5-hour limit. Only the weekly limits apply."
    static let limitIDs: Set<String> = ["primary", "secondary"]
    /// Server `limits[]` rows of kind `weekly_scoped`, from the OAuth, web, and CLI sources.
    static let modelWeeklyIDPrefix = "claude-weekly-scoped-"
    private static let weekMinutes = 7 * 24 * 60

    static func isPinned(_ id: String) -> Bool {
        self.limitIDs.contains(id)
    }

    static func isModelWeekly(_ id: String) -> Bool {
        id.hasPrefix(self.modelWeeklyIDPrefix)
    }

    /// "Fable only" (Claude's own label) becomes "Fable weekly limit".
    static func modelWeeklyTitle(_ sourceTitle: String) -> String {
        var model = sourceTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if model.lowercased().hasSuffix(" only") { model = String(model.dropLast(" only".count)) }
        model = model.trimmingCharacters(in: .whitespacesAndNewlines)
        return model.isEmpty ? self.weeklyTitle : "\(model) weekly limit"
    }

    static func arrange(_ metrics: [MidasQuotaMetric], snapshot: UsageSnapshot?) -> [MidasQuotaMetric] {
        var session = metrics.first { $0.id == "primary" }
        var weekly = metrics.first { $0.id == "secondary" }
        // Card percentages are clamped for drawing; validate the original readings before using them as quotas.
        if snapshot?.primary?.usedPercent.isFinite == false { session = nil }
        if snapshot?.secondary?.usedPercent.isFinite == false { weekly = nil }
        if let minutes = snapshot?.primary?.windowMinutes, minutes >= self.weekMinutes {
            // No 5-hour window was reported; the primary slot already carries a weekly window.
            if weekly == nil { weekly = session }
            session = nil
        }
        let weeklyHelp = snapshot != nil && snapshot?.primary == nil ? self.noFiveHourLimitHelp : nil
        let limits = [
            session?.retitled(self.fiveHourTitle),
            weekly?.retitled(self.weeklyTitle, helpText: weeklyHelp),
        ].compactMap(\.self)
        let modelLimits = metrics.filter { self.isModelWeekly($0.id) }.map { metric in
            self.modelWeekly(metric, window: snapshot?.extraRateWindows?.first { $0.id == metric.id }?.window)
        }
        let limitIDs = Set((limits + modelLimits).map(\.id))
        let extras = metrics.filter { !self.limitIDs.contains($0.id) && !limitIDs.contains($0.id) }
        return limits + modelLimits + extras
    }

    private static func modelWeekly(_ metric: MidasQuotaMetric, window: RateWindow?) -> MidasQuotaMetric {
        let title = self.modelWeeklyTitle(metric.title)
        let model = String(title.dropLast(" weekly limit".count))
        var explanation = "Claude's separate weekly limit for \(model) only. "
            + "The all-models weekly limit still applies."
        if let resetsAt = window?.resetsAt {
            explanation += " Resets \(resetsAt.formatted(date: .complete, time: .shortened))."
        }
        var result = MidasQuotaMetric(
            id: metric.id,
            title: title,
            remainingPercent: metric.remainingPercent,
            resetText: metric.resetText,
            helpText: explanation)
        result.resetsAt = window?.resetsAt ?? metric.resetsAt
        return result
    }
}

/// Gemini's overview shows its primary and secondary quota windows (e.g. 5-hour + weekly pools,
/// or Pro + Flash daily windows for Gemini CLI); per-model rows stay in provider details.
/// Credit subscriptions (ElevenLabs, Suno) are judged by exact counts, not only a percentage:
/// "Resets in 14d · 470 / 2,500 credits". Rows that never reset (voice slots) show the count alone.
enum MidasCreditCounts {
    static func annotate(
        _ metrics: [MidasQuotaMetric],
        card: UsageMenuCardView.Model?) -> [MidasQuotaMetric]
    {
        metrics.map { metric in
            guard let detail = card?.metrics.first(where: { $0.id == metric.id })?.detailText?
                .trimmingCharacters(in: .whitespacesAndNewlines),
                !detail.isEmpty
            else { return metric }
            let reset = metric.resetText?.trimmingCharacters(in: .whitespacesAndNewlines)
            let text = [reset, detail].compactMap { $0?.isEmpty == false ? $0 : nil }.joined(separator: " · ")
            var copy = MidasQuotaMetric(
                id: metric.id,
                title: metric.title,
                remainingPercent: metric.remainingPercent,
                resetText: text,
                helpText: metric.helpText)
            copy.resetsAt = metric.resetsAt
            copy.statusText = metric.statusText
            copy.iconAssetName = metric.iconAssetName
            copy.isLastKnown = metric.isLastKnown
            return copy
        }
    }
}

enum MidasGeminiLimits {
    static let fiveHourTitle = "5-hour limit"
    static let weeklyTitle = "Weekly limit"
    static let limitIDs: Set<String> = ["primary", "secondary"]
    private static let fiveHourMinutes = 5 * 60
    private static let weekMinutes = 7 * 24 * 60

    static func isPinned(_ id: String) -> Bool {
        self.limitIDs.contains(id)
    }

    static func arrange(_ metrics: [MidasQuotaMetric], snapshot: UsageSnapshot?) -> [MidasQuotaMetric] {
        let hasFiveHourPrimary = snapshot?.primary?.windowMinutes == self.fiveHourMinutes
        let hasWeeklySecondary = snapshot?.secondary?.windowMinutes == self.weekMinutes
        let usesRollingWindows = hasWeeklySecondary || (hasFiveHourPrimary && snapshot?.secondary == nil)
        guard usesRollingWindows else { return metrics }
        return metrics.map { metric in
            if metric.id == "primary", hasFiveHourPrimary {
                return metric.retitled(self.fiveHourTitle)
            }
            if metric.id == "secondary", hasWeeklySecondary {
                return metric.retitled(self.weeklyTitle)
            }
            return metric
        }
    }
}

/// Orbit always represents the provider-wide week (Cursor's billing month).
/// Named/model windows must never substitute for an unavailable overall allowance.
enum MidasOrbitQuota {
    private static let weekMinutes = 7 * 24 * 60
    static let codexMonthlyID = "codex-monthly"

    private static func codexWindow(_ snapshot: UsageSnapshot) -> (id: String, window: RateWindow)? {
        // Slot names are not duration guarantees: free accounts can return a monthly secondary window.
        // Prefer an explicit semantic week in either slot before the legacy undated secondary contract.
        let windows = [snapshot.secondary, snapshot.primary].compactMap(\.self)
        if let weekly = windows.first(where: { $0.windowMinutes == self.weekMinutes }) {
            return ("secondary", weekly)
        }
        if let weekly = snapshot.secondary, weekly.windowMinutes == nil {
            return ("secondary", weekly)
        }
        // Free accounts can report an explicit 30-day allowance instead of a weekly one.
        // Unknown durations and short sessions must never become a monthly allowance.
        guard let monthly = [snapshot.primary, snapshot.secondary].compactMap(\.self)
            .first(where: { $0.windowMinutes == 30 * 24 * 60 }) else { return nil }
        return (self.codexMonthlyID, monthly)
    }

    static func make(provider: UsageProvider, snapshot: UsageSnapshot?) -> MidasQuotaMetric? {
        guard provider != .meta, let snapshot else { return nil }
        let selected: (id: String, window: RateWindow)?
        switch provider {
        case .codex:
            selected = self.codexWindow(snapshot)
        case .claude:
            // OAuth primary may fall back to a model-only week. All-model usage is secondary.
            if let weekly = snapshot.secondary,
               weekly.windowMinutes == nil || weekly.windowMinutes == self.weekMinutes
            {
                selected = ("secondary", weekly)
            } else {
                selected = nil
            }
        case .cursor:
            // Missing billing dates retain Cursor's canonical monthly-total contract.
            // Explicit durations must describe a calendar month (allowing daylight saving changes),
            // or the week of a unified plan's shared pool.
            if let total = snapshot.primary,
               total.windowMinutes.map({
                   $0 == self.weekMinutes || ((28 * 24 * 60 - 60)...(31 * 24 * 60 + 60)).contains($0)
               }) ?? true
            {
                selected = ("primary", total)
            } else {
                selected = nil
            }
        case .gemini:
            if let weekly = snapshot.secondary,
               weekly.windowMinutes == self.weekMinutes
            {
                selected = ("secondary", weekly)
            } else {
                selected = nil
            }
        default:
            // Both the canonical label and duration must identify an overall weekly allowance.
            // Model quotas (Gemini Pro/Flash, Premium, MCP) are not provider-wide limits.
            let metadata = ProviderDefaults.metadata[provider]
            let primaryLabel = provider == .grok ? "Weekly" : metadata?.sessionLabel ?? ""
            selected = [
                ("primary", snapshot.primary, primaryLabel),
                ("secondary", snapshot.secondary, metadata?.weeklyLabel ?? ""),
            ].compactMap { id, window, label -> (String, RateWindow)? in
                guard let window, window.windowMinutes == self.weekMinutes,
                      label.lowercased().contains("week") else { return nil }
                return (id, window)
            }.first
        }
        guard let selected, selected.window.usedPercent.isFinite else { return nil }
        let window = selected.window
        return MidasQuotaMetric(
            id: selected.id,
            title: selected.id == self.codexMonthlyID
                || (provider == .cursor && window.windowMinutes != self.weekMinutes)
                ? "Monthly limit" : "Weekly limit",
            remainingPercent: min(100, max(0, window.remainingPercent)),
            resetText: window.resetsAt.map {
                "Resets \(UsageFormatter.resetCountdownDescription(from: $0, now: Date()))"
            } ?? window.resetDescription,
            helpText: window.resetsAt?.formatted(date: .complete, time: .shortened),
            resetsAt: window.resetsAt,
            rateWindow: window)
    }
}
