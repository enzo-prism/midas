import CodexBarCore
import Foundation
import Testing
@testable import CodexBar

@Suite(.serialized)
@MainActor
struct MidasMenuBarChoiceTests {
    @Test func everyAccountIsListedDirectlyUnderItsProvider() {
        let group = MidasMenuBarChoice.group(
            provider: .claude,
            accounts: [
                .init(id: "a", name: "Personal", identity: "me@example.com", isCurrent: false),
                .init(id: "b", name: "Work", identity: "work@example.com", isCurrent: true),
            ],
            selectedAccountID: nil)
        #expect(!group.isSingle)
        #expect(group.options.map(\.id.accountID) == [nil, "a", "b"])
        #expect(group.options.map(\.fullTitle) == [
            "Current account (now Work)", "Personal (me@example.com)", "Work (work@example.com)",
        ])
    }

    @Test func providerWithoutSeparateAccountsIsOneChoice() {
        for accounts in [[], [MidasMenuBarChoice.Account(id: "a", name: "Me", identity: "", isCurrent: true)]] {
            let group = MidasMenuBarChoice.group(provider: .claude, accounts: accounts, selectedAccountID: nil)
            #expect(group.isSingle)
            #expect(group.options.first?.title == "Claude")
            #expect(group.options.first?.id == .init(provider: .claude, accountID: nil))
        }
    }

    @Test func removedAccountStaysVisibleButCannotBeChosen() {
        let group = MidasMenuBarChoice.group(
            provider: .claude,
            accounts: [.init(id: "a", name: "a@example.com", identity: "a@example.com", isCurrent: true)],
            selectedAccountID: "removed")
        #expect(group.options.map(\.isAvailable) == [true, true, false])
        #expect(group.options[1].detail == nil)
        #expect(group.options.last?.id.accountID == "removed")
    }

    @Test func choosingKeepsStylesThatCanShowTheAccount() {
        #expect(MidasMenuBarMode.orbit.showing(.claude, constellation: []) == .orbit)
        #expect(MidasMenuBarMode.focus.showing(.claude, constellation: []) == .focus)
        #expect(MidasMenuBarMode.constellation.showing(.claude, constellation: [.claude]) == .constellation)
        #expect(MidasMenuBarMode.constellation.showing(.claude, constellation: [.codex]) == .orbit)
        #expect(MidasMenuBarMode.crown.showing(.claude, constellation: [.claude]) == .orbit)
        #expect(MidasPanelView.styleNote(.focus, constellation: []) == nil)
        #expect(MidasPanelView.styleNote(.crown, constellation: [])?.contains("from Crown to Orbit") == true)
    }

    @Test func choosingClaudeAccountSavesProviderAndAccountWithoutChangingSignIn() throws {
        let (settings, defaults, suite) = try self.makeSettings()
        defer { defaults.removePersistentDomain(forName: TestUserDefaults.domain(suite)) }
        self.addClaudeAccounts(settings)
        settings.midasMenuBarMode = .focus
        let signedIn = settings.selectedTokenAccount(for: .claude)?.id
        let other = try #require(settings.tokenAccounts(for: .claude).first { $0.id != signedIn })
        let choice = MidasMenuBarChoice(provider: .claude, accountID: other.id.uuidString)
        settings.selectMidasMenuBar(choice)
        #expect(settings.midasMenuBarChoice == choice)
        #expect(settings.midasMenuBarMode == .focus)
        #expect(settings.selectedTokenAccount(for: .claude)?.id == signedIn)
        settings.selectMidasMenuBar(.init(provider: .codex, accountID: nil))
        #expect(settings.midasMenuBarChoice.provider == .codex)
        #expect(settings.midasMenuBarAccountID(for: .claude) == other.id.uuidString)
    }

    @Test func settingsNamesClaudeAccountsByNicknameAndHonorsPrivacy() throws {
        let (settings, defaults, suite) = try self.makeSettings()
        defer { defaults.removePersistentDomain(forName: TestUserDefaults.domain(suite)) }
        self.addClaudeAccounts(settings)
        #expect(settings.midasMenuBarAccounts(for: .claude).map(\.name) == ["Personal", "Business"])
        let first = try #require(settings.tokenAccounts(for: .claude).first)
        settings.setMidasAccountLabel("Home", for: .claude, accountID: first.id.uuidString)
        #expect(settings.midasMenuBarAccounts(for: .claude).map(\.name) == ["Home", "Business"])
        settings.hidePersonalInfo = true
        let hidden = settings.midasMenuBarAccounts(for: .claude)
        #expect(hidden.map(\.name) == ["Account 1", "Account 2"])
        #expect(hidden.allSatisfy(\.identity.isEmpty))
    }

    private func addClaudeAccounts(_ settings: SettingsStore) {
        for (label, email) in [("Personal", "sam@home.example"), ("Business", "sam@work.example")] {
            settings.addTokenAccount(
                provider: .claude, label: label, token: "fixture-\(label)", externalIdentifier: email)
        }
    }

    private func makeSettings() throws -> (SettingsStore, UserDefaults, String) {
        let suite = "MidasMenuBarChoiceTests-\(UUID().uuidString)"
        let defaults = try #require(TestUserDefaults.suite(suite))
        let settings = SettingsStore(
            userDefaults: defaults,
            configStore: testConfigStore(suiteName: suite, reset: false),
            zaiTokenStore: NoopZaiTokenStore(),
            syntheticTokenStore: NoopSyntheticTokenStore(),
            tokenAccountStore: InMemoryTokenAccountStore())
        return (settings, defaults, suite)
    }
}
