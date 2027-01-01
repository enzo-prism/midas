import Foundation

public enum CursorProviderDescriptor {
    public static let descriptor: ProviderDescriptor = Self.makeDescriptor()

    public static func primaryLabel(_ snapshot: UsageSnapshot) -> String {
        if snapshot.cursorRequests != nil { return "Requests" }
        return snapshot.primary?.windowMinutes == 7 * 24 * 60 ? "Shared weekly limit" : "Total"
    }

    static func makeDescriptor() -> ProviderDescriptor {
        ProviderDescriptor(
            id: .cursor,
            metadata: ProviderMetadata(
                id: .cursor,
                displayName: "Grok Bot",
                sessionLabel: "Total",
                weeklyLabel: "Auto",
                opusLabel: "API",
                supportsOpus: true,
                supportsCredits: true,
                creditsHint: "On-demand usage beyond included plan limits.",
                toggleTitle: "Show Grok Bot usage",
                cliName: "cursor",
                defaultEnabled: false,
                isPrimaryProvider: false,
                usesAccountFallback: false,
                browserCookieOrder: ProviderBrowserCookieDefaults.cursorCookieImportOrder
                    ?? ProviderBrowserCookieDefaults.defaultImportOrder,
                dashboardURL: "https://cursor.com/dashboard?tab=usage",
                statusPageURL: "https://status.cursor.com",
                statusLinkURL: nil),
            branding: ProviderBranding(
                iconStyle: .cursor,
                iconResourceName: "ProviderIcon-cursor",
                color: ProviderColor(red: 0 / 255, green: 191 / 255, blue: 165 / 255)),
            tokenCost: ProviderTokenCostConfig(
                supportsTokenCost: true,
                noDataMessage: { "Grok Bot spend needs a web session (browser cookies or manual header)." }),
            fetchPlan: ProviderFetchPlan(
                sourceModes: [.auto, .cli],
                pipeline: ProviderFetchPipeline(resolveStrategies: { _ in [CursorStatusFetchStrategy()] })),
            cli: ProviderCLIConfig(
                name: "cursor",
                versionDetector: nil))
    }
}

struct CursorStatusFetchStrategy: ProviderFetchStrategy {
    let id: String = "cursor.web"
    let kind: ProviderFetchKind = .web

    func isAvailable(_ context: ProviderFetchContext) async -> Bool {
        guard context.settings?.cursor?.cookieSource != .off else { return false }
        return true
    }

    func fetch(_ context: ProviderFetchContext) async throws -> ProviderFetchResult {
        let probe = CursorStatusProbe(browserDetection: context.browserDetection)
        let manual = Self.manualCookieHeader(from: context)
        let expectedEmail = context.settings?.cursor?.expectedAccountEmail
        let selectedAccountID = context.selectedTokenAccountID
        let tokenUpdater = context.tokenAccountTokenUpdater
        let log = CodexBarLog.logger(LogCategories.providers)
        let snap = try await probe.fetch(
            cookieHeaderOverride: manual,
            fallbackToBrowserOnAuthFailure: manual != nil && expectedEmail != nil,
            expectedAccountEmail: expectedEmail,
            logger: { log.debug($0) },
            onAcceptedCookieHeader: { acceptedCookieHeader in
                guard let expectedEmail, !expectedEmail.isEmpty, let selectedAccountID, let tokenUpdater else { return }
                #if os(macOS)
                let normalizedAccepted = CursorCookieImporter.sessionHeader(acceptedCookieHeader)
                guard let normalizedAccepted, normalizedAccepted != manual else { return }
                await tokenUpdater(.cursor, selectedAccountID, normalizedAccepted)
                #endif
            })
        return self.makeResult(
            usage: snap.toUsageSnapshot(),
            sourceLabel: "web")
    }

    func shouldFallback(on _: Error, context _: ProviderFetchContext) -> Bool {
        false
    }

    private static func manualCookieHeader(from context: ProviderFetchContext) -> String? {
        guard context.settings?.cursor?.cookieSource == .manual else { return nil }
        return CookieHeaderNormalizer.normalize(context.settings?.cursor?.manualCookieHeader)
    }
}
