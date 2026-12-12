import CodexBarCore
import SwiftUI

/// Native sidebar navigation with a resizable workspace for usage and cost history.
struct MidasUsageWindowView: View {
    private enum Destination: Hashable {
        case overview, limits, history, value, data
        case provider(UsageProvider)
    }

    let store: UsageStore
    let settings: SettingsStore
    @Bindable var navigation: MidasNavigationState
    let presentation: (UsageProvider) -> MidasProviderPresentation
    let actions: MidasActions
    @State private var showsCosts = false
    @State private var periods: [UsageProvider: MidasCostPresentation.Period] = [:]
    @State private var monthlyShowsCosts = true
    @State private var monthCount = 6
    @State private var table = false
    @State private var selectedMonth: Date?

    private var providers: [UsageProvider] {
        self.store.midasProvidersForUsageDisplay()
    }

    private var selection: Binding<Destination?> {
        Binding(
            get: {
                if let provider = self.navigation.provider, self.providers.contains(provider) {
                    return .provider(provider)
                }
                if self.navigation.section == .limits { return .limits }
                if self.navigation.section == .value { return .value }
                if self.navigation.section == .data { return .data }
                return self.navigation.showsHistory ? .history : .overview
            },
            set: { destination in
                guard let destination else { return }
                if destination == .limits {
                    self.navigation.showLimits()
                    return
                }
                self.navigation.showsHistory = destination == .history
                self.navigation.section = destination == .value ? .value : destination == .data ? .data : .analytics
                switch destination {
                case .overview, .limits, .history, .value, .data: self.navigation.provider = nil
                case let .provider(provider): self.navigation.provider = provider
                }
            })
    }

    private var navigationTitle: String {
        if let provider = self.navigation.provider, self.providers.contains(provider) {
            return Self.providerName(provider)
        }
        if self.navigation.section == .limits { return "Limits" }
        if self.navigation.section == .value { return "Subscription value" }
        if self.navigation.section == .data { return "History & alerts" }
        return self.navigation.showsHistory ? "Monthly history" : "Overview"
    }

    private static func providerName(_ provider: UsageProvider) -> String {
        provider == .localInference ? "DGX Spark" : ProviderDefaults.metadata[provider]?.displayName ?? provider
            .rawValue
    }

    var body: some View {
        NavigationSplitView {
            self.sidebar
                .navigationSplitViewColumnWidth(min: 180, ideal: 200, max: 260)
        } detail: {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let provider = self.navigation.provider, self.providers.contains(provider) {
                        self.providerContent(provider)
                    } else if self.navigation.section == .limits {
                        MidasLimitsView(
                            limits: MidasLimits(
                                providers: self.providers,
                                presentation: self.presentation,
                                accounts: self.actions.accountPresentations,
                                hidePersonalInfo: self.settings.hidePersonalInfo),
                            compact: false,
                            refresh: self.actions.refresh,
                            inspect: { self.selection.wrappedValue = .provider($0) })
                    } else if self.navigation.section == .data {
                        MidasHistorySettings(store: self.store)
                    } else if self.navigation.section == .value {
                        if let report = self.store.analytics.report {
                            MidasValueView(report: report, store: self.store)
                        } else {
                            Text(self.store.analytics.issue ?? "Loading recorded usage…")
                        }
                    } else if self.navigation.showsHistory {
                        self.history
                    } else {
                        self.overview
                    }
                }
                .padding(24)
                .frame(maxWidth: 880, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .id(self.selection.wrappedValue)
            .background(MidasTheme.background)
            .navigationTitle(self.navigationTitle)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button(action: self.actions.refresh) {
                        Label("Refresh usage", systemImage: "arrow.clockwise")
                    }
                    .help("Refresh usage").keyboardShortcut("r", modifiers: .command)
                }
            }
        }
        .navigationSplitViewStyle(.balanced)
        .tint(MidasTheme.accent)
        .onAppear { self.store.analytics.update(store: self.store, force: true) }
        .frame(minWidth: 760, minHeight: 520)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "crown.fill")
                    .foregroundStyle(MidasTheme.accent)
                    .accessibilityHidden(true)
                Text("Midas").font(.headline)
            }
            .padding(16)
            List(selection: self.selection) {
                Label("Overview", systemImage: "square.grid.2x2")
                    .tag(Destination.overview)
                Label("Limits", systemImage: "clock.arrow.circlepath")
                    .tag(Destination.limits)
                Label("Monthly history", systemImage: "chart.bar.xaxis")
                    .tag(Destination.history)
                Label("Value", systemImage: "creditcard").tag(Destination.value)
                Label("History & alerts", systemImage: "externaldrive").tag(Destination.data)
                Section("Providers") {
                    ForEach(self.providers, id: \.self) { provider in
                        Label {
                            Text(Self.providerName(provider))
                                .lineLimit(1)
                        } icon: {
                            MidasProviderLogo(provider: provider, size: 18)
                                .fixedSize().accessibilityHidden(true)
                        }
                        .tag(Destination.provider(provider))
                    }
                }
            }
            .listStyle(.sidebar)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                HStack {
                    Button(action: self.actions.settings) {
                        Label("Settings…", systemImage: "gearshape")
                    }
                    .buttonStyle(.borderless)
                    Spacer(minLength: 0)
                }
                .padding(16)
            }
        }
    }

    private var history: some View {
        let sources = self.store.midasProvidersForTotalDisplay().map(self.store.midasHistorySource)
        let shared = self.store.midasUsesCombinedTotals
        let scope = shared ? "Across devices · UTC" : "Provider calendars"
        return VStack(alignment: .leading, spacing: 14) {
            if let issue = self.store.analytics.issue {
                Label(issue, systemImage: "exclamationmark.triangle").foregroundStyle(.secondary)
            }
            if let report = self.store.analytics.report, !report.rows.isEmpty {
                MidasHistoryExplorer(
                    report: report,
                    store: self.store,
                    scope: scope,
                    inspect: { self.navigation.provider = $0 },
                    table: self.$table,
                    selectedMonth: self.$selectedMonth)
                    .id(self.store.analytics.scopes)
            } else {
                MidasCombinedHistoryView(
                    history: MidasCombinedHistory(sources: sources, displayTimeZone: self.store.midasDisplayTimeZone),
                    scope: scope)
            }
            if shared, self.settings.midasCodexAccountEmailFilter != nil {
                Text("Codex uses the selected account’s verified history.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if !shared, self.settings.costUsageEnabled, self.settings.costUsageHistoryDays < 365 {
                HStack {
                    Text("Local history is set to \(self.settings.costUsageHistoryDays) days.")
                    Spacer()
                    self.loadHistoryButton
                }
            }
            if sources.allSatisfy({ $0.snapshot?.daily.isEmpty != false }) ||
                (!shared && !self.settings.costUsageEnabled)
            {
                Button("Open Settings", action: self.actions.settings)
            }
            DisclosureGroup("Usage scope & sync") {
                MidasSyncStatusView(coordinator: self.store.midasUsageSync)
                    .padding(.top, 8)
            }
        }
    }

    private var loadHistoryButton: some View {
        Button("Load up to 12 months") {
            self.settings.costUsageHistoryDays = 365
            self.actions.refresh()
        }
        .disabled(self.store.isRefreshing)
    }

    private var overview: some View {
        let providers = self.providers
        let totalProviders = self.store.midasProvidersForTotalDisplay()
        let items = Dictionary(uniqueKeysWithValues: Set(providers + totalProviders).map {
            ($0, self.presentation($0))
        })
        return VStack(alignment: .leading, spacing: 16) {
            MidasTotalSpendView(
                presentations: totalProviders.compactMap { items[$0] },
                tokenTotal: self.store.midasRecordedTokenTotal(providers: totalProviders),
                periodLabel: MidasSpendPeriod(selection: self.settings.midasSpendPeriodSelection)
                    .label(reportingTimeZone: self.store.midasDisplayTimeZone),
                periodControl: AnyView(MidasSpendPeriodControl(settings: self.settings, store: self.store)))
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(MidasTheme.surface, in: RoundedRectangle(cornerRadius: 12))
            if providers.isEmpty {
                ContentUnavailableView {
                    Label("Make yourself at home", systemImage: "sparkles")
                } description: {
                    Text("Add a provider in Settings to start seeing your available capacity.")
                } actions: {
                    Button("Set up providers", action: self.actions.settings)
                }
            } else {
                if let report = self.store.analytics.report, !report.rows.isEmpty {
                    MidasPulse(report: report, hideSpend: false) { self.navigation.showUsage(nil) }.midasCard()
                }
                Button {
                    self.navigation.showUsage(nil)
                } label: {
                    Label("Compare monthly totals", systemImage: "chart.bar.xaxis")
                }
                .buttonStyle(.link)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 230), spacing: 16)], alignment: .leading, spacing: 16) {
                    ForEach(providers.compactMap { items[$0] }, id: \.provider) { item in
                        self.overviewCard(item)
                    }
                }
            }
            DisclosureGroup("Usage scope & sync") {
                MidasSyncStatusView(coordinator: self.store.midasUsageSync)
                    .padding(.top, 8)
            }
        }
    }

    @ViewBuilder
    private func overviewCard(_ item: MidasProviderPresentation) -> some View {
        if let spark = item.dgxSpark {
            Button { self.navigation.provider = item.provider } label: {
                MidasDGXSparkCard(model: spark, isRefreshing: item.isRefreshing, showsNavigation: true)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Show DGX Spark token breakdown and API pricing basis")
        } else {
            self.cloudOverviewCard(item)
        }
    }

    private func cloudOverviewCard(_ item: MidasProviderPresentation) -> some View {
        Button {
            self.navigation.provider = item.provider
        } label: {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 10) {
                    MidasProviderLogo(provider: item.provider, size: 24)
                        .fixedSize().accessibilityHidden(true)
                    Text(item.name).font(.headline)
                        .lineLimit(2).multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                    Image(systemName: "arrow.up.right").font(.caption).foregroundStyle(MidasTheme.secondaryText)
                }
                Text(item.spend.flatMap {
                    $0.isDisplayable ? MidasOverviewMoney.format($0.amount, currency: $0.currency) : nil
                } ?? "—")
                    .font(.system(size: 28, weight: .medium)).monospacedDigit()
                    .lineLimit(1).minimumScaleFactor(0.65)
                    .accessibilityLabel(item.spend?.accessibilityTitle ?? "Estimated inference spend")
                    .accessibilityValue(item.spend?.value ?? "Unavailable")
                MidasOverviewMetrics(item: item, accounts: self.actions.accountPresentations(item.provider))
                if item.spend?.isBilled == true {
                    Text("Billed · not in estimate total")
                        .font(.caption).foregroundStyle(MidasTheme.secondaryText)
                } else if item.spend?.isEstimate != true {
                    Text(item.spendUnavailableReason ?? "Estimate unavailable")
                        .font(.caption).foregroundStyle(MidasTheme.secondaryText)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(MidasTheme.surface, in: RoundedRectangle(cornerRadius: 12))
            .contentShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Show provider usage and costs")
    }

    private func providerContent(_ provider: UsageProvider) -> some View {
        let snapshot = self.costSnapshot(provider)
        let timeZone = self.store.spendReportingTimeZone(for: provider, snapshot: snapshot)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let period = self.periods[provider] ?? .month
        let daily = MidasCostPresentation(snapshot: snapshot, period: period, reportingCalendar: calendar)
        let dates = snapshot?.daily.map(\.date) ?? []
        let selected = if case let .calendarMonth(key) = period { key } else { "currentMonth" }
        let months = MidasSpendPeriodChoices.recordedMonths(dates: dates, selection: selected, timeZone: timeZone)
        return VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(provider == .localInference ? "DGX Spark" : "Spend & usage")
                    .font(.title2.weight(.semibold))
                Spacer()
                Picker("View", selection: self.$showsCosts) {
                    Text("Usage").tag(false)
                    Text("Costs").tag(true)
                }
                .pickerStyle(.segmented)
                .frame(width: 170)
            }
            if provider == .localInference || !self.showsCosts {
                MidasProviderDetailView(
                    presentation: self.presentation(provider), actions: self.actions, showsOpenUsage: false)
                Divider()
            }
            self.monthlyComparison(provider, snapshot: snapshot, timeZone: timeZone)
            Divider()
            HStack {
                Text(self.showsCosts
                    ? daily.costLabel
                    : "Activity history")
                    .font(.title3.weight(.semibold))
                Spacer()
                Picker("History period", selection: Binding(
                    get: { period },
                    set: { self.periods[provider] = $0 }))
                {
                    Text("7 days").tag(MidasCostPresentation.Period.week)
                    Text("30 days").tag(MidasCostPresentation.Period.month)
                    Text("All available").tag(MidasCostPresentation.Period.all)
                    if !months.isEmpty {
                        Section("Recorded months") {
                            ForEach(months, id: \.self) { key in
                                Text(MidasSpendPeriod(selection: key).label(reportingTimeZone: timeZone))
                                    .tag(MidasCostPresentation.Period.calendarMonth(key))
                            }
                        }
                    }
                }
                .fixedSize()
            }
            MidasUsageHistoryView(
                model: daily,
                showsCosts: self.showsCosts,
                isRefreshing: self.store.isTokenRefreshInFlight(for: provider))
            if snapshot == nil {
                let explanation = self.store.usesSyncedUsage(for: provider)
                    ? "Shared history appears after a connected Mac supplies supported usage records."
                    : (self.settings.costUsageEnabled
                        ? "History appears when this provider supplies supported usage records."
                        : "Local cost history is off. You can enable it in Settings.")
                Text(explanation)
                    .font(.callout)
                    .foregroundStyle(MidasTheme.secondaryText)
                Button("Open Settings", action: self.actions.settings)
            }
        }
    }

    private func costSnapshot(_ provider: UsageProvider) -> CostUsageTokenSnapshot? {
        self.store.displayTokenSnapshot(for: provider)
    }

    private func monthlyComparison(
        _ provider: UsageProvider, snapshot: CostUsageTokenSnapshot?, timeZone: TimeZone) -> some View
    {
        let utcDays = timeZone == MidasSpendPeriod.utc
        return VStack(alignment: .leading, spacing: 16) {
            MidasMonthlySpendView(
                model: MidasMonthlySpend(
                    snapshot: snapshot,
                    monthCount: self.monthCount,
                    reportingTimeZone: timeZone),
                showsCosts: self.$monthlyShowsCosts,
                monthCount: self.$monthCount)
                .id(provider)
            if self.store.usesSyncedUsage(for: provider) {
                Text("Shared history uses UTC days and retains up to 12 months. Only recorded usage is included.")
                    .font(.caption).foregroundStyle(MidasTheme.secondaryText)
            } else if provider == .codex, self.settings.midasCloudUsageEnabled {
                Text("Codex cloud currently supplies 30 days. Older months remain unavailable.")
                    .font(.caption).foregroundStyle(MidasTheme.secondaryText)
            } else if provider == .mistral {
                Text("Mistral currently supplies the current UTC month. Older months remain unavailable.")
                    .font(.caption).foregroundStyle(MidasTheme.secondaryText)
            } else if self.settings.costUsageHistoryDays < 365,
                      self.settings.costUsageEnabled || UsageStore.tokenCostRequiresProviderSnapshot(provider)
            {
                HStack {
                    Text("History is set to \(self.settings.costUsageHistoryDays) days. "
                        + "Load a longer window to compare more months where the source supports it.")
                        .font(.caption).foregroundStyle(MidasTheme.secondaryText)
                    Spacer(minLength: 8)
                    self.loadHistoryButton
                }
            }
            if !self.settings.costUsageEnabled, !UsageStore.tokenCostRequiresProviderSnapshot(provider),
               !self.store.usesSyncedUsage(for: provider)
            {
                HStack {
                    Text("Local cost history is off. Enable it in Settings to load available local records.")
                        .font(.caption).foregroundStyle(MidasTheme.secondaryText)
                    Spacer(minLength: 8)
                    Button("Open Settings", action: self.actions.settings)
                }
            }
            Text(utcDays ? "Source dates use UTC." : "Source dates use this Mac’s time zone.")
                .font(.caption).foregroundStyle(MidasTheme.secondaryText)
            if let updated = snapshot?.updatedAt {
                Text("Source updated \(updated.formatted(date: .abbreviated, time: .shortened))")
                    .font(.caption).foregroundStyle(MidasTheme.secondaryText)
            }
            if self.store.isTokenRefreshInFlight(for: provider) {
                Label("Refreshing · showing saved records", systemImage: "arrow.clockwise")
                    .font(.caption).foregroundStyle(MidasTheme.secondaryText)
            }
        }
    }
}
