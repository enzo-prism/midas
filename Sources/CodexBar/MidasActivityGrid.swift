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
            Text("Higher contrast means more activity. Faint squares are zero. Empty squares have no data.")
                .font(.caption).foregroundStyle(.secondary)
        }.midasCard()
    }

    private func label(_ date: Date) -> String {
        let value = self.report.groups[.day]?[date]?.total.value(self.costs)
        return MidasInsights.Period.day.label(date) + " · " + MidasChartStyle.number(value, costs: self.costs)
    }

    private func cell(_ date: Date, peak: Double) -> some View {
        let value = self.report.groups[.day]?[date]?.total.value(self.costs)
        let intensity = min(1, sqrt((value ?? 0) / max(peak, 0.0001)))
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
                    MidasTheme.text.opacity(0.24 + self.intensity * 0.76))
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
        let change = comparison.change.map { " · " + MidasChartStyle.percent($0) + (comparison.limited ? "*" : "") }
        return Button(action: self.open) {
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
