import CodexBarCore
import Foundation
import Observation
import Testing
@testable import CodexBar

@Suite(.serialized)
@MainActor
struct MidasMenuBarSettingsTests {
    @Test @MainActor func constellationPersistsButPresentationModeIsTemporary() throws {
        let (settings, defaults, suite) = try self.makeSettings()
        defer { defaults.removePersistentDomain(forName: TestUserDefaults.domain(suite)) }
        settings.midasConstellation = [.claude, .codex, .codex, .meta, .cursor]
        settings.midasPanelPrivacy = true
        let reopened = self.store(defaults: defaults, suite: suite)
        #expect(reopened.midasConstellation == [.claude, .codex, .meta])
        #expect(!reopened.midasMenuPrivacy)
    }

    @Test func defaultsChooseLedgerWithoutChangingLegacyPreferences() throws {
        let (settings, defaults, suite) = try self.makeSettings()
        defer { defaults.removePersistentDomain(forName: TestUserDefaults.domain(suite)) }
        #expect(settings.midasMenuBarMode == .ledger)
        #expect(settings.midasMenuBarFocusProvider == .codex)
        #expect(!settings.midasMenuBarHideSpend)
        settings.mergeIcons = false
        settings.midasMenuBarMode = .focus
        settings.midasMenuBarMode = .legacy
        #expect(!settings.mergeIcons)
    }

    @Test func allPreferencesPersistAndReload() throws {
        let (settings, defaults, suite) = try self.makeSettings()
        defer { defaults.removePersistentDomain(forName: TestUserDefaults.domain(suite)) }
        settings.midasTrackAllAccounts = true
        settings.midasSpendPeriodSelection = "2026-08"
        settings.midasAccountAliases = ["codex:fixture": "Personal"]
        settings.midasMenuBarMode = .constellation
        settings.midasMenuBarFocusProvider = .meta
        settings.midasMenuBarHideSpend = true
        #expect(defaults.string(forKey: "midasMenuBarMode") == "constellation")
        #expect(defaults.string(forKey: "midasMenuBarFocusProvider") == "meta")
        #expect(defaults.bool(forKey: "midasMenuBarHideSpend"))
        let reloaded = self.store(defaults: defaults, suite: suite)
        #expect(reloaded.midasTrackAllAccounts)
        #expect(reloaded.midasSpendPeriodSelection == "2026-08")
        #expect(reloaded.midasAccountAliases == ["codex:fixture": "Personal"])
        #expect(reloaded.midasMenuBarMode == .constellation)
        #expect(reloaded.midasMenuBarFocusProvider == .meta)
        #expect(reloaded.midasMenuBarHideSpend)
    }

    @Test func menuBarAccountSelectionPersistsIndependentlyOfAuthenticationAndTracking() throws {
        let (settings, defaults, suite) = try self.makeSettings()
        defer { defaults.removePersistentDomain(forName: TestUserDefaults.domain(suite)) }
        let activeSource = settings.codexActiveSource
        let tracksAll = settings.midasTrackAllAccounts
        settings.setMidasMenuBarAccountID("business", for: .codex)
        settings.setMidasMenuBarAccountID("personal", for: .claude)
        let reloaded = self.store(defaults: defaults, suite: suite)
        #expect(reloaded.midasMenuBarAccountID(for: .codex) == "business")
        #expect(reloaded.midasMenuBarAccountID(for: .claude) == "personal")
        #expect(settings.codexActiveSource == activeSource)
        #expect(settings.midasTrackAllAccounts == tracksAll)
        reloaded.setMidasMenuBarAccountID(nil, for: .codex)
        #expect(reloaded.midasMenuBarAccountID(for: .codex) == nil)
        #expect(reloaded.midasMenuBarAccountID(for: .claude) == "personal")
        #expect(self.store(defaults: defaults, suite: suite).midasMenuBarAccountID(for: .codex) == nil)
    }

    @Test func menuBarAccountSelectionParticipatesInMenuObservation() throws {
        let (settings, defaults, suite) = try self.makeSettings()
        defer { defaults.removePersistentDomain(forName: TestUserDefaults.domain(suite)) }
        let flag = ObservationFlag()
        withObservationTracking {
            _ = settings.menuObservationToken
        } onChange: {
            flag.markChanged()
        }
        settings.setMidasMenuBarAccountID("business", for: .codex)
        #expect(flag.changed)
    }

    @Test func invalidStoredValuesHaveSafeDefaults() throws {
        let (_, defaults, suite) = try self.makeSettings()
        defer { defaults.removePersistentDomain(forName: TestUserDefaults.domain(suite)) }
        defaults.set("future-style", forKey: "midasMenuBarMode")
        defaults.set("missing-provider", forKey: "midasMenuBarFocusProvider")
        let reloaded = self.store(defaults: defaults, suite: suite)
        #expect(reloaded.midasMenuBarMode == .ledger)
        #expect(reloaded.midasMenuBarFocusProvider == .codex)
    }

    @Test func preferencesParticipateInObservation() throws {
        let (settings, defaults, suite) = try self.makeSettings()
        defer { defaults.removePersistentDomain(forName: TestUserDefaults.domain(suite)) }
        let flag = ObservationFlag()
        withObservationTracking {
            _ = settings.midasMenuBarMode
            _ = settings.midasMenuBarFocusProvider
            _ = settings.midasMenuBarHideSpend
        } onChange: {
            flag.markChanged()
        }
        settings.midasMenuBarHideSpend = true
        #expect(flag.changed)
    }

    @Test func descriptionsPreserveCodexWeeklyMeaning() {
        #expect(DisplayPane.menuBarDescription(.focus).contains("weekly capacity remaining"))
        #expect(DisplayPane.menuBarDescription(.ledger).contains("estimate"))
        #expect(MidasMenuBarMode.allCases.allSatisfy { !DisplayPane.menuBarPreview($0).isEmpty })
    }

    @Test func orbitMigrationPromotesNewAndLedgerMidasDefaultsOnlyOnce() throws {
        for initial in [nil, "ledger"] as [String?] {
            let suite = "MidasOrbitMigration-\(UUID().uuidString)"
            let defaults = try #require(TestUserDefaults.suite(suite))
            defer { defaults.removePersistentDomain(forName: TestUserDefaults.domain(suite)) }
            if let initial { defaults.set(initial, forKey: "midasMenuBarMode") }
            defaults.set("meta", forKey: "midasMenuBarFocusProvider")
            #expect(SettingsStore.loadMidasMenuBarMode(userDefaults: defaults, isMidasApp: true) == .orbit)
            #expect(defaults.string(forKey: "midasMenuBarFocusProvider") == "meta")
            defaults.set("ledger", forKey: "midasMenuBarMode")
            #expect(SettingsStore.loadMidasMenuBarMode(userDefaults: defaults, isMidasApp: true) == .ledger)
        }
    }

    @Test func orbitMigrationPreservesExplicitAlternativeModes() throws {
        for initial in [MidasMenuBarMode.focus, .constellation, .legacy, .orbit] {
            let suite = "MidasOrbitPreservation-\(UUID().uuidString)"
            let defaults = try #require(TestUserDefaults.suite(suite))
            defer { defaults.removePersistentDomain(forName: TestUserDefaults.domain(suite)) }
            defaults.set(initial.rawValue, forKey: "midasMenuBarMode")
            #expect(SettingsStore.loadMidasMenuBarMode(userDefaults: defaults, isMidasApp: true) == initial)
            #expect(defaults.bool(forKey: "midasMenuBarOrbitMigrationCompleted"))
        }
    }

    @Test func nonMidasLaunchDoesNotConsumeOrbitMigration() throws {
        let suite = "MidasOrbitOtherBundle-\(UUID().uuidString)"
        let defaults = try #require(TestUserDefaults.suite(suite))
        defer { defaults.removePersistentDomain(forName: TestUserDefaults.domain(suite)) }
        #expect(SettingsStore.loadMidasMenuBarMode(userDefaults: defaults, isMidasApp: false) == .ledger)
        #expect(!defaults.bool(forKey: "midasMenuBarOrbitMigrationCompleted"))
        #expect(SettingsStore.loadMidasMenuBarMode(userDefaults: defaults, isMidasApp: true) == .orbit)
    }

    private func makeSettings() throws -> (SettingsStore, UserDefaults, String) {
        let suite = "MidasMenuBarSettingsTests-\(UUID().uuidString)"
        let defaults = try #require(TestUserDefaults.suite(suite))
        return (self.store(defaults: defaults, suite: suite), defaults, suite)
    }

    private func store(defaults: UserDefaults, suite: String) -> SettingsStore {
        SettingsStore(
            userDefaults: defaults,
            configStore: testConfigStore(suiteName: suite, reset: false),
            zaiTokenStore: NoopZaiTokenStore(),
            syntheticTokenStore: NoopSyntheticTokenStore(),
            tokenAccountStore: InMemoryTokenAccountStore())
    }

    private final class ObservationFlag: @unchecked Sendable {
        private let lock = NSLock()
        private var value = false
        var changed: Bool {
            self.lock.lock()
            defer { self.lock.unlock() }
            return self.value
        }

        func markChanged() {
            self.lock.lock()
            self.value = true
            self.lock.unlock()
        }
    }
}

extension MidasMenuBarSettingsTests {
    @Test func selectingManagedCodexAccountPreservesLocalHistoryScope() throws {
        let (settings, defaults, suite) = try self.makeSettings()
        defer { defaults.removePersistentDomain(forName: TestUserDefaults.domain(suite)) }
        let account = ManagedCodexAccount(
            id: UUID(),
            email: "managed@example.com",
            managedHomePath: "/tmp/midas-fixture-managed-home",
            createdAt: 1,
            updatedAt: 1,
            lastAuthenticatedAt: 1)
        settings._test_activeManagedCodexAccount = account
        defer { settings._test_activeManagedCodexAccount = nil }
        settings._test_codexAccountSnapshotLoader = { source in
            CodexAccountReconciliationSnapshot(
                storedAccounts: [account],
                activeStoredAccount: source == .managedAccount(id: account.id) ? account : nil,
                liveSystemAccount: nil,
                matchingStoredAccountForLiveSystemAccount: nil,
                activeSource: source,
                hasUnreadableAddedAccountStore: false)
        }
        settings.midasTrackAllAccounts = false
        let store = UsageStore(
            fetcher: UsageFetcher(environment: [:]),
            browserDetection: BrowserDetection(cacheTTL: 0),
            settings: settings,
            startupBehavior: .testing,
            environmentBase: [:])
        let originalScope = store.tokenCostScope(for: .codex)
        settings.codexActiveSource = .managedAccount(id: account.id)
        #expect(settings.activeManagedCodexRemoteHomePath == account.managedHomePath)

        let selectedScope = store.tokenCostScope(for: .codex)
        #expect(selectedScope.codexHomePath == nil)
        #expect(selectedScope.additionalHomes.isEmpty)
        #expect(selectedScope.signature == originalScope.signature)
        #expect(selectedScope.signature == "codex:ambient")

        settings.midasTrackAllAccounts = true
        let allAccountsScope = store.tokenCostScope(for: .codex)
        #expect(allAccountsScope.codexHomePath == nil)
        #expect(allAccountsScope.additionalHomes == [account.managedHomePath])
        #expect(allAccountsScope.signature != selectedScope.signature)

        settings.midasTrackAllAccounts = false
        #expect(store.tokenCostScope(for: .codex).signature == originalScope.signature)
    }

    @Test func trackingAllAccountsDoesNotDependOnMenuLayout() throws {
        let (settings, defaults, suite) = try self.makeSettings()
        defer { defaults.removePersistentDomain(forName: TestUserDefaults.domain(suite)) }
        settings.multiAccountMenuLayout = .segmented
        settings.midasTrackAllAccounts = true
        let store = UsageStore(
            fetcher: UsageFetcher(environment: [:]),
            browserDetection: BrowserDetection(cacheTTL: 0),
            settings: settings,
            startupBehavior: .testing,
            environmentBase: [:])
        let accounts = (0..<8).map { index in
            ProviderTokenAccount(
                id: UUID(),
                label: "Fixture \(index)",
                token: "fixture-\(index)",
                addedAt: 0,
                lastUsed: nil)
        }
        #expect(store.shouldFetchAllTokenAccounts(provider: .openai, accounts: accounts))
        #expect(store.limitedTokenAccounts(accounts, selected: accounts.first).count == 8)
        #expect(store.tokenCostScope(for: .codex).codexHomePath == nil)
        #expect(store.tokenCostScope(for: .codex).signature.hasPrefix("codex:all:"))
        settings.midasTrackAllAccounts = false
        #expect(!store.shouldFetchAllTokenAccounts(provider: .openai, accounts: accounts))
        #expect(store.limitedTokenAccounts(accounts, selected: accounts.first).count == 6)
    }
}
