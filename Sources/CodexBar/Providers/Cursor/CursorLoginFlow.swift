import CodexBarCore

@MainActor
extension StatusItemController {
    func runCursorLoginFlow() async {
        let cursorRunner = CursorLoginRunner(browserDetection: self.store.browserDetection)
        let phaseHandler: @MainActor (CursorLoginRunner.Phase) -> Void = { [weak self] phase in
            switch phase {
            case .loading, .waitingLogin:
                self?.loginPhase = .waitingBrowser
            case .success, .failed:
                self?.loginPhase = .idle
            }
        }
        let result = await cursorRunner.run(onPhaseChange: phaseHandler)
        guard !Task.isCancelled else { return }
        self.loginPhase = .idle
        self.presentCursorLoginResult(result)
        let outcome = self.describe(result.outcome)
        self.loginLogger.info("Cursor login", metadata: ["outcome": outcome])
        if case .success = result.outcome {
            self.persistCursorLoginCookieIfNeeded(
                email: result.email,
                cookieHeader: result.cookieHeader)
            self.postLoginNotification(for: .cursor)
            await self.store.refreshProvider(.cursor, allowDisabled: true)
        }
    }

    private func persistCursorLoginCookieIfNeeded(email: String?, cookieHeader: String?) {
        guard let cookieHeader, let normalized = CursorCookieImporter.sessionHeader(cookieHeader),
              let email = email?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(), !email.isEmpty
        else { return }
        let accounts = self.settings.tokenAccounts(for: .cursor)
        if !accounts.isEmpty {
            if let target = accounts.first(where: { account in
                [account.externalIdentifier, account.label]
                    .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
                    .first { $0.contains("@") } == email
            }) {
                self.settings.updateTokenAccount(
                    provider: .cursor, accountID: target.id, token: normalized, externalIdentifier: email)
            } else {
                self.settings.addTokenAccount(
                    provider: .cursor,
                    label: email,
                    token: normalized,
                    externalIdentifier: email)
            }
        } else if self.settings.cursorCookieSource == .manual {
            self.settings.cursorCookieHeader = normalized
        }
    }
}
