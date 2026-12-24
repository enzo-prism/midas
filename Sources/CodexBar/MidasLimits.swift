import CodexBarCore
import Foundation

/// Read-only schedule built from the same account projections as provider details.
/// A percentage belongs to one window only. Balances are never pooled across rows.
struct MidasLimits {
    enum Order: String, CaseIterable {
        case reset = "Next reset"
        case low = "Least left"
        case high = "Most left"
    }

    struct Entry: Identifiable {
        struct ID: Hashable {
            let provider: UsageProvider
            let account: String?
            let window: String
        }

        let id: ID
        let name: String
        let account: String?
        let metric: MidasQuotaMetric
        let updated: Date?
        let lastKnown: Bool

        var title: String {
            self.account.map { "\(self.name) · \($0)" } ?? self.name
        }

        func isPending(_ now: Date) -> Bool {
            self.metric.resetsAt.map { $0 <= now } ?? false
        }

        func isOld(_ now: Date) -> Bool {
            guard let updated else { return true }
            return self.lastKnown || now.timeIntervalSince(updated) > 900 || updated > now.addingTimeInterval(60)
        }

        func countdown(_ now: Date) -> String {
            guard let reset = self.metric.resetsAt else { return "No reset time" }
            if reset <= now { return "Update pending" }
            return UsageFormatter.resetCountdownDescription(from: reset, now: now)
        }

        /// Equal shares of the original allowance, not a prediction of future consumption.
        func budget(_ now: Date) -> String? {
            guard !self.isOld(now), let reset = self.metric.resetsAt,
                  let minutes = self.metric.rateWindow?.windowMinutes, minutes > 0,
                  self.metric.remainingPercent > 0 else { return nil }
            let seconds = reset.timeIntervalSince(now)
            guard seconds >= 3600, seconds <= Double(minutes) * 60 else { return nil }
            let daily = seconds >= 86400
            let amount = self.metric.remainingPercent * (daily ? 86400 : 3600) / seconds
            let number = amount < 0.1 ? "<0.1" : amount.formatted(.number.precision(.fractionLength(0...1)))
            return number + (daily ? "% / day" : "% / hour")
        }
    }

    let entries: [Entry]

    init(
        providers: [UsageProvider],
        presentation: (UsageProvider) -> MidasProviderPresentation,
        accounts: (UsageProvider) -> [MidasAccountPresentation],
        hidePersonalInfo: Bool)
    {
        var entries: [Entry] = []
        var seen = Set<Entry.ID>()
        for provider in providers where provider != .localInference {
            let scoped = accounts(provider).filter { $0.presentation.provider == provider }
            // A lone non-Codex connection uses the provider reading, just like the compact overview.
            // Never attach a saved name to an unscoped reading.
            let useAccounts = scoped.count > 1 || (provider == .codex && !scoped.isEmpty)
            for index in 0..<max(1, scoped.count) {
                let account = useAccounts ? scoped[index] : nil
                let item = account?.presentation ?? presentation(provider)
                guard item.provider == provider else { continue }
                let label = account.map { account in
                    let fallback = "Account \(index + 1)"
                    return hidePersonalInfo ? fallback : account.displayName ?? fallback
                }
                for metric in MidasAccountQuotaLayout.allMetrics(item) {
                    guard let window = metric.rateWindow, (0...100).contains(window.usedPercent),
                          metric.statusText == nil, window.nextRegenPercent == nil,
                          metric.title != MidasCursorLimits.grokBotTrialTitle,
                          abs(window.remainingPercent - metric.remainingPercent) < 0.01,
                          window.resetsAt.map({ $0 >= .distantPast && $0 <= .distantFuture }) ?? true else { continue }
                    let id = Entry.ID(provider: provider, account: account?.id, window: metric.id)
                    guard seen.insert(id).inserted else { continue }
                    entries.append(Entry(
                        id: id,
                        name: item.name,
                        account: label,
                        metric: metric,
                        updated: item.updatedAt,
                        lastKnown: item.isStale || item.error != nil || metric.isLastKnown))
                }
            }
        }
        self.entries = entries
    }

    struct Schedule {
        let current: [Entry]
        let outdated: [Entry]
        var next: Entry? {
            self.current.filter { $0.metric.resetsAt != nil }
                .min { ($0.metric.resetsAt ?? .distantFuture) < ($1.metric.resetsAt ?? .distantFuture) }
        }
    }

    func schedule(at now: Date, order: Order, search: String = "") -> Schedule {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        var current: [Entry] = []
        var outdated: [Entry] = []
        for entry in self.entries {
            guard query.isEmpty || "\(entry.title) \(entry.metric.title)".localizedStandardContains(query)
            else { continue }
            if entry.isOld(now) || entry.isPending(now) {
                outdated.append(entry)
            } else {
                current.append(entry)
            }
        }
        func precedes(_ a: Entry, _ b: Entry) -> Bool {
            if order != .reset, a.metric.remainingPercent != b.metric.remainingPercent {
                return order == .low ? a.metric.remainingPercent < b.metric.remainingPercent :
                    a.metric.remainingPercent > b.metric.remainingPercent
            }
            return (a.metric.resetsAt ?? .distantFuture) < (b.metric.resetsAt ?? .distantFuture)
        }
        return Schedule(current: current.sorted(by: precedes), outdated: outdated.sorted(by: precedes))
    }
}
