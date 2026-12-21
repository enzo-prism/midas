import CodexBarCore
import Foundation

extension UsageMenuCardView.Model {
    static func tokenUsageSnapshot(input: Input) -> CostUsageTokenSnapshot? {
        if usesProviderCostHistoryAsPrimaryDashboard(input.provider), input.snapshot != nil {
            return primaryCostHistorySnapshot(input: input)
        }
        return input.tokenSnapshot
    }

    static func creditsLine(
        metadata: ProviderMetadata,
        snapshot: UsageSnapshot?,
        credits: CreditsSnapshot?,
        error: String?) -> String?
    {
        guard metadata.supportsCredits else { return nil }
        if metadata.id == .higgsfield { return snapshot?.higgsfieldBalanceText }
        if metadata.id == .amp,
           let ampUsage = snapshot?.ampUsage,
           let ampCredits = self.ampCreditsLine(ampUsage)
        {
            return ampCredits
        }
        if let credits {
            return UsageFormatter.creditsString(from: credits.remaining)
        }
        if let error, !error.isEmpty {
            return error.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return L(metadata.creditsHint)
    }

    private static func ampCreditsLine(_ usage: AmpUsageDetails) -> String? {
        var lines: [String] = []
        if let individualCredits = usage.individualCredits {
            lines.append(
                "\(L("Individual credits")): \(UsageFormatter.currencyString(individualCredits, currencyCode: "USD"))")
        }
        lines.append(contentsOf: usage.workspaceBalances.map { workspace in
            "\(L("Workspace")) \(workspace.name): " +
                UsageFormatter.currencyString(workspace.remaining, currencyCode: "USD")
        })
        return lines.isEmpty ? nil : lines.joined(separator: "\n")
    }

    static func tokenUsageSection(
        provider: UsageProvider,
        enabled: Bool,
        snapshot: CostUsageTokenSnapshot?,
        error: String?) -> TokenUsageSection?
    {
        guard ProviderDescriptorRegistry.descriptor(for: provider).tokenCost.supportsTokenCost else {
            return nil
        }
        guard enabled else { return nil }
        guard let snapshot else { return nil }
        let isSharedHistory = snapshot.historyLabel == "Across devices · 12 months"

        let sessionCost = snapshot.sessionCostUSD.map {
            UsageFormatter.currencyString($0, currencyCode: snapshot.currencyCode)
        } ?? "—"
        let sessionTokens = snapshot.sessionTokens.map { UsageFormatter.tokenCountString($0) }
        let sessionLabel = if isSharedHistory {
            L("Today (UTC)")
        } else if provider == .bedrock || provider == .mistral {
            Self.latestBillingDayLabel(from: snapshot)
        } else if provider == .cursor {
            L("Billing cycle")
        } else {
            L("Today")
        }
        let sessionLine: String = {
            if let sessionTokens {
                return String(format: L("%@: %@ · %@ tokens"), sessionLabel, sessionCost, sessionTokens)
            }
            return "\(sessionLabel): \(sessionCost)"
        }()

        let monthCost = snapshot.last30DaysCostUSD.map {
            UsageFormatter.currencyString($0, currencyCode: snapshot.currencyCode)
        } ?? "—"
        let fallbackTokens = snapshot.daily.compactMap(\.totalTokens).reduce(0, +)
        let monthTokensValue = snapshot.last30DaysTokens ?? (fallbackTokens > 0 ? fallbackTokens : nil)
        let monthTokens = monthTokensValue.map { UsageFormatter.tokenCountString($0) }
        let windowLabel = snapshot.historyLabel ?? Self.costHistoryWindowLabel(days: snapshot.historyDays)
        let monthLine: String = {
            if let monthTokens {
                return String(format: L("%@: %@ · %@ tokens"), windowLabel, monthCost, monthTokens)
            }
            return "\(windowLabel): \(monthCost)"
        }()
        // Plan-metered spend over the same window (what the plan actually deducts);
        // only providers that report it (currently Cursor) populate `meteredCostUSD`.
        let meteredLine: String? = snapshot.meteredCostUSD.map {
            let amount = UsageFormatter.currencyString($0, currencyCode: snapshot.currencyCode)
            return String(format: L("Grok Bot-metered: %@ (%@)"), amount, windowLabel.lowercased())
        }
        let err = (error?.isEmpty ?? true) ? nil : error
        let hint = isSharedHistory
            ? (provider == .cursor
                ? "Shared Grok Bot history, counted once per account and UTC day. An API-rate estimate, not a bill."
                : "Combined recorded session history across Macs, counted once. An API-rate estimate, not a bill.")
            : Self.tokenUsageHint(provider: provider)
        return TokenUsageSection(
            sessionLine: sessionLine,
            monthLine: monthLine,
            meteredLine: meteredLine,
            hintLine: hint,
            errorLine: err,
            errorCopyText: (error?.isEmpty ?? true) ? nil : error)
    }

    static func tokenUsageHint(provider: UsageProvider) -> String? {
        switch provider {
        case .codex:
            L("Estimated from local Codex logs for the selected account.")
        case .claude:
            UsageFormatter.costEstimateHint(provider: provider)
        case .vertexai:
            L("cost_estimate_hint")
        case .bedrock:
            L("AWS Cost Explorer billing can lag.")
        case .openai:
            L("Reported by OpenAI Admin API organization usage.")
        case .anthropic:
            L("Reported by Anthropic Admin API organization cost report (UTC days).")
        case .mistral:
            L("Reported by Mistral billing usage.")
        case .cursor:
            L("Reported by Grok Bot billing cycle usage.")
        default:
            nil
        }
    }

    static func costHistoryWindowLabel(days: Int) -> String {
        days == 1 ? L("Today") : String(format: L("Last %d days"), days)
    }

    private static func latestBillingDayLabel(from snapshot: CostUsageTokenSnapshot) -> String {
        guard let entry = bedrockLatestBillingDay(from: snapshot.daily),
              let displayDate = bedrockDisplayDate(from: entry.date)
        else { return L("Latest billing day") }
        return String(format: L("Latest billing day (%@)"), displayDate)
    }

    private static func bedrockLatestBillingDay(from entries: [CostUsageDailyReport.Entry])
        -> CostUsageDailyReport.Entry?
    {
        entries.max { lhs, rhs in
            let lDate = Self.bedrockBillingDate(from: lhs.date) ?? .distantPast
            let rDate = Self.bedrockBillingDate(from: rhs.date) ?? .distantPast
            if lDate != rDate { return lDate < rDate }
            let lCost = lhs.costUSD ?? -1
            let rCost = rhs.costUSD ?? -1
            if lCost != rCost { return lCost < rCost }
            let lTokens = lhs.totalTokens ?? -1
            let rTokens = rhs.totalTokens ?? -1
            if lTokens != rTokens { return lTokens < rTokens }
            return lhs.date < rhs.date
        }
    }

    private static func bedrockDisplayDate(from text: String) -> String? {
        guard let date = bedrockBillingDate(from: text) else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "MMM d"
        return formatter.string(from: date)
    }

    private static func bedrockBillingDate(from text: String) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.date(from: text.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    static func providerCostSection(
        provider: UsageProvider,
        cost: ProviderCostSnapshot?) -> ProviderCostSection?
    {
        if provider == .manus {
            return nil
        }
        guard let cost else { return nil }
        guard provider != .synthetic else { return nil }

        if provider == .factory, cost.period == "Extra usage balance" {
            let balance = UsageFormatter.currencyString(cost.used, currencyCode: cost.currencyCode)
            return ProviderCostSection(
                title: L("Extra usage"),
                percentUsed: nil,
                spendLine: "\(L("Balance")): \(balance)",
                percentLine: nil)
        }

        if provider == .opencodego, cost.period == "Zen balance" {
            let balance = UsageFormatter.currencyString(cost.used, currencyCode: cost.currencyCode)
            return ProviderCostSection(
                title: L("Zen balance"),
                percentUsed: nil,
                spendLine: "\(L("Balance")): \(balance)",
                percentLine: nil)
        }

        if provider == .minimax, cost.period == "MiniMax points balance" {
            let balance = String(format: "%.0f", cost.used)
            return ProviderCostSection(
                title: L("Credits"),
                percentUsed: nil,
                spendLine: "\(L("Balance")): \(balance)",
                percentLine: nil)
        }

        if provider == .openai || provider == .claude || provider == .anthropic, cost.limit <= 0 {
            let spend = UsageFormatter.currencyString(cost.used, currencyCode: cost.currencyCode)
            let periodLabel = Self.localizedPeriodLabel(cost.period ?? "Last 30 days")
            return ProviderCostSection(
                title: L("API spend"),
                percentUsed: nil,
                spendLine: "\(periodLabel): \(spend)",
                percentLine: nil)
        }

        guard cost.limit > 0 else { return nil }

        let used: String
        let limit: String
        let title: String

        if cost.currencyCode == "Quota" {
            title = L("Quota usage")
            used = String(format: "%.0f", cost.used)
            limit = String(format: "%.0f", cost.limit)
        } else {
            title = L("Extra usage")
            used = UsageFormatter.currencyString(cost.used, currencyCode: cost.currencyCode)
            limit = UsageFormatter.currencyString(cost.limit, currencyCode: cost.currencyCode)
        }

        let percentUsed = Self.clamped((cost.used / cost.limit) * 100)
        let periodLabel = Self.localizedPeriodLabel(cost.period ?? "This month")

        return ProviderCostSection(
            title: title,
            percentUsed: percentUsed,
            spendLine: "\(periodLabel): \(used) / \(limit)",
            percentLine: String(format: L("%.0f%% used"), min(100, max(0, percentUsed))))
    }

    private static func localizedPeriodLabel(_ label: String) -> String {
        let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
        switch trimmed.lowercased() {
        case "last 30 days":
            return L("Last 30 days")
        case "this month":
            return L("This month")
        case "today":
            return L("Today")
        default:
            return L(trimmed)
        }
    }

    static func clamped(_ value: Double) -> Double {
        min(100, max(0, value))
    }

    /// Claude-style usage rows for Meta. Meta reports no plan limit, so percent
    /// left is measured against the busiest comparable recorded window and the
    /// copy names that baseline. Follows the global show-used preference like
    /// every other provider's bars.
    static func metaActivityMetrics(input: Input) -> [Metric] {
        let activity: MetaActivitySnapshot? = if let tokenSnapshot = input.tokenSnapshot,
                                                 !tokenSnapshot.daily.isEmpty
        {
            MetaActivitySnapshot(tokenSnapshot: tokenSnapshot)
        } else if let recorded = input.snapshot?.metaActivity, recorded.hasActivity {
            recorded
        } else if let tokenSnapshot = input.tokenSnapshot {
            MetaActivitySnapshot(tokenSnapshot: tokenSnapshot)
        } else {
            nil
        }
        guard let activity else { return [] }
        let showUsed = input.usageBarsShowUsed
        return activity.windows.enumerated().map { index, window in
            Metric(
                id: window.id,
                title: L(window.title),
                percent: Self.clamped(showUsed ? window.sharePercent : window.remainingPercent),
                percentStyle: showUsed ? .used : .left,
                valueText: "\(UsageFormatter.tokenCountString(window.tokens)) \(L("tokens"))",
                resetText: Self.metaRemainingText(window: window, showUsed: showUsed),
                detailText: index == activity.windows.count - 1
                    ? L("Left estimated vs busiest recorded day/week · Meta reports no plan limit") : nil,
                detailLeftText: window.requests > 0
                    ? "\(UsageFormatter.tokenCountString(window.requests)) \(L("requests"))" : nil,
                detailRightText: nil,
                pacePercent: nil,
                paceOnTop: true,
                warningMarkerPercents: [])
        }
    }

    private static func metaRemainingText(window: MetaActivityWindow, showUsed: Bool) -> String {
        guard window.hasBaseline else { return L("No recorded baseline yet") }
        if showUsed {
            return String(
                format: L("%.0f%% used · %@ left"),
                window.sharePercent,
                "\(UsageFormatter.tokenCountString(window.remainingTokens)) \(L("tokens"))")
        }
        return String(
            format: L("%.0f%% left · %@ left of %@"),
            window.remainingPercent,
            "\(UsageFormatter.tokenCountString(window.remainingTokens)) \(L("tokens"))",
            L(window.comparisonLabel))
    }
}
