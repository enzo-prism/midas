import Foundation

/// Let the official CLI own authentication and workspace selection. Never invoke login during refresh.
struct HiggsfieldCLIProbe: Sendable {
    let runLock: ProviderCLIRunLock

    init(runLock: ProviderCLIRunLock = .higgsfield) {
        self.runLock = runLock
    }

    func fetch(environment: [String: String], now: Date = Date()) async throws -> UsageSnapshot {
        let loginPATH = LoginShellPathCache.shared.current
        guard let executable = BinaryLocator.resolveHiggsfieldBinary(env: environment, loginPATH: loginPATH) else {
            throw HiggsfieldUsageError.cliNotInstalled
        }
        var env = environment
        env["HIGGSFIELD_NO_UPDATE_CHECK"] = "1"
        env["HIGGSFIELD_DISABLE_TELEMETRY"] = "1"
        env["PATH"] = PathBuilder.effectivePATH(purposes: [.tty], env: environment, loginPATH: loginPATH)
        let result = try await self.runLock.run { [env] in
            try await SubprocessRunner.run(
                binary: executable,
                arguments: ["account", "status", "--json", "--no-color"],
                environment: env,
                timeout: 30,
                standardInput: FileHandle.nullDevice,
                acceptedNonZeroExitCodes: Set(1...255),
                label: "higgsfield-account-status")
        }
        return try Self.parse(stdout: result.stdout, stderr: result.stderr, exitCode: result.exitCode, updatedAt: now)
    }

    private struct Account: Decodable {
        let credits: Double
        let email: String?
        let subscriptionPlanType: String?
    }

    static func parse(stdout: String, stderr: String, exitCode: Int32, updatedAt: Date) throws -> UsageSnapshot {
        guard exitCode == 0 else {
            // CLI errors can contain private data. Only surface known recovery steps.
            let message = stderr.lowercased()
            if message.contains("workspace set") || message.contains("no workspace selected") {
                throw HiggsfieldUsageError.workspaceRequired
            }
            if message.contains("rate limit") || message.contains("too many requests") || message.contains("429") {
                throw HiggsfieldUsageError.rateLimited
            }
            if exitCode == 2 || message.contains("auth login") || message.contains("session expired")
                || message.contains("not authenticated")
            {
                throw HiggsfieldUsageError.signedOut
            }
            throw HiggsfieldUsageError.failed(exitCode)
        }

        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        guard let account = try? decoder.decode(Account.self, from: Data(stdout.utf8)),
              account.credits.isFinite, account.credits >= 0
        else { throw HiggsfieldUsageError.invalidBalance }

        // The balance can include credit packs. There is no denominator or reset in account status.
        return UsageSnapshot(
            primary: nil,
            secondary: nil,
            higgsfieldCredits: account.credits,
            updatedAt: updatedAt,
            identity: ProviderIdentitySnapshot(
                providerID: .higgsfield,
                accountEmail: account.email?.trimmingCharacters(in: .whitespacesAndNewlines),
                accountOrganization: nil,
                loginMethod: account.subscriptionPlanType?.trimmingCharacters(in: .whitespacesAndNewlines)))
    }
}

enum HiggsfieldUsageError: LocalizedError, Equatable {
    case cliNotInstalled
    case signedOut
    case workspaceRequired
    case rateLimited
    case failed(Int32)
    case invalidBalance

    var errorDescription: String? {
        switch self {
        case .cliNotInstalled:
            "Install the Higgsfield CLI, then run `higgsfield auth login` in Terminal."
        case .signedOut:
            "Sign in with `higgsfield auth login` in Terminal, then refresh Midas."
        case .workspaceRequired:
            "Run `higgsfield workspace list`, then `higgsfield workspace set <workspace_id>` in Terminal."
        case .rateLimited:
            "Higgsfield is rate limiting requests. Midas will try again on the next refresh."
        case let .failed(code):
            "Higgsfield CLI failed (exit \(code)). Check `higgsfield account status` in Terminal."
        case .invalidBalance:
            "Higgsfield did not report a valid credit balance. Check `higgsfield account status --json` in Terminal."
        }
    }
}

extension UsageSnapshot {
    public var higgsfieldBalanceText: String? {
        guard self.identity(for: .higgsfield) != nil, let balance = self.higgsfieldCredits else { return nil }
        let amount = balance.formatted(.number.precision(.fractionLength(0...6)))
        return balance == 1 ? "1 credit left" : "\(amount) credits left"
    }
}
