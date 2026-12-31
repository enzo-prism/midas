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
                Button("Choose menu bar account…") { self.showMenuBarPage() }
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

    func pinAction(_ entry: MidasLimits.Entry) -> some View {
        MidasLimitPin(
            entry: entry,
            settings: self.settings,
            actions: self.actions,
            presentation: self.presentation,
            select: self.selectMenuBar,
            change: self.showMenuBarPage)
    }
}

struct MidasLimitPin: View {
    let entry: MidasLimits.Entry
    let settings: SettingsStore
    let actions: MidasActions
    let presentation: (UsageProvider) -> MidasProviderPresentation
    let select: (MidasMenuBarChoice) -> Void
    var change: (() -> Void)?

    var body: some View {
        let provider = self.entry.id.provider
        let mode = self.settings.midasMenuBarMode.showing(provider, constellation: self.settings.midasConstellation)
        let pin = self.settings.midasMenuBarAccountID(for: provider)
        let pinned = self.settings.midasMenuBarFocusProvider == provider
            && self.settings.midasMenuBarMode == mode && pin == self.entry.id.account
        let item = self.item
        let quota = item.flatMap { mode == .orbit
            ? MidasMenuBarPresentation.orbitQuota($0) : MidasMenuBarPresentation.quota($0)
        }
        if let quota, quota.statusText == nil {
            VStack(alignment: .leading, spacing: 7) {
                if quota.id != self.entry.metric.id {
                    Text("\(quota.title) · \(quota.valueText)").foregroundStyle(MidasTheme.secondaryText)
                }
                Button {
                    self.select(.init(provider: provider, accountID: self.entry.id.account))
                } label: {
                    Label(
                        pinned ? "Pinned in menu bar" : "Pin \(quota.title.lowercased()) to menu bar",
                        systemImage: pinned ? "checkmark" : "pin")
                }.disabled(pinned).buttonStyle(.bordered)
                    .help("Changes the menu bar display only. Your sign-in stays the same.")
                if pinned, let change {
                    Button("Choose another account…", action: change).buttonStyle(.link)
                }
            }
        }
    }

    private var item: MidasProviderPresentation? {
        let provider = self.entry.id.provider
        guard let id = self.entry.id.account else {
            let item = self.presentation(provider)
            return item.provider == provider ? item : nil
        }
        return self.actions.menuBarAccountPresentations(provider).first {
            $0.id == id && $0.presentation.provider == provider
        }?.presentation
    }
}
