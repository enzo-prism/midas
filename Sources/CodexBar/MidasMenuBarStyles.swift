import CodexBarCore
import KeyboardShortcuts
import SwiftUI

/// The same passive layer-backed view that draws the live item, using only sample values.
struct MidasMenuBarSample: NSViewRepresentable {
    let reading: MidasMenuBarPresentation

    func makeNSView(context: Context) -> MidasMenuBarView {
        MidasMenuBarView(frame: NSRect(x: 0, y: 0, width: self.reading.width, height: 24))
    }

    func updateNSView(_ view: MidasMenuBarView, context: Context) {
        view.update(presentation: self.reading, reduceMotion: true)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: MidasMenuBarView, context: Context) -> CGSize? {
        CGSize(width: self.reading.width, height: 24)
    }
}

struct MidasMenuBarStyles: View {
    @Bindable var settings: SettingsStore
    private let primary: [MidasMenuBarMode] = [.orbit, .crown, .focus, .ledger, .constellation]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Menu bar style").font(.headline)
            ForEach(self.primary) { mode in
                let selected = self.settings.midasMenuBarMode == mode
                Button {
                    self.settings.midasMenuBarMode = mode
                } label: {
                    HStack(spacing: 9) {
                        Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(selected ? MidasTheme.gold : MidasTheme.secondaryText)
                        Text(mode.label).fontWeight(.medium)
                        Spacer()
                        MidasMenuBarSample(reading: self.preview(mode))
                            .fixedSize().allowsHitTesting(false).accessibilityHidden(true)
                    }
                    .padding(.horizontal, 10).frame(height: 34)
                    .background(
                        selected ? MidasTheme.gold.opacity(0.09) : MidasTheme.surface,
                        in: RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(MidasRowStyle(radius: 8, brackets: true))
                .accessibilityAddTraits(selected ? .isSelected : [])
                .accessibilityHint(DisplayPane.menuBarDescription(mode))
                .help(DisplayPane.menuBarDescription(mode))
            }
            HStack {
                Menu {
                    ForEach(MidasMenuBarMode.allCases.filter { !self.primary.contains($0) }) { mode in
                        Button(mode.label) { self.settings.midasMenuBarMode = mode }
                    }
                } label: {
                    Text(self.primary.contains(self.settings.midasMenuBarMode)
                        ? "More styles" : self.settings.midasMenuBarMode.label)
                }.fixedSize()
                if !self.primary.contains(self.settings.midasMenuBarMode), self.settings.midasMenuBarMode != .legacy {
                    MidasMenuBarSample(reading: self.preview(self.settings.midasMenuBarMode)).fixedSize()
                }
            }
            Text(DisplayPane.menuBarDescription(self.settings.midasMenuBarMode))
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Text("Actual size · Example values · Legacy icon settings are preserved.")
                .font(.caption).foregroundStyle(.secondary)
            HStack {
                Text("Open menu shortcut")
                Spacer()
                KeyboardShortcuts.Recorder(for: .openMenu)
            }
        }
    }

    private func preview(_ mode: MidasMenuBarMode) -> MidasMenuBarPresentation {
        let provider = self.settings.midasMenuBarFocusProvider
        let hide = self.settings.midasMenuBarHideSpend || self.settings.midasMenuPrivacy
        let title = switch mode {
        case .ledger: hide ? "••••" : "≈$73.20 +12%"
        case .crown: ""
        case .focus: "72%"
        case .orbit: hide ? "••••" : "$73.20"
        case .constellation: "C 72%  GB 38%  M —"
        case .live: (hide ? "••••" : "$73") + " · C72% · GB38%"
        default: hide ? "••••" : DisplayPane.menuBarPreview(mode)
        }
        var result = MidasMenuBarPresentation(
            title: title,
            accessibilityLabel: mode.label,
            tooltip: mode.label,
            isRefreshing: false,
            attention: false,
            isStale: false,
            width: mode == .crown ? 36 : nil,
            orbitProvider: mode == .orbit ? provider : nil,
            orbitRemainingPercent: mode == .orbit ? 72 : nil)
        result.crownOnly = mode == .crown
        result.focusMark = mode == .focus ? provider : nil
        return result
    }
}

struct MidasMenuAccountPicker: View {
    @Bindable var settings: SettingsStore
    let provider: UsageProvider

    private var accounts: [(id: String, identity: String)] {
        if self.provider == .codex {
            return self.settings.codexVisibleAccountProjection.visibleAccounts.map { ($0.id, $0.email) }
        }
        return self.settings.tokenAccounts(for: self.provider).map { (
            $0.id.uuidString,
            $0.externalIdentifier ?? $0.label) }
    }

    var body: some View {
        let accounts = self.accounts
        let selected = self.settings.midasMenuBarAccountID(for: self.provider)
        let names = MidasAccountNames.resolve(
            identities: accounts,
            provider: self.provider,
            aliases: self.settings.midasAccountAliases,
            hidePersonalInfo: self.settings.hidePersonalInfo || self.settings.midasMenuPrivacy)
        if accounts.count > 1 || selected != nil {
            Picker(
                (ProviderDefaults.metadata[self.provider]?.displayName ?? self.provider.rawValue) + " account",
                selection: Binding(
                    get: { self.settings.midasMenuBarAccountID(for: self.provider) },
                    set: { self.settings.setMidasMenuBarAccountID($0, for: self.provider) }))
            {
                Text("Follow current account").tag(String?.none)
                if let selected, !accounts.contains(where: { $0.id == selected }) {
                    Text("Pinned account unavailable").tag(Optional(selected)).disabled(true)
                }
                ForEach(accounts, id: \.id) { account in
                    Text(names[account.id] ?? "Account").tag(Optional(account.id))
                }
            }.pickerStyle(.menu)
            Text("Monitoring an account leaves your sign-in and combined estimate unchanged.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
}

struct MidasConstellationPicker: View {
    @Bindable var settings: SettingsStore
    let providers: [UsageProvider]

    var body: some View {
        let pinned = self.settings.midasConstellation
        Menu {
            Button("Automatic order") { self.settings.midasConstellation = [] }
            Divider()
            ForEach(pinned + self.providers.filter { !pinned.contains($0) }, id: \.self) { provider in
                let name = ProviderDefaults.metadata[provider]?.displayName ?? provider.rawValue
                Button {
                    if pinned.contains(provider) {
                        self.settings.midasConstellation = pinned.filter { $0 != provider }
                    } else {
                        self.settings.midasConstellation = pinned + [provider]
                    }
                } label: {
                    if pinned.contains(provider) {
                        Label(name, systemImage: "checkmark")
                    } else {
                        Text(name)
                    }
                }.disabled(!pinned.contains(provider) && pinned.count >= 3)
            }
        } label: {
            Text(pinned.isEmpty ? "Automatic order" : pinned.map {
                ProviderDefaults.metadata[$0]?.displayName ?? $0.rawValue
            }.joined(separator: " · "))
        }
        .accessibilityLabel("Constellation providers")
        ForEach(pinned, id: \.self) { provider in
            MidasMenuAccountPicker(settings: self.settings, provider: provider)
        }
    }
}
