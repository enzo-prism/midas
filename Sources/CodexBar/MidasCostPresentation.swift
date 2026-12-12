import CodexBarCore
import Foundation

/// A display-only projection. Missing values and days never become zero.
struct MidasCostPresentation {
    enum Period: Hashable {
        case week, month, all
        case calendarMonth(String)

        var days: Int? {
            switch self {
            case .week: 7
            case .month: 30
            case .all, .calendarMonth: nil
            }
        }

        func includes(_ key: String) -> Bool {
            if case let .calendarMonth(month) = self { return key.hasPrefix(month + "-") }
            return true
        }
    }

    struct Day: Identifiable {
        let id: String
        let date: Date
        let tokens: Int?
        let requests: Int?
        let cost: Double?
        let apiEquivalent: Double?
    }

    struct Model: Identifiable {
        let id: String
        let tokens: Int?
        let cost: Double?
    }

    let days: [Day]
    let models: [Model]
    let currency: String
    let costLabel: String
    let explanation: String
    let updatedAt: Date?
    let coverage: String
    let totalTokens: Int?
    let totalCost: Double?
    let totalAPIEquivalent: Double?
    let meteredTotal: Double?
    let meteredPeriod: String

    init(
        snapshot: CostUsageTokenSnapshot?,
        period: Period,
        now: Date = Date(),
        reportingCalendar: Calendar = .current)
    {
        self.currency = snapshot?.currencyCode ?? "USD"
        self.updatedAt = snapshot?.updatedAt
        var source = Calendar(identifier: .gregorian)
        source.timeZone = reportingCalendar.timeZone
        let calendar = MidasDayKey.calendar
        let today = calendar.date(from: source.dateComponents([.year, .month, .day], from: now)) ?? now
        let lower = period.days.flatMap { calendar.date(byAdding: .day, value: 1 - $0, to: today) }
        var dates: [String: Date] = [:]
        var conflicts: Set<String> = []
        for row in snapshot?.daily ?? [] {
            guard period.includes(row.date), let date = MidasDayKey(row.date)?.date,
                  date <= today, date >= (lower ?? .distantPast)
            else { continue }
            if dates.updateValue(date, forKey: row.date) != nil { conflicts.insert(row.date) }
        }
        let entries = (snapshot?.daily ?? []).filter {
            dates[$0.date] != nil && !conflicts.contains($0.date)
        }.sorted { $0.date < $1.date }
        (self.costLabel, self.explanation) = Self.labels(
            provenance: snapshot?.costProvenance ?? .unknown,
            hasCosts: entries.contains { Self.valid($0.costUSD) != nil },
            hasEquivalent: entries.contains { Self.valid($0.apiEquivalentCostUSD) != nil })
        self.days = entries.compactMap { entry in
            guard let date = dates[entry.date] else { return nil }
            return Day(
                id: entry.date,
                date: date,
                tokens: entry.totalTokens.flatMap { $0 >= 0 ? $0 : nil },
                requests: entry.requestCount,
                cost: Self.valid(entry.costUSD),
                apiEquivalent: Self.valid(entry.apiEquivalentCostUSD))
        }
        let grouped = Dictionary(grouping: entries.flatMap { $0.modelBreakdowns ?? [] }, by: \.modelName)
        self.models = grouped.map { name, rows in
            Model(
                id: name,
                tokens: Self.sum(rows.map(\.totalTokens)),
                cost: Self.sum(rows.map { Self.valid($0.costUSD) }))
        }.sorted { ($0.tokens ?? 0) > ($1.tokens ?? 0) }
        self.totalTokens = Self.sum(self.days.map(\.tokens))
        self.totalCost = Self.sum(self.days.map(\.cost))
        self.totalAPIEquivalent = Self.sum(self.days.map(\.apiEquivalent))
        self.meteredTotal = Self.valid(snapshot?.meteredCostUSD)
        self.meteredPeriod = snapshot?.historyLabel ?? "\(snapshot?.historyDays ?? 0)-day source window"
        let priced = self.days.count(where: { $0.cost != nil })
        if !conflicts.isEmpty {
            self.coverage = "\(self.days.count) recorded days · conflicting dates excluded (\(conflicts.count))."
        } else if self.days.isEmpty {
            self.coverage = "No daily records available for this period. Missing days are not treated as zero."
        } else {
            self.coverage = "\(self.days.count) recorded days · \(priced) with a usage value. "
                + "Totals include recorded values only; missing days and unpriced usage are excluded."
        }
    }

    static func labels(
        provenance: CostProvenance, hasCosts: Bool, hasEquivalent: Bool) -> (String, String)
    {
        let costLabel: String
        let explanation: String
        // The chart sums daily records only; meteredCostUSD is shown separately below it.
        // Cursor marks their enclosing snapshot mixed even when every daily row is an API estimate.
        let dailyProvenance = CostProvenance.forWindow(
            snapshot: provenance,
            hasWindowCosts: hasCosts,
            includesMetered: false)
        switch dailyProvenance {
        case .listPriceEstimate:
            if hasEquivalent {
                costLabel = "Estimated model-tier cost"
                explanation = "Token usage valued at the model's pricing tier. This is an estimate, not a bill. "
                    + "Standard API-equivalent value is shown separately."
            } else {
                costLabel = "API-equivalent value"
                explanation = "Token usage valued at public API rates. This is an estimate, not a bill."
            }
        case .vendorMetered:
            costLabel = "Provider-metered usage"
            explanation = "Usage reported by the provider. Plan deductions are not necessarily cash charges."
        case .mixed:
            costLabel = "Mixed-source usage value"
            explanation = "These records mix provider metering and API-rate estimates; they are not billed spend."
        case .vendorBilled:
            costLabel = "Billed API spend"
            explanation = "Charges from the provider's organization cost report, in UTC days. "
                + "This is billed spend, kept separate from inference estimates."
        case .unknown:
            costLabel = "Usage value · source unspecified"
            explanation = "The source does not establish how these values were calculated. Billing is unavailable."
        }
        return (costLabel, explanation)
    }

    func money(_ amount: Double?) -> String {
        Self.money(amount, currency: self.currency)
    }

    /// Preserve normal cents while keeping a recorded sub-cent value distinct from zero.
    static func money(_ amount: Double?, currency: String) -> String {
        guard let amount, amount.isFinite else { return "Unavailable" }
        if amount != 0, abs(amount) < 0.01 {
            let sign = amount < 0 ? "−" : ""
            return sign + "<" + 0.01.formatted(.currency(code: currency))
        }
        return amount.formatted(.currency(code: currency))
    }

    private static func valid(_ value: Double?) -> Double? {
        guard let value, value.isFinite, value >= 0 else { return nil }
        return value
    }

    private static func sum(_ values: [Int?]) -> Int? {
        MidasMonthlySpend.sum(values.map { $0.flatMap { $0 >= 0 ? $0 : nil } })
    }

    private static func sum(_ values: [Double?]) -> Double? {
        MidasMonthlySpend.sum(values)
    }
}
