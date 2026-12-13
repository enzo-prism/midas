import CodexBarCore
import SwiftUI

struct MidasPanelView: View {
    private enum InfoPage {
        case sync, coverage
    }

    let store: UsageStore
    let settings: SettingsStore
    @Bindable var navigation: MidasNavigationState
    let presentation: (UsageProvider) -> MidasProviderPresentation
    let actions: MidasActions
    /// Also permits deterministic previews of the Reduce Transparency fallback.
    var opaqueNavigation = false
    @State private var infoPage: InfoPage?

    var body: some View {
        VStack(spacing: 0) {
            self.header
                .padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 8)
            if let page = self.infoPage {
                Divider()
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(page == .sync ? "Usage scope & sync" : "Estimate coverage").font(.headline)
                        if page == .sync {
                            MidasSyncStatusView(coordinator: self.store.midasUsageSync)
                        } else {
                            MidasSpendCoverageView(presentations: self.store.midasProvidersForTotalDisplay()
                                .map(self.presentation))
                        }
                    }
                    .padding(16)
                }
            } else if let provider = self.navigation.provider {
                Divider()
                ScrollView {
                    MidasProviderDetailView(
                        presentation: self.presentation(provider), actions: self.actions, showsOpenUsage: false)
                        .padding(16)
                }
                .id(provider)
            } else if self.navigation.section == .limits {
                Divider()
                ScrollView {
                    MidasLimitsView(
                        limits: MidasLimits(
                            providers: self.providers,
                            presentation: self.presentation,
                            accounts: self.actions.accountPresentations,
                            hidePersonalInfo: self.settings.hidePersonalInfo),
                        compact: true,
                        opaqueNavigation: self.opaqueNavigation,
                        refresh: self.actions.refresh,
                        inspect: { self.navigation.provider = $0 })
                        .padding(.horizontal, 16).padding(.vertical, 10)
                }
            } else {
                let providers = self.providers
                let totalProviders = self.store.midasProvidersForTotalDisplay()
                let items = Dictionary(uniqueKeysWithValues: Set(providers + totalProviders).map {
                    ($0, self.presentation($0))
                })
                MidasTotalSpendView(
                    presentations: totalProviders.compactMap { items[$0] },
                    tokenTotal: self.store
                        .midasRecordedTokenTotal(providers: totalProviders),
                    periodLabel: MidasSpendPeriod(selection: self.settings.midasSpendPeriodSelection)
                        .label(reportingTimeZone: self.store.midasDisplayTimeZone),
                    periodControl: AnyView(MidasSpendPeriodControl(settings: self.settings, store: self.store)),
                    compact: true,
                    openCoverage: { self.infoPage = .coverage },
                    openOverview: self.actions.openOverview)
                    .padding(.horizontal, 18).padding(.top, 7).padding(.bottom, 13)
                if let report = self.store.analytics.report, !report.rows.isEmpty {
                    MidasPulse(report: report, hideSpend: self.settings.midasMenuBarHideSpend) {
                        self.actions.openUsage(nil)
                    }.padding(.horizontal, 16).padding(.bottom, 9)
                }
                Divider()
                ScrollView {
                    self.providerList(providers.compactMap { items[$0] })
                        .padding(.horizontal, 16)
                }
                .scrollIndicators(.automatic)
            }
            Divider()
            self.footer
                .padding(.horizontal, 16).padding(.vertical, 7)
                .background(MidasTheme.background)
        }
        .frame(width: MidasPanelLayout.width)
        .frame(maxHeight: .infinity)
        .background(MidasTheme.background)
        .foregroundStyle(MidasTheme.text)
        .tint(MidasTheme.accent)
        .font(.system(size: 13))
    }

    private var header: some View {
        HStack(spacing: 8) {
            if self.navigation.provider != nil || self.infoPage != nil {
                Button {
                    if self.infoPage != nil {
                        self.infoPage = nil
                    } else {
                        self.navigation.provider = nil
                    }
                } label: {
                    Image(systemName: "chevron.left")
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(MidasRowStyle(radius: 14, compact: true))
                .help("Back").accessibilityLabel("Back")
                .keyboardShortcut("[", modifiers: .command)
            } else {
                Button(action: self.actions.openOverview) {
                    HStack(spacing: 6) {
                        MidasPixelCrown(animated: !self.opaqueNavigation)
                        Text("Midas").font(.system(size: 15, weight: .semibold)).tracking(-0.4)
                    }.frame(height: 26).contentShape(Rectangle())
                }
                .buttonStyle(MidasRowStyle(inset: 4, compact: true))
                .accessibilityLabel("Open Midas overview").help("Open overview (⌘1)")
                .keyboardShortcut("1", modifiers: .command)
            }
            if self.navigation.provider == nil, self.infoPage == nil {
                Spacer(minLength: 0)
                MidasGlassPicker(
                    label: "Midas",
                    values: [.analytics, .limits],
                    selection: self.$navigation.section,
                    width: 51,
                    forceOpaque: self.opaqueNavigation)
                { $0 == .analytics ? "Usage" : "Limits" }
            } else {
                Text("Midas").font(.headline)
            }
            Spacer(minLength: 4)
            MidasNavigationGlass(forceOpaque: self.opaqueNavigation) {
                HStack(spacing: 0) {
                    Button(action: self.actions.refresh) {
                        Image(systemName: "arrow.clockwise").foregroundStyle(MidasTheme.text).frame(
                            width: 28,
                            height: 28)
                    }
                    .help("Refresh usage").accessibilityLabel("Refresh usage")
                    .keyboardShortcut("r", modifiers: .command)
                    Button(action: self.actions.settings) {
                        Image(systemName: "gearshape").foregroundStyle(MidasTheme.text).frame(width: 28, height: 28)
                    }
                    .help("Settings").accessibilityLabel("Settings")
                    .keyboardShortcut(",", modifiers: .command)
                    self.moreActions
                }
                .buttonStyle(MidasRowStyle(radius: 14, compact: true))
                .padding(2)
            }
            .fixedSize()
        }
    }

    private var moreActions: some View {
        Menu {
            Button("Open overview", action: self.actions.openOverview)
            Button("Estimate details…") { self.infoPage = .coverage }
            Divider()
            Menu("Menu-bar provider") {
                ForEach(self.providers, id: \.self) { provider in
                    self.menuBarProviderChoice(provider)
                }
            }
            Button("Provider actions & accounts…", action: self.actions.legacyMenu)
            Button("Check for Updates…", action: self.actions.checkForUpdates)
            Divider()
            Button("Quit Midas", action: self.actions.quit).keyboardShortcut("q", modifiers: .command)
        } label: {
            Image(systemName: "ellipsis").frame(width: 28, height: 28)
        }
        .menuStyle(.borderlessButton).menuIndicator(.hidden)
        .fixedSize().help("More actions").accessibilityLabel("More actions")
    }

    @ViewBuilder
    private func menuBarProviderChoice(_ provider: UsageProvider) -> some View {
        let name = ProviderDefaults.metadata[provider]?.displayName ?? provider.rawValue
        let accounts = self.actions.menuBarAccountPresentations(provider)
        let selectedID = self.settings.midasMenuBarAccountID(for: provider)
        let isFocused = self.settings.midasMenuBarFocusProvider == provider
        if accounts.count > 1 || selectedID != nil {
            Menu {
                Button {
                    self.selectMenuBarAccount(nil, provider: provider)
                } label: {
                    if isFocused, selectedID == nil {
                        Label("Current account", systemImage: "checkmark")
                    } else {
                        Text("Current account")
                    }
                }
                Divider()
                ForEach(accounts) { account in
                    Button {
                        self.selectMenuBarAccount(account.id, provider: provider)
                    } label: {
                        let title = MidasMenuBarAccountLabel.title(
                            account,
                            hidePersonalInfo: self.settings.hidePersonalInfo)
                        if isFocused, selectedID == account.id {
                            Label(title, systemImage: "checkmark")
                        } else {
                            Text(title)
                        }
                    }
                }
                if let selectedID, !accounts.contains(where: { $0.id == selectedID }) {
                    Label("Selected account unavailable", systemImage: "exclamationmark.circle")
                }
            } label: {
                if isFocused {
                    Label(name, systemImage: "checkmark")
                } else {
                    Text(name)
                }
            }
        } else {
            Button {
                self.settings.midasMenuBarFocusProvider = provider
            } label: {
                if isFocused {
                    Label(name, systemImage: "checkmark")
                } else {
                    Text(name)
                }
            }
        }
    }

    private func selectMenuBarAccount(_ accountID: String?, provider: UsageProvider) {
        self.settings.setMidasMenuBarAccountID(accountID, for: provider)
        self.settings.midasMenuBarFocusProvider = provider
        self.actions.refresh()
    }

    private var providers: [UsageProvider] {
        self.store.midasProvidersForUsageDisplay()
    }

    private func providerList(_ items: [MidasProviderPresentation]) -> some View {
        VStack(spacing: 0) {
            if items.isEmpty {
                VStack(spacing: 10) {
                    Text("Your usage, at a glance").font(.headline)
                    Button("Connect an account", action: self.actions.settings)
                        .buttonStyle(.borderedProminent)
                }
                .frame(maxWidth: .infinity).padding(.vertical, 18)
            } else {
                ForEach(items, id: \.provider) { item in
                    if item.provider != items.first?.provider { Divider() }
                    self.providerRow(item)
                }
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 8) {
            Button { self.infoPage = .sync } label: {
                Label(self.syncPresentation.title, systemImage: self.syncPresentation.symbol)
                    .font(.system(size: 11))
                    .lineLimit(1)
                    .foregroundStyle(self.store.midasUsageSync.issue == nil
                        ? MidasTheme.secondaryText : MidasTheme.warning)
                    .frame(minHeight: 24)
            }
            .buttonStyle(MidasRowStyle(inset: 4, radius: 7))
            .help("Usage scope and sync status")
            .accessibilityLabel("Usage scope: \(self.syncPresentation.title). Show sync status")
            Spacer(minLength: 4)
            if self.navigation.section == .limits, self.navigation.provider == nil, self.infoPage == nil {
                Button(action: self.actions.openLimits) {
                    Label("Open limits", systemImage: "arrow.up.right.square")
                        .font(.system(size: 11, weight: .medium)).frame(minHeight: 24)
                }.buttonStyle(MidasRowStyle(inset: 4, radius: 7)).help("Open limits in the Usage window")
            } else {
                Button { self.actions.openUsage(self.navigation.provider) } label: {
                    Label(
                        self.navigation.provider == nil ? "Monthly history" : "Spend history",
                        systemImage: "chart.bar.xaxis")
                        .font(.system(size: 11, weight: .medium))
                        .frame(minHeight: 24)
                }
                .buttonStyle(MidasRowStyle(inset: 4, radius: 7))
                .help("Open usage and spend history")
            }
        }
        .controlSize(.small)
        .frame(minHeight: 22)
    }

    private var syncPresentation: MidasSyncPresentation {
        let sync = self.store.midasUsageSync
        return MidasSyncPresentation(
            isEnabled: sync.isEnabled,
            includesSyncedUsage: sync.includesSyncedUsage,
            hasConnection: sync.hasConnection,
            otherDeviceCount: sync.devices.count(where: { !$0.isThisMac }),
            transport: sync.transport)
    }

    private func providerValue(_ item: MidasProviderPresentation) -> String {
        if let spark = item.dgxSpark {
            return spark.amount.map { MidasOverviewMoney.format($0, currency: "USD") } ?? "—"
        }
        return item.spend.flatMap {
            $0.isDisplayable ? MidasOverviewMoney.format($0.amount, currency: $0.currency) : nil
        } ?? "—"
    }

    private func providerRow(_ item: MidasProviderPresentation) -> some View {
        let accounts = self.actions.accountPresentations(item.provider)
        return Button { self.navigation.provider = item.provider } label: {
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 8) {
                    MidasProviderTile(provider: item.provider, size: 24)
                        .fixedSize().accessibilityHidden(true)
                    Text(item.name).font(.system(size: 13, weight: .semibold))
                        .lineLimit(1)
                    if item.isStale || item.error != nil {
                        Image(systemName: "exclamationmark.circle")
                            .foregroundStyle(MidasTheme.warning)
                            .help("Last known usage. Open provider details for connection status.")
                            .accessibilityLabel("Last known usage")
                    }
                    Spacer(minLength: 4)
                    if item.isRefreshing {
                        ProgressView().controlSize(.mini).accessibilityLabel("Refreshing usage")
                    }
                    Text(self.providerValue(item))
                        .font(.system(size: 16, weight: .medium)).monospacedDigit()
                        .lineLimit(1).minimumScaleFactor(0.7)
                        .accessibilityLabel(item.dgxSpark == nil
                            ? item.spend?.accessibilityTitle ?? "Estimated inference spend"
                            : "API-equivalent value, last 30 days UTC")
                        .accessibilityValue(self.providerValue(item))
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .semibold)).foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                }
                MidasCompactOverviewMetrics(item: item, accounts: accounts)
                if item.dgxSpark != nil {
                    EmptyView()
                } else if item.spend?.isBilled == true {
                    Text("Billed separately · excluded from estimate")
                        .font(.system(size: 11)).foregroundStyle(MidasTheme.secondaryText)
                } else if item.spend?.isEstimate != true {
                    Text(item.spendUnavailableReason ?? "Estimate unavailable")
                        .font(.system(size: 11)).foregroundStyle(MidasTheme.secondaryText)
                }
            }
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(MidasRowStyle(inset: 7))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(item.name)
        .accessibilityValue(MidasCompactAccessibility.summary(item, accounts: accounts))
        .accessibilityHint("Show provider details")
    }
}

/// Capacity belongs to each account; money is shown once in the provider heading.
struct MidasOverviewMetrics: View {
    let item: MidasProviderPresentation
    var accounts: [MidasAccountPresentation] = []

    var body: some View {
        let account = self.item.provider == .codex && self.accounts.count == 1 ? self.accounts.first : nil
        let usage = account?.presentation ?? self.item
        let metrics = MidasAccountQuotaLayout.overviewMetrics(usage)
        VStack(alignment: .leading, spacing: 10) {
            if let account {
                Text(account.displayName ?? account.presentation.account)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1).truncationMode(.middle)
                    .help(account.presentation.account)
            }
            if let spark = self.item.dgxSpark {
                Text("\(spark.tokenText) recorded tokens · Last 30 days")
                    .font(.callout).monospacedDigit()
                Text(spark.coverageText).font(.caption).foregroundStyle(MidasTheme.secondaryText)
            } else if self.accounts.count > 1 {
                MidasAccountOverviewBars(accounts: self.accounts)
            } else if !usage.activityMetrics.isEmpty {
                ForEach(usage.activityMetrics) { metric in
                    MidasCompactActivityMetric(metric: metric)
                }
                if usage.isStale || usage.error != nil {
                    Text("Stale").font(.caption).foregroundStyle(MidasTheme.warning)
                }
            } else if !metrics.isEmpty {
                ForEach(metrics) { selected in
                    MidasAccountQuotaBar(metric: selected)
                }
                if usage.isStale || usage.error != nil {
                    Text("Stale").font(.caption).foregroundStyle(MidasTheme.warning)
                }
            } else {
                Text(usage.error != nil ? "Needs attention" : "Limit unavailable")
                    .font(.caption)
                    .foregroundStyle(usage.error != nil ? MidasTheme.warning : MidasTheme.secondaryText)
            }
            if self.item.dgxSpark == nil, self.accounts.count <= 1, usage.resetCreditsText != nil {
                MidasBankedResetsRow(presentation: usage)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Keep estimates scannable without rounding a nonzero amount down to zero.
enum MidasOverviewMoney {
    static func format(_ amount: Double, currency: String) -> String {
        if amount > 0, amount < 0.01 {
            return "<" + 0.01.formatted(.currency(code: currency))
        }
        return amount.formatted(.currency(code: currency).precision(.fractionLength(2)))
    }
}

/// Keep aliases useful while disambiguating accounts with their provider-owned identity.
enum MidasMenuBarAccountLabel {
    static func title(_ account: MidasAccountPresentation, hidePersonalInfo: Bool = false) -> String {
        if hidePersonalInfo { return account.displayName ?? "Account" }
        let identity = account.presentation.account.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = account.displayName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if name.isEmpty { return identity.isEmpty ? "Account" : identity }
        if identity.isEmpty || name == identity { return name }
        return "\(name) (\(identity))"
    }
}
