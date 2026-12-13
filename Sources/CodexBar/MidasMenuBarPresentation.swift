import CodexBarCore
import Foundation

enum MidasMenuBarMode: String, CaseIterable, Identifiable {
    case orbit, ledger, minimal, compact, live, focus, constellation, legacy

    var id: String {
        self.rawValue
    }

    var label: String {
        switch self {
        case .orbit: "Orbit"
        case .ledger: "Ledger"
        case .minimal: "Minimal"
        case .compact: "Compact"
        case .live: "Live"
        case .focus: "Focus"
        case .constellation: "Constellation"
        case .legacy: "Legacy"
        }
    }
}

/// Pure menu-bar projection; movement and state never stand in for measured data.
struct MidasMenuBarPresentation: Equatable {
    let title: String
    let accessibilityLabel: String
    let tooltip: String
    let isRefreshing: Bool
    let attention: Bool
    let isStale: Bool
    let isPartial: Bool
    let width: CGFloat
    let orbitProvider: UsageProvider?
    let orbitRemainingPercent: Double?

    init(
        title: String,
        accessibilityLabel: String,
        tooltip: String,
        isRefreshing: Bool,
        attention: Bool,
        isStale: Bool,
        width: CGFloat? = nil,
        isPartial: Bool = false,
        orbitProvider: UsageProvider? = nil,
        orbitRemainingPercent: Double? = nil)
    {
        self.title = title
        self.accessibilityLabel = accessibilityLabel
        self.tooltip = tooltip
        self.isRefreshing = isRefreshing
        self.attention = attention
        self.isStale = isStale
        self.isPartial = isPartial
        self.width = width ?? MidasMenuBarLayout.width(title: title, orbit: orbitProvider != nil)
        self.orbitProvider = orbitProvider
        self.orbitRemainingPercent = orbitRemainingPercent
    }

    init(
        mode: MidasMenuBarMode,
        presentations: [MidasProviderPresentation],
        totalProviders: Set<UsageProvider>? = nil,
        focusProvider: UsageProvider,
        refreshingProviders: Set<UsageProvider>,
        hideSpend: Bool,
        now: Date = Date(),
        incidentDescriptions: [String] = [],
        incidentDescriptionsByProvider: [UsageProvider: String] = [:],
        spendStatusDescriptions: [String] = [],
        monthlyChange: Double? = nil)
    {
        var seen = Set<UsageProvider>()
        let unique = presentations.filter { seen.insert($0.provider).inserted }
        let displayed: [MidasProviderPresentation]
        switch mode {
        case .focus, .orbit:
            displayed = unique.filter { $0.provider == focusProvider }
        case .constellation:
            let priority: [UsageProvider] = [.codex, .cursor, .meta]
            let ordered = priority.compactMap { provider in unique.first { $0.provider == provider } }
                + unique.filter { !priority.contains($0.provider) }
            displayed = Array(ordered.prefix(3))
        case .ledger, .minimal, .compact, .live, .legacy:
            displayed = unique
        }
        let selectedIncidents = mode == .orbit
            ? incidentDescriptionsByProvider[focusProvider].map { [$0] } ?? [] : incidentDescriptions
        self.orbitProvider = mode == .orbit ? focusProvider : nil
        self.orbitRemainingPercent = mode == .orbit
            ? displayed.first.flatMap(Self.orbitQuota).map { min(100, max(0, $0.remainingPercent)) } : nil
        self.isRefreshing = displayed.contains { refreshingProviders.contains($0.provider) }
        self.attention = !selectedIncidents.isEmpty || displayed.contains { item in
            item.error != nil || (mode == .orbit ? Self.orbitQuota(item) : Self.quota(item))
                .map { $0.remainingPercent <= 10 } == true
                || item.metrics.contains { metric in
                    mode != .orbit
                        && item.provider != .meta && metric.id != "cursor-models" && metric.statusText == nil
                        && metric.remainingPercent <= 10
                }
        }
        let total = MidasTotalSpend(presentations: unique.filter { totalProviders?.contains($0.provider) ?? true })
        self.isStale = displayed.contains { Self.stale($0, now: now, includeSpend: !hideSpend && mode != .orbit) }
        self.isPartial = [.ledger, .orbit, .minimal, .compact, .live].contains(mode) && !hideSpend && total
            .includedProviderCount > 0
            && total.hasIncompleteCoverage
        switch mode {
        case .minimal, .compact, .live:
            let amount = total.totals.first
            let base = hideSpend ? "••••" : total.totals.count > 1 ? "FX" :
                amount.map { Self.compactMoney($0.amount, currency: $0.currency) } ?? "—"
            if mode == .compact, !hideSpend, let monthlyChange, monthlyChange.isFinite,
               !self.isPartial, amount?.currency == "USD", total.totals.count == 1
            {
                self.title = base + " " + monthlyChange.formatted(.percent.precision(.fractionLength(0))
                    .sign(strategy: .always(includingZero: false)))
            } else if mode == .live {
                let readings = displayed.compactMap { item -> String? in
                    let value = Self.reading(item)
                    return value == "—" ? nil : Self.initial(item.provider) + value
                }.prefix(2)
                self.title = ([base] + readings).joined(separator: " · ")
            } else { self.title = base }
        case .ledger, .orbit:
            if hideSpend {
                self.title = "••••"
            } else if total.totals.isEmpty {
                self.title = "—"
            } else {
                let prefix = mode == .orbit ? "" : "≈"
                self.title = total.totals.count > 1 ? "\(prefix)\(total.totals.count) FX"
                    : prefix + Self.compactMoney(total.totals[0].amount, currency: total.totals[0].currency)
            }
        case .focus:
            let reading = displayed.first.map(Self.reading) ?? "—"
            self.title = "\(Self.initial(focusProvider)) \(reading)"
        case .constellation:
            self.title = displayed.isEmpty ? "—" : displayed.map { item in
                "\(Self.initial(item.provider)) \(Self.reading(item))"
            }.joined(separator: "  ")
        case .legacy:
            self.title = ""
        }
        self.width = mode == .legacy ? 24 : MidasMenuBarLayout.width(title: self.title, orbit: mode == .orbit)
        var descriptions = displayed.map {
            Self.describe($0, hideSpend: hideSpend, now: now, weeklyOnly: mode == .orbit)
        }
        if displayed.isEmpty {
            descriptions.append(mode == .focus || mode == .orbit
                ? "\(ProviderDefaults.metadata[focusProvider]?.displayName ?? focusProvider.rawValue): unavailable"
                : "No enabled providers")
        }
        if mode == .constellation, unique.count > displayed.count {
            descriptions.append("\(unique.count - displayed.count) more providers in Midas")
        }
        if !hideSpend, [.ledger, .orbit, .minimal, .compact, .live].contains(mode) {
            let amounts = total.totals.map { "\($0.value) \($0.currency)" }.joined(separator: ", ")
            descriptions.insert(
                amounts.isEmpty ? "Estimated inference spend unavailable" : "Estimated inference spend: \(amounts)",
                at: 0)
            descriptions.append(total.periodText)
            descriptions.append(total.coverageText)
        }
        if mode == .orbit {
            let name = ProviderDefaults.metadata[focusProvider]?.displayName ?? focusProvider.rawValue
            descriptions.insert("Favorite: \(name)", at: 0)
            descriptions
                .append(hideSpend ? "Token spend hidden" :
                    "Usage-rate estimate across enabled providers; not billed charges")
        }
        descriptions.append(contentsOf: selectedIncidents)
        if !hideSpend { descriptions.append(contentsOf: spendStatusDescriptions) }
        if self.isRefreshing { descriptions.append("Refreshing; displaying available recorded values") }
        self.accessibilityLabel = "Midas. " + descriptions.joined(separator: ". ")
        self.tooltip = descriptions.joined(separator: "\n")
    }

    private static func orbitQuota(_ item: MidasProviderPresentation) -> MidasQuotaMetric? {
        guard let quota = item.orbitQuota, quota.statusText == nil, quota.remainingPercent.isFinite else { return nil }
        return quota
    }

    private static func reading(_ item: MidasProviderPresentation) -> String {
        if let spark = item.dgxSpark {
            return spark.tokens.map(UsageFormatter.tokenCountString) ?? "—"
        }
        return Self.quota(item).map { "\(Int($0.remainingPercent.rounded()))%" } ?? "—"
    }

    private static func quota(_ item: MidasProviderPresentation) -> MidasQuotaMetric? {
        if item.provider == .claude {
            // The outer ring represents the all-models weekly allowance, never session or model quotas.
            return ([item.hero].compactMap(\.self) + item.metrics).first {
                MidasClaudeLimits.limitIDs.contains($0.id) && $0.title == MidasClaudeLimits.weeklyTitle
                    && $0.statusText == nil && $0.remainingPercent.isFinite
            }
        }
        guard item.provider != .meta, let hero = item.hero, hero.remainingPercent.isFinite else { return nil }
        if item.provider == .codex, hero.id != "secondary", hero.id != MidasOrbitQuota.codexMonthlyID { return nil }
        if item.provider == .cursor, hero.id == "cursor-models" { return nil }
        return hero
    }

    private static func stale(_ item: MidasProviderPresentation, now: Date, includeSpend: Bool) -> Bool {
        let updated = [item.updatedAt, includeSpend ? item.spend?.updatedAt : nil].compactMap(\.self).min()
        return item.isStale || updated.map { now.timeIntervalSince($0) > 15 * 60 } == true
    }

    private static func describe(
        _ item: MidasProviderPresentation,
        hideSpend: Bool,
        now: Date,
        weeklyOnly: Bool) -> String
    {
        if let spark = item.dgxSpark {
            var text = "DGX Spark: \(spark.tokenText) recorded tokens, last 30 days (UTC)"
            if !hideSpend { text += "; API-equivalent value: \(spark.preciseValueText ?? "unavailable") USD" }
            text += "; \(spark.coverageText); \(spark.freshnessText)"
            return text
        }
        var text = item.name + ": "
        if let quota = weeklyOnly ? Self.orbitQuota(item) : Self.quota(item) {
            text += "\(quota.remainingPercent.formatted()) percent remaining, \(quota.title)"
            if let reset = quota.resetText { text += "; \(reset)" }
        } else {
            if weeklyOnly {
                text += item.provider == .cursor ? "monthly quota unavailable" : "weekly quota unavailable"
            } else {
                text += item.provider == .codex || item.provider == .claude
                    ? "weekly quota unavailable" : "quota unavailable"
            }
            if let activity = item.activitySummary { text += "; \(activity)" }
        }
        for metric in item.metrics where !weeklyOnly && item.provider != .meta && metric.id != "cursor-models" {
            if let status = metric.statusText {
                text += "; \(metric.title): \(status.lowercased())"
            } else if metric.remainingPercent.isFinite {
                text += "; \(metric.title): \(metric.remainingPercent.formatted()) percent remaining"
            }
        }
        if !hideSpend, let spend = item.spend {
            text += "; \(spend.title): \(spend.value) \(spend.currency), \(spend.period)"
        }
        if item.error != nil { text += "; refresh failed" }
        if Self.stale(item, now: now, includeSpend: !hideSpend) { text += "; last known data" }
        if let updated = [item.updatedAt, hideSpend ? nil : item.spend?.updatedAt].compactMap(\.self).min() {
            text += "; updated \(updated.formatted(date: .abbreviated, time: .shortened))"
        }
        return text
    }

    private static func initial(_ provider: UsageProvider) -> String {
        switch provider {
        case .codex: "C"
        case .cursor: "GB"
        case .gemini: "G"
        case .meta: "M"
        default: String((ProviderDefaults.metadata[provider]?.displayName ?? provider.rawValue).prefix(2))
        }
    }

    private static func compactMoney(_ amount: Double, currency: String) -> String {
        let magnitude: Double
        let suffix: String
        if amount >= 1_000_000_000 {
            magnitude = 1_000_000_000
            suffix = "B"
        } else if amount >= 1_000_000 {
            magnitude = 1_000_000
            suffix = "M"
        } else if amount >= 1000 {
            magnitude = 1000
            suffix = "k"
        } else {
            magnitude = 1
            suffix = ""
        }
        let number = (amount / magnitude).formatted(.number.precision(.fractionLength(0...(magnitude == 1 ? 2 : 1))))
        let symbol: String = switch currency {
        case "USD": "$"
        case "EUR": "€"
        case "GBP": "£"
        case "JPY": "¥"
        default: currency + " "
        }
        return symbol + number + suffix
    }
}
