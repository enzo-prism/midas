import CodexBarCore
import Foundation

/// The same display snapshots as Overview, before applying the menu's period selection.
/// Only the source decides whether daily USD figures are eligible estimates.
struct MidasCombinedHistory: Sendable {
    struct Source: Sendable, Equatable {
        let provider: UsageProvider
        let snapshot: CostUsageTokenSnapshot?
        let timeZone: TimeZone
        let includesEstimates: Bool
    }

    struct Contribution: Identifiable, Sendable {
        let id: UsageProvider
        let tokens: Int?
        let estimate: Double?
        let tokenDays: Set<Int>
        let pricedDays: Set<Int>
        let hasConflict: Bool
        let hasUnpricedUsage: Bool

        init(provider: UsageProvider, days: [MidasMonthlySpend.Day], includesEstimates: Bool) {
            self.id = provider
            let conflict = days.contains(where: \.isDuplicate)
            self.hasConflict = conflict
            self.tokens = conflict ? nil : MidasMonthlySpend.sum(days.map(\.tokens))
            self.estimate = conflict || !includesEstimates ? nil : MidasMonthlySpend.sum(days.map(\.cost))
            self.tokenDays = Set(days.compactMap { $0.tokens == nil ? nil : $0.ordinal })
            self.pricedDays = Set(days.compactMap { $0.cost == nil ? nil : $0.ordinal })
            self.hasUnpricedUsage = days.contains {
                $0.hasUnpricedUsage || $0.cost == nil || (!includesEstimates && $0.tokens != nil)
            }
        }
    }

    struct Total: Sendable {
        let contributions: [Contribution]
        let tokens: Int?
        let estimate: Double?

        init(_ contributions: [Contribution]) {
            self.contributions = contributions
            self.tokens = MidasMonthlySpend.sum(contributions.map(\.tokens))
            self.estimate = MidasMonthlySpend.sum(contributions.map(\.estimate))
        }

        var partialPricing: Bool {
            self.contributions.contains { $0.hasConflict || $0.hasUnpricedUsage }
        }

        func value(costs: Bool) -> Double? {
            costs ? self.estimate : self.tokens.map(Double.init)
        }

        func providers(costs: Bool) -> Set<UsageProvider> {
            Set(self.contributions.compactMap { row in
                (costs ? row.estimate != nil : row.tokens != nil) ? row.id : nil
            })
        }

        func days(costs: Bool) -> Set<Int> {
            self.contributions.reduce(into: Set<Int>()) { result, row in
                if costs, row.estimate != nil { result.formUnion(row.pricedDays) }
                if !costs, row.tokens != nil { result.formUnion(row.tokenDays) }
            }
        }
    }

    struct Month: Identifiable, Sendable {
        let id: String
        let date: Date
        let previousDate: Date
        let total: Total
        let baseline: Total
        let comparable: Total
        let throughDay: Int?
        let length: Int
        let previousLength: Int

        var pricingGap: Bool {
            self.comparable.partialPricing || self.baseline.partialPricing
        }

        func change(costs: Bool) -> Change? {
            if costs, self.pricingGap { return nil }
            guard let current = self.comparable.value(costs: costs),
                  let previous = self.baseline.value(costs: costs) else { return nil }
            let tokenDelta = self.comparable.tokens.flatMap { now in self.baseline.tokens.map { now - $0 } }
            let difference = costs ? current - previous : Double(tokenDelta ?? 0)
            let percent = previous > 0 ? difference / previous * 100 : nil
            // Check each source separately. A provider reporting every day can otherwise hide
            // a new provider, a delayed sync, or missing dates in another provider's history.
            let varying = zip(self.comparable.contributions, self.baseline.contributions).contains { lhs, rhs in
                if lhs.hasConflict || rhs.hasConflict { return true }
                let left = costs ? lhs.pricedDays : lhs.tokenDays
                let right = costs ? rhs.pricedDays : rhs.tokenDays
                return left != right && !(left.count == self.length && right.count == self.previousLength)
            }
            return Change(
                difference: difference,
                tokenDelta: costs ? nil : tokenDelta,
                percent: percent.flatMap { $0.isFinite ? $0 : nil },
                varyingCoverage: varying)
        }
    }

    struct Change: Sendable {
        let difference: Double
        let tokenDelta: Int?
        let percent: Double?
        let varyingCoverage: Bool
    }

    let months: [Month]
    let lastUpdate: Date?

    init(sources: [Source], now: Date = Date(), displayTimeZone: TimeZone = .current) {
        var seen = Set<UsageProvider>()
        let eligible = sources.filter {
            $0.snapshot?.costProvenance != .vendorBilled && seen.insert($0.provider).inserted
        }.sorted { $0.provider.rawValue < $1.provider.rawValue }
        self.lastUpdate = eligible.compactMap { $0.snapshot?.updatedAt }.min()
        let grouped = eligible.map { source in
            let entries = MidasMonthlySpend.validEntries(source.snapshot, now: now, timeZone: source.timeZone)
            return (source, MidasMonthlySpend.grouped(entries))
        }
        func total(_ key: String, through day: Int? = nil) -> Total {
            Total(grouped.map { source, months in
                let days = months[key] ?? []
                return Contribution(
                    provider: source.provider,
                    days: day.map { limit in days.filter { $0.ordinal <= limit } } ?? days,
                    includesEstimates: source.includesEstimates && source.snapshot?.currencyCode == "USD")
            })
        }

        var display = Calendar(identifier: .gregorian)
        display.timeZone = displayTimeZone
        let calendar = MidasDayKey.calendar
        let today = display.dateComponents([.year, .month, .day], from: now)
        let first = calendar.date(from: DateComponents(year: today.year, month: today.month)) ?? now
        let oldest = grouped.compactMap { $0.1.keys.min() }.min()
        // A rolling year can touch 13 calendar months. Keep the leading partial month when present.
        var months: [Month] = []
        for offset in 0...12 {
            guard let date = calendar.date(byAdding: .month, value: -offset, to: first),
                  let previous = calendar.date(byAdding: .month, value: -1, to: date),
                  let length = calendar.range(of: .day, in: .month, for: date)?.count,
                  let previousLength = calendar.range(of: .day, in: .month, for: previous)?.count else { continue }
            let key = MidasMonthlySpend.monthKey(date)
            if offset > 0, key < (oldest ?? MidasMonthlySpend.monthKey(first)) { break }
            let full = total(key)
            // A new UTC day can begin hours before the first new entry is available.
            let lastDay = full.days(costs: false).union(full.days(costs: true)).max() ?? today.day ?? 1
            let cutoff = offset == 0 ? min(lastDay, today.day ?? 1, previousLength) : nil
            months.append(Month(
                id: key,
                date: date,
                previousDate: previous,
                total: full,
                baseline: total(MidasMonthlySpend.monthKey(previous), through: cutoff),
                comparable: cutoff.map { total(key, through: $0) } ?? full,
                throughDay: cutoff,
                length: length,
                previousLength: previousLength))
        }
        self.months = months
    }
}

extension UsageStore {
    func midasHistorySource(_ provider: UsageProvider) -> MidasCombinedHistory.Source {
        let snapshot = self.displayTokenSnapshot(for: provider)
        let estimates: Bool = if provider == .codex, !self.usesSyncedUsage(for: provider),
                                 self.settings.midasCloudUsageEnabled
        {
            self.lastTokenFetchScope[.codex]?.hasPrefix("cloud:") == true
                && self.midasCodexEstimate != nil && snapshot?.last30DaysCostUSD != nil
        } else {
            MidasSpendPresentation.make(provider: provider, snapshot: snapshot)?.isEstimate == true
        }
        return MidasCombinedHistory.Source(
            provider: provider,
            snapshot: snapshot,
            timeZone: self.spendReportingTimeZone(for: provider, snapshot: snapshot),
            includesEstimates: estimates)
    }
}
