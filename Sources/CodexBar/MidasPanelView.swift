import CodexBarCore
import SwiftUI

struct MidasPanelView: View {
    enum InfoPage { case sync, coverage }
    let store: UsageStore
    let settings: SettingsStore
    @Bindable var navigation: MidasNavigationState
    let presentation: (UsageProvider) -> MidasProviderPresentation
    let actions: MidasActions
    /// Also permits deterministic previews of the Reduce Transparency fallback.
    var opaqueNavigation = false
    @State var infoPage: InfoPage?
    @State var target: MidasPanelTarget?
    @State var keepOpen = false
    @State var pinFlash = false
    @State var sort = MidasLimits.Order.reset
    @State var scrollAnchor: MidasPanelTarget?
    @State var restore: MidasPanelTarget?
    @State var cursor: MidasPanelTarget?
    @Environment(\.accessibilityReduceMotion) var reduceMotion

    var masked: Bool {
        self.settings.midasMenuPrivacy
    }

    var providers: [UsageProvider] {
        self.store.midasProvidersForUsageDisplay()
    }

    var body: some View {
        let reading = MidasPanelReading(
            store: self.store, settings: self.settings, actions: self.actions, presentation: self.presentation)
        GeometryReader { size in
            let short = size.size.height < 420
            VStack(spacing: 0) {
                self.header.padding(.horizontal, 13).frame(height: short ? 42 : 50)
                Divider()
                let selected = self.target ?? self.focusTarget(reading)
                TimelineView(.everyMinute) { _ in
                    self.content(reading, short: short, now: Date(), selected: selected)
                }
                Divider()
                self.footer.padding(.horizontal, 15).frame(height: short ? 32 : 38)
            }
        }
        .frame(width: MidasPanelLayout.width)
        .frame(maxHeight: .infinity)
        .background(MidasTheme.background)
        .foregroundStyle(MidasTheme.text)
        .tint(MidasTheme.accent)
        .font(.system(size: 13))
        .onChange(of: self.navigation.section) { _, _ in
            self.cursor = nil
            self.scrollAnchor = nil
            self.restore = nil
        }
        .onChange(of: self.masked) { _, _ in
            self.infoPage = nil
            self.navigation.provider = nil
            self.target = nil
        }
        .background {
            Button("Limits") { self.showLimits() }.keyboardShortcut("2", modifiers: .command)
                .hidden().accessibilityHidden(true)
        }
        .task(id: self.pinFlash) {
            guard self.pinFlash else { return }
            do { try await Task.sleep(for: .milliseconds(900)) } catch { return }
            self.pinFlash = false
        }
    }

    private func focusTarget(_ reading: MidasPanelReading) -> MidasPanelTarget? {
        guard self.settings.midasMenuBarMode == .focus,
              let provider = self.navigation.provider, provider == self.settings.midasMenuBarFocusProvider,
              self.settings.midasMenuBarAccountID(for: provider) != nil,
              reading.pinnedEntry() != nil else { return nil }
        return .pinned
    }

    @ViewBuilder
    private func content(
        _ reading: MidasPanelReading,
        short: Bool,
        now: Date,
        selected: MidasPanelTarget?) -> some View
    {
        if let page = self.infoPage, !self.masked {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(page == .sync ? "Usage scope & sync" : "Estimate coverage").font(.headline)
                    if page == .sync {
                        MidasSyncStatusView(coordinator: self.store.midasUsageSync)
                    } else {
                        MidasSpendCoverageView(presentations: reading.estimates)
                    }
                }.padding(16)
            }
        } else if let provider = self.navigation.provider {
            self.detail(provider, reading: reading, now: now, selected: selected)
        } else if reading.providers.isEmpty {
            self.firstRun
        } else {
            let schedule = reading.limits.schedule(at: now, order: self.sort)
            let targets = self.targets(reading, schedule: schedule)
            ScrollViewReader { reader in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        if self.navigation.section == .limits {
                            self.limitList(schedule, now: now)
                        } else {
                            self.overview(reading, schedule: schedule, short: short, now: now)
                        }
                    }
                    .padding(.horizontal, 16)
                    .scrollTargetLayout()
                }
                .scrollPosition(id: self.$scrollAnchor)
                .onAppear {
                    if let restore = self.restore, targets.contains(restore) {
                        self.cursor = restore
                        reader.scrollTo(restore)
                        self.restore = nil
                    }
                }
                .onChange(of: self.cursor) { _, id in
                    if let id { reader.scrollTo(id) }
                }
                .background {
                    MidasPanelKeys { self.key($0, targets: targets) }
                        .allowsHitTesting(false).accessibilityHidden(true)
                }
            }
        }
    }

    private func key(_ key: KeyEquivalent, targets: [MidasPanelTarget]) -> Bool {
        guard !targets.isEmpty else { return false }
        if key == .return {
            guard let cursor, targets.contains(cursor) else { return false }
            self.inspect(cursor)
        } else {
            let direction = key == .upArrow ? -1 : 1
            let previous = self.cursor.flatMap { targets.firstIndex(of: $0) } ?? (direction > 0 ? -1 : targets.count)
            self.cursor = targets[min(targets.count - 1, max(0, previous + direction))]
        }
        return true
    }

    private func targets(_ reading: MidasPanelReading, schedule: MidasLimits.Schedule) -> [MidasPanelTarget] {
        if self.navigation.section == .limits {
            return (schedule.current + schedule.outdated).map { .limit($0.id) }
        }
        var targets: [MidasPanelTarget] = []
        if reading.pinnedEntry() != nil, self.displaysPin { targets.append(.pinned) }
        if let next = schedule.next { targets.append(.limit(next.id)) }
        if self.masked {
            targets += (schedule.current + schedule.outdated).filter { $0.id != schedule.next?.id }
                .map { .limit($0.id) }
        } else { targets += reading.providers.map { .provider($0) } }
        return targets
    }

    func inspect(_ target: MidasPanelTarget) {
        self.restore = target
        self.target = target
        self.navigation.provider = target.provider(favorite: self.settings.midasMenuBarFocusProvider)
    }

    func showLimits() {
        self.infoPage = nil
        self.target = nil
        self.navigation.showLimits()
    }

    func back() {
        if self.infoPage != nil {
            self.infoPage = nil
        } else {
            self.navigation.provider = nil
            self.target = nil
        }
    }

    private var firstRun: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 13) {
                Text("Choose your first provider").font(.headline)
                Text("See remaining limits and reset times here.").foregroundStyle(MidasTheme.secondaryText)
                HStack {
                    ForEach([UsageProvider.codex, .claude, .cursor], id: \.self) { provider in
                        Button { self.actions.accounts(provider) } label: {
                            HStack(spacing: 4) {
                                MidasProviderTile(provider: provider, size: 23)
                                Text(ProviderDefaults.metadata[provider]?.displayName ?? provider.rawValue)
                            }.frame(minHeight: 30)
                        }.buttonStyle(MidasRowStyle(inset: 3, brackets: true))
                    }
                }
                Button("All providers…", action: self.actions.settings).buttonStyle(.link)
            }.padding(16).frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func detail(
        _ provider: UsageProvider, reading: MidasPanelReading, now: Date, selected: MidasPanelTarget?) -> some View
    {
        ScrollView {
            VStack(alignment: .leading, spacing: 15) {
                if let target = selected, target != .provider(provider) {
                    let entry = self.resolve(target, reading: reading)
                    if let entry, entry.id.provider == provider {
                        MidasPanelQuota(entry: entry, now: now, retry: { self.retry(provider) })
                            .padding(12).midasSurface()
                        if !self.masked {
                            self.pinAction(entry)
                        }
                    } else {
                        Label("This account or limit is no longer available.", systemImage: "exclamationmark.circle")
                            .foregroundStyle(MidasTheme.warning)
                    }
                }
                if self.masked {
                    Label("Amounts and identities hidden", systemImage: "eye.slash")
                        .foregroundStyle(MidasTheme.secondaryText)
                } else if let item = reading.items[provider] {
                    if selected != nil, selected != .provider(provider) {
                        DisclosureGroup("All accounts and provider details") {
                            MidasProviderDetailView(presentation: item, actions: self.actions, showsOpenUsage: false)
                                .padding(.top, 12)
                        }
                    } else {
                        MidasProviderDetailView(presentation: item, actions: self.actions, showsOpenUsage: false)
                    }
                } else {
                    Text("Provider unavailable")
                }
            }.frame(maxWidth: .infinity, alignment: .leading).padding(16)
        }.id(provider)
    }

    private func resolve(_ target: MidasPanelTarget, reading: MidasPanelReading) -> MidasLimits.Entry? {
        switch target {
        case .pinned: reading.pinnedEntry()
        case let .limit(id): reading.entry(id)
        case .provider: nil
        }
    }

    private func limitList(_ schedule: MidasLimits.Schedule, now: Date) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            MidasGlassPicker(
                label: "Sort limits",
                values: MidasLimits.Order.allCases,
                selection: self.$sort,
                width: 77,
                forceOpaque: self.opaqueNavigation,
                title: \.rawValue)
                .frame(maxWidth: .infinity).padding(.vertical, 10)
            if schedule.current.isEmpty, schedule.outdated.isEmpty {
                Text("No reported limits yet").font(.headline)
                Text("Accounts with percentage limits appear here after a refresh.").foregroundStyle(.secondary)
                Button("Refresh usage", action: self.actions.refresh).padding(.vertical)
            }
            ForEach(schedule.current + schedule.outdated) { entry in
                if schedule.outdated.first?.id == entry.id {
                    HStack {
                        Text("Last known").fontWeight(.medium)
                        Spacer()
                        Button("Refresh", action: self.actions.refresh).buttonStyle(.link)
                    }.padding(.vertical, 6)
                }
                let id = MidasPanelTarget.limit(entry.id)
                MidasLimitRow(
                    entry: entry,
                    now: now,
                    compact: true,
                    outdated: entry.isOld(now) || entry.isPending(now))
                {
                    self.inspect(id)
                }
                .midasPanelRow(id, selection: self.cursor)
                Divider()
            }
            Text("Each limit resets independently. Times are local.")
                .font(.caption).foregroundStyle(.secondary).padding(.vertical, 8)
        }.monospacedDigit()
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
                    MidasAccountQuotaBar(
                        metric: selected,
                        reading: MidasMeterReading(selected, item: usage, accountID: account?.id))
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
