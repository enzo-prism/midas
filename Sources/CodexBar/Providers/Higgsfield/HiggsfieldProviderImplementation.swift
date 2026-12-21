import AppKit
import CodexBarCore

struct HiggsfieldProviderImplementation: ProviderImplementation {
    let id: UsageProvider = .higgsfield

    @MainActor
    func presentation(context _: ProviderPresentationContext) -> ProviderPresentation {
        ProviderPresentation { context in
            context.store.snapshot(for: .higgsfield)?.higgsfieldBalanceText ?? "Higgsfield CLI"
        }
    }

    @MainActor
    func defaultSourceLabel(context _: ProviderSourceLabelContext) -> String? {
        "cli"
    }

    @MainActor
    func settingsActions(context _: ProviderSettingsContext) -> [ProviderSettingsActionsDescriptor] {
        [
            ProviderSettingsActionsDescriptor(
                id: "higgsfield-cli",
                title: "Higgsfield CLI",
                subtitle: "Run higgsfield auth login in Terminal. Midas reads credits for the selected workspace.",
                actions: [
                    ProviderSettingsActionDescriptor(
                        id: "higgsfield-cli-guide",
                        title: "Installation guide",
                        style: .link,
                        isVisible: nil,
                        perform: {
                            if let url = URL(string: "https://github.com/higgsfield-ai/cli#install") {
                                NSWorkspace.shared.open(url)
                            }
                        }),
                ],
                isVisible: nil),
        ]
    }
}
