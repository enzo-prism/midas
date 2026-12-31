import CodexBarCore
import SwiftUI

extension MidasPanelView {
    var displaysPin: Bool {
        [.orbit, .focus].contains(self.settings.midasMenuBarMode)
    }

    func overview(
        _ reading: MidasPanelReading,
        schedule: MidasLimits.Schedule,
        short: Bool,
        now: Date) -> some View
    {
        VStack(alignment: .leading, spacing: 0) {
            if !self.masked {
                MidasPanelSummary(
                    total: MidasTotalSpend(presentations: reading.estimates),
                    tokens: self.store.midasRecordedTokenTotal(providers: self.store.midasProvidersForTotalDisplay()),
                    settings: self.settings,
                    store: self.store,
                    short: short,
                    coverage: { self.infoPage = .coverage },
                    overview: self.actions.openOverview)
                Divider()
            }
            if self.displaysPin {
                self.watch(reading, short: short, now: now)
                    .padding(.vertical, short ? 5 : 9)
            }
            let low = schedule.low.count
            if schedule.next != nil || low > 0 {
                HStack {
                    Text(schedule.next == nil ? "Limits" : "Next reset")
                    Spacer()
                    if low > 0 {
                        Button {
                            self.sort = .low
                            self.showLimits()
                        } label: {
                            Label("\(low) low", systemImage: "exclamationmark.triangle")
                                .foregroundStyle(MidasTheme.warning).frame(minHeight: 20)
                        }
                        .buttonStyle(MidasRowStyle(inset: 4, radius: 5))
                        .help("Show limits with the least remaining first")
                    }
                }.font(.system(size: 11, weight: .medium)).foregroundStyle(MidasTheme.secondaryText)
            }
            if let next = schedule.next {
                let id = MidasPanelTarget.limit(next.id)
                MidasLimitRow(entry: next, now: now, compact: true, outdated: false) {
                    self.inspect(id)
                }.midasPanelRow(id, selection: self.cursor)
                Divider()
            }
            if self.masked {
                ForEach((schedule.current + schedule.outdated).filter { $0.id != schedule.next?.id }) { entry in
                    let id = MidasPanelTarget.limit(entry.id)
                    MidasLimitRow(
                        entry: entry,
                        now: now,
                        compact: true,
                        outdated: entry.isOld(now) || entry.isPending(now))
                    {
                        self.inspect(id)
                    }.midasPanelRow(id, selection: self.cursor)
                    Divider()
                }
            } else {
                self.caption("Providers", right: "Estimated value")
                    .padding(.top, 7)
                ForEach(reading.providers, id: \.self) { provider in
                    if let item = reading.items[provider] {
                        self.providerRow(item, accounts: reading.accounts[provider] ?? [], now: now)
                        Divider()
                    }
                }
                if let report = self.store.analytics.report, !report.rows.isEmpty {
                    MidasPulse(report: report, hideSpend: self.settings.midasMenuBarHideSpend) {
                        self.actions.openUsage(nil)
                    }.padding(.vertical, 9)
                }
            }
        }
    }

    private func caption(_ title: String, right: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(right)
        }.font(.system(size: 11, weight: .medium)).foregroundStyle(MidasTheme.secondaryText)
    }

    private func watch(_ reading: MidasPanelReading, short: Bool, now: Date) -> some View {
        VStack(alignment: .leading, spacing: short ? 4 : 6) {
            HStack(spacing: 5) {
                Image(systemName: self.pinFlash ? "sparkle" : "pin.fill")
                    .symbolEffect(.bounce, options: .nonRepeating, value: self.reduceMotion ? false : self.pinFlash)
                    .accessibilityHidden(true)
                Text(self.pinFlash ? "PINNED" : "PINNED IN MENU BAR")
                    .tracking(0.35)
                Spacer()
                if !self.masked {
                    Button { self.showMenuBarPage() } label: {
                        HStack(spacing: 3) {
                            Text("Change")
                            Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold))
                        }.frame(minHeight: 23).contentShape(Rectangle())
                    }
                    .buttonStyle(MidasRowStyle(inset: 4, radius: 6))
                    .font(.system(size: 12, weight: .medium, design: .default))
                    .foregroundStyle(MidasTheme.text)
                    .help("Choose the provider or account in the menu bar without switching sign-in")
                    .accessibilityLabel("Change menu bar account")
                }
            }.font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(MidasTheme.gold)
            if let entry = reading.pinnedEntry() {
                Button { self.inspect(.pinned) } label: {
                    MidasPanelQuota(entry: entry, now: now, warning: reading.warning, short: short)
                        .contentShape(Rectangle())
                }
                .buttonStyle(MidasRowStyle(inset: 4, radius: 6, brackets: true))
                .midasPanelRow(.pinned, selection: self.cursor)
                .accessibilityHint("Inspect pinned limit")
                if entry.isOld(now) || entry.isPending(now) || reading.warning != nil {
                    self.retryButton(entry.id.provider, busy: reading.watched?.isRefreshing == true)
                }
            } else {
                let favorite = self.settings.midasMenuBarFocusProvider
                HStack {
                    MidasProviderTile(provider: favorite, size: 25)
                    VStack(alignment: .leading) {
                        Text(reading.watched?.name ?? ProviderDefaults.metadata[favorite]?.displayName ?? favorite
                            .rawValue)
                            .fontWeight(.semibold).lineLimit(1).truncationMode(.middle)
                        let fallback = reading.watched == nil ? "Provider disabled" : "Quota unavailable"
                        let balance = self.masked ? nil : reading.watched?.creditBalance
                        Text(reading.warning ?? balance ?? fallback)
                            .font(.caption).foregroundStyle(MidasTheme.secondaryText)
                    }
                    Spacer()
                    if reading.watched != nil, reading.watched?.creditBalance == nil || reading.warning != nil {
                        self.retryButton(favorite, busy: reading.watched?.isRefreshing == true)
                    }
                }
            }
        }
        .padding(.horizontal, 11).padding(.vertical, short ? 6 : 9)
        .background(MidasTheme.gold.opacity(0.055), in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(MidasTheme.gold.opacity(0.27)))
    }

    private func retryButton(_ provider: UsageProvider, busy: Bool) -> some View {
        Button(busy ? "Checking…" : "Retry") { self.retry(provider) }
            .buttonStyle(.link).font(.caption).disabled(busy)
            .accessibilityLabel(busy ? "Checking usage" : "Retry usage refresh")
    }

    private func providerRow(
        _ item: MidasProviderPresentation,
        accounts: [MidasAccountPresentation],
        now: Date) -> some View
    {
        let target = MidasPanelTarget.provider(item.provider)
        let old = item.error != nil || item.isStale
        return Button { self.inspect(target) } label: {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    MidasProviderTile(provider: item.provider, size: 24).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.name).fontWeight(.semibold)
                        Text(self.subtitle(item, accounts: accounts, now: now))
                            .font(.caption).foregroundStyle(old ? MidasTheme.warning : MidasTheme.secondaryText)
                    }.lineLimit(1).truncationMode(.tail)
                    Spacer(minLength: 3)
                    if item.isRefreshing { ProgressView().controlSize(.mini).accessibilityLabel("Refreshing usage") }
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(self.providerValue(item)).fontWeight(.medium).monospacedDigit()
                        if item.spend?.isBilled == true { Text("Billed separately").font(.caption2) }
                    }.fixedSize()
                    MidasRowChevron()
                }
                .frame(minHeight: 41)
                if self.settings.midasExpandedMeters, item.provider != .higgsfield {
                    MidasCompactOverviewMetrics(item: item, accounts: accounts).padding(.bottom, 10)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(MidasRowStyle(inset: 6, radius: 7, brackets: true))
        .midasPanelRow(target, selection: self.cursor)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(item.name)
        .accessibilityValue(MidasCompactAccessibility.summary(item, accounts: accounts))
        .accessibilityHint("Show provider details")
    }

    private func subtitle(
        _ item: MidasProviderPresentation, accounts: [MidasAccountPresentation], now: Date) -> String
    {
        if item.error != nil || item.isStale {
            return (item.error != nil ? "Refresh failed" : "Last known") + " · " + MidasPanelReading.age(
                item.updatedAt,
                now: now)
        }
        if accounts.count > 1 { return "\(accounts.count) accounts" }
        if let hero = item.hero { return "\(hero.title) · \(hero.valueText)" }
        if item.provider == .higgsfield { return item.creditBalance ?? item.freshness }
        return item.activitySummary ?? item.spendUnavailableReason ?? item.freshness
    }

    private func providerValue(_ item: MidasProviderPresentation) -> String {
        if let spark = item.dgxSpark {
            return spark.amount.map { MidasOverviewMoney.format($0, currency: "USD") } ?? "—"
        }
        return item.spend.flatMap {
            $0.isDisplayable ? MidasOverviewMoney.format($0.amount, currency: $0.currency) : nil
        } ?? "—"
    }
}

extension View {
    func midasPanelRow(_ id: MidasPanelTarget, selection: MidasPanelTarget?) -> some View {
        self.background {
            if selection == id {
                RoundedRectangle(cornerRadius: 7).fill(MidasTheme.gold.opacity(0.12))
                    .overlay(MidasCorners().stroke(MidasTheme.gold, lineWidth: 1.5))
                    .padding(.horizontal, -4)
            }
        }
        .accessibilityAddTraits(selection == id ? .isSelected : [])
        .id(id)
    }
}
