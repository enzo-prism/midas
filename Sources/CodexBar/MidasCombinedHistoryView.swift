import CodexBarCore
import SwiftUI

struct MidasCombinedHistoryView: View {
    typealias Month = MidasCombinedHistory.Month
    let history: MidasCombinedHistory
    let scope: String
    @State var costs = false
    @State var selectedID: String?
    @State var expandedID: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Combined usage").font(.title2.weight(.semibold))
                    Text(self.scope).font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                Picker("Compare", selection: self.$costs) {
                    Text("Tokens").tag(false)
                    Text("Est. spend").tag(true)
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(width: 174)
                .help("Choose which measure drives the bars and month-over-month change")
            }
            if let month = self.history.months.first(where: { $0.id == self.selectedID }) ?? self.history.months.first,
               self.history.months.contains(where: { $0.total.tokens != nil || $0.total.estimate != nil })
            {
                self.summary(month)
                self.table(selected: month)
                self.notes
            } else {
                ContentUnavailableView(
                    "No monthly records yet",
                    systemImage: "calendar",
                    description: Text("Refresh usage or check your history sources in Settings."))
            }
        }
    }

    private func summary(_ month: Month) -> some View {
        let days = month.total.days(costs: self.costs).count
        let providers = month.total.providers(costs: self.costs).count
        let count = month.total.contributions.count
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(Self.label(month.date, long: true)).font(.headline)
                if month.throughDay != nil {
                    Text("Month to date")
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 7).padding(.vertical, 3)
                        .background(MidasTheme.accent.opacity(0.12), in: Capsule())
                }
                Spacer()
                Text(
                    "\(days) \(days == 1 ? "day" : "days") recorded · \(providers)/\(count) providers")
                    .foregroundStyle(.secondary).font(.caption)
            }
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(self.value(month.total))
                    .font(.system(size: 34, weight: .semibold, design: .rounded))
                    .lineLimit(1).minimumScaleFactor(0.6)
                    .textSelection(.enabled)
                Text(self.costs ? (month.total.partialPricing ? "est. USD†" : "est. USD") : "tokens")
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
                if let change = month.change(costs: self.costs), change.percent != nil {
                    Text(Self.percent(change))
                        .font(.headline)
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(MidasTheme.accent.opacity(0.12), in: Capsule())
                }
            }
            .monospacedDigit()
            self.comparison(month)
                .font(.callout).monospacedDigit().foregroundStyle(.secondary)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(MidasTheme.accent.opacity(0.045), in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(MidasTheme.accent.opacity(0.19), lineWidth: 1))
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func comparison(_ month: Month) -> some View {
        let previous = Self.label(month.previousDate)
        if let change = month.change(costs: self.costs) {
            let sign = change.difference > 0 ? "+" : ""
            let delta = change.tokenDelta?.formatted() ?? Self.money(change.difference)
            let period = month.throughDay.map { " · both through day \($0)" } ?? ""
            let clipped = month.comparable.value(costs: self.costs) != month.total.value(costs: self.costs)
            let values = clipped ? "\(self.value(month.comparable)) vs \(self.value(month.baseline))"
                : self.value(month.baseline)
            Text("\(sign)\(delta) vs \(previous) (\(values))\(period)")
            if change.varyingCoverage {
                Label("Recorded coverage differs or is incomplete.", systemImage: "info.circle")
                    .font(.caption)
            }
        } else if self.costs, month.pricingGap {
            Label("Spend change unavailable because some usage has no price.", systemImage: "info.circle")
        } else {
            Text("No comparable \(self.costs ? "estimate" : "token count") for these two months.")
        }
    }

    private func table(selected: Month) -> some View {
        let peak = self.history.months.compactMap { $0.total.value(costs: self.costs) }.max() ?? 0
        return VStack(spacing: 0) {
            HStack(spacing: 8) {
                Text("Month").padding(.leading, 16).frame(maxWidth: .infinity, alignment: .leading)
                Text("Tokens").frame(width: 117, alignment: .trailing)
                Text("Est. USD").frame(width: 90, alignment: .trailing)
                Text(self.costs ? "Spend Δ" : "Token Δ").frame(width: 72, alignment: .trailing)
                    .help("Change from the previous calendar month, based on the selected measure")
            }
            .font(.caption.weight(.medium)).foregroundStyle(.secondary)
            .padding(.horizontal, 12).padding(.vertical, 10)
            Divider()
            ForEach(self.history.months) { month in
                self.row(month, peak: peak, selected: selected.id == month.id)
                if self.expandedID == month.id {
                    self.breakdown(month)
                }
            }
        }
        .padding(6)
        .background(MidasTheme.surface, in: RoundedRectangle(cornerRadius: 14))
    }

    private func row(_ month: Month, peak: Double, selected: Bool) -> some View {
        let expanded = self.expandedID == month.id
        let change = month.change(costs: self.costs)
        let monthName = Self.label(month.date)
        return Button {
            self.selectedID = month.id
            self.expandedID = expanded ? nil : month.id
        } label: {
            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: expanded ? "chevron.down" : "chevron.right")
                        .font(.caption2.weight(.bold)).frame(width: 10)
                        .foregroundStyle(.secondary)
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 6) {
                            self.monthName(monthName, current: month.throughDay != nil)
                                .frame(width: 78, alignment: .leading)
                            self.bar(month, peak: peak, selected: selected)
                                .frame(minWidth: 62).frame(height: 9)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            self.monthName(monthName, current: month.throughDay != nil)
                            self.bar(month, peak: peak, selected: selected)
                                .frame(height: 3)
                        }
                    }
                    .fontWeight(selected ? .semibold : .regular)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text(month.total.tokens?.formatted() ?? "—")
                    .fontWeight(self.costs ? .regular : .semibold)
                    .frame(width: 117, alignment: .trailing)
                Text(Self.estimate(month.total.estimate, partial: month.total.partialPricing))
                    .fontWeight(self.costs ? .semibold : .regular)
                    .frame(width: 90, alignment: .trailing)
                Text(Self.percent(change) + (change?.varyingCoverage == true && change?.percent != nil ? "*" : ""))
                    .foregroundStyle(.secondary)
                    .frame(width: 72, alignment: .trailing)
            }
            .lineLimit(1).minimumScaleFactor(0.68)
            .monospacedDigit()
            .padding(.horizontal, 12).frame(height: 37)
            .background(
                selected ? MidasTheme.accent.opacity(0.115) : Color.clear,
                in: RoundedRectangle(cornerRadius: 8))
            .contentShape(Rectangle())
        }
        .buttonStyle(HistoryRowStyle())
        .accessibilityLabel("\(monthName)\(month.throughDay == nil ? "" : ", month to date")")
        .accessibilityValue("\(month.total.tokens?.formatted() ?? "Unavailable") tokens, "
            + "\(Self.money(month.total.estimate)) estimated, change \(Self.percent(change))")
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityHint(expanded ? "Collapse providers" : "Show recorded days and totals by provider")
        .help("\(monthName) · \(month.total.days(costs: self.costs).count) recorded days · "
            + "\(month.total.providers(costs: self.costs).count) providers. "
            + (expanded ? "Hide breakdown" : "Show breakdown"))
    }

    private func monthName(_ name: String, current: Bool) -> some View {
        HStack(spacing: 3) {
            Text(name).lineLimit(1).minimumScaleFactor(0.75)
            if current {
                Image(systemName: "clock")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(MidasTheme.accent)
                    .help("Month to date")
            }
        }
    }

    private func bar(_ month: Month, peak: Double, selected: Bool) -> some View {
        GeometryReader { geometry in
            if let value = month.total.value(costs: self.costs), value > 0, peak > 0 {
                Capsule()
                    .fill(MidasTheme.accent.opacity(selected ? 1 : 0.48))
                    .frame(width: max(2, geometry.size.width * (value / peak)))
            }
        }
        .accessibilityHidden(true)
    }

    private struct HistoryRowStyle: ButtonStyle {
        @State private var hovered = false

        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .background(
                    Color.primary.opacity(configuration.isPressed ? 0.09 : self.hovered ? 0.045 : 0),
                    in: RoundedRectangle(cornerRadius: 8))
                .onHover { self.hovered = $0 }
        }
    }

    private func breakdown(_ month: Month) -> some View {
        let rows = month.total.contributions.sorted { lhs, rhs in
            let left = self.costs ? lhs.estimate : lhs.tokens.map(Double.init)
            let right = self.costs ? rhs.estimate : rhs.tokens.map(Double.init)
            return (left ?? -1) > (right ?? -1)
        }
        return VStack(alignment: .leading, spacing: 9) {
            ForEach(rows) { row in
                HStack(spacing: 8) {
                    MidasProviderLogo(provider: row.id, size: 16)
                    Text(row.id == .localInference ? "DGX Spark" :
                        ProviderDefaults.metadata[row.id]?.displayName ?? row.id.rawValue)
                        .lineLimit(1).minimumScaleFactor(0.8).frame(maxWidth: .infinity, alignment: .leading)
                    Text(row.tokens?.formatted() ?? "—").frame(width: 117, alignment: .trailing)
                    Text(Self.estimate(row.estimate, partial: row.hasUnpricedUsage))
                        .lineLimit(1).minimumScaleFactor(0.72).frame(width: 90, alignment: .trailing)
                    Text(self.coverage(row)).foregroundStyle(.secondary).frame(width: 72, alignment: .trailing)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .font(.callout).monospacedDigit().textSelection(.enabled)
        .padding(12)
        .background(Color.primary.opacity(0.025), in: RoundedRectangle(cornerRadius: 8))
    }

    private func coverage(_ row: MidasCombinedHistory.Contribution) -> String {
        if row.hasConflict { return "Conflict" }
        if self.costs ? row.estimate == nil : row.tokens == nil { return "No data" }
        let days = self.costs ? row.pricedDays.count : row.tokenDays.count
        return days == 1 ? "1 day" : "\(days) days"
    }

    private var notes: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("Δ compares recorded \(self.costs ? "estimates" : "tokens") with the prior month. "
                + "A dash means unavailable. * Coverage varies.")
            Text("† Partial estimate. Spend changes require prices for all recorded usage in both periods.")
            Text("Month to date uses matching dates. Estimates exclude bills and provider balances.")
            if let updated = self.history.lastUpdate {
                Text("Oldest source update \(updated.formatted(date: .abbreviated, time: .shortened))")
            }
        }
        .font(.caption).foregroundStyle(.secondary)
    }

    private func value(_ total: MidasCombinedHistory.Total) -> String {
        self.costs ? Self.money(total.estimate) : total.tokens?.formatted() ?? "—"
    }

    private static func label(_ date: Date, long: Bool = false) -> String {
        var format = Date.FormatStyle().month(long ? .wide : .abbreviated).year()
        format.calendar = MidasDayKey.calendar
        format.timeZone = .gmt
        return date.formatted(format)
    }

    private static func estimate(_ amount: Double?, partial: Bool) -> String {
        self.money(amount) + (amount != nil && partial ? "†" : "")
    }

    private static func money(_ amount: Double?) -> String {
        guard let amount else { return "—" }
        return MidasCostPresentation.money(amount, currency: "USD")
    }

    private static func percent(_ change: MidasCombinedHistory.Change?) -> String {
        guard let percent = change?.percent else { return "—" }
        return (percent > 0 ? "+" : "") + percent.formatted(.number.precision(.fractionLength(1))) + "%"
    }
}
