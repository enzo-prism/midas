import CodexBarCore
import Foundation

/// Only IDs survive navigation. Always resolve them against the latest snapshot.
enum MidasPanelTarget: Hashable {
    case pinned
    case limit(MidasLimits.Entry.ID)
    case provider(UsageProvider)

    func provider(favorite: UsageProvider) -> UsageProvider {
        switch self {
        case .pinned: favorite
        case let .limit(id): id.provider
        case let .provider(provider): provider
        }
    }
}

struct MidasPanelReading {
    let providers: [UsageProvider]
    let estimates: [MidasProviderPresentation]
    let items: [UsageProvider: MidasProviderPresentation]
    let limits: MidasLimits
    let watched: MidasProviderPresentation?
    let watchedID: String?
    let quota: MidasQuotaMetric?
    let accounts: [UsageProvider: [MidasAccountPresentation]]
    let warning: String?

    @MainActor init(
        store: UsageStore,
        settings: SettingsStore,
        actions: MidasActions,
        presentation: (UsageProvider) -> MidasProviderPresentation)
    {
        let providers = store.midasProvidersForUsageDisplay()
        let totals = store.midasProvidersForTotalDisplay()
        let items = Dictionary(uniqueKeysWithValues: Set(providers + totals).map { ($0, presentation($0)) })
        self.providers = providers
        self.items = items
        self.estimates = totals.compactMap { items[$0] }
        let hidden = settings.hidePersonalInfo || settings.midasMenuPrivacy
        let favorite = settings.midasMenuBarFocusProvider
        let selected = settings.midasMenuBarAccountID(for: favorite)
        let accounts = Dictionary(uniqueKeysWithValues: providers.map { ($0, actions.accountPresentations($0)) })
        self.accounts = accounts
        self.limits = MidasLimits(
            providers: providers,
            presentation: { items[$0] ?? presentation($0) },
            accounts: { accounts[$0] ?? [] },
            hidePersonalInfo: hidden)
        let choices = providers.contains(favorite) ? actions.menuBarAccountPresentations(favorite) : []
        let scoped = (choices.isEmpty ? accounts[favorite] ?? [] : choices)
            .filter { $0.presentation.provider == favorite }
        self.watchedID = MidasMenuBarAccountSelection.selectedAccount(
            accounts: scoped, selectedAccountID: selected)?.id ?? selected
        let watched = providers.contains(favorite) ? items[favorite].map {
            MidasMenuBarAccountSelection.project(
                providerPresentation: $0, accounts: scoped, selectedAccountID: selected, hidePersonalInfo: hidden)
        } : nil
        self.watched = watched
        self.quota = watched.flatMap {
            settings.midasMenuBarMode == .focus
                ? MidasMenuBarPresentation.quota($0) : MidasMenuBarPresentation.orbitQuota($0)
        }
        if let status = store.statuses[favorite], status.indicator != .none, status.indicator != .unknown {
            self.warning = "Service status · " + status.indicator.label
        } else if selected != nil, !scoped.contains(where: { $0.id == selected }) {
            self.warning = "Pinned account unavailable"
        } else if watched?.error != nil {
            self.warning = "Refresh failed"
        } else {
            self.warning = nil
        }
    }

    func entry(_ id: MidasLimits.Entry.ID) -> MidasLimits.Entry? {
        self.limits.entries.first { $0.id == id }
    }

    func pinnedEntry() -> MidasLimits.Entry? {
        guard let item = self.watched, let quota else { return nil }
        return .init(
            id: .init(provider: item.provider, account: self.watchedID, window: quota.id),
            name: item.name,
            account: nil,
            metric: quota,
            updated: item.updatedAt,
            lastKnown: item.isStale || item.error != nil || quota.isLastKnown)
    }

    static func age(_ date: Date?, now: Date) -> String {
        guard let date, date <= now.addingTimeInterval(60) else { return "Time unknown" }
        let minutes = max(0, Int(now.timeIntervalSince(date) / 60))
        if minutes == 0 { return "Just now" }
        if minutes < 60 { return "\(minutes)m ago" }
        if minutes < 1440 { return "\(minutes / 60)h ago" }
        return date.formatted(date: .abbreviated, time: .shortened)
    }
}
