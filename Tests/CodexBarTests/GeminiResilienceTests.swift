import Foundation
import Testing
@testable import CodexBar
@testable import CodexBarCore

struct GeminiResilienceTests {
    @Test func localFetchSnapshotRetriesTransientGeminiQuotaSummaryFailure() async throws {
        final class Counter: @unchecked Sendable {
            private let lock = NSLock()
            private var value = 0
            func next() -> Int {
                self.lock.lock()
                defer { self.lock.unlock() }
                self.value += 1
                return self.value
            }
        }

        let summaryAttempts = Counter()
        let endpoint = AntigravityStatusProbe.AntigravityConnectionEndpoint(
            scheme: "https",
            port: 54321,
            csrfToken: "csrf-test",
            source: .languageServer)

        let snapshot = try await AntigravityStatusProbe.fetchSnapshot(
            context: AntigravityStatusProbe.RequestContext(endpoints: [endpoint], timeout: 2),
            includeGeminiSummary: true,
            summaryRetryDelayNanoseconds: 0,
            send: { payload, _, _ in
                if payload.path.hasSuffix("GetUserStatus") {
                    return Data("""
                    {
                      "userStatus": {
                        "email": "personal@example.com",
                        "userTier": { "name": "Google AI Pro" },
                        "cascadeModelConfigData": {
                          "clientModelConfigs": [
                            {
                              "label": "Gemini 2.5 Pro",
                              "modelOrAlias": { "model": "gemini-2.5-pro" },
                              "quotaInfo": { "remainingFraction": 1.0 }
                            }
                          ]
                        }
                      }
                    }
                    """.utf8)
                }
                if payload.path.hasSuffix("RetrieveUserQuotaSummary") {
                    if summaryAttempts.next() == 1 {
                        throw AntigravityStatusProbeError.apiError("HTTP 503: warming")
                    }
                    return Data("""
                    {"response":{"groups":[{"buckets":[
                      {"bucketId":"gemini-5h","remainingFraction":0.85,"resetTime":"2026-12-07T05:28:07Z"},
                      {"bucketId":"gemini-weekly","remainingFraction":0.76,"resetTime":"2026-12-13T15:59:35Z"}
                    ]}]}}
                    """.utf8)
                }
                throw AntigravityStatusProbeError.apiError("unexpected path \(payload.path)")
            })

        let usage = try GeminiAntigravityQuotaMapper.toUsageSnapshot(from: snapshot)
        #expect(abs((usage.primary?.remainingPercent ?? 0) - 85) < 0.01)
        #expect(abs((usage.secondary?.remainingPercent ?? 0) - 76) < 0.01)
    }

    @Test func remoteUsageFetcherPrefersPaidTierNameAndDailyConsumedQuotaOverFullProduction() async throws {
        let env = try GeminiTestEnvironment()
        defer { env.cleanup() }
        let credentials = AntigravityOAuthCredentials(
            accessToken: "test-access-token",
            refreshToken: nil,
            expiryDate: Date().addingTimeInterval(3600),
            idToken: GeminiAPITestHelpers.makeIDToken(email: "personal@example.com"),
            email: "personal@example.com")
        let token = try AntigravityOAuthCredentialsStore.tokenAccountValue(for: credentials)

        let dataLoader = GeminiAPITestHelpers.dataLoader { request in
            guard let url = request.url, let host = url.host else {
                throw URLError(.badURL)
            }
            if url.path == "/v1internal:loadCodeAssist" {
                return GeminiAPITestHelpers.response(
                    url: url.absoluteString,
                    status: 200,
                    body: GeminiAPITestHelpers.jsonData([
                        "currentTier": ["id": "free-tier", "name": "Antigravity"],
                        "paidTier": ["id": "g1-pro-tier", "name": "Google AI Pro"],
                        "cloudaicompanionProject": "aicode-consumers",
                    ]))
            }
            if url.path == "/v1internal:retrieveUserQuotaSummary" {
                return GeminiAPITestHelpers.response(
                    url: url.absoluteString,
                    status: 200,
                    body: Data(#"{"groups":[{"buckets":[{"bucketId":"3p-weekly","remainingFraction":1}]}]}"#.utf8))
            }
            if url.path == "/v1internal:fetchAvailableModels" {
                let fraction = host == "daily-cloudcode-pa.googleapis.com" ? 0.85 : 1.0
                return GeminiAPITestHelpers.response(
                    url: url.absoluteString,
                    status: 200,
                    body: GeminiAPITestHelpers.jsonData([
                        "models": [
                            "gemini-2.5-pro": [
                                "displayName": "Gemini 2.5 Pro",
                                "quotaInfo": [
                                    "remainingFraction": fraction,
                                    "resetTime": "2026-12-07T05:28:07Z",
                                ],
                            ],
                        ],
                    ]))
            }
            if url.path == "/v1internal:retrieveUserQuota" {
                return GeminiAPITestHelpers.response(
                    url: url.absoluteString,
                    status: 200,
                    body: GeminiAPITestHelpers.jsonData(["buckets": []]))
            }
            return GeminiAPITestHelpers.response(url: url.absoluteString, status: 404, body: Data())
        }

        let fetcher = AntigravityRemoteUsageFetcher(
            timeout: 1,
            homeDirectory: env.homeURL.path,
            environment: [AntigravityOAuthCredentialsStore.environmentCredentialsKey: token],
            dataLoader: dataLoader)
        let snapshot = try await fetcher.fetch(includeGeminiSummary: true)

        #expect(snapshot.accountPlan == "Google AI Pro")
        let pro = try #require(snapshot.modelQuotas.first { $0.modelId == "gemini-2.5-pro" })
        #expect(abs(pro.remainingPercent - 85) < 0.01)
    }

    @Test func cliAuthenticationPromptIgnoresTransientSigningInBanner() {
        let transientStartup = Data("""
        Welcome to the Antigravity CLI. You are currently not signed in.
        Signing in...
        Antigravity CLI 1.5.25
        personal@example.com
        """.utf8)
        let signedOutPrompt = Data("""
        Welcome to the Antigravity CLI. You are currently not signed in.
        Select login method:
        """.utf8)
        let standaloneSignedOut = Data("You are currently not signed in".utf8)

        #expect(!AntigravityCLIHTTPSFetchStrategy.containsAuthenticationPrompt(transientStartup))
        #expect(AntigravityCLIHTTPSFetchStrategy.containsAuthenticationPrompt(signedOutPrompt))
        #expect(AntigravityCLIHTTPSFetchStrategy.containsAuthenticationPrompt(standaloneSignedOut))
    }

    @Test func geminiRollingWindowRetentionPreservesUnexpiredPoolsAndGuardsAccountsAndExpiry() {
        let now = Date(timeIntervalSince1970: 1_760_000_000)
        let previous = UsageSnapshot(
            primary: RateWindow(
                usedPercent: 18,
                windowMinutes: 300,
                resetsAt: now.addingTimeInterval(3600),
                resetDescription: nil),
            secondary: RateWindow(
                usedPercent: 24,
                windowMinutes: 10080,
                resetsAt: now.addingTimeInterval(5 * 86400),
                resetDescription: nil),
            updatedAt: now.addingTimeInterval(-300),
            identity: ProviderIdentitySnapshot(
                providerID: .gemini,
                accountEmail: "personal@example.com",
                accountOrganization: nil,
                loginMethod: "Google AI Pro"))
        let partialIncoming = UsageSnapshot(
            primary: nil,
            secondary: nil,
            extraRateWindows: [
                NamedRateWindow(
                    id: "gemini-model-pro",
                    title: "Gemini 2.5 Pro",
                    window: RateWindow(usedPercent: 0, windowMinutes: nil, resetsAt: nil, resetDescription: nil)),
            ],
            updatedAt: now,
            identity: ProviderIdentitySnapshot(
                providerID: .gemini,
                accountEmail: "personal@example.com",
                accountOrganization: nil,
                loginMethod: nil))

        let retained = UsageStore.retainingGeminiRollingWindows(partialIncoming, previous: previous, now: now)
        #expect(retained.carriedRollingWindows)
        #expect(retained.snapshot.primary?.usedPercent == 18)
        #expect(retained.snapshot.secondary?.usedPercent == 24)
        #expect(retained.snapshot.identity?.loginMethod == "Google AI Pro")

        // Expired 5-hour window is dropped while unexpired weekly window is kept.
        let afterFiveHours = now.addingTimeInterval(7200)
        let partiallyExpired = UsageStore.retainingGeminiRollingWindows(
            partialIncoming,
            previous: previous,
            now: afterFiveHours)
        #expect(partiallyExpired.carriedRollingWindows)
        #expect(partiallyExpired.snapshot.primary == nil)
        #expect(partiallyExpired.snapshot.secondary?.usedPercent == 24)

        // Different Google account must never inherit prior rolling windows.
        let otherAccountIncoming = partialIncoming.withIdentity(ProviderIdentitySnapshot(
            providerID: .gemini,
            accountEmail: "work@example.com",
            accountOrganization: nil,
            loginMethod: nil))
        let crossAccount = UsageStore.retainingGeminiRollingWindows(
            otherAccountIncoming,
            previous: previous,
            now: now)
        #expect(!crossAccount.carriedRollingWindows)
        #expect(crossAccount.snapshot.primary == nil)
        #expect(crossAccount.snapshot.secondary == nil)

        // Gemini CLI 24h daily limits must not be mixed with Antigravity rolling pools.
        let dailyCLI = UsageSnapshot(
            primary: RateWindow(usedPercent: 5, windowMinutes: 1440, resetsAt: nil, resetDescription: nil),
            secondary: nil,
            updatedAt: now,
            identity: previous.identity)
        let dailyResult = UsageStore.retainingGeminiRollingWindows(dailyCLI, previous: previous, now: now)
        #expect(!dailyResult.carriedRollingWindows)
        #expect(dailyResult.snapshot.secondary == nil)
    }

    @Test @MainActor func geminiSnapshotStoreHydratesMatchingAccountAndPreservesOnNonMismatchErrors() throws {
        let now = Date(timeIntervalSince1970: 1_760_000_000)
        let cached = UsageSnapshot(
            primary: RateWindow(
                usedPercent: 12,
                windowMinutes: 300,
                resetsAt: now.addingTimeInterval(3600),
                resetDescription: nil),
            secondary: RateWindow(
                usedPercent: 31,
                windowMinutes: 10080,
                resetsAt: now.addingTimeInterval(6 * 86400),
                resetDescription: nil),
            updatedAt: now,
            identity: ProviderIdentitySnapshot(
                providerID: .gemini,
                accountEmail: "personal@example.com",
                accountOrganization: nil,
                loginMethod: "Google AI Pro"))

        let tempFile = FileManager.default.temporaryDirectory
            .appendingPathComponent("gemini-snapshot-store-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: tempFile) }
        let fileStore = FileGeminiSnapshotStore(fileURL: tempFile)
        fileStore.store(cached)

        let suite = "GeminiSnapshotHydrationTest-\(UUID().uuidString)"
        let defaults = try #require(TestUserDefaults.suite(suite))
        defer { defaults.removePersistentDomain(forName: TestUserDefaults.domain(suite)) }
        let settings = SettingsStore(
            userDefaults: defaults,
            configStore: testConfigStore(suiteName: suite),
            zaiTokenStore: NoopZaiTokenStore(),
            syntheticTokenStore: NoopSyntheticTokenStore())
        settings.statusChecksEnabled = false
        settings.geminiAccountEmail = "personal@example.com"

        let store = UsageStore(
            fetcher: UsageFetcher(environment: [:]),
            browserDetection: BrowserDetection(cacheTTL: 0),
            settings: settings,
            geminiSnapshotStore: fileStore)
        #expect(store.snapshots[.gemini]?.secondary?.usedPercent == 31)

        // Mismatched configured account must not hydrate another account's cached snapshot.
        settings.geminiAccountEmail = "other@example.com"
        let mismatchedStore = UsageStore(
            fetcher: UsageFetcher(environment: [:]),
            browserDetection: BrowserDetection(cacheTTL: 0),
            settings: settings,
            geminiSnapshotStore: fileStore)
        #expect(mismatchedStore.snapshots[.gemini] == nil)

        // Preserve policy keeps snapshot when Antigravity is closed, but never on account mismatch.
        #expect(UsageStore.shouldPreserveGeminiSnapshot(
            after: AntigravityStatusProbeError.notRunning,
            priorSnapshot: cached,
            expectedEmail: "personal@example.com"))
        #expect(UsageStore.shouldPreserveGeminiSnapshot(
            after: GeminiStatusProbeError.notLoggedIn,
            priorSnapshot: cached,
            expectedEmail: "personal@example.com"))
        #expect(!UsageStore.shouldPreserveGeminiSnapshot(
            after: GeminiStatusProbeError.accountMismatch(expected: "personal@example.com", found: "work@example.com"),
            priorSnapshot: cached,
            expectedEmail: "personal@example.com"))
        #expect(!UsageStore.shouldPreserveGeminiSnapshot(
            after: AntigravityStatusProbeError.notRunning,
            priorSnapshot: cached,
            expectedEmail: "work@example.com"))
    }
}
