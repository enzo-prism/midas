import Foundation
import Testing
@testable import CodexBarCore

struct HiggsfieldUsageTests {
    private static let account = #"""
    {"email":"creator@example.com","credits":230.2,"subscription_plan_type":"creator"}
    """#

    @Test
    func readsOnlyAccountStatus() async throws {
        let script = try FakeCLI.make(name: "higgsfield", body: """
        [ "$*" = "account status --json --no-color" ] || exit 5
        [ "$HIGGSFIELD_NO_UPDATE_CHECK" = "1" ] || exit 5
        [ "$HIGGSFIELD_DISABLE_TELEMETRY" = "1" ] || exit 5
        [ "$HIGGSFIELD_WORKSPACE_ID" = "fixture" ] || exit 5
        echo '\(Self.account)'
        """)
        defer { script.remove() }
        let date = Date(timeIntervalSince1970: 123)
        let snapshot = try await HiggsfieldCLIProbe(runLock: script.runLock).fetch(
            environment: ["HIGGSFIELD_CLI_PATH": script.path, "HIGGSFIELD_WORKSPACE_ID": "fixture"],
            now: date)
        #expect(snapshot.updatedAt == date)
        #expect(snapshot.higgsfieldCredits == 230.2)
        #expect(snapshot.accountEmail(for: .higgsfield) == "creator@example.com")
        #expect(snapshot.loginMethod(for: .higgsfield) == "creator")
        #expect(snapshot.identity(for: .suno) == nil)
        #expect(snapshot.hasRateLimitWindows == false)
        #expect(snapshot.providerCost == nil)
        #expect(snapshot.subscriptionRenewsAt == nil)
        let saved = try JSONEncoder().encode(snapshot.withIdentity(snapshot.identity))
        let restored = try JSONDecoder().decode(UsageSnapshot.self, from: saved)
        #expect(restored.higgsfieldCredits == 230.2)
        #expect(restored.higgsfieldBalanceText == snapshot.higgsfieldBalanceText)
    }

    @Test
    func allowsZeroAndMissingIdentity() throws {
        let usage = try HiggsfieldCLIProbe.parse(
            stdout: #"{"credits":0,"email":null}"#,
            stderr: "Update available",
            exitCode: 0,
            updatedAt: Date())
        #expect(usage.higgsfieldBalanceText == "0 credits left")
        #expect(usage.loginMethod(for: .higgsfield) == nil)
        #expect(usage.accountEmail(for: .higgsfield) == nil)
    }

    @Test(arguments: ["", "{}", "null", #"{"credits":-1}"#, #"{"credits":true}"#, #"{"credits":"unknown"}"#])
    func rejectsInvalidBalances(_ output: String) {
        #expect(throws: HiggsfieldUsageError.invalidBalance) {
            try HiggsfieldCLIProbe.parse(stdout: output, stderr: "", exitCode: 0, updatedAt: Date())
        }
    }

    @Test
    func failsClosedWithActionableErrors() {
        let failures: [(Int32, String, HiggsfieldUsageError)] = [
            (2, "Hint: Run: higgsfield auth login", .signedOut),
            (4, "Error: No workspace selected.", .workspaceRequired),
            (1, "Too many requests", .rateLimited),
            (1, "private data", .failed(1)),
        ]
        for (code, message, error) in failures {
            #expect(throws: error) {
                try HiggsfieldCLIProbe.parse(stdout: Self.account, stderr: message, exitCode: code, updatedAt: Date())
            }
            #expect(!error.localizedDescription.contains("private data"))
        }
    }

    @Test
    func usesTheOfficialBinaryAndOptInSource() {
        let descriptor = ProviderDescriptorRegistry.descriptor(for: .higgsfield)
        #expect(descriptor.metadata.displayName == "Higgsfield")
        #expect(!descriptor.metadata.defaultEnabled)
        #expect(!descriptor.metadata.usesAccountFallback)
        #expect(descriptor.fetchPlan.sourceModes == [.auto, .cli])
        #expect(!descriptor.tokenCost.supportsTokenCost)
        #expect(descriptor.cli.name == "higgsfield")
    }
}
