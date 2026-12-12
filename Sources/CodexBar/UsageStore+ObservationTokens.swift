import CodexBarCore
import Foundation

@MainActor
extension UsageStore {
    var backgroundWorkSettingsObservationToken: Int {
        _ = self.settings.refreshFrequency
        _ = self.settings.statusChecksEnabled
        _ = self.settings.sessionQuotaNotificationsEnabled
        _ = self.settings.quotaWarningNotificationsEnabled
        _ = self.settings.quotaWarningThresholds
        _ = self.settings.quotaWarningThresholds(.session)
        _ = self.settings.quotaWarningThresholds(.weekly)
        _ = self.settings.quotaWarningSoundEnabled
        _ = self.settings.usageBarsShowUsed
        _ = self.settings.costUsageEnabled
        _ = self.settings.costUsageHistoryDays
        _ = self.settings.randomBlinkEnabled
        _ = self.settings.configRevision
        for implementation in ProviderCatalog.all {
            implementation.observeSettings(self.settings)
        }
        _ = self.settings.midasCodexAccountEmailFilter
        _ = self.settings.midasTrackAllAccounts
        _ = self.settings.multiAccountMenuLayout
        _ = self.settings.tokenAccountsByProvider
        _ = self.settings.mergeIcons
        _ = self.settings.debugLoadingPattern
        _ = self.settings.debugKeepCLISessionsAlive
        _ = self.settings.historicalTrackingEnabled
        _ = self.settings.providerStorageFootprintsEnabled
        return 0
    }

    var menuObservationToken: Int {
        _ = self.midasUsageSync.snapshots
        _ = self.midasUsageSync.isEnabled
        _ = self.midasUsageSync.includesSyncedUsage
        _ = self.snapshots
        _ = self.errors
        _ = self.lastSourceLabels
        _ = self.lastFetchAttempts
        _ = self.accountSnapshots
        _ = self.codexAccountSnapshots
        _ = self.kiloScopeSnapshots
        _ = self.tokenSnapshots
        _ = self.priorSpendTotals
        _ = self.priorSpendFullWindow
        _ = self.tokenErrors
        _ = self.tokenRefreshInFlight
        _ = self.credits
        _ = self.lastCreditsError
        _ = self.openAIDashboard
        _ = self.lastOpenAIDashboardError
        _ = self.openAIDashboardRequiresLogin
        _ = self.openAIDashboardAttachmentRevision
        _ = self.versions
        _ = self.isRefreshing
        _ = self.refreshingProviders
        _ = self.pathDebugInfo
        _ = self.statuses
        _ = self.probeLogs
        _ = self.historicalPaceRevision
        _ = self.planUtilizationHistoryRevision
        _ = self.providerStorageFootprints
        return 0
    }

    var iconObservationToken: Int {
        _ = self.midasUsageSync.snapshots
        _ = self.midasUsageSync.isEnabled
        _ = self.midasUsageSync.includesSyncedUsage
        _ = self.tokenSnapshots
        _ = self.tokenErrors
        _ = self.tokenRefreshInFlight
        _ = self.snapshots
        _ = self.errors
        _ = self.credits
        _ = self.lastCreditsError
        _ = self.openAIDashboard
        _ = self.lastOpenAIDashboardError
        _ = self.openAIDashboardRequiresLogin
        _ = self.refreshingProviders
        _ = self.statuses
        _ = self.historicalPaceRevision
        return 0
    }
}
