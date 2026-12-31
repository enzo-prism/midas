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
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @FocusState private var sidebarFocus: Destination?
    @State var crownFocus = MidasCrownFocus()
    @State private var limitsBrowser = MidasLimits.Browser()
    @State private var returnCard: UsageProvider?
    @State private var crownPass = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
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

    private var daily: MidasCrownSeries? {
        guard let report = self.store.analytics.report else { return nil }
        return MidasCrownSeries(report: report, period: MidasSpendPeriod(
            selection: self.settings.midasSpendPeriodSelection))
    }

    var body: some View {
        let series = self.daily
        return NavigationSplitView {
            self.sidebar(series)
                .navigationSplitViewColumnWidth(min: 180, ideal: 200, max: 260)
        } detail: {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        if let provider = self.navigation.provider, self.providers.contains(provider) {
                            self.providerContent(provider)
                                .environment(\.midasSeries, provider)
                        } else if self.navigation.section == .limits {
                            MidasLimitsView(
                                limits: MidasLimits(
                                    providers: self.providers,
                                    presentation: self.presentation,
                                    accounts: self.actions.accountPresentations,
                                    hidePersonalInfo: self.settings.hidePersonalInfo),
                                browser: self.$limitsBrowser,
                                refresh: self.actions.refresh,
                                retry: self.actions.retryProvider ?? { _ in self.actions.refresh() },
                                inspect: { self.navigation.provider = $0 },
                                reveal: { proxy.scrollTo($0) },
                                pin: { entry in
                                    MidasLimitPin(
                                        entry: entry,
                                        settings: self.settings,
                                        actions: self.actions,
                                        presentation: self.presentation,
                                        select: { choice in
                                            self.settings.selectMidasMenuBar(choice)
                                            self.actions.retryProvider?(choice.provider)
                                        })
                                })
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
                            self.overview(series)
                        }
                    }
                    .padding(.horizontal, 22).padding(.vertical, 16)
                    .frame(maxWidth: 914, alignment: .leading)
                    .frame(maxWidth: .infinity)
                }
                .id(self.selection.wrappedValue)
                .animation(self.reduceMotion ? nil : .easeOut(duration: 0.16), value: self.selection.wrappedValue)
                .transition(self.reduceMotion ? .identity : .opacity)
                .onAppear {
                    if self.selection.wrappedValue == .overview, let card = self.returnCard {
                        proxy.scrollTo(card)
                        self.returnCard = nil
                    }
                }
            }
            .background(MidasTheme.background)
            .navigationTitle(self.navigationTitle)
            .toolbar {
                if case let .provider(provider) = self.selection.wrappedValue {
                    ToolbarItem(placement: .navigation) {
                        let fromLimits = self.navigation.section == .limits
                        let title = fromLimits ? "Back to limits" : "Back to overview"
                        Button {
                            if fromLimits {
                                self.navigation.showLimits()
                            } else {
                                self.returnCard = provider
                                self.selection.wrappedValue = .overview
                            }
                        } label: {
                            Label(title, systemImage: "chevron.left")
                        }
                        .keyboardShortcut("[", modifiers: .command)
                        .help(title + " (⌘[)")
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button(action: self.actions.refresh) {
                        Label("Refresh usage", systemImage: "arrow.clockwise")
                            .symbolEffect(
                                .pulse,
                                options: .nonRepeating,
                                value: self.store.isRefreshing && !self.reduceMotion)
                    }
                    .help("Refresh usage").keyboardShortcut("r", modifiers: .command)
                }
            }
        }
        .navigationSplitViewStyle(.balanced)
        .onChange(of: self.selection.wrappedValue) { self.crownFocus.leave() }
        .onKeyPress(.escape) {
            guard self.selection.wrappedValue == .overview,
                  self.crownFocus.pinned != nil || self.crownFocus.pinnedDay != nil else { return .ignored }
            self.crownFocus.clear()
            return .handled
        }
        .environment(\.midasCrownFocus, self.crownFocus)
        .onChange(of: self.settings.hidePersonalInfo) { self.limitsBrowser = .init() }
        .onChange(of: self.navigation.section) { _, section in
            if section != .limits { self.limitsBrowser = .init() }
        }
        .onChange(of: self.store.analytics.scopes) { self.crownFocus.clear() }
        .onChange(of: self.settings.midasSpendPeriodSelection) { self.crownFocus.pinnedDay = nil }
        .onChange(of: self.providers) { _, providers in
            if let pin = self.crownFocus.pinned, !providers.contains(pin) { self.crownFocus.clear() }
        }
        .environment(\.midasDetailed, true)
        .tint(MidasTheme.accent)
        .onAppear { self.store.analytics.update(store: self.store, force: true) }
        .frame(minWidth: 760, minHeight: 520)
    }

    private func sidebar(_ series: MidasCrownSeries?) -> some View {
        let providers = self.providers
        let selected = self.selection.wrappedValue
        return VStack(alignment: .leading, spacing: 0) {
            Button { self.selection.wrappedValue = .overview } label: {
                HStack(spacing: 9) {
                    MidasPixelCrown(gold: true)
                        .scaleEffect(1.25).frame(width: 24, height: 24)
                    Text("Midas").font(.system(size: 19, weight: .semibold)).tracking(-0.6)
                }
                .foregroundStyle(MidasTheme.text)
                .padding(.vertical, 4)
            }
            .buttonStyle(MidasRowStyle(inset: 7, compact: true))
            .onHover { inside in
                if inside, !self.reduceMotion { self.crownPass += 1 }
            }
            .accessibilityLabel("Open Midas overview").help("Open overview (⌘1)")
            .padding(.horizontal, 19).padding(.vertical, 14)
            ScrollView {
                VStack(alignment: .leading, spacing: 3) {
                    self.destination(.overview, selected, "Overview", "square.grid.2x2")
                        .keyboardShortcut("1", modifiers: .command)
                    self.destination(.limits, selected, "Limits", "clock.arrow.circlepath")
                        .keyboardShortcut("2", modifiers: .command)
                    self.destination(.history, selected, "Monthly history", "chart.bar.xaxis")
                        .keyboardShortcut("3", modifiers: .command)
                    self.destination(.value, selected, "Value", "creditcard")
                        .keyboardShortcut("4", modifiers: .command)
                    self.destination(.data, selected, "History & alerts", "externaldrive")
                        .keyboardShortcut("5", modifiers: .command)
                    if !providers.isEmpty {
                        Divider().padding(.horizontal, 8).padding(.vertical, 10)
                        Text("Providers").font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(MidasTheme.secondaryText)
                            .padding(.leading, 10).padding(.bottom, 4)
                        ForEach(providers, id: \.self) { provider in
                            self.destination(
                                .provider(provider),
                                selected,
                                Self.providerName(provider),
                                nil,
                                series: series)
                        }
                    }
                }
                .padding(.horizontal, 10)
                MidasCastle(pass: self.crownPass).padding(.top, 10)
            }
            Divider()
            Button(action: self.actions.settings) {
                Label("Settings…", systemImage: "gearshape")
                    .frame(maxWidth: .infinity, alignment: .leading).padding(10)
                    .contentShape(Rectangle())
            }
            .buttonStyle(MidasRowStyle()).keyboardShortcut(",", modifiers: .command)
            .padding(8)
        }
        .foregroundStyle(MidasTheme.text)
        .background {
            // On Tahoe, let the native split view supply the floating sidebar material.
            if #available(macOS 26, *), !self.reduceTransparency, self.contrast != .increased {
                Color.clear
            } else {
                MidasTheme.sidebar
            }
        }
    }

    private func destination(
        _ item: Destination,
        _ selection: Destination?,
        _ title: String,
        _ symbol: String?,
        series: MidasCrownSeries? = nil) -> some View
    {
        let active = item == selection
        let tint: Color = if case let .provider(provider) = item {
            MidasChartStyle.color(provider)
        } else {
            MidasTheme.gold
        }
        return Button {
            self.selection.wrappedValue = item
            self.sidebarFocus = item
        } label: {
            HStack(spacing: 10) {
                if case let .provider(provider) = item {
                    MidasProviderLogo(provider: provider, size: 17)
                } else if let symbol {
                    Image(systemName: symbol).foregroundStyle(active ? tint : MidasTheme.secondaryText).frame(width: 17)
                        .accessibilityHidden(true)
                }
                Text(title).font(.system(size: 13, weight: active ? .semibold : .regular))
                    .lineLimit(1).truncationMode(.tail)
                Spacer(minLength: 0)
                if case let .provider(provider) = item, let daily = series {
                    MidasSidebarSpark(series: daily, provider: provider)
                }
            }
            .padding(.horizontal, 10).frame(height: 35)
            .foregroundStyle(active ? MidasTheme.text : MidasTheme.secondaryText)
            .background(
                active ? tint.opacity(self.contrast == .increased ? 0.22 : 0.14) : .clear,
                in: RoundedRectangle(cornerRadius: 9))
            .contentShape(Rectangle())
        }
        .buttonStyle(MidasRowStyle(radius: 9))
        .modifier(SidebarHighlight(item: item))
        .focused(self.$sidebarFocus, equals: item)
        .onKeyPress(keys: [.upArrow, .downArrow]) { press in
            let destinations: [Destination] = [.overview, .limits, .history, .value, .data]
                + self.providers.map(Destination.provider)
            guard let index = destinations.firstIndex(of: item) else { return .ignored }
            let next = index + (press.key == .upArrow ? -1 : 1)
            guard destinations.indices.contains(next) else { return .handled }
            self.selection.wrappedValue = destinations[next]
            self.sidebarFocus = destinations[next]
            return .handled
        }
        .accessibilityAddTraits(active ? .isSelected : [])
        .help(title)
    }

    private struct SidebarHighlight: ViewModifier {
        let item: Destination

        func body(content: Content) -> some View {
            if case let .provider(provider) = self.item {
                content.midasHighlight(provider, source: .sidebar)
            } else {
                content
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

    private func overview(_ series: MidasCrownSeries?) -> some View {
        let providers = self.providers
        let totalProviders = self.store.midasProvidersForTotalDisplay()
        let items = Dictionary(uniqueKeysWithValues: Set(providers + totalProviders).map {
            ($0, self.presentation($0))
        })
        let accounts = Dictionary(uniqueKeysWithValues: providers.map { ($0, self.actions.accountPresentations($0)) })
        let limits = MidasLimits(
            providers: providers,
            presentation: { items[$0] ?? self.presentation($0) },
            accounts: { accounts[$0] ?? [] },
            hidePersonalInfo: self.settings.hidePersonalInfo)
        return VStack(alignment: .leading, spacing: 12) {
            MidasTotalSpendView(
                presentations: totalProviders.compactMap { items[$0] },
                tokenTotal: self.store.midasRecordedTokenTotal(providers: totalProviders),
                periodLabel: MidasSpendPeriod(selection: self.settings.midasSpendPeriodSelection)
                    .label(reportingTimeZone: self.store.midasDisplayTimeZone),
                periodControl: AnyView(MidasSpendPeriodControl(settings: self.settings, store: self.store)),
                daily: series)
                .padding(.horizontal, 3)
                .frame(maxWidth: .infinity, alignment: .leading)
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
                    MidasPulse(report: report, hideSpend: false) { self.navigation.showUsage(nil) }
                        .padding(.horizontal, 13).padding(.vertical, 9).midasSurface()
                }
                if !limits.entries.isEmpty {
                    MidasNextReset(limits: limits) { filter in
                        self.limitsBrowser = MidasLimits.Browser(filter: filter)
                        self.navigation.showLimits()
                    }
                }
                HStack(spacing: 8) {
                    Text(">_").font(.system(.body, design: .monospaced).bold()).foregroundStyle(MidasTheme.gold)
                        .accessibilityHidden(true)
                    Text("Providers").font(.system(size: 17, weight: .semibold)).tracking(-0.4)
                    Text("[\(providers.count)]").font(.system(.caption, design: .monospaced))
                        .foregroundStyle(MidasTheme.secondaryText).monospacedDigit()

                    Spacer()
                    MidasNavigationGlass {
                        Button { self.navigation.showUsage(nil) } label: {
                            Label("Monthly history", systemImage: "chart.bar.xaxis")
                                .font(.callout.weight(.medium)).foregroundStyle(MidasTheme.text)
                                .padding(.horizontal, 13).frame(height: 30).contentShape(Capsule())
                        }.buttonStyle(MidasRowStyle(radius: 15, compact: true))
                    }
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 225), spacing: 12)], alignment: .leading, spacing: 12) {
                    ForEach(providers.compactMap { items[$0] }, id: \.provider) { item in
                        self.overviewCard(item, accounts: accounts[item.provider] ?? [])
                            .midasHighlight(item.provider, source: .card)
                            .environment(\.midasSeries, item.provider)
                            .id(item.provider)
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
    private func overviewCard(_ item: MidasProviderPresentation, accounts: [MidasAccountPresentation]) -> some View {
        if let spark = item.dgxSpark {
            Button { self.navigation.provider = item.provider } label: {
                MidasDGXSparkCard(model: spark, isRefreshing: item.isRefreshing, showsNavigation: true)
            }
            .buttonStyle(MidasRowStyle(radius: 18))
            .accessibilityHint("Show DGX Spark token breakdown and API pricing basis")
        } else {
            self.cloudOverviewCard(item, accounts: accounts)
        }
    }

    private func cloudOverviewCard(
        _ item: MidasProviderPresentation,
        accounts: [MidasAccountPresentation]) -> some View
    {
        Button {
            self.navigation.provider = item.provider
        } label: {
            VStack(alignment: .leading, spacing: 13) {
                HStack(spacing: 8) {
                    MidasProviderTile(provider: item.provider, size: 26)
                        .fixedSize().accessibilityHidden(true)
                    Text(item.name).font(.system(size: 15, weight: .semibold))
                        .lineLimit(2).multilineTextAlignment(.leading)
                    Spacer(minLength: 6)
                    if item.provider != .higgsfield {
                        Text(item.spend.flatMap {
                            $0.isDisplayable ? MidasOverviewMoney.format($0.amount, currency: $0.currency) : nil
                        } ?? "—")
                            .font(.system(size: 15, weight: .medium, design: .monospaced)).tracking(-0.4)
                            .monospacedDigit()
                            .lineLimit(1).minimumScaleFactor(0.65)
                            .accessibilityLabel(item.spend?.accessibilityTitle ?? "Estimated inference spend")
                            .accessibilityValue(item.spend?.value ?? "Unavailable")
                    }
                }
                if item.provider == .higgsfield {
                    MidasCreditBalanceView(item: item)
                } else {
                    MidasOverviewMetrics(item: item, accounts: accounts)
                        .environment(\.midasOverviewTile, true)
                    if item.spend?.isBilled == true {
                        Text("Billed · not in estimate total")
                            .font(.caption).foregroundStyle(MidasTheme.secondaryText)
                    } else if item.spend?.isEstimate != true {
                        Text(item.spendUnavailableReason ?? "Estimate unavailable")
                            .font(.caption).foregroundStyle(MidasTheme.secondaryText)
                    }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .midasSurface(providerTint: true)
            .contentShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(MidasRowStyle(radius: 18))
        .accessibilityElement(children: .combine)
        .accessibilityHint(item.provider == .higgsfield ? "Show credit balance" : "Show provider usage and costs")
    }

    @ViewBuilder
    private func providerContent(_ provider: UsageProvider) -> some View {
        if provider == .higgsfield {
            MidasProviderDetailView(
                presentation: self.presentation(provider),
                actions: self.actions,
                showsOpenUsage: false)
        } else {
            self.providerHistory(provider)
        }
    }

    private func providerHistory(_ provider: UsageProvider) -> some View {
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
