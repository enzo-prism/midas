import AppKit
import CodexBarCore
import Foundation
import SwiftUI
import Testing
@testable import CodexBar

struct MidasPresentationTests {
    private func window(_ used: Double, minutes: Int) -> RateWindow {
        RateWindow(usedPercent: used, windowMinutes: minutes, resetsAt: nil, resetDescription: nil)
    }

    private func present(_ snapshot: UsageSnapshot?, refreshing: Bool = false, stale: Bool = false)
        -> MidasProviderPresentation
    {
        MidasProviderPresentation.make(
            provider: .codex,
            card: nil,
            snapshot: snapshot,
            tokenSnapshot: nil,
            isRefreshing: refreshing,
            isStale: stale)
    }

    @Test func weeklyHeroIgnoresSessionRemaining() {
        let snapshot = UsageSnapshot(
            primary: self.window(99, minutes: 300),
            secondary: self.window(28, minutes: 10080),
            updatedAt: Date())
        let result = self.present(snapshot)
        #expect(result.hero?.remainingPercent == 72)
        #expect(result.hero?.title == "This week")
        #expect(result.metrics.first(where: { $0.id == "primary" })?.remainingPercent == 1)
    }

    @Test func missingWeeklyNeverFallsBackToSession() {
        let snapshot = UsageSnapshot(
            primary: self.window(10, minutes: 300),
            secondary: nil,
            updatedAt: Date())
        #expect(self.present(snapshot).hero == nil)
        #expect(self.present(snapshot).summary == "Weekly usage unavailable")
    }

    @Test func weeklyInPrimarySlotUsesWeeklySemantics() {
        let reset = Date().addingTimeInterval(3600)
        let snapshot = UsageSnapshot(
            primary: RateWindow(usedPercent: 40, windowMinutes: 10080, resetsAt: reset, resetDescription: nil),
            secondary: nil,
            updatedAt: Date())
        #expect(self.present(snapshot).hero?.remainingPercent == 60)
        #expect(self.present(snapshot).hero?.resetsAt == reset)
    }

    @Test func exhaustedIsDifferentFromUnknown() {
        let snapshot = UsageSnapshot(primary: nil, secondary: self.window(100, minutes: 10080), updatedAt: Date())
        #expect(self.present(snapshot).hero?.remainingPercent == 0)
        #expect(self.present(snapshot).hero?.isExhausted == true)
        #expect(self.present(nil).hero == nil)
    }

    @Test func cachedWeeklyRemainsVisibleDuringRefresh() {
        let snapshot = UsageSnapshot(primary: nil, secondary: self.window(28, minutes: 10080), updatedAt: Date())
        let result = self.present(snapshot, refreshing: true, stale: true)
        #expect(result.hero?.remainingPercent == 72)
        #expect(result.isStale)
        #expect(result.freshness.contains("last update"))
    }

    @Test func percentDirectionAndInvalidNumbers() {
        func metric(_ value: Double, style: UsageMenuCardView.Model.PercentStyle) -> UsageMenuCardView.Model.Metric {
            .init(
                id: "primary",
                title: "Session",
                percent: value,
                percentStyle: style,
                resetText: nil,
                detailText: nil,
                detailLeftText: nil,
                detailRightText: nil,
                pacePercent: nil,
                paceOnTop: true)
        }
        #expect(MidasQuotaMetric.make(metric(28, style: .used))?.remainingPercent == 72)
        #expect(MidasQuotaMetric.make(metric(28, style: .left))?.remainingPercent == 28)
        #expect(MidasQuotaMetric.make(metric(.nan, style: .used)) == nil)
    }

    @Test @MainActor func completeSurfaceFixturesKeepProviderLimitsAndSpendDistinct() throws {
        let providers: [UsageProvider] = [.codex, .claude, .cursor, .meta]
        let models = try providers.map { try self.previewPresentation($0, state: .healthy) }
        let claude = try #require(models.first { $0.provider == .claude })
        #expect(MidasAccountQuotaLayout.overviewMetrics(claude).map(\.id) == ["primary", "secondary"])
        let cursor = try #require(models.first { $0.provider == .cursor })
        #expect(MidasAccountQuotaLayout.overviewMetrics(cursor).map(\.id) == [
            MidasCursorLimits.cursorModelsID, MidasCursorLimits.otherModelsID, MidasCursorLimits.grokBotID,
        ])
        let accounts = try self.previewAccounts(state: .healthy)
        #expect(accounts.map { $0.presentation.hero?.remainingPercent } == [72, 46])
        #expect(accounts.allSatisfy { $0.presentation.spend == nil })
        let meta = try #require(models.first { $0.provider == .meta })
        #expect(meta.hero == nil)
        #expect(meta.metrics.isEmpty)
        #expect(meta.activityMetrics.map(\.id) == ["meta-activity-today", "meta-activity-week"])
        #expect(meta.activityMetrics.map(\.remainingPercent) == [75, 70])
        let limits = MidasLimits(
            providers: providers,
            presentation: { provider in models.first { $0.provider == provider }! },
            accounts: { $0 == .codex ? accounts : [] },
            hidePersonalInfo: false)
        #expect(limits.entries.count(where: { $0.id.provider == .codex }) == 4)
        #expect(limits.entries.count(where: { $0.id.provider == .claude }) == 2)
        #expect(limits.entries.contains { $0.id.window == MidasCursorLimits.cursorModelsID })
        #expect(!limits.entries.contains { $0.id.provider == .meta })
        let totals = MidasTotalSpend(presentations: models)
        #expect(totals.hasIncompleteCoverage)
        let total = try #require(totals.totals.first)
        #expect(abs(total.amount - 197.36) < 0.001)
    }

    @Test @MainActor func completeSurfaceFixturesDistinguishUnavailableFromExhausted() throws {
        let unavailable = try self.previewPresentation(.codex, state: .unavailable)
        let exhausted = try self.previewPresentation(.codex, state: .staleExhausted)
        #expect(unavailable.hero == nil)
        #expect(unavailable.spend == nil)
        #expect(exhausted.hero?.remainingPercent == 0)
        #expect(exhausted.isStale)
        #expect(exhausted.spend?.isDisplayable == true)
    }

    @Test @MainActor func metaActivityFitsTheSameCompactSpaceAsTwoClaudeLimits() throws {
        let meta = try self.previewPresentation(.meta, state: .healthy)
        let claude = try self.previewPresentation(.claude, state: .healthy)
        let known = try #require(meta.activityMetrics.first)
        let noBaselineMeta = try self.previewPresentation(.meta, state: .metaNoBaseline)
        let noBaseline = try #require(noBaselineMeta.activityMetrics.first)
        #expect(!noBaseline.hasBaseline)
        #expect(noBaseline.tokens == 0)
        #expect(!noBaseline.valueText.contains("%"))
        for scheme in [ColorScheme.light, .dark] {
            let metaSize = self.compactFittingSize(MidasCompactOverviewMetrics(item: meta), scheme: scheme)
            let claudeSize = self.compactFittingSize(MidasCompactOverviewMetrics(item: claude), scheme: scheme)
            #expect(abs(metaSize.width - 328) < 1)
            #expect(metaSize.height > 20)
            #expect(claudeSize.height > 20)
            #expect(metaSize.height <= claudeSize.height + 16)
            let noBaselineMetaSize = self.compactFittingSize(
                MidasCompactOverviewMetrics(item: noBaselineMeta), scheme: scheme)
            #expect(noBaselineMetaSize.height <= metaSize.height + 1)
            let knownSize = self.compactFittingSize(MidasCompactActivityMetric(metric: known), scheme: scheme)
            let noBaselineSize = self.compactFittingSize(
                MidasCompactActivityMetric(metric: noBaseline), scheme: scheme)
            #expect(noBaselineSize.height > 20)
            #expect(noBaselineSize.height <= knownSize.height + 1)
        }
    }

    @Test @MainActor func metaSurfaceFixturesPreserveMissingAndLastKnownActivity() throws {
        let missing = try self.previewPresentation(.meta, state: .unavailable)
        #expect(missing.activityMetrics.isEmpty)
        #expect(missing.hero == nil)
        #expect(missing.spend == nil)
        let stale = try self.previewPresentation(.meta, state: .staleExhausted)
        #expect(stale.isStale)
        #expect(stale.hero == nil)
        #expect(stale.activityMetrics.map(\.remainingPercent) == [0, 0])
        #expect(stale.activityMetrics.map(\.hasBaseline) == [true, true])
        #expect(MidasCompactAccessibility.summary(stale).contains("no reported plan limit"))
    }

    /// Opt-in export uses synthetic data only; it never initializes stores or probes credentials.
    @Test @MainActor func exportDesignFixturesWhenRequested() throws {
        guard let output = ProcessInfo.processInfo.environment["MIDAS_PREVIEW_OUTPUT"] else { return }
        try FileManager.default.createDirectory(atPath: output, withIntermediateDirectories: true)
        let actions = MidasActions(
            refresh: {},
            settings: {},
            accounts: { _ in },
            openUsage: { _ in },
            legacyMenu: {},
            quit: {})
        for (label, used, stale) in [
            ("healthy", 28.0, false),
            ("exhausted", 100.0, false),
            ("stale", 64.0, true),
            ("missing", -1.0, false),
        ] {
            let snapshot = UsageSnapshot(
                primary: self.window(label == "exhausted" ? 100 : 15, minutes: 300),
                secondary: used < 0 ? nil : self.window(used, minutes: 10080),
                updatedAt: Date())
            let model = self.present(snapshot, stale: stale)
            for scheme in [ColorScheme.light, .dark] {
                let view = MidasProviderDetailView(presentation: model, actions: actions)
                    .padding(24).frame(width: 400, alignment: .topLeading)
                    .background(MidasTheme.background).environment(\.colorScheme, scheme)
                let renderer = ImageRenderer(content: view)
                renderer.scale = 2
                let image = try #require(renderer.nsImage)
                let data = try #require(image.tiffRepresentation)
                let bitmap = try #require(NSBitmapImageRep(data: data))
                let png = try #require(bitmap.representation(using: .png, properties: [:]))
                let name = "midas-\(label)-\(scheme == .dark ? "dark" : "light").png"
                try png.write(to: URL(fileURLWithPath: output).appendingPathComponent(name))
            }
        }
    }

    @MainActor private func previewSettings(defaults: UserDefaults, suite: String) -> SettingsStore {
        let settings = SettingsStore(
            userDefaults: defaults,
            configStore: testConfigStore(suiteName: suite),
            zaiTokenStore: NoopZaiTokenStore(),
            syntheticTokenStore: NoopSyntheticTokenStore(),
            tokenAccountStore: InMemoryTokenAccountStore())
        settings._test_managedCodexAccountStoreURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
        settings._test_liveSystemCodexAccount = nil
        settings.refreshFrequency = .manual
        settings.statusChecksEnabled = false
        settings.costUsageEnabled = false
        settings.midasSpendPeriodSelection = "rolling30Days"
        settings.midasMenuBarMode = .orbit
        return settings
    }

    /// Complete surfaces use isolated settings and a store whose background work is explicitly disabled.
    @Test @MainActor func exportCompleteSurfacesWhenRequested() throws {
        guard let output = ProcessInfo.processInfo.environment["MIDAS_PREVIEW_OUTPUT"] else { return }
        try FileManager.default.createDirectory(atPath: output, withIntermediateDirectories: true)
        let suite = "MidasSurfacePreview-\(UUID().uuidString)"
        let defaults = try #require(TestUserDefaults.suite(suite))
        defer { defaults.removePersistentDomain(forName: TestUserDefaults.domain(suite)) }
        let settings = self.previewSettings(defaults: defaults, suite: suite)
        let providers: [UsageProvider] = [.codex, .claude, .cursor, .meta]
        settings.mergedOverviewSelectedProviders = providers
        let store = UsageStore(
            fetcher: UsageFetcher(environment: [:]),
            browserDetection: BrowserDetection(cacheTTL: 0),
            settings: settings,
            planUtilizationHistoryStore: testPlanUtilizationHistoryStore(suiteName: suite),
            startupBehavior: .testing,
            environmentBase: [:])
        store._test_widgetSnapshotSaveOverride = { _ in }
        for state in PreviewState.allCases {
            self.configurePreviewProviders(state == .empty ? [] : providers, settings: settings)
            let models = try Dictionary(uniqueKeysWithValues: providers.map { provider in
                try (provider, self.previewPresentation(provider, state: state))
            })
            let accounts = try self.previewAccounts(state: state)
            let actions = MidasActions(
                refresh: {},
                settings: {},
                accounts: { _ in },
                openUsage: { _ in },
                legacyMenu: {},
                quit: {},
                accountPresentations: { $0 == .codex ? accounts : [] },
                menuBarAccountPresentations: { $0 == .codex ? accounts : [] })
            for appearance in PreviewAppearance.all {
                let navigation = MidasNavigationState()
                let panel = MidasPanelView(
                    store: store,
                    settings: settings,
                    navigation: navigation,
                    presentation: { models[$0]! },
                    actions: actions,
                    opaqueNavigation: appearance.accessible)
                let name = state == .healthy ? "overview" : "overview-\(state.rawValue)"
                let overviewHeight = MidasPanelLayout.height(
                    providerCount: state == .empty ? 0 : providers.count, availableHeight: 900)
                try self.export(
                    panel,
                    name: name,
                    appearance: appearance,
                    output: output,
                    size: NSSize(width: MidasPanelLayout.width, height: overviewHeight))
                if state == .healthy || state == .staleExhausted || state == .empty {
                    navigation.showLimits()
                    try self.export(
                        panel,
                        name: "limits-\(state.rawValue)",
                        appearance: appearance,
                        output: output,
                        size: NSSize(width: MidasPanelLayout.width, height: overviewHeight))
                    navigation.section = .analytics
                }
                guard state == .healthy else { continue }
                try self.export(
                    panel,
                    name: "overview-short-screen",
                    appearance: appearance,
                    output: output,
                    size: NSSize(width: MidasPanelLayout.width, height: MidasPanelLayout.height(
                        providerCount: providers.count, availableHeight: 400)))
                settings.midasPanelPrivacy = true
                try self.export(
                    panel,
                    name: "masked",
                    appearance: appearance,
                    output: output,
                    size: NSSize(width: MidasPanelLayout.width, height: overviewHeight))
                settings.midasPanelPrivacy = false
                try self.export(
                    MidasMenuBarStyles(settings: settings).padding(15),
                    name: "styles",
                    appearance: appearance,
                    output: output,
                    size: NSSize(width: 425, height: 420))
                for provider in providers {
                    navigation.provider = provider
                    try self.export(
                        panel,
                        name: "detail-\(provider.rawValue)",
                        appearance: appearance,
                        output: output,
                        size: NSSize(width: MidasPanelLayout.width, height: MidasPanelLayout.maximumHeight))
                }
                navigation.provider = nil
                do {
                    let visible: [UsageProvider] = [.cursor, .meta]
                    self.configurePreviewProviders(visible, settings: settings)
                    defer { self.configurePreviewProviders(providers, settings: settings) }
                    #expect(Set(store.midasProvidersForUsageDisplay()) == Set(visible))
                    try self.export(
                        panel,
                        name: "overview-cursor-meta",
                        appearance: appearance,
                        output: output,
                        size: NSSize(width: MidasPanelLayout.width, height: MidasPanelLayout.height(
                            providerCount: visible.count, availableHeight: 900)))
                }
                #expect(Set(store.midasProvidersForUsageDisplay()) == Set(providers))
                try self.exportWideOverview(
                    store: store,
                    settings: settings,
                    actions: actions,
                    appearance: appearance,
                    output: output)
                store.analytics.report = self.previewReport(providers)
                defer { store.analytics.report = nil }
                let usage = MidasUsageWindowView(
                    store: store,
                    settings: settings,
                    navigation: navigation,
                    presentation: { models[$0]! },
                    actions: actions)
                for (name, size) in [
                    ("usage-overview", NSSize(width: 900, height: 640)),
                    ("usage-overview-narrow", NSSize(width: 760, height: 520)),
                    ("usage-overview-large", NSSize(width: 980, height: 760)),
                ] {
                    try self.export(usage, name: name, appearance: appearance, output: output, size: size)
                }
                navigation.showLimits()
                try self.export(
                    usage,
                    name: "usage-limits",
                    appearance: appearance,
                    output: output,
                    size: NSSize(width: 900, height: 640))
                try self.export(
                    usage,
                    name: "usage-limits-narrow",
                    appearance: appearance,
                    output: output,
                    size: NSSize(width: 760, height: 520))
                navigation.showUsage(.codex)
                try self.export(
                    usage,
                    name: "usage-codex",
                    appearance: appearance,
                    output: output,
                    size: NSSize(width: 900, height: 640))
            }
        }
    }

    /// Opt-in native interaction host: all controls use isolated settings and synthetic provider data.
    @Test @MainActor func interactiveDesignPreviewWhenRequested() throws {
        guard let requested = ProcessInfo.processInfo.environment["MIDAS_INTERACTIVE_PREVIEW_SECONDS"],
              let seconds = Double(requested), seconds.isFinite, seconds > 0
        else { return }
        let suite = "MidasInteractivePreview-\(UUID().uuidString)"
        let defaults = try #require(TestUserDefaults.suite(suite))
        defer { defaults.removePersistentDomain(forName: TestUserDefaults.domain(suite)) }
        let settings = self.previewSettings(defaults: defaults, suite: suite)
        let providers: [UsageProvider] = [.codex, .claude, .cursor, .meta]
        settings.mergedOverviewSelectedProviders = providers
        self.configurePreviewProviders(providers, settings: settings)
        let store = UsageStore(
            fetcher: UsageFetcher(environment: [:]),
            browserDetection: BrowserDetection(cacheTTL: 0),
            settings: settings,
            planUtilizationHistoryStore: testPlanUtilizationHistoryStore(suiteName: suite),
            startupBehavior: .testing,
            environmentBase: [:])
        store._test_widgetSnapshotSaveOverride = { _ in }
        let models = try Dictionary(uniqueKeysWithValues: providers.map { provider in
            try (provider, self.previewPresentation(provider, state: .healthy))
        })
        let accounts = try self.previewAccounts(state: .healthy)
        store.analytics.report = self.previewReport(providers)
        let usageNavigation = MidasNavigationState()
        let usageActions = MidasActions(
            refresh: {},
            settings: {},
            accounts: { _ in },
            openUsage: { _ in },
            legacyMenu: {},
            quit: {},
            accountPresentations: { $0 == .codex ? accounts : [] },
            menuBarAccountPresentations: { $0 == .codex ? accounts : [] })
        var usageWindow: NSWindow?
        let presentWindow = {
            if let usageWindow {
                usageWindow.makeKeyAndOrderFront(nil)
                return
            }
            let usage = MidasUsageWindowView(
                store: store,
                settings: settings,
                navigation: usageNavigation,
                presentation: { models[$0]! },
                actions: usageActions)
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 940, height: 680),
                styleMask: [.titled, .closable, .miniaturizable, .resizable],
                backing: .buffered,
                defer: false)
            window.title = "Midas Usage Design Preview"
            window.identifier = NSUserInterfaceItemIdentifier("midas-usage-design-preview")
            window.isReleasedWhenClosed = false
            window.contentViewController = NSHostingController(rootView: usage)
            window.contentMinSize = NSSize(width: 760, height: 520)
            window.center()
            usageWindow = window
            window.makeKeyAndOrderFront(nil)
        }
        let actions = MidasActions(
            refresh: {},
            settings: {},
            accounts: { _ in },
            openUsage: { provider in
                usageNavigation.showUsage(provider)
                presentWindow()
            },
            legacyMenu: {},
            quit: {},
            openOverview: {
                usageNavigation.provider = nil
                usageNavigation.section = .analytics
                usageNavigation.showsHistory = false
                presentWindow()
            },
            openLimits: {
                usageNavigation.showLimits()
                presentWindow()
            },
            accountPresentations: { $0 == .codex ? accounts : [] },
            menuBarAccountPresentations: { $0 == .codex ? accounts : [] })
        let navigation = MidasNavigationState()
        let height = MidasPanelLayout.height(providerCount: providers.count, availableHeight: 900)
        let panel = MidasPanelView(
            store: store,
            settings: settings,
            navigation: navigation,
            presentation: { models[$0]! },
            actions: actions)
            .frame(width: MidasPanelLayout.width, height: height)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: MidasPanelLayout.width, height: height),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false)
        window.title = "Midas Design Preview"
        window.identifier = NSUserInterfaceItemIdentifier("midas-design-preview")
        window.isReleasedWhenClosed = false
        window.contentViewController = NSHostingController(rootView: panel)
        window.center()
        let application = NSApplication.shared
        let originalActivationPolicy = application.activationPolicy()
        application.setActivationPolicy(.regular)
        defer {
            usageWindow?.close()
            usageWindow?.contentViewController = nil
            window.close()
            window.contentViewController = nil
            application.setActivationPolicy(originalActivationPolicy)
        }
        window.makeKeyAndOrderFront(nil)
        application.finishLaunching()
        application.activate(ignoringOtherApps: true)
        if ProcessInfo.processInfo.environment["MIDAS_PREVIEW_OVERVIEW"] == "1" { presentWindow() }
        print("MIDAS_INTERACTIVE_PREVIEW_READY: Midas Design Preview")
        let deadline = Date().addingTimeInterval(min(seconds, 300))
        let timer = Timer(timeInterval: 0.1, repeats: true) { _ in
            MainActor.assumeIsolated {
                if !window.isVisible || Date() >= deadline {
                    application.stop(nil)
                    // Wake nextEvent so a quiet preview also returns from NSApplication.run().
                    if let event = NSEvent.otherEvent(
                        with: .applicationDefined,
                        location: .zero,
                        modifierFlags: [],
                        timestamp: 0,
                        windowNumber: 0,
                        context: nil,
                        subtype: 0,
                        data1: 0,
                        data2: 0)
                    {
                        application.postEvent(event, atStart: true)
                    }
                }
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        defer { timer.invalidate() }
        application.run()
    }

    private enum PreviewState: String, CaseIterable {
        case healthy, unavailable, staleExhausted = "stale-exhausted", metaNoBaseline = "meta-no-baseline", empty
    }

    private struct PreviewAppearance {
        let scheme: ColorScheme
        let accessible: Bool

        static var all: [Self] {
            [
                .init(scheme: .light, accessible: false),
                .init(scheme: .dark, accessible: false),
                .init(scheme: .light, accessible: true),
                .init(scheme: .dark, accessible: true),
            ]
        }

        var name: String {
            (self.scheme == .dark ? "dark" : "light") + (self.accessible ? "-accessible" : "")
        }

        var nativeAppearance: NSAppearance.Name {
            if self.accessible {
                return self.scheme == .dark ? .accessibilityHighContrastDarkAqua : .accessibilityHighContrastAqua
            }
            return self.scheme == .dark ? .darkAqua : .aqua
        }
    }

    @MainActor private func configurePreviewProviders(_ providers: [UsageProvider], settings: SettingsStore) {
        for provider in UsageProvider.allCases {
            if let metadata = ProviderRegistry.shared.metadata[provider] {
                settings.setProviderEnabled(
                    provider: provider,
                    metadata: metadata,
                    enabled: providers.contains(provider))
            }
        }
    }

    @MainActor private func compactFittingSize(_ view: some View, scheme: ColorScheme) -> NSSize {
        _ = NSApplication.shared
        let content = view.frame(width: 328).fixedSize(horizontal: false, vertical: true)
            .environment(\.colorScheme, scheme)
        // An attached window requests a Metal drawable on headless Intel runners. Only measure layout here.
        return NSHostingController(rootView: content)
            .sizeThatFits(in: CGSize(width: 328, height: CGFloat.greatestFiniteMagnitude))
    }

    private func previewSnapshot(
        _ provider: UsageProvider,
        state: PreviewState,
        accountIndex: Int = 0) -> UsageSnapshot?
    {
        guard state != .unavailable else { return nil }
        let exhausted = state == .staleExhausted
        if provider == .meta {
            let noBaseline = state == .metaNoBaseline
            return UsageSnapshot(
                primary: nil,
                secondary: nil,
                metaActivity: MetaActivitySnapshot(
                    todayTokens: noBaseline ? 0 : (exhausted ? 4000 : 1000),
                    todayRequests: noBaseline ? 0 : 3,
                    last7DaysTokens: noBaseline ? 1000 : (exhausted ? 10000 : 3000),
                    last7DaysRequests: 30,
                    last30DaysTokens: 18000,
                    busiestDayTokens: noBaseline ? 0 : 4000,
                    busiestWeekTokens: noBaseline ? 1000 : 10000),
                updatedAt: Date(timeIntervalSince1970: 1_792_238_400))
        }
        func metric(_ used: Double, _ minutes: Int, _ reset: String) -> RateWindow {
            let hours: Double = switch minutes {
            case 300: provider == .claude ? 0.4 : (accountIndex == 0 ? 2.2 : 3.5)
            case 10080: provider == .cursor ? 72 : (accountIndex == 0 ? 52 : 104)
            default: 288
            }
            return RateWindow(
                usedPercent: used,
                windowMinutes: minutes,
                resetsAt: Date().addingTimeInterval(hours * 3600),
                resetDescription: provider == .elevenlabs ? "15,000 / 100,000 credits" : reset)
        }
        let primary = metric(exhausted ? 100 : (provider == .claude ? 94 : 15), 300, "Resets in 2h 10m")
        let weekly = metric(exhausted ? 100 : (accountIndex == 0 ? 28 : 54), 10080, "Resets in 2d 4h")
        let extras: [NamedRateWindow]? = provider == .cursor ? [
            .init(
                id: MidasCursorLimits.cursorModelsID,
                title: "Cursor Models",
                window: metric(exhausted ? 100 : 20, 43200, "Resets in 12d")),
            .init(
                id: MidasCursorLimits.otherModelsID,
                title: "Other Models",
                window: metric(exhausted ? 96 : 45, 43200, "Resets in 12d")),
            .init(
                id: MidasCursorLimits.grokBotID,
                title: "Grok Bot",
                window: metric(exhausted ? 100 : 80, 10080, "Resets in 3d")),
        ] : nil
        return UsageSnapshot(
            primary: provider == .cursor ? metric(exhausted ? 98 : 30, 43200, "Resets in 12d") : primary,
            secondary: provider == .cursor ? nil : weekly,
            extraRateWindows: extras,
            updatedAt: Date(),
            identity: ProviderIdentitySnapshot(
                providerID: provider,
                accountEmail: "fixture-\(accountIndex)@example.com",
                accountOrganization: nil,
                loginMethod: "Pro"))
    }

    @MainActor private func exportWideOverview(
        store: UsageStore,
        settings: SettingsStore,
        actions: MidasActions,
        appearance: PreviewAppearance,
        output: String) throws
    {
        let restore = store.midasProvidersForUsageDisplay()
        let providers: [UsageProvider] = [.codex, .claude, .cursor, .gemini, .elevenlabs, .meta]
        let models = try Dictionary(uniqueKeysWithValues: providers.map { provider in
            try (provider, self.previewPresentation(provider, state: .healthy))
        })
        self.configurePreviewProviders(providers, settings: settings)
        defer { self.configurePreviewProviders(restore, settings: settings) }
        let report = self.previewReport(providers)
        store.analytics.report = report
        let focus = MidasCrownFocus()
        let wide = MidasUsageWindowView(
            store: store,
            settings: settings,
            navigation: MidasNavigationState(),
            presentation: { models[$0]! },
            actions: actions,
            crownFocus: focus)
        try self.export(
            wide,
            name: "usage-overview-wide",
            appearance: appearance,
            output: output,
            size: NSSize(width: 1140, height: 920))
        focus.toggle(.claude)
        focus.pinnedDay = report.today.addingTimeInterval(-5 * 86400)
        try self.export(
            wide,
            name: "usage-pinned",
            appearance: appearance,
            output: output,
            size: NSSize(width: 1140, height: 920))
        let rows = report.rows.filter { $0.provider == .codex }.map {
            CostUsageDailyReport.Entry(
                date: $0.day,
                inputTokens: nil,
                outputTokens: nil,
                totalTokens: $0.tokens,
                costUSD: $0.estimate,
                modelsUsed: nil,
                modelBreakdowns: nil)
        }
        let snapshot = CostUsageTokenSnapshot(
            sessionTokens: nil,
            sessionCostUSD: nil,
            last30DaysTokens: nil,
            last30DaysCostUSD: nil,
            costProvenance: .listPriceEstimate,
            daily: rows,
            updatedAt: report.today)
        let model = MidasCostPresentation(
            snapshot: snapshot, period: .month, now: report.today, reportingCalendar: MidasDayKey.calendar)
        let chart = MidasDailyChart(model: model, showsCosts: false)
            .environment(\.midasDetailed, true)
            .environment(\.midasSeries, .codex)
            .padding(24)
            .background(MidasTheme.background)
        try self.export(
            chart,
            name: "daily",
            appearance: appearance,
            output: output,
            size: NSSize(width: 760, height: 300))
    }

    private func previewReport(_ providers: [UsageProvider]) -> MidasInsights {
        let fixture = MidasAnalyticsTests()
        let today = fixture.date("2026-12-11")
        var rows: [MidasDayRecord] = []
        for offset in 0..<42 {
            let key = MidasInsights.key(today.addingTimeInterval(Double(offset - 41) * 86400))
            for (index, provider) in providers.enumerated() {
                let tokens = 28000 + (offset * 124_121 + index * 9871) % 212_021 / (index + 1)
                rows.append(fixture.row(key, tokens, provider: provider, price: Double(tokens) * 0.000022))
            }
        }
        return MidasInsights(rows: rows, today: today)
    }

    @MainActor private func previewPresentation(
        _ provider: UsageProvider, state: PreviewState, accountIndex: Int = 0, includesSpend: Bool = true) throws
        -> MidasProviderPresentation
    {
        let now = Date()
        let snapshot = self.previewSnapshot(provider, state: state, accountIndex: accountIndex)
        let amount = switch provider {
        case .codex: 128.42
        case .claude: 42.80
        case .meta: 7.42
        default: 18.72
        }
        let cost: CostUsageTokenSnapshot? = state == .unavailable || !includesSpend ? nil : .init(
            sessionTokens: 12000,
            sessionCostUSD: 1.25,
            last30DaysTokens: 820_000,
            last30DaysCostUSD: amount,
            costProvenance: .listPriceEstimate,
            daily: [],
            updatedAt: now)
        let card = try UsageMenuCardView.Model.make(.init(
            provider: provider,
            metadata: #require(ProviderDefaults.metadata[provider]),
            snapshot: snapshot,
            credits: nil,
            creditsError: nil,
            dashboard: nil,
            dashboardError: nil,
            tokenSnapshot: cost,
            tokenError: nil,
            account: AccountInfo(email: nil, plan: nil),
            isRefreshing: false,
            lastError: nil,
            usageBarsShowUsed: false,
            resetTimeDisplayStyle: .countdown,
            tokenCostUsageEnabled: true,
            showOptionalCreditsAndExtraUsage: true,
            hidePersonalInfo: true,
            now: now))
        var result = MidasProviderPresentation.make(
            provider: provider,
            card: card,
            snapshot: snapshot,
            tokenSnapshot: cost,
            isRefreshing: false,
            isStale: state == .staleExhausted)
        if provider == .meta {
            // Preserve incomplete source coverage while the overview omits prominent warning badges.
            result.spend?.coverageNote = "Recorded history only; complete date coverage is not established."
        }
        return result
    }

    @MainActor private func previewAccounts(
        provider: UsageProvider = .codex, state: PreviewState) throws -> [MidasAccountPresentation]
    {
        try [0, 1].map { index in
            try MidasAccountPresentation(
                id: "synthetic-\(index)",
                isPrimary: index == 0,
                presentation: self.previewPresentation(
                    provider,
                    state: state,
                    accountIndex: index,
                    includesSpend: false),
                displayName: index == 0 ? "Personal" : "Work")
        }
    }

    @MainActor private func export(
        _ view: some View, name: String, appearance: PreviewAppearance, output: String, size: NSSize) throws
    {
        let content = view
            .frame(width: size.width, height: size.height)
            .environment(\.colorScheme, appearance.scheme)
        let hosting = NSHostingView(rootView: content)
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: .borderless,
            backing: .buffered,
            defer: false)
        window.appearance = NSAppearance(named: appearance.nativeAppearance)
        window.contentView = hosting
        hosting.frame = NSRect(origin: .zero, size: size)
        hosting.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        let bitmap = try #require(hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds))
        hosting.cacheDisplay(in: hosting.bounds, to: bitmap)
        let png = try #require(bitmap.representation(using: .png, properties: [:]))
        #expect(bitmap.pixelsWide >= Int(size.width))
        #expect(bitmap.pixelsHigh >= Int(size.height))
        let filename = "midas-\(name)-\(appearance.name).png"
        try png.write(to: URL(fileURLWithPath: output).appendingPathComponent(filename), options: .withoutOverwriting)
        window.contentView = nil
    }
}

extension MidasPresentationTests {
    @Test @MainActor func exportMenuBarPickerWhenRequested() throws {
        guard let output = ProcessInfo.processInfo.environment["MIDAS_PREVIEW_OUTPUT"] else { return }
        try FileManager.default.createDirectory(atPath: output, withIntermediateDirectories: true)
        let suite = "MidasPickerPreview-\(UUID().uuidString)"
        let defaults = try #require(TestUserDefaults.suite(suite))
        defer { defaults.removePersistentDomain(forName: TestUserDefaults.domain(suite)) }
        let settings = self.previewSettings(defaults: defaults, suite: suite)
        let providers: [UsageProvider] = [.codex, .claude, .cursor, .meta]
        settings.mergedOverviewSelectedProviders = providers
        self.configurePreviewProviders(providers, settings: settings)
        settings.selectMidasMenuBar(.init(provider: .claude, accountID: "synthetic-1"))
        let store = UsageStore(
            fetcher: UsageFetcher(environment: [:]),
            browserDetection: BrowserDetection(cacheTTL: 0),
            settings: settings,
            planUtilizationHistoryStore: testPlanUtilizationHistoryStore(suiteName: suite),
            startupBehavior: .testing,
            environmentBase: [:])
        store._test_widgetSnapshotSaveOverride = { _ in }
        let models = try Dictionary(uniqueKeysWithValues: providers.map { provider in
            try (provider, self.previewPresentation(provider, state: .healthy))
        })
        let accounts = try Dictionary(uniqueKeysWithValues: [UsageProvider.codex, .claude].map { provider in
            try (provider, self.previewAccounts(provider: provider, state: .healthy))
        })
        let actions = MidasActions(
            refresh: {},
            settings: {},
            accounts: { _ in },
            openUsage: { _ in },
            legacyMenu: {},
            quit: {},
            accountPresentations: { accounts[$0] ?? [] },
            menuBarAccountPresentations: { accounts[$0] ?? [] })
        for appearance in PreviewAppearance.all {
            for page in [MidasPanelView.InfoPage.menuBar, nil] {
                try self.export(
                    MidasPanelView(
                        store: store,
                        settings: settings,
                        navigation: MidasNavigationState(),
                        presentation: { models[$0]! },
                        actions: actions,
                        opaqueNavigation: appearance.accessible,
                        infoPage: page),
                    name: page == nil ? "menu-bar-picked" : "menu-bar-picker",
                    appearance: appearance,
                    output: output,
                    size: NSSize(width: MidasPanelLayout.width, height: MidasPanelLayout.height(
                        providerCount: providers.count, availableHeight: 900)))
            }
        }
    }
}
