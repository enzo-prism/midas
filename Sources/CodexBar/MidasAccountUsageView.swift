import CodexBarCore
import SwiftUI

struct MidasWeeklyProductUsage: View {
    let presentation: MidasProviderPresentation

    var body: some View {
        if let breakdown = self.presentation.cursorWeeklyBreakdown {
            Text("Used · \(breakdown)")
                .font(.caption).monospacedDigit().foregroundStyle(MidasTheme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
                .help("Each product uses part of the same weekly limit.")
        }
    }
}

struct MidasAccountUsageView: View {
    let accounts: [MidasAccountPresentation]

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            ForEach(self.accounts) { account in
                VStack(alignment: .leading, spacing: 12) {
                    Text(account.displayName ?? account.presentation.account)
                        .font(.callout.weight(.semibold))
                        .textSelection(.enabled)
                        .help(account.presentation.account)
                    let metrics = MidasAccountQuotaLayout.allMetrics(account.presentation)
                    if metrics.isEmpty {
                        Text(MidasCodexAccountPolicy.emptyUsageText(account.presentation))
                            .foregroundStyle(MidasTheme.secondaryText)
                    }
                    ForEach(metrics) { metric in
                        MidasAccountQuotaBar(
                            metric: metric,
                            reading: MidasMeterReading(metric, item: account.presentation, accountID: account.id))
                    }
                    MidasWeeklyProductUsage(presentation: account.presentation)
                    if account.presentation.error != nil || account.presentation.isStale {
                        Text(metrics.isEmpty ? "Needs attention" : "Last known usage")
                            .font(.caption).foregroundStyle(MidasTheme.warning)
                            .help(account.presentation.error ?? account.presentation.freshness)
                    }
                    MidasBankedResetsRow(presentation: account.presentation)
                    self.details(for: account, metrics: metrics)
                }
            }
        }
    }

    private func details(for account: MidasAccountPresentation, metrics: [MidasQuotaMetric]) -> some View {
        DisclosureGroup {
            VStack(alignment: .leading, spacing: 8) {
                if !account.presentation.account.isEmpty {
                    Text(account.presentation.account)
                }
                if let plan = account.presentation.plan, !plan.isEmpty {
                    Text(plan)
                }
                if let help = account.presentation.resetCreditsHelp,
                   account.presentation.provider == .codex || account.presentation.resetCreditsText != nil
                {
                    Text("\(account.presentation.resetCreditsLabel): \(help)")
                }
                ForEach(metrics) { metric in
                    if let reset = metric.resetsAt {
                        Text("\(metric.title) reset: \(reset.formatted(date: .complete, time: .shortened))")
                    } else if let help = metric.helpText, !help.isEmpty {
                        Text("\(metric.title): \(help)")
                    }
                }
                ForEach(Array(account.presentation.notes.enumerated()), id: \.offset) { _, note in
                    Text(note)
                }
                if !account.presentation.freshness.isEmpty {
                    Text(account.presentation.freshness)
                }
                if let updated = account.presentation.updatedAt {
                    Text("Updated \(updated.formatted(date: .abbreviated, time: .shortened))")
                }
                if let error = account.presentation.error, !error.isEmpty {
                    Text(error).foregroundStyle(MidasTheme.warning)
                }
            }
            .font(.caption).foregroundStyle(MidasTheme.secondaryText)
            .textSelection(.enabled).padding(.top, 6)
        } label: {
            Text("Account details")
                .accessibilityLabel("Account details for \(account.displayName ?? account.presentation.account)")
        }
        .font(.caption).foregroundStyle(MidasTheme.secondaryText)
    }
}

/// Keep independent limits visible when the headline balance would hide a tighter constraint.
enum MidasAccountQuotaLayout {
    static func allMetrics(_ presentation: MidasProviderPresentation) -> [MidasQuotaMetric] {
        var seen = Set<String>()
        return ([presentation.hero].compactMap(\.self) + presentation.metrics)
            .filter { $0.remainingPercent.isFinite && seen.insert($0.id).inserted }
    }

    static func overviewMetrics(_ presentation: MidasProviderPresentation) -> [MidasQuotaMetric] {
        let metrics = self.allMetrics(presentation)
        if presentation.provider == .claude {
            return metrics.filter { MidasClaudeLimits.isPinned($0.id) }
        }
        if presentation.provider == .gemini {
            let pinned = metrics.filter { MidasGeminiLimits.isPinned($0.id) }
            return pinned.isEmpty ? Array(metrics.prefix(2)) : pinned
        }
        if presentation.provider == .meta {
            // Both real plan windows (current + weekly) stay visible in the overview.
            return metrics
        }
        guard let first = metrics.first else { return [] }
        // Cursor pins its dashboard pools and Grok Bot; other providers lead with one.
        let pinned: [MidasQuotaMetric] = switch presentation.provider {
        case .cursor:
            MidasCursorLimits.pinned(metrics) ?? [first]
        default:
            [first]
        }
        let head = pinned.isEmpty ? [first] : pinned
        let headIDs = Set(head.map(\.id))
        return head + metrics.filter { !headIDs.contains($0.id) }.filter {
            $0.isExhausted || ($0.remainingPercent < first.remainingPercent
                && ($0.remainingPercent <= 10 || first.remainingPercent - $0.remainingPercent >= 20))
        }
    }

    static func resetLine(_ metric: MidasQuotaMetric, includesWindow: Bool, now: Date = Date()) -> String {
        let window = metric.title == "This week" ? "Weekly" : metric.title
        let reset = metric.resetText?.trimmingCharacters(in: .whitespacesAndNewlines)
        var detail = if metric.statusText != nil {
            "Not returned by the provider · retrying"
        } else if let date = metric.resetsAt, date <= now {
            "Reset pending update"
        } else if let date = metric.resetsAt, let reset,
                  let range = reset.range(
                      of: #"^Resets in [0-9]+[dhm]( [0-9]+[hm])?(?= · |$)"#,
                      options: .regularExpression)
        {
            // Refresh only the relative part. Absolute times and provider notes keep their original wording.
            "Resets " + UsageFormatter.resetCountdownDescription(from: date, now: now) + reset[range.upperBound...]
        } else {
            reset.flatMap { $0.isEmpty ? nil : $0 } ?? "Reset unavailable"
        }
        if metric.isLastKnown { detail += " · last known" }
        return includesWindow ? "\(window) · \(detail)" : detail
    }
}

enum MidasAccountNames {
    static func resolve(
        identities: [(id: String, identity: String)],
        provider: UsageProvider,
        aliases: [String: String],
        hidePersonalInfo: Bool = false) -> [String: String]
    {
        if hidePersonalInfo {
            return Dictionary(identities.enumerated().map { index, account in
                (account.id, "Account \(index + 1)")
            }, uniquingKeysWith: { _, new in new })
        }
        let candidates = identities.enumerated().map { index, account in
            let alias = aliases[provider.rawValue + ":" + account.id]?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let identity = account.identity.trimmingCharacters(in: .whitespacesAndNewlines)
            let fallback = identity.isEmpty ? "Account \(index + 1)" : identity
            let candidate = alias.flatMap { $0.isEmpty ? nil : $0 }
                ?? (identity.contains("@") ? String(identity.split(separator: "@", omittingEmptySubsequences: false)[0])
                    : fallback)
            return (
                id: account.id,
                candidate: candidate.isEmpty ? fallback : candidate,
                fallback: fallback,
                isCustom: alias?.isEmpty == false)
        }
        let counts = Dictionary(grouping: candidates, by: { $0.candidate.lowercased() }).mapValues(\.count)
        return Dictionary(candidates.map { account in
            (
                account.id,
                !account.isCustom && counts[account.candidate.lowercased(), default: 0] > 1
                    ? account.fallback : account.candidate)
        }, uniquingKeysWith: { _, new in new })
    }
}

/// Mirrors the refresh policy and keeps selected-account fallback scoped to its authenticated identity.
enum MidasCodexAccountPolicy {
    static func visibleAccounts(
        _ accounts: [CodexVisibleAccount],
        trackAll: Bool,
        stacked: Bool) -> [CodexVisibleAccount]
    {
        accounts.filter { trackAll || stacked || $0.isActive }.sorted { $0.isActive && !$1.isActive }
    }

    static func canUseProviderSnapshot(
        for account: CodexVisibleAccount,
        refreshGuard: CodexAccountScopedRefreshGuard?) -> Bool
    {
        guard account.isActive, let refreshGuard,
              refreshGuard.source == account.selectionSource,
              CodexAuthFingerprint.normalize(refreshGuard.authFingerprint)
              == CodexAuthFingerprint.normalize(account.authFingerprint)
        else { return false }
        let identity: CodexIdentity = if let workspace = account.workspaceAccountID?
            .trimmingCharacters(in: .whitespacesAndNewlines),
            !workspace.isEmpty
        {
            .providerAccount(id: CodexOpenAIWorkspaceIdentity.normalizeWorkspaceAccountID(workspace))
        } else {
            CodexIdentityResolver.resolve(accountId: nil, email: account.email)
        }
        return identity != .unresolved && refreshGuard.identity == identity
    }

    static func snapshot(
        for account: CodexVisibleAccount,
        in snapshots: [String: CodexAccountUsageSnapshot]) -> CodexAccountUsageSnapshot?
    {
        if let entry = snapshots[account.id], self.entryBelongs(to: account, entry: entry) {
            return entry
        }
        return snapshots.values.first { self.entryBelongs(to: account, entry: $0) }
    }

    static func entryBelongs(to account: CodexVisibleAccount, entry: CodexAccountUsageSnapshot) -> Bool {
        let stored = entry.account
        guard CodexIdentityResolver.normalizeEmail(stored.email)
            == CodexIdentityResolver.normalizeEmail(account.email)
        else { return false }

        let storedWorkspace = CodexOpenAIWorkspaceResolver.normalizeWorkspaceAccountID(stored.workspaceAccountID)
        let currentWorkspace = CodexOpenAIWorkspaceResolver.normalizeWorkspaceAccountID(account.workspaceAccountID)
        if let storedWorkspace, let currentWorkspace, storedWorkspace != currentWorkspace {
            return false
        }

        if let storedID = stored.storedAccountID, let currentID = account.storedAccountID {
            return storedID == currentID
        }

        return stored.id == account.id
            && stored.workspaceAccountID == account.workspaceAccountID
            && stored.authFingerprint == account.authFingerprint
    }

    static func usage(
        for account: CodexVisibleAccount,
        entry: CodexAccountUsageSnapshot?,
        providerSnapshot: UsageSnapshot?,
        providerError: String?,
        refreshGuard: CodexAccountScopedRefreshGuard?) -> (snapshot: UsageSnapshot?, error: String?)
    {
        if let entry, self.entryBelongs(to: account, entry: entry) {
            if let email = entry.snapshot?.accountEmail(for: .codex),
               CodexIdentityResolver.normalizeEmail(email) != CodexIdentityResolver.normalizeEmail(account.email)
            {
                return (nil, nil)
            }
            return (entry.snapshot, entry.error)
        }
        guard self.canUseProviderSnapshot(for: account, refreshGuard: refreshGuard) else { return (nil, nil) }
        if let email = providerSnapshot?.accountEmail(for: .codex),
           CodexIdentityResolver.normalizeEmail(email) != CodexIdentityResolver.normalizeEmail(account.email)
        {
            return (nil, nil)
        }
        return (providerSnapshot, providerError)
    }

    /// Cached usage is stale once it has missed about two scheduled refreshes (at least 15 minutes).
    /// Manual refresh has no schedule to miss, so only a refresh error marks it stale.
    static func isStale(
        snapshot: UsageSnapshot?,
        error: String?,
        refreshInterval: TimeInterval?,
        now: Date = Date()) -> Bool
    {
        if error != nil { return true }
        guard let snapshot, let refreshInterval else { return false }
        return now.timeIntervalSince(snapshot.updatedAt) > max(15 * 60, 2 * refreshInterval)
    }

    static func emptyUsageText(_ presentation: MidasProviderPresentation) -> String {
        if presentation.error != nil || presentation.isStale { return "Usage unavailable" }
        return presentation.isRefreshing ? "Refreshing…" : "Waiting for first update"
    }
}

extension StatusItemController {
    func midasAccountPresentations(
        for provider: UsageProvider,
        includeAll: Bool = false) -> [MidasAccountPresentation]
    {
        guard provider == .codex else { return self.midasTokenAccountPresentations(for: provider) }
        let projection = self.settings.codexVisibleAccountProjection
        let snapshots = Dictionary(
            self.store.codexAccountSnapshots.map { ($0.id, $0) },
            uniquingKeysWith: { _, new in new })
        let visible = MidasCodexAccountPolicy.visibleAccounts(
            projection.visibleAccounts,
            trackAll: includeAll || self.settings.midasTrackAllAccounts
                || self.settings.midasMenuBarAccountID(for: provider) != nil,
            stacked: self.settings.multiAccountMenuLayout == .stacked)
        let names = MidasAccountNames.resolve(
            identities: visible.map { ($0.id, self.accountInfo(for: $0).email ?? "") },
            provider: provider,
            aliases: self.settings.midasAccountAliases,
            hidePersonalInfo: self.settings.hidePersonalInfo)
        return visible.map { account in
            let usage = MidasCodexAccountPolicy.usage(
                for: account,
                entry: MidasCodexAccountPolicy.snapshot(for: account, in: snapshots),
                providerSnapshot: self.store.snapshot(for: .codex),
                providerError: self.store.error(for: .codex),
                refreshGuard: self.store.lastCodexAccountScopedRefreshGuard)
            let snapshot = usage.snapshot
            let card = self.menuCardModel(
                for: provider,
                snapshotOverride: snapshot,
                errorOverride: usage.error,
                forceOverrideCard: true,
                accountOverride: self.accountInfo(for: account))
            let presentation = MidasProviderPresentation.make(
                provider: provider,
                card: card,
                snapshot: snapshot,
                tokenSnapshot: nil,
                isRefreshing: self.store.refreshingProviders.contains(provider),
                isStale: MidasCodexAccountPolicy.isStale(
                    snapshot: snapshot,
                    error: usage.error,
                    refreshInterval: self.settings.refreshFrequency.seconds))
            return MidasAccountPresentation(
                id: account.id,
                isPrimary: account.isActive,
                presentation: presentation,
                displayName: names[account.id])
        }
    }
}

extension EnvironmentValues {
    @Entry var midasOverviewTile = false
}

struct MidasAccountQuotaBar: View {
    static let iconSize: CGFloat = 13

    let metric: MidasQuotaMetric
    var label: String?
    var reading: MidasMeterReading?
    @Environment(\.midasOverviewTile) private var tile

    private var icon: NSImage? {
        self.metric.iconAssetName.flatMap { MidasProviderLogoLoader.templateImage(named: $0, size: Self.iconSize) }
    }

    private var status: some View {
        Text(self.metric.valueText)
            .font(self.tile ? .system(size: 11, weight: .medium, design: .monospaced) : .callout)
            .monospacedDigit()
            .foregroundStyle(self.metric.statusText != nil ? MidasTheme.secondaryText :
                self.metric.remainingPercent <= 10 && self.reading?.stale != true ? MidasTheme.warning : Color.primary)
            .fixedSize()
    }

    private var name: some View {
        HStack(spacing: 5) {
            if self.label == nil, let icon = self.icon {
                Image(nsImage: icon)
                    .renderingMode(.template)
                    .resizable()
                    .frame(width: Self.iconSize, height: Self.iconSize)
                    .foregroundStyle(MidasTheme.secondaryText)
                    .accessibilityHidden(true)
            }
            Text(self.label ?? self.metric.title).lineLimit(1).truncationMode(.middle)
        }
        .font(self.tile ? .system(size: 12) : .callout)
    }

    var body: some View {
        TimelineView(.everyMinute) { _ in
            self.content(at: Date())
        }
    }

    private func content(at now: Date) -> some View {
        let reset = MidasAccountQuotaLayout.resetLine(self.metric, includesWindow: self.label != nil, now: now)
        let detail = Text(reset).font(.caption).foregroundStyle(MidasTheme.secondaryText)
        return VStack(alignment: .leading, spacing: self.tile ? 5 : 6) {
            ViewThatFits(in: .horizontal) {
                if self.tile, self.metric.statusText == nil {
                    VStack(spacing: 5) {
                        HStack(spacing: 7) {
                            self.name.fixedSize()
                            Spacer(minLength: 1)
                            self.status
                            detail.fixedSize()
                        }
                        MidasRemainingBar(percent: self.metric.remainingPercent, reading: self.reading)
                    }
                }
                VStack(alignment: .leading, spacing: self.tile ? 5 : 6) {
                    HStack(spacing: 5) {
                        self.name
                        Spacer(minLength: 4)
                        self.status
                    }
                    if self.metric.statusText == nil {
                        MidasRemainingBar(percent: self.metric.remainingPercent, reading: self.reading)
                    }
                    detail
                }
            }
        }
        .help(self.metric.helpText ?? reset)
    }
}

/// Claude-style bar for Meta usage: title, percent left, the same remaining-bar
/// capsule as quota providers (warning when headroom runs low), and a caption
/// naming the busiest-window baseline. No reset line is shown because Meta
/// reports no reset.
struct MidasActivityBar: View {
    let metric: MidasActivityMetric

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                Text(self.metric.title)
                    .lineLimit(1).truncationMode(.middle)
                Spacer(minLength: 8)
                Text(self.metric.valueText).monospacedDigit()
            }
            .font(.callout)
            MidasRemainingBar(percent: self.metric.remainingPercent, warningWhenLow: false)
            Text(self.metric.detailText)
                .font(.caption).foregroundStyle(MidasTheme.secondaryText)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(self.metric.title) usage left")
        .accessibilityValue("\(self.metric.valueText), \(self.metric.detailText)")
    }
}

struct MidasAccountOverviewBars: View {
    let accounts: [MidasAccountPresentation]

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            ForEach(self.accounts) { account in
                VStack(alignment: .leading, spacing: 10) {
                    let metrics = MidasAccountQuotaLayout.overviewMetrics(account.presentation)
                    let name = account.displayName ?? account.presentation.account
                    if let first = metrics.first {
                        MidasAccountQuotaBar(
                            metric: first,
                            label: name,
                            reading: MidasMeterReading(first, item: account.presentation, accountID: account.id))
                            .help(account.presentation.account)
                        ForEach(metrics.dropFirst()) { metric in
                            MidasAccountQuotaBar(
                                metric: metric,
                                reading: MidasMeterReading(metric, item: account.presentation, accountID: account.id))
                        }
                    } else {
                        HStack {
                            Text(name).lineLimit(1).truncationMode(.middle)
                            Spacer(minLength: 8)
                            Text(MidasCodexAccountPolicy.emptyUsageText(account.presentation))
                                .foregroundStyle(MidasTheme.secondaryText)
                        }
                        .font(.callout)
                    }
                    MidasWeeklyProductUsage(presentation: account.presentation)
                    if account.presentation.resetCreditsText != nil {
                        MidasBankedResetsRow(presentation: account.presentation)
                    }
                    if account.presentation.isStale || account.presentation.error != nil {
                        Text(metrics.isEmpty ? "Needs attention" : "Last known usage")
                            .font(.caption).foregroundStyle(MidasTheme.warning)
                            .help(account.presentation.error ?? account.presentation.freshness)
                    }
                }
            }
        }
    }
}

extension StatusItemController {
    private func midasTokenAccountPresentations(for provider: UsageProvider) -> [MidasAccountPresentation] {
        let accounts = self.settings.tokenAccounts(for: provider)
        guard !accounts.isEmpty,
              accounts.count > 1 || self.settings.midasMenuBarAccountID(for: provider) != nil
              || accounts.contains(where: {
                  !self.settings.midasAccountLabel(for: provider, accountID: $0.id.uuidString).isEmpty
              })
        else { return [] }
        let names = self.settings.midasTokenAccountNames(
            for: provider, hidePersonalInfo: self.settings.hidePersonalInfo)
        let snapshots = Dictionary(
            (self.store.accountSnapshots[provider] ?? []).map { ($0.id, $0) },
            uniquingKeysWith: { _, new in new })
        return accounts.map { account in
            let entry = snapshots[account.id].flatMap {
                MidasTokenAccountPolicy.entryBelongs(to: account, entry: $0) ? $0 : nil
            }
            let snapshot = entry?.snapshot
            let identity = snapshot?.identity(for: provider)
            let card = self.menuCardModel(
                for: provider,
                snapshotOverride: snapshot,
                errorOverride: entry?.error,
                forceOverrideCard: true,
                accountOverride: AccountInfo(
                    email: identity?.accountEmail ?? account.externalIdentifier ?? account.label,
                    plan: identity?.loginMethod))
            let presentation = MidasProviderPresentation.make(
                provider: provider,
                card: card,
                snapshot: snapshot,
                tokenSnapshot: nil,
                isRefreshing: self.store.refreshingProviders.contains(provider),
                isStale: MidasCodexAccountPolicy.isStale(
                    snapshot: snapshot,
                    error: entry?.error,
                    refreshInterval: self.settings.refreshFrequency.seconds))
            return MidasAccountPresentation(
                id: account.id.uuidString,
                isPrimary: self.settings.selectedTokenAccount(for: provider)?.id == account.id,
                presentation: presentation,
                displayName: names[account.id.uuidString])
        }
    }
}

/// Reset credits are account-owned counts, separate from percentage quotas and scheduled resets.
struct MidasBankedResetsRow: View {
    let presentation: MidasProviderPresentation

    var body: some View {
        if self.presentation.provider == .codex || self.presentation.resetCreditsText != nil {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(self.presentation.resetCreditsLabel)
                Spacer(minLength: 8)
                Text(MidasBankedResetsState.value(self.presentation)).monospacedDigit()
            }
            .font(.caption)
            .foregroundStyle(MidasTheme.secondaryText)
            .help(self.presentation.resetCreditsHelp ?? "Reset availability has not been reported for this account.")
            .accessibilityElement(children: .combine)
        }
    }
}

enum MidasBankedResetsState {
    static func value(_ presentation: MidasProviderPresentation) -> String {
        if let count = presentation.resetCreditsText {
            return presentation.isStale || presentation.error != nil ? "\(count) · last known" : count
        }
        return presentation.isRefreshing ? "Refreshing…" : "Unavailable"
    }
}
