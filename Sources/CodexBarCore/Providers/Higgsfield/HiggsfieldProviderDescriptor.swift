import Foundation

public enum HiggsfieldProviderDescriptor {
    public static let descriptor: ProviderDescriptor = Self.makeDescriptor()

    static func makeDescriptor() -> ProviderDescriptor {
        ProviderDescriptor(
            id: .higgsfield,
            metadata: ProviderMetadata(
                id: .higgsfield,
                displayName: "Higgsfield",
                sessionLabel: "Credits",
                weeklyLabel: "Balance",
                opusLabel: nil,
                supportsOpus: false,
                supportsCredits: true,
                creditsHint: "",
                toggleTitle: "Show Higgsfield usage",
                cliName: "higgsfield",
                defaultEnabled: false,
                isPrimaryProvider: false,
                usesAccountFallback: false,
                browserCookieOrder: nil,
                dashboardURL: "https://higgsfield.ai/me/settings",
                subscriptionDashboardURL: "https://higgsfield.ai/me/settings",
                statusPageURL: nil,
                statusLinkURL: nil),
            branding: ProviderBranding(
                iconStyle: .higgsfield,
                iconResourceName: "ProviderIcon-higgsfield",
                color: ProviderColor(red: 0.82, green: 0.98, blue: 0.05)),
            tokenCost: ProviderTokenCostConfig(
                supportsTokenCost: false,
                noDataMessage: { "Higgsfield reports available credits only." }),
            fetchPlan: ProviderFetchPlan(
                sourceModes: [.auto, .cli],
                pipeline: ProviderFetchPipeline(resolveStrategies: { _ in [HiggsfieldCLIFetchStrategy()] })),
            cli: ProviderCLIConfig(
                name: "higgsfield",
                aliases: [],
                versionDetector: nil))
    }
}

struct HiggsfieldCLIFetchStrategy: ProviderFetchStrategy {
    let id: String = "higgsfield.cli"
    let kind: ProviderFetchKind = .cli

    func isAvailable(_: ProviderFetchContext) async -> Bool {
        // Stay available so a missing or signed-out CLI surfaces as actionable setup guidance.
        true
    }

    func fetch(_ context: ProviderFetchContext) async throws -> ProviderFetchResult {
        let usage = try await HiggsfieldCLIProbe().fetch(environment: context.env)
        return self.makeResult(
            usage: usage,
            sourceLabel: "cli")
    }

    func shouldFallback(on _: Error, context _: ProviderFetchContext) -> Bool {
        false
    }
}
