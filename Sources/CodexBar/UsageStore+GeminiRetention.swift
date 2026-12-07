import CodexBarCore
import Foundation

extension UsageStore {
    nonisolated static let geminiFiveHourWindowMinutes = 5 * 60
    nonisolated static let geminiWeeklyWindowMinutes = 7 * 24 * 60
    nonisolated static let geminiCLIDailyWindowMinutes = 24 * 60

    struct GeminiRetentionResult {
        let snapshot: UsageSnapshot
        let carriedRollingWindows: Bool
    }

    /// Carries forward unexpired Gemini rolling pool windows (5-hour and weekly) when a partial
    /// refresh — such as remote OAuth without `RetrieveUserQuotaSummary` or a transient desktop
    /// summary hiccup — returns only per-model quotas.
    ///
    /// Never overwrites fresh rolling windows, never crosses Google accounts, and never mixes
    /// rolling pools into Gemini CLI's 24-hour Pro/Flash/Flash Lite snapshots.
    nonisolated static func retainingGeminiRollingWindows(
        _ current: UsageSnapshot,
        previous: UsageSnapshot?,
        now: Date = Date()) -> GeminiRetentionResult
    {
        guard let previous else {
            return GeminiRetentionResult(snapshot: current, carriedRollingWindows: false)
        }
        guard current.primary?.windowMinutes != Self.geminiCLIDailyWindowMinutes,
              current.secondary?.windowMinutes != Self.geminiCLIDailyWindowMinutes,
              current.tertiary == nil
        else {
            return GeminiRetentionResult(snapshot: current, carriedRollingWindows: false)
        }
        guard Self.geminiAccountsCompatible(current: current, previous: previous) else {
            return GeminiRetentionResult(snapshot: current, carriedRollingWindows: false)
        }

        let carriedPrimary: RateWindow? = if current.primary == nil,
                                             let prevPrimary = previous.primary,
                                             prevPrimary.windowMinutes == Self.geminiFiveHourWindowMinutes,
                                             prevPrimary.resetsAt.map({ $0 > now }) ?? true
        {
            prevPrimary
        } else {
            nil
        }
        let carriedSecondary: RateWindow? = if current.secondary == nil,
                                               let prevSecondary = previous.secondary,
                                               prevSecondary.windowMinutes == Self.geminiWeeklyWindowMinutes,
                                               prevSecondary.resetsAt.map({ $0 > now }) ?? true
        {
            prevSecondary
        } else {
            nil
        }

        guard carriedPrimary != nil || carriedSecondary != nil else {
            return GeminiRetentionResult(snapshot: current, carriedRollingWindows: false)
        }

        let mergedIdentity: ProviderIdentitySnapshot? = {
            guard let currentID = current.identity else { return previous.identity }
            let resolvedPlan = currentID.loginMethod ?? previous.identity?.loginMethod
            let resolvedEmail = currentID.accountEmail ?? previous.identity?.accountEmail
            guard resolvedPlan != currentID.loginMethod || resolvedEmail != currentID.accountEmail else {
                return currentID
            }
            return ProviderIdentitySnapshot(
                providerID: currentID.providerID,
                accountEmail: resolvedEmail,
                accountOrganization: currentID.accountOrganization,
                loginMethod: resolvedPlan)
        }()

        let merged = current.withRateWindows(
            primary: current.primary ?? carriedPrimary,
            secondary: current.secondary ?? carriedSecondary,
            identity: mergedIdentity)
        return GeminiRetentionResult(snapshot: merged, carriedRollingWindows: true)
    }

    /// Keeps the last-known Gemini snapshot visible (badged stale via the surfaced error) when a
    /// refresh fails — for example while Antigravity desktop is closed — instead of blanking out
    /// the card and menu-bar ring. Account-mismatch failures are never preserved.
    nonisolated static func shouldPreserveGeminiSnapshot(
        after error: Error,
        priorSnapshot: UsageSnapshot?,
        expectedEmail: String?) -> Bool
    {
        guard let priorSnapshot else { return false }
        if case GeminiStatusProbeError.accountMismatch = error { return false }
        if case AntigravityStatusProbeError.accountMismatch = error { return false }
        let normalizedExpected = Self.normalizedGeminiEmail(expectedEmail)
        if let normalizedExpected,
           let priorEmail = Self.normalizedGeminiEmail(priorSnapshot.accountEmail(for: .gemini)),
           priorEmail != normalizedExpected
        {
            return false
        }
        return true
    }

    func expectedGeminiAccountEmail() -> String? {
        if let selected = self.settings.selectedTokenAccount(for: .gemini) {
            if let credentials = AntigravityOAuthCredentialsStore.credentials(fromTokenAccountValue: selected.token),
               let email = Self.normalizedGeminiEmail(credentials.resolvedAccountEmail)
            {
                return email
            }
            if let external = Self.normalizedGeminiEmail(selected.externalIdentifier) {
                return external
            }
        }
        return Self.normalizedGeminiEmail(self.settings.geminiAccountEmail)
    }

    func geminiSnapshotMatchesConfiguredAccount(_ snapshot: UsageSnapshot) -> Bool {
        guard let expected = self.expectedGeminiAccountEmail(),
              let actual = Self.normalizedGeminiEmail(snapshot.accountEmail(for: .gemini))
        else {
            return true
        }
        return expected == actual
    }

    func hydrateCachedProviderSnapshots() {
        // Hydrate z.ai's last successful snapshot so the card renders before the first network
        // refresh completes. This matches the Codex account-snapshot hydration pattern.
        if let zaiSnapshotStore = self.zaiSnapshotStore,
           let cachedZaiSnapshot = zaiSnapshotStore.load()
        {
            self.snapshots[.zai] = cachedZaiSnapshot
        }
        self.hydrateCachedGeminiSnapshot()
    }

    func hydrateCachedGeminiSnapshot() {
        guard let geminiSnapshotStore = self.geminiSnapshotStore,
              let cachedGeminiSnapshot = geminiSnapshotStore.load(),
              self.geminiSnapshotMatchesConfiguredAccount(cachedGeminiSnapshot)
        else {
            return
        }
        self.snapshots[.gemini] = cachedGeminiSnapshot
        self.lastKnownResetSnapshots[.gemini] = cachedGeminiSnapshot
    }

    func retainProviderSnapshot(
        _ snapshot: UsageSnapshot,
        provider: UsageProvider) -> (retained: UsageSnapshot, historySource: UsageSnapshot)
    {
        switch provider {
        case .cursor:
            let retained = Self.retainingCursorGrokBot(snapshot, previous: self.snapshots[.cursor])
            return (retained, retained)
        case .gemini:
            let retention = Self.retainingGeminiRollingWindows(snapshot, previous: self.snapshots[.gemini])
            return (retention.snapshot, retention.carriedRollingWindows ? snapshot : retention.snapshot)
        default:
            return (snapshot, snapshot)
        }
    }

    func persistProviderSnapshotIfNeeded(_ snapshot: UsageSnapshot, provider: UsageProvider) {
        if provider == .zai {
            // Persist the z.ai quota snapshot so the card renders instantly on cold launch
            // (the in-memory dictionary is rebuilt on each app start). modelUsage inside
            // ZaiUsageSnapshot is dropped at encode time to keep the cache compact.
            self.zaiSnapshotStore?.store(snapshot)
        } else if provider == .gemini {
            self.geminiSnapshotStore?.store(snapshot)
        }
    }

    func dropGeminiSnapshotIfAccountChanged() {
        guard let snapshot = self.snapshots[.gemini],
              !self.geminiSnapshotMatchesConfiguredAccount(snapshot)
        else {
            return
        }
        self.snapshots.removeValue(forKey: .gemini)
        self.lastKnownResetSnapshots.removeValue(forKey: .gemini)
        self.geminiSnapshotStore?.store(nil)
    }

    private nonisolated static func geminiAccountsCompatible(
        current: UsageSnapshot,
        previous: UsageSnapshot) -> Bool
    {
        let currentEmail = Self.normalizedGeminiEmail(current.accountEmail(for: .gemini))
        let previousEmail = Self.normalizedGeminiEmail(previous.accountEmail(for: .gemini))
        if let currentEmail, let previousEmail {
            return currentEmail == previousEmail
        }
        return true
    }

    private nonisolated static func normalizedGeminiEmail(_ raw: String?) -> String? {
        guard let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
              !trimmed.isEmpty
        else {
            return nil
        }
        return trimmed
    }
}
