import CodexBarCore
import SwiftUI

struct MidasRecap: View {
    let report: MidasInsights
    let costs: Bool
    let select: (Date) -> Void

    var body: some View {
        let period = MidasInsights.Period.week
        let week = period.advance(period.start(self.report.today), by: -1)
        let comparison = self.report.compare(period, start: week, to: period.advance(week, by: -1), costs: self.costs)
        VStack(alignment: .leading, spacing: 9) {
            Label("Weekly recap", systemImage: "calendar").font(.headline)
            if let total = comparison.left.total.value(self.costs) {
                Text(
                    "Week of \(period.label(week)) · \(MidasChartStyle.number(total, costs: self.costs)) "
                        + "\(self.costs ? "estimated" : "tokens") over \(comparison.left.total.days) recorded days.")
                if let change = comparison.change {
                    Text(
                        "\(MidasChartStyle.percent(change)) vs last week"
                            + "\(comparison.limited ? " · coverage varies" : "")")
                        .foregroundStyle(.secondary)
                }
            } else {
                Text("No usage recorded for last week.").foregroundStyle(.secondary)
            }
            if let spike = self.report.spike(costs: self.costs) {
                Button(
                    "Yesterday was \(spike.multiple.formatted(.number.precision(.fractionLength(1))))× "
                        + "the prior 14-day average across recorded days.")
                {
                    self.select(spike.date)
                }.buttonStyle(MidasRowStyle(inset: 4, radius: 5)).foregroundStyle(MidasTheme.text).underline()
            }
            if let best = self.report.bestDay[self.costs] {
                Button {
                    self.select(best.id)
                } label: {
                    Label(
                        "Highest recorded day · \(MidasInsights.Period.day.label(best.id)) · "
                            + "\(MidasChartStyle.number(best.total.value(self.costs), costs: self.costs))",
                        systemImage: "trophy")
                }.buttonStyle(MidasRowStyle(inset: 4, radius: 5)).foregroundStyle(MidasTheme.text).underline()
            }
        }.midasCard()
    }
}

struct MidasActivityGrid: View {
    @Environment(\.midasFill) private var midasFill
    let report: MidasInsights
    let costs: Bool
    let select: (Date) -> Void
    @State private var hover: Date?

    var body: some View {
        let week = MidasInsights.Period.week.start(self.report.today)
        let peak = self.report.bestDay[self.costs]?.total.value(self.costs) ?? 0
        VStack(alignment: .leading, spacing: 10) {
            MidasActivityHeader(hover: self.$hover, label: self.label)
            HStack(spacing: 4) {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(0..<7, id: \.self) { index in
                        Text(["M", "", "W", "", "F", "", "S"][index]).font(.caption2)
                            .frame(height: 16)
                    }
                }
                ForEach(0..<26, id: \.self) { column in
                    VStack(spacing: 3) {
                        ForEach(0..<7, id: \.self) { day in
                            let date = week.addingTimeInterval(Double((column - 25) * 7 + day) * 86400)
                            self.cell(date, peak: peak)
                        }
                    }
                }
            }
            HStack(spacing: 5) {
                Text("Faint squares are zero. Empty squares have no data.")
                Spacer(minLength: 0)
                Text("Less")
                ForEach(1...5, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(self.midasFill.opacity(Double(index) / 5))
                        .frame(width: 10, height: 10)
                }
                Text("More")
            }
            .font(.caption).foregroundStyle(.secondary)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(
                "Faint squares are zero. Empty squares have no data. Stronger color means more activity.")
        }.midasCard()
    }

    private func label(_ date: Date) -> String {
        let value = self.report.groups[.day]?[date]?.total.value(self.costs)
        return MidasInsights.Period.day.label(date) + " · " + MidasChartStyle.number(value, costs: self.costs)
    }

    private func cell(_ date: Date, peak: Double) -> some View {
        let value = self.report.groups[.day]?[date]?.total.value(self.costs)
        let intensity = min(1, (value ?? 0) / max(peak, 0.0001))
        return MidasActivityCell(
            date: date,
            value: value,
            intensity: intensity,
            label: self.label(date),
            hover: self.$hover,
            select: self.select)
    }
}

/// A pointer move invalidates the header and the touched cells, without formatting all 182 dates again.
private struct MidasActivityHeader: View {
    @Binding var hover: Date?
    let label: (Date) -> String

    var body: some View {
        HStack {
            Text("Activity").font(.headline)
            Spacer()
            if let hover {
                Text(self.label(hover))
            } else {
                Text("Last 26 weeks").foregroundStyle(.secondary)
            }
        }
    }
}

private struct MidasActivityCell: View {
    @Environment(\.midasFill) private var midasFill
    let date: Date
    let value: Double?
    let intensity: Double
    let label: String
    @Binding var hover: Date?
    let select: (Date) -> Void
    @State private var highlighted = false

    var body: some View {
        Button { self.select(self.date) } label: {
            RoundedRectangle(cornerRadius: 3)
                .fill(self.value == nil ? Color.clear : self.value == 0 ? MidasTheme.text.opacity(0.07) :
                    self.midasFill.opacity(0.16 + self.intensity * 0.84))
                .overlay(RoundedRectangle(cornerRadius: 3)
                    .strokeBorder(.primary.opacity(self.highlighted ? 0.85 : 0.08)))
                .frame(height: 13)
        }.buttonStyle(MidasRowStyle(radius: 3, compact: true))
            .accessibilityLabel(self.label)
            .disabled(self.value == nil)
            .onHover { inside in
                self.highlighted = inside
                if inside { self.hover = self.date } else if self.hover == self.date { self.hover = nil }
            }
    }
}

struct MidasPulse: View {
    @Environment(\.midasDetailed) private var detailed
    let report: MidasInsights
    let hideSpend: Bool
    let open: () -> Void

    var body: some View {
        let days = (0..<7).reversed().map { self.report.bucket(
            .day,
            self.report.today.addingTimeInterval(-86400 * Double($0))) }
        let peak = days.compactMap(\.total.tokens).max() ?? 0
        let month = MidasInsights.Period.month.start(self.report.today)
        let comparison = self.report.compare(
            .month,
            start: month,
            to: MidasInsights.Period.month.advance(month, by: -1),
            costs: false)
        let monthly = self.report.bucket(.month, month).total
        let change = comparison.change.map { MidasChartStyle.percent($0) + (comparison.limited ? "*" : "") }
        return Group {
            if self.detailed {
                Button(action: self.open) {
                    ViewThatFits(in: .horizontal) {
                        self.summary(days, peak: peak, monthly: monthly, change: change, wide: true)
                            .frame(minWidth: 630)
                        self.summary(days, peak: peak, monthly: monthly, change: change, wide: false)
                    }.contentShape(Rectangle())
                }
                .buttonStyle(MidasRowStyle(inset: 6))
                .help("Open history. Bars show recorded tokens by provider. * Coverage differs between months.")
            } else {
                self.compact(days, peak: peak, monthly: monthly, change: change.map { " · " + $0 })
            }
        }
    }

    private func summary(
        _ days: [MidasInsights.Bucket],
        peak: Int,
        monthly: MidasInsights.Totals,
        change: String?,
        wide: Bool) -> some View
    {
        let today = days.last?.total
        return HStack(spacing: 14) {
            self.reading(
                "Today",
                tokens: today?.tokens,
                partial: today?.missingTokens == true,
                note: self.hideSpend ? nil :
                    MidasChartStyle.number(today?.usd, costs: true, compact: true)
                    + (today?.partial == true ? " partial" : " est."))
            Divider().frame(height: 40)
            self.reading(
                "This month",
                tokens: monthly.tokens,
                partial: monthly.missingTokens,
                note: monthly.missingTokens ? nil : change.map { $0 + " vs last month" })
            if wide {
                Divider().frame(height: 40)
                let count = days.count { $0.total.tokens != nil }
                self.reading(
                    "Last 7 days",
                    tokens: MidasMonthlySpend.sum(days.map(\.total.tokens)),
                    partial: days.contains { $0.total.missingTokens },
                    note: "\(count) of 7 days recorded")
            }
            self.week(days, peak: peak)
            Image(systemName: "chevron.right").foregroundStyle(.secondary).font(.caption)
        }
    }

    private func reading(_ title: String, tokens: Int?, partial: Bool, note: String?) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption.weight(.medium)).foregroundStyle(MidasTheme.secondaryText)
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(MidasChartStyle.number(tokens.map(Double.init), costs: false, compact: true))
                    .font(.system(size: 19, weight: .semibold)).monospacedDigit()
                Text(partial ? "tokens · partial" : "tokens")
                    .font(.caption).foregroundStyle(MidasTheme.secondaryText)
            }
            if let note {
                Text(note).font(.caption.weight(.medium)).monospacedDigit()
                    .foregroundStyle(MidasTheme.secondaryText)
            }
        }
        .frame(minWidth: 98, maxWidth: .infinity, alignment: .leading)
        .lineLimit(1).minimumScaleFactor(0.76)
    }

    private func week(_ days: [MidasInsights.Bucket], peak: Int) -> some View {
        HStack(alignment: .bottom, spacing: 7) {
            ForEach(days) { day in
                VStack(spacing: 4) {
                    Group {
                        if let tokens = day.total.tokens {
                            if tokens > 0 {
                                MidasProviderStack(
                                    bucket: day,
                                    providers: self.report.providers,
                                    costs: false,
                                    peak: Double(peak),
                                    height: 42)
                            } else {
                                Capsule().fill(.secondary).frame(height: 2)
                            }
                        } else {
                            Text("–").foregroundStyle(.tertiary)
                        }
                    }
                    .frame(height: 42, alignment: .bottom)
                    let calendar = MidasDayKey.calendar
                    Text(calendar.veryShortStandaloneWeekdaySymbols[calendar.component(.weekday, from: day.id) - 1])
                        .font(.system(size: 10, weight: day.id == self.report.today ? .bold : .regular))
                        .foregroundStyle(day.id == self.report.today ? MidasTheme.text : MidasTheme.secondaryText)
                }
                .frame(width: 14)
                .accessibilityHidden(true)
                .help(MidasInsights.Period.day.label(day.id) + " · " +
                    MidasChartStyle.number(day.total.value(false), costs: false) + " tokens")
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Seven days of recorded tokens")
        .accessibilityValue(days.map { MidasInsights.Period.day.label($0.id) + " " +
                MidasChartStyle.number($0.total.value(false), costs: false)
        }.joined(separator: ", "))
    }

    private func compact(
        _ days: [MidasInsights.Bucket], peak: Int, monthly: MidasInsights.Totals, change: String?) -> some View
    {
        Button(action: self.open) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    let today = days.last?.total
                    let spend = self.hideSpend ? "" : " · " + MidasChartStyle.number(
                        today?.usd,
                        costs: true,
                        compact: true) + (today?.partial == true ? " partial" : " est.")
                    Text("Today · " + MidasChartStyle.number(
                        today?.tokens.map(Double.init),
                        costs: false,
                        compact: true) + (today?.missingTokens == true ? " tokens · partial" : " tokens") + spend)
                        .font(.callout.weight(.medium))
                    Text("Month · " + MidasChartStyle.number(
                        monthly.value(false), costs: false, compact: true)
                        + " tokens" + (monthly.missingTokens ? " · partial" : change ?? ""))
                        .font(.caption).foregroundStyle(.secondary)
                }.lineLimit(1).minimumScaleFactor(0.75)
                Spacer()
                HStack(alignment: .bottom, spacing: 3) {
                    ForEach(days) { day in
                        RoundedRectangle(cornerRadius: 2)
                            .fill(day.total.tokens == nil ? Color.clear : MidasTheme.accent)
                            .frame(width: 6, height: max(2, 25 * Double(day.total.tokens ?? 0) / Double(max(1, peak))))
                    }
                }.frame(height: 25, alignment: .bottom)
                Image(systemName: "chevron.right").foregroundStyle(.secondary).font(.caption2)
            }.contentShape(Rectangle())
        }.buttonStyle(MidasRowStyle(inset: 5))
            .help("Last seven days of recorded tokens. * Monthly coverage differs or is incomplete.")
    }
}
