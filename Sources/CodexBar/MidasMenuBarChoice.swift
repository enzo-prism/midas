import CodexBarCore
import SwiftUI

/// One selectable reading for the menu bar. A nil account follows the provider's current sign-in.
struct MidasMenuBarChoice: Hashable {
    let provider: UsageProvider
    let accountID: String?

    struct Account: Equatable {
        let id: String
        let name: String
        let identity: String
        let isCurrent: Bool
    }

    struct Option: Identifiable, Equatable {
        let id: MidasMenuBarChoice
        let title: String
        let detail: String?
        var isAvailable = true

        var fullTitle: String {
            self.detail.map { "\(self.title) (\($0))" } ?? self.title
        }
    }

    struct Group: Identifiable, Equatable {
        let id: UsageProvider
        let name: String
        let options: [Option]

        /// A provider without separate accounts needs one row, not a heading and a row.
        var isSingle: Bool {
            self.options.count == 1
        }
    }

    static func group(
        provider: UsageProvider,
        accounts: [Account],
        selectedAccountID: String?) -> Group
    {
        let name = ProviderDefaults.metadata[provider]?.displayName ?? provider.rawValue
        guard accounts.count > 1 || selectedAccountID != nil else {
            let option = Option(id: .init(provider: provider, accountID: nil), title: name, detail: nil)
            return Group(id: provider, name: name, options: [option])
        }
        let current = accounts.first(where: \.isCurrent) ?? accounts.first
        var options = [Option(
            id: .init(provider: provider, accountID: nil),
            title: "Current account",
            detail: current.map { "now \($0.name)" })]
        options += accounts.map { account in
            let identity = account.identity.trimmingCharacters(in: .whitespacesAndNewlines)
            return Option(
                id: .init(provider: provider, accountID: account.id),
                title: account.name,
                detail: identity.isEmpty || identity == account.name ? nil : identity)
        }
        if let selectedAccountID, !accounts.contains(where: { $0.id == selectedAccountID }) {
            options.append(Option(
                id: .init(provider: provider, accountID: selectedAccountID),
                title: "Pinned account unavailable",
                detail: nil,
                isAvailable: false))
        }
        return Group(id: provider, name: name, options: options)
    }
}

extension MidasMenuBarMode {
    /// Keep a style that can show the choice. Other styles have no place for one account's capacity.
    func showing(_ provider: UsageProvider, constellation: [UsageProvider]) -> Self {
        switch self {
        case .orbit, .focus: self
        case .constellation where constellation.contains(provider): self
        default: .orbit
        }
    }
}

extension SettingsStore {
    var midasMenuBarChoice: MidasMenuBarChoice {
        let provider = self.midasMenuBarFocusProvider
        return .init(provider: provider, accountID: self.midasMenuBarAccountID(for: provider))
    }

    func selectMidasMenuBar(_ choice: MidasMenuBarChoice) {
        self.setMidasMenuBarAccountID(choice.accountID, for: choice.provider)
        self.midasMenuBarFocusProvider = choice.provider
        let mode = self.midasMenuBarMode.showing(choice.provider, constellation: self.midasConstellation)
        if self.midasMenuBarMode != mode { self.midasMenuBarMode = mode }
    }

    /// The panel and Settings must name an account the same way, including its sign-in nickname.
    func midasTokenAccountNames(for provider: UsageProvider, hidePersonalInfo: Bool) -> [String: String] {
        let accounts = self.tokenAccounts(for: provider)
        var aliases = self.midasAccountAliases
        for account in accounts where account.externalIdentifier != nil && !account.label.contains("@") {
            let key = provider.rawValue + ":" + account.id.uuidString
            if aliases[key] == nil { aliases[key] = account.label }
        }
        return MidasAccountNames.resolve(
            identities: accounts.map { ($0.id.uuidString, $0.externalIdentifier ?? $0.label) },
            provider: provider,
            aliases: aliases,
            hidePersonalInfo: hidePersonalInfo)
    }

    func midasMenuBarAccounts(for provider: UsageProvider) -> [MidasMenuBarChoice.Account] {
        let hidden = self.hidePersonalInfo || self.midasMenuPrivacy
        if provider == .codex {
            let accounts = MidasCodexAccountPolicy.visibleAccounts(
                self.codexVisibleAccountProjection.visibleAccounts, trackAll: true, stacked: false)
            let names = MidasAccountNames.resolve(
                identities: accounts.map { ($0.id, $0.email) },
                provider: provider,
                aliases: self.midasAccountAliases,
                hidePersonalInfo: hidden)
            return accounts.map {
                .init(
                    id: $0.id,
                    name: names[$0.id] ?? "Account",
                    identity: hidden ? "" : $0.email,
                    isCurrent: $0.isActive)
            }
        }
        let names = self.midasTokenAccountNames(for: provider, hidePersonalInfo: hidden)
        let currentID = self.selectedTokenAccount(for: provider)?.id
        return self.tokenAccounts(for: provider).map {
            .init(
                id: $0.id.uuidString,
                name: names[$0.id.uuidString] ?? "Account",
                identity: hidden ? "" : $0.externalIdentifier ?? $0.label,
                isCurrent: $0.id == currentID)
        }
    }
}

/// Settings picks the provider and account together, so neither step can leave the other behind.
struct MidasMenuBarChoicePicker: View {
    @Bindable var settings: SettingsStore
    let title: String
    let providers: [UsageProvider]
    let refresh: (UsageProvider) -> Void

    var body: some View {
        let selected = self.settings.midasMenuBarChoice
        let groups = self.providers.map { provider in
            MidasMenuBarChoice.group(
                provider: provider,
                accounts: self.settings.midasMenuBarAccounts(for: provider),
                selectedAccountID: self.settings.midasMenuBarAccountID(for: provider))
        }
        Picker(self.title, selection: Binding(
            get: { selected },
            set: { choice in
                self.settings.selectMidasMenuBar(choice)
                self.refresh(choice.provider)
            })) {
                if !self.providers.contains(selected.provider) {
                    let name = ProviderDefaults.metadata[selected.provider]?.displayName ?? selected.provider.rawValue
                    Text("\(name) (not enabled)").tag(selected).disabled(true)
                }
                ForEach(groups) { group in
                    Section {
                        ForEach(group.options) { option in
                            HStack(spacing: 8) {
                                MidasProviderLogo(provider: group.id, size: 16)
                                Text(group.isSingle ? option.title : "\(group.name) · \(option.fullTitle)")
                            }
                            .tag(option.id)
                            .disabled(!option.isAvailable)
                        }
                    }
                }
            }
            .pickerStyle(.menu)
        Text("Showing an account here doesn’t change your sign-in or combined estimate.")
            .font(.caption).foregroundStyle(.secondary)
    }
}

/// An inline page: every account is one click away, and a refresh cannot collapse it like an open submenu.
extension MidasPanelView {
    func menuBarPage(_ reading: MidasPanelReading) -> some View {
        let mode = self.settings.midasMenuBarMode
        return VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Show in menu bar").font(.headline)
                Text("Choose a provider or account. Your sign-in stays the same.")
                    .font(.caption).foregroundStyle(MidasTheme.secondaryText)
                if let note = Self.styleNote(mode, constellation: self.settings.midasConstellation) {
                    Text(note).font(.caption).foregroundStyle(MidasTheme.secondaryText)
                }
            }.fixedSize(horizontal: false, vertical: true)
            if reading.providers.isEmpty {
                Button("Enable a provider…", action: self.actions.settings).buttonStyle(.link)
            }
            ForEach(reading.providers, id: \.self) { provider in
                Divider()
                self.menuBarGroup(provider, reading: reading)
            }
        }
    }

    static func styleNote(_ mode: MidasMenuBarMode, constellation: [UsageProvider]) -> String? {
        switch mode {
        case .orbit, .focus: nil
        case .constellation where !constellation.isEmpty:
            "Providers you haven’t pinned in Constellation switch the menu bar style to Orbit."
        default: "Choosing one switches the menu bar style from \(mode.label) to Orbit."
        }
    }

    @ViewBuilder
    private func menuBarGroup(_ provider: UsageProvider, reading: MidasPanelReading) -> some View {
        let accounts = self.actions.menuBarAccountPresentations(provider)
        let hidden = self.settings.hidePersonalInfo
        let group = MidasMenuBarChoice.group(
            provider: provider,
            accounts: accounts.map {
                .init(
                    id: $0.id,
                    name: $0.displayName ?? "Account",
                    identity: hidden ? "" : $0.presentation.account,
                    isCurrent: $0.isPrimary)
            },
            selectedAccountID: self.settings.midasMenuBarAccountID(for: provider))
        VStack(alignment: .leading, spacing: 2) {
            if !group.isSingle {
                HStack(spacing: 8) {
                    MidasProviderTile(provider: provider, size: 22).accessibilityHidden(true)
                    Text(group.name).fontWeight(.semibold)
                }.accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
            }
            ForEach(group.options) { option in
                let item = group.isSingle ? reading.items[provider] : MidasMenuBarAccountSelection.selectedAccount(
                    accounts: accounts, selectedAccountID: option.id.accountID)?.presentation
                self.menuBarOption(option, group: group, item: item)
            }
        }
    }

    private func menuBarOption(
        _ option: MidasMenuBarChoice.Option,
        group: MidasMenuBarChoice.Group,
        item: MidasProviderPresentation?) -> some View
    {
        let selected = self.settings.midasMenuBarChoice == option.id
        let quota = item.flatMap {
            self.settings.midasMenuBarMode == .focus
                ? MidasMenuBarPresentation.quota($0) : MidasMenuBarPresentation.orbitQuota($0)
        }
        return Button {
            self.selectMenuBar(option.id)
            // Return to the pinned card, which confirms the new reading.
            self.infoPage = nil
            self.target = nil
            self.navigation.provider = nil
            self.navigation.section = .analytics
        } label: {
            HStack(spacing: 8) {
                if group.isSingle {
                    MidasProviderTile(provider: group.id, size: 22).accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(option.title).fontWeight(group.isSingle ? .semibold : .regular)
                    if let detail = option.detail {
                        Text(detail).font(.caption).foregroundStyle(MidasTheme.secondaryText)
                    }
                }.lineLimit(1).truncationMode(.middle)
                Spacer(minLength: 4)
                if option.isAvailable {
                    Text(quota?.valueText ?? "No limit reading")
                        .font(.caption).monospacedDigit().foregroundStyle(MidasTheme.secondaryText).fixedSize()
                }
                Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(MidasTheme.gold)
                    .opacity(selected ? 1 : 0).accessibilityHidden(true)
            }
            .padding(.leading, group.isSingle ? 0 : 30)
            .frame(minHeight: 34).contentShape(Rectangle())
        }
        .buttonStyle(MidasRowStyle(inset: 6, radius: 7, brackets: true))
        .disabled(!option.isAvailable)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(group.isSingle ? option.title : "\(group.name), \(option.fullTitle)")
        .accessibilityValue(quota?.valueText ?? "")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    func selectMenuBar(_ choice: MidasMenuBarChoice) {
        self.settings.selectMidasMenuBar(choice)
        self.pinFlash = true
        self.retry(choice.provider)
    }
}
