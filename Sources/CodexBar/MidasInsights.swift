import CodexBarCore
import Foundation

struct MidasInsights: Sendable {
    typealias Row = MidasDayRecord

    enum Period: String, CaseIterable, Identifiable, Sendable {
        case day = "Day", week = "Week", month = "Month", quarter = "Quarter", year = "Year", lifetime = "All"
        var id: String {
            self.rawValue
        }

        func start(_ date: Date) -> Date {
            let cal = MidasDayKey.calendar
            let parts = cal.dateComponents([.year, .month, .day, .weekday], from: date)
            if self == .week {
                return date.addingTimeInterval(Double(-((parts.weekday! + 5) % 7)) * 86400)
            }
            let month = switch self {
            case .year: 1
            case .quarter: ((parts.month! - 1) / 3) * 3 + 1
            default: parts.month!
            }
            return cal
                .date(from: DateComponents(year: parts.year, month: month, day: self == .day ? parts.day : 1)) ?? date
        }

        func advance(_ date: Date, by steps: Int) -> Date {
            let cal = MidasDayKey.calendar
            switch self {
            case .day: return date.addingTimeInterval(Double(steps) * 86400)
            case .week: return date.addingTimeInterval(Double(steps) * 604_800)
            case .quarter: return cal.date(byAdding: .month, value: steps * 3, to: date) ?? date
            case .year: return cal.date(byAdding: .year, value: steps, to: date) ?? date
            case .month, .lifetime: return cal.date(byAdding: .month, value: steps, to: date) ?? date
            }
        }

        func label(_ date: Date) -> String {
            let cal = MidasDayKey.calendar
            let m = cal.component(.month, from: date)
            let year = String(cal.component(.year, from: date))
            let name = cal.shortMonthSymbols[m - 1]
            switch self {
            case .year: return year
            case .quarter: return "Q\((m - 1) / 3 + 1) \(year)"
            case .month: return "\(name) \(year)"
            case .lifetime: return "Lifetime"
            default: return "\(name) \(cal.component(.day, from: date)), \(year)"
            }
        }
    }

    struct Totals: Sendable {
        let tokens: Int?
        let usd: Double?
        let partial: Bool
        let missingTokens: Bool
        let days: Int
        init(_ rows: [Row]) {
            self.tokens = MidasMonthlySpend.sum(rows.map(\.tokens))
            self.usd = MidasMonthlySpend.sum(rows.map(\.estimate))
            self.partial = rows.contains { $0.partial || $0.estimate == nil }
            self.missingTokens = rows.contains { $0.tokens == nil }
            self.days = Set(rows.map(\.day)).count
        }

        func incomplete(_ costs: Bool) -> Bool {
            costs ? self.partial : self.missingTokens
        }

        func value(_ cost: Bool) -> Double? {
            cost ? self.usd : self.tokens.map(Double.init)
        }
    }

    struct Bucket: Identifiable, Sendable {
        let id: Date
        let rows: [Row]
        let total: Totals
        let parts: [UsageProvider: Totals]
        init(_ date: Date, _ rows: [Row]) {
            self.id = date
            self.rows = rows
            self.total = Totals(rows)
            self.parts = Dictionary(grouping: rows, by: \.provider).mapValues(Totals.init)
        }
    }

    struct Comparison {
        let left: Bucket
        let right: Bucket
        let matchedDays: Int?
        let limited: Bool
        let costs: Bool
        var difference: Double? {
            guard let a = self.left.total.value(self.costs), let b = self.right.total.value(self.costs),
                  !self.left.total.incomplete(self.costs), !self.right.total.incomplete(self.costs) else { return nil }
            return a - b
        }

        var change: Double? {
            guard let difference, let old = self.right.total.value(self.costs), old > 0 else { return nil }
            let result = difference / old
            return result.isFinite ? result : nil
        }

        var driver: (UsageProvider, Double)? {
            guard self.difference != nil else { return nil }
            return self.left.parts.compactMap { provider, totals -> (UsageProvider, Double)? in
                guard let a = totals.value(self.costs), let b = self.right.parts[provider]?.value(self.costs),
                      a != b else { return nil }
                return (provider, a - b)
            }.max { abs($0.1) < abs($1.1) }
        }
    }

    let revision = UUID()
    let today: Date
    let rows: [Row]
    let bills: [Row]
    let providers: [UsageProvider]
    let groups: [Period: [Date: Bucket]]
    let dates: [Period: [Date]]
    let first: Date
    let bestDay: [Bool: Bucket]
    let latestUpdate: Date?

    init(rows: [Row], today: Date) {
        let end = Self.key(today)
        let data = rows.filter { $0.day <= end && $0.billed == nil }.sorted { $0.day < $1.day }
        self.bills = rows.filter { $0.day <= end && $0.billed != nil }
        self.rows = data
        self.today = today
        self.providers = Set(data.map(\.provider)).sorted { $0.rawValue < $1.rawValue }
        self.latestUpdate = rows.map(\.updated).max()
        let days = Dictionary(grouping: data, by: \.day)
        let dayDates = days.keys.compactMap { MidasDayKey($0)?.date }.sorted()
        let first = dayDates.first ?? today
        self.first = first
        var groups: [Period: [Date: Bucket]] = [:]
        var dates: [Period: [Date]] = [:]
        for period in Period.allCases {
            var buckets: [Date: [Row]] = [:]
            for date in dayDates {
                let start = period == .lifetime ? first : period.start(date)
                buckets[start, default: []] += days[Self.key(date)] ?? []
            }
            groups[period] = Dictionary(uniqueKeysWithValues: buckets.map { ($0.key, Bucket($0.key, $0.value)) })
            var sequence: [Date] = []
            var date = period.start(today)
            let earliest = period.start(first)
            while date >= earliest, period != .lifetime {
                sequence.append(date)
                let previous = period.advance(date, by: -1)
                guard previous < date else { break }
                date = previous
            }
            dates[period] = period == .lifetime ? [first] : sequence
        }
        self.groups = groups
        self.dates = dates
        var best: [Bool: Bucket] = [:]
        for cost in [true, false] {
            best[cost] = groups[.day]?.values.filter { $0.total.value(cost) != nil && !$0.total.incomplete(cost) }
                .max { ($0.total.value(cost) ?? 0) < ($1.total.value(cost) ?? 0) }
        }
        self.bestDay = best
    }

    func filtered(to provider: UsageProvider) -> Self {
        Self(rows: self.rows.filter { $0.provider == provider }, today: self.today)
    }

    static func key(_ date: Date) -> String {
        MidasUsageSyncPublication.day(date)
    }

    func bucket(_ period: Period, _ start: Date) -> Bucket {
        self.groups[period]?[start] ?? Bucket(start, [])
    }

    func compare(_ period: Period, start: Date, to previous: Date, costs: Bool) -> Comparison {
        let a = self.bucket(period, start)
        let b = self.bucket(period, previous)
        let partial = period.start(self.today) == start && period != .day && period != .lifetime
        let rightDays = Int(period.advance(previous, by: 1).timeIntervalSince(previous) / 86400)
        let leftDays = Int(period.advance(start, by: 1).timeIntervalSince(start) / 86400)
        let latest = a.rows.last.flatMap { MidasDayKey($0.day)?.date } ?? self.today
        let count = min(rightDays, Int(latest.timeIntervalSince(start) / 86400) + 1)
        func slice(_ bucket: Bucket) -> Bucket {
            guard partial else { return bucket }
            let end = Self.key(bucket.id.addingTimeInterval(Double(count) * 86400))
            return Bucket(bucket.id, bucket.rows.filter { $0.day < end })
        }
        let left = slice(a)
        let right = slice(b)
        let limited = left.parts.keys != right.parts.keys || left.parts.contains { provider, part in
            part.days != (partial ? count : leftDays) || right.parts[provider]?.days != (partial ? count : rightDays)
        }
        return Comparison(
            left: left,
            right: right,
            matchedDays: partial && !left.rows.isEmpty ? count : nil,
            limited: limited,
            costs: costs)
    }

    func projection(costs: Bool) -> Double? {
        let start = Period.month.start(self.today)
        let month = self.bucket(.month, start)
        let days = Int(self.today.timeIntervalSince(start) / 86400) + 1
        let length = MidasDayKey.calendar.range(of: .day, in: .month, for: start)?.count ?? 0
        guard days >= 4, days < length, month.total.days == days,
              !month.total.incomplete(costs), let value = month.total.value(costs),
              month.parts.values.allSatisfy({ $0.days == days && $0.value(costs) != nil }) else { return nil }
        let projection = value / Double(days) * Double(length)
        return projection.isFinite ? projection : nil
    }

    func spike(costs: Bool) -> (date: Date, multiple: Double)? {
        let yesterday = Period.day.advance(self.today, by: -1)
        func value(_ date: Date) -> Double? {
            let totals = self.bucket(.day, date).total
            return totals.incomplete(costs) ? nil : totals.value(costs)
        }
        let recent = (1...14).compactMap { value(Period.day.advance(yesterday, by: -$0)) }
        guard recent.count >= 7, let amount = value(yesterday) else { return nil }
        let mean = recent.reduce(0, +) / Double(recent.count)
        guard mean > 0, amount / mean >= 2, (amount / mean).isFinite else { return nil }
        return (yesterday, amount / mean)
    }
}
