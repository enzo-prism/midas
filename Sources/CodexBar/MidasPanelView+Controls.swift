import CodexBarCore
import SwiftUI

extension MidasPanelView {
    private var refreshing: Bool {
        !self.store.refreshingProviders.isEmpty || !self.store.tokenRefreshInFlight.isEmpty
    }

    var header: some View {
        HStack(spacing: 8) {
            if self.navigation.provider != nil || self.infoPage != nil {
                Button(action: self.back) {
                    Image(systemName: "chevron.left")
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(MidasRowStyle(radius: 14, compact: true))
                .help("Back").accessibilityLabel("Back")
                .keyboardShortcut("[", modifiers: .command)
            } else {
                Button(action: self.masked ? self.showLimits : self.actions.openOverview) {
                    HStack(spacing: 6) {
                        MidasPixelCrown(animated: !self.opaqueNavigation, gold: true)
                        Text("Midas").font(.system(size: 15, weight: .semibold)).tracking(-0.4)
                    }.frame(height: 26).contentShape(Rectangle())
                }
                .buttonStyle(MidasRowStyle(inset: 4, compact: true))
                .accessibilityLabel(self.masked ? "Show limits" : "Open Midas overview")
                .help(self.masked ? "Show limits" : "Open overview (⌘1)")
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
                        Group {
                            if self.refreshing {
                                if self.reduceMotion {
                                    Image(systemName: "hourglass")
                                } else {
                                    ProgressView().controlSize(.small)
                                }
                            } else { Image(systemName: "arrow.clockwise") }
                        }.foregroundStyle(MidasTheme.text).frame(width: 28, height: 28)
                    }
                    .help("Refresh usage").accessibilityLabel(self.refreshing ? "Refreshing usage" : "Refresh usage")
                    .keyboardShortcut("r", modifiers: .command)
                    Button { self.keepOpen.toggle(); self.actions.keepOpen(self.keepOpen) } label: {
                        Image(systemName: self.keepOpen ? "pin.fill" : "pin")
                            .foregroundStyle(self.keepOpen ? MidasTheme.gold : MidasTheme.text).frame(
                                width: 28,
                                height: 28)
                    }
                    .help(self.keepOpen ? "Close when clicking outside" : "Keep open")
                    .accessibilityLabel("Keep open").accessibilityValue(self.keepOpen ? "On" : "Off")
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
            Button(self.masked ? "End presentation mode" : "Hide amounts and account names") {
                self.settings.midasPanelPrivacy.toggle()
            }
            .disabled(self.settings.midasMenuBarMode == .legacy)
            if !self.masked {
                Button("Open overview", action: self.actions.openOverview)
                Button("Open limits") { self.showLimits() }.keyboardShortcut("2", modifiers: .command)
                Button("Estimate details…") { self.infoPage = .coverage }
                Button("Monthly history") { self.actions.openUsage(nil) }
                Divider()
                Toggle("Show all provider meters", isOn: Binding(
                    get: { self.settings.midasExpandedMeters },
                    set: { self.settings.midasExpandedMeters = $0 }))
                Menu("Menu-bar provider") { self.providerChoices }
                Button("Provider actions & accounts…", action: self.actions.legacyMenu)
                Button("Settings…", action: self.actions.settings).keyboardShortcut(",", modifiers: .command)
            }
            Button("Check for Updates…", action: self.actions.checkForUpdates)
            Divider()
            Button("Quit Midas", action: self.actions.quit).keyboardShortcut("q", modifiers: .command)
        } label: {
            Image(systemName: "ellipsis").frame(width: 28, height: 28)
        }
        .menuStyle(.borderlessButton).menuIndicator(.hidden)
        .fixedSize().help("More actions").accessibilityLabel("More actions")
    }

    var providerChoices: some View {
        ForEach(self.providers, id: \.self) { provider in self.menuBarProviderChoice(provider) }
    }

    @ViewBuilder
    func menuBarProviderChoice(_ provider: UsageProvider) -> some View {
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
                        Label("Follow current account", systemImage: "checkmark")
                    } else {
                        Text("Follow current account")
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
                self.selectMenuBarAccount(selectedID, provider: provider)
            } label: {
                if isFocused {
                    Label(name, systemImage: "checkmark")
                } else {
                    Text(name)
                }
            }
        }
    }

    func selectMenuBarAccount(_ accountID: String?, provider: UsageProvider) {
        self.settings.setMidasMenuBarAccountID(accountID, for: provider)
        self.settings.midasMenuBarFocusProvider = provider
        if self.settings.midasMenuBarMode != .focus { self.settings.midasMenuBarMode = .orbit }
        self.pinFlash = true
        self.retry(provider)
    }

    @ViewBuilder var footer: some View {
        if self.masked {
            HStack {
                Label("Presentation mode", systemImage: "eye.slash")
                Spacer()
                Button("Reveal") { self.settings.midasPanelPrivacy = false }.buttonStyle(.link)
            }.font(.caption)
        } else {
            self.standardFooter
        }
    }

    private var standardFooter: some View {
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
}

extension MidasPanelView {
    func retry(_ provider: UsageProvider) {
        if let retry = self.actions.retryProvider { retry(provider) } else { self.actions.refresh() }
    }

    @ViewBuilder func pinAction(_ entry: MidasLimits.Entry) -> some View {
        let provider = entry.id.provider
        let pin = self.settings.midasMenuBarAccountID(for: provider)
        let pinned = self.settings.midasMenuBarFocusProvider == provider && self.displaysPin && pin == entry.id.account
        let account = self.actions.menuBarAccountPresentations(provider).first { $0.id == entry.id.account }
        let item = entry.id.account == nil ? self.presentation(provider) : account?.presentation
        let quota = item.flatMap { self.settings.midasMenuBarMode == .focus
            ? MidasMenuBarPresentation.quota($0) : MidasMenuBarPresentation.orbitQuota($0)
        }
        if let quota {
            VStack(alignment: .leading, spacing: 7) {
                if quota.id != entry.metric.id {
                    Text("\(quota.title) · \(quota.valueText)").foregroundStyle(MidasTheme.secondaryText)
                }
                Button {
                    self.selectMenuBarAccount(entry.id.account, provider: provider)
                } label: {
                    Label(
                        pinned ? "Pinned in menu bar" : "Pin \(quota.title.lowercased()) to menu bar",
                        systemImage: pinned ? "checkmark" : "pin")
                }.disabled(pinned).buttonStyle(.bordered)
            }
        }
    }
}
