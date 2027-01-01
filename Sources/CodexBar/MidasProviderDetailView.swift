import CodexBarCore
import SwiftUI

struct MidasProviderDetailView: View {
    let presentation: MidasProviderPresentation
    let actions: MidasActions
    var showsOpenUsage = true

    var body: some View {
        if let spark = self.presentation.dgxSpark {
            MidasDGXSparkDetailView(
                model: spark,
                actions: self.actions,
                isRefreshing: self.presentation.isRefreshing)
        } else {
            MidasCloudProviderDetail(
                presentation: self.presentation,
                actions: self.actions,
                showsOpenUsage: self.showsOpenUsage,
                accounts: self.actions.accountPresentations(self.presentation.provider))
        }
    }
}

/// Resolve the scoped account models once per detail update, including expanded disclosures.
private struct MidasCloudProviderDetail: View {
    let presentation: MidasProviderPresentation
    let actions: MidasActions
    let showsOpenUsage: Bool
    let accounts: [MidasAccountPresentation]

    private var usagePresentation: MidasProviderPresentation {
        guard self.presentation.provider == .codex, self.accounts.count == 1 else { return self.presentation }
        return self.accounts[0].presentation
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            self.identity
            if self.presentation.provider == .higgsfield {
                MidasCreditBalanceView(item: self.presentation)
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .midasSurface()
            } else {
                self.spendHeadline
                self.usageSection
            }
            if let error = self.usagePresentation.error {
                VStack(alignment: .leading, spacing: 8) {
                    Label("Connection needs attention", systemImage: "exclamationmark.triangle")
                        .font(.callout.weight(.medium))
                    DisclosureGroup("Connection details") {
                        Text(error).font(.caption).textSelection(.enabled)
                    }
                    Button("Manage connection") { self.actions.accounts(self.presentation.provider) }
                        .buttonStyle(.bordered)
                }
                .foregroundStyle(MidasTheme.warning)
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .midasSurface()
            }
            if self.usagePresentation.isStale {
                Label("Usage may be outdated", systemImage: "clock.badge.exclamationmark")
                    .font(.caption).foregroundStyle(MidasTheme.warning)
            }
            if self.presentation.provider != .higgsfield { self.estimateDetails }
            if let cloud = self.presentation.cloudUsage {
                DisclosureGroup("Token history") {
                    MidasCloudUsageView(summary: cloud, showsAccounts: true)
                        .padding(.top, 8)
                }
            }
            self.sourceDetails
            if self.showsOpenUsage, self.presentation.provider != .higgsfield {
                Button {
                    self.actions.openUsage(self.presentation.provider)
                } label: {
                    HStack {
                        Label("Spend history", systemImage: "chart.bar.xaxis")
                        Spacer()
                        Image(systemName: "arrow.up.right")
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
        }
        .foregroundStyle(MidasTheme.text)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var usageSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            if self.accounts.count > 1 || (self.presentation.provider == .codex && !self.accounts.isEmpty) {
                MidasAccountUsageView(accounts: self.accounts)
            } else {
                if let name = self.accounts.first?.displayName {
                    Text(name).font(.callout.weight(.semibold))
                }
                self.hero
                MidasWeeklyProductUsage(presentation: self.presentation)
                ForEach(self.presentation.metrics) { metric in
                    MidasAccountQuotaBar(metric: metric, reading: MidasMeterReading(metric, item: self.presentation))
                }
                ForEach(self.activityRows) { metric in
                    MidasActivityBar(metric: metric)
                }
                MidasBankedResetsRow(presentation: self.accounts.first?.presentation ?? self.presentation)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .midasSurface()
    }

    private var estimateDetails: some View {
        DisclosureGroup(self.presentation.spend?.isBilled == true ? "Spend details" : "Estimate details") {
            VStack(alignment: .leading, spacing: 8) {
                if let spend = self.presentation.spend {
                    Text(spend.title).fontWeight(.medium)
                    Text(spend.detail)
                    if let value = spend.secondaryValue, let label = spend.secondaryLabel {
                        Text("\(label): \(value)")
                    }
                    Text("Updated \(spend.updatedAt.formatted(date: .abbreviated, time: .shortened))")
                } else if self.presentation.cloudUsage != nil {
                    Text(
                        "An estimate needs reported history and a blended rate. OpenAI does not provide the input, "
                            + "cached, and output token breakdown needed for exact API pricing.")
                    Button("Review estimate setup") { self.actions.settings() }
                } else {
                    Text("No cost data is available for this period.")
                }
                if let value = self.presentation.financialSummary {
                    Text("\(self.presentation.financialLabel ?? "Provider usage"): \(value)")
                }
            }
            .font(.caption).foregroundStyle(MidasTheme.secondaryText)
            .textSelection(.enabled).padding(.top, 8)
        }
    }

    private var sourceDetails: some View {
        DisclosureGroup("Account & source details") {
            VStack(alignment: .leading, spacing: 8) {
                if self.accounts.count <= 1 {
                    if !self.usagePresentation.account.isEmpty { Text(self.usagePresentation.account) }
                    if let plan = self.usagePresentation.plan, !plan.isEmpty { Text(plan) }
                }
                if let activity = self.usagePresentation.activitySummary { Text(activity) }
                if self.accounts.count <= 1, let resets = self.usagePresentation.resetCreditsText {
                    Text("\(self.usagePresentation.resetCreditsLabel): \(resets)")
                    if let help = self.usagePresentation.resetCreditsHelp { Text(help) }
                }
                ForEach(Array(self.usagePresentation.notes.enumerated()), id: \.offset) { _, note in
                    Text(note)
                }
                Text(self.usagePresentation.freshness)
                if let updatedAt = self.usagePresentation.updatedAt {
                    Text(updatedAt.formatted(date: .complete, time: .shortened))
                }
                if self.usagePresentation.isRefreshing {
                    ProgressView().controlSize(.mini).accessibilityLabel("Refreshing usage")
                }
                Button("Refresh") { self.actions.refresh() }
            }
            .font(.caption).foregroundStyle(MidasTheme.secondaryText)
            .textSelection(.enabled).padding(.top, 8)
        }
    }

    private var identity: some View {
        HStack(spacing: 10) {
            MidasProviderTile(provider: self.presentation.provider)
                .accessibilityHidden(true)
            Text(self.presentation.name).font(.system(size: 17, weight: .semibold))
            Spacer(minLength: 0)
            Button { self.actions.accounts(self.presentation.provider) } label: {
                Image(systemName: "person.crop.circle")
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.borderless)
            .controlSize(.small)
            .help("Manage accounts for \(self.presentation.name)")
            .accessibilityLabel("Manage accounts for \(self.presentation.name)")
        }
    }

    private var spendHeadline: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(self.presentation.spend?.title ?? "Estimated inference spend")
                .font(.callout).foregroundStyle(MidasTheme.secondaryText)
            Text(self.presentation.spend?.value ?? "—")
                .font(.system(size: 34, weight: .semibold))
                .monospacedDigit().lineLimit(1).minimumScaleFactor(0.55)
                .textSelection(.enabled)
            if let spend = self.presentation.spend {
                Text(spend.period)
                    .font(.caption).foregroundStyle(MidasTheme.secondaryText)
                    .help("Spend data updated \(spend.updatedAt.formatted(date: .abbreviated, time: .shortened))")
            } else {
                Text(self.presentation.spendUnavailableReason ?? "Estimate unavailable")
                    .font(.caption).foregroundStyle(MidasTheme.secondaryText)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .midasSurface()
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isStaticText)
        .accessibilityLabel(self.presentation.spend?.title ?? "Estimated inference spend")
        .accessibilityValue([
            self.presentation.spend?.value ?? "Unavailable",
            self.presentation.spend?.period ?? self.presentation.spendUnavailableReason ?? "Estimate unavailable",
            self.presentation.spend?.coverageNote == nil ? "" : "Partial estimate",
        ].filter { !$0.isEmpty }.joined(separator: ", "))
    }

    /// Activity windows shown as rows below the hero; the hero window itself is excluded.
    private var activityRows: [MidasActivityMetric] {
        guard self.presentation.hero == nil, let hero = self.activityHero else {
            return self.presentation.activityMetrics
        }
        return self.presentation.activityMetrics.filter { $0.id != hero.id }
    }

    private var activityHero: MidasActivityMetric? {
        self.presentation.activityMetrics.first { $0.id == "meta-activity-week" }
            ?? self.presentation.activityMetrics.first
    }

    private var hero: some View {
        Group {
            if self.presentation.hero == nil, let metric = self.activityHero {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(metric.title).font(.callout).foregroundStyle(MidasTheme.secondaryText)
                        Spacer(minLength: 4)
                        Text(metric.valueText)
                            .font(.title2.weight(.semibold)).monospacedDigit()
                            .foregroundStyle(MidasTheme.text)
                            .minimumScaleFactor(0.65).lineLimit(1)
                    }
                    MidasRemainingBar(percent: metric.remainingPercent, warningWhenLow: false)
                    Text(metric.detailText)
                        .font(.caption).foregroundStyle(MidasTheme.secondaryText)
                    Text(
                        "Left is estimated against your busiest recorded day/week. "
                            + "Meta reports no plan limit or reset.")
                        .font(.caption).foregroundStyle(MidasTheme.secondaryText)
                }
                .accessibilityElement(children: .combine)
            } else if let metric = self.presentation.hero {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(metric.title).font(.callout).foregroundStyle(MidasTheme.secondaryText)
                        Spacer(minLength: 4)
                        Text(metric.valueText)
                            .font(.title2.weight(.semibold)).monospacedDigit()
                            .foregroundStyle(metric.isExhausted ? MidasTheme.warning : MidasTheme.text)
                            .minimumScaleFactor(0.65).lineLimit(1)
                    }
                    MidasRemainingBar(
                        percent: metric.remainingPercent,
                        reading: MidasMeterReading(metric, item: self.presentation))
                    Text(MidasAccountQuotaLayout.resetLine(metric, includesWindow: false))
                        .font(.caption).foregroundStyle(MidasTheme.secondaryText)
                    if let help = metric.helpText {
                        DisclosureGroup("Reset time") {
                            Text(help).font(.caption).textSelection(.enabled)
                        }
                        .font(.caption)
                    }
                }
                .accessibilityElement(children: .combine)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    Text(self.presentation.provider == .codex ? "Weekly limit unavailable" : "Limit unavailable")
                        .font(.headline)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct MidasCreditBalanceView: View {
    let item: MidasProviderPresentation

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(self.item.creditBalance ?? "Credit balance unavailable")
                .font(.title2.weight(.semibold)).monospacedDigit()
                .minimumScaleFactor(0.65).lineLimit(1)
            if let plan = self.item.plan, !plan.isEmpty {
                Text(plan).font(.callout)
            }
            if self.item.error != nil || self.item.isStale {
                Text(self.item.creditBalance == nil ? "Needs attention" : "Last known balance")
                    .foregroundStyle(MidasTheme.warning)
            } else {
                Text(self.item.freshness).font(.caption).foregroundStyle(MidasTheme.secondaryText)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
