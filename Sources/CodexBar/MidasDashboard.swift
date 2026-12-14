import CodexBarCore
import SwiftUI

struct MidasDashboard: View {
    @Environment(\.midasInk) private var midasInk
    typealias Period = MidasInsights.Period
    typealias Style = MidasChartStyle
    let report: MidasInsights
    let store: UsageStore
    let inspect: (UsageProvider) -> Void
    @State var period: Period = .month
    @State var selected: Date?
    @State var baseline: Date?
    @Binding var costs: Bool
    @State var detail: UsageProvider?
    @State private var showsShareBars = false

    private var date: Date {
        if self.period == .lifetime { return self.report.first }
        let today = self.period.start(self.report.today)
        return min(today, max(self.period.start(self.report.first), self.selected ?? today))
    }

    var body: some View {
        let current = self.report.bucket(self.period, self.date)
        let comparison = self.report.compare(
            self.period,
            start: self.date,
            to: self.baseline ?? self.period.advance(self.date, by: -1),
            costs: self.costs)
        VStack(alignment: .leading, spacing: 14) {
            self.controls
            VStack(alignment: .leading, spacing: 16) {
                self.headline(current, comparison)
                MidasTrendChart(
                    report: self.report,
                    period: self.period,
                    selected: self.date,
                    costs: self.costs)
                { value in
                    self.choose(self.period == .lifetime ? .year : self.period, date: value)
                }
                self.keyFigures(current)
            }.midasCard()
            if self.period != .lifetime {
                self.comparison(comparison)
            }
            self.breakdown(current, comparison)
            MidasRecap(report: self.report, costs: self.costs) { self.choose(.day, date: $0) }
            MidasActivityGrid(report: self.report, costs: self.costs) { self.choose(.day, date: $0) }
            Text(
                "Recorded since \(Period.day.label(self.report.first)) · "
                    + "\(self.store.midasUsesCombinedTotals ? "Combined UTC history" : "Source calendars") · "
                    + "Missing days stay blank. Estimated USD excludes billed charges.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .monospacedDigit()
        .onChange(of: self.report.providers) { self.detail = nil }
    }

    private var controls: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                self.interval
                Spacer(minLength: 0)
                self.metric
            }
            VStack(alignment: .leading, spacing: 8) {
                self.interval
                self.metric
            }
        }
    }

    private var interval: some View {
        Picker(
            "Interval",
            selection: Binding(get: { self.period }, set: { self.choose($0, date: self.report.today) }))
        {
            ForEach(Period.allCases) { p in Text(p.rawValue).tag(p) }
        }.labelsHidden().pickerStyle(.segmented)
    }

    private var metric: some View {
        Picker("Metric", selection: self.$costs) {
            Text("Tokens").tag(false)
            Text("Est. USD").tag(true)
        }.labelsHidden().pickerStyle(.segmented).frame(width: 146)
    }

    func choose(_ period: Period, date: Date) {
        self.period = period
        self.selected = period.start(date)
        self.baseline = nil
        self.detail = nil
    }

    private func headline(_ current: MidasInsights.Bucket, _ comparison: MidasInsights.Comparison) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                if self.period == .lifetime {
                    Text("Lifetime").font(.headline)
                } else {
                    self.periodPicker
                }
                Spacer()
                if self.period != .lifetime, let change = comparison.change {
                    Text(Style.percent(change) + (comparison.limited ? "*" : ""))
                        .font(.headline).foregroundStyle(self.midasInk)
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(self.midasInk.opacity(0.11), in: Capsule())
                }
            }
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(Style.number(current.total.value(self.costs), costs: self.costs))
                    .font(.system(size: 36, weight: .semibold, design: .rounded))
                    .textSelection(.enabled).lineLimit(1).minimumScaleFactor(0.65)
                Text(self.costs ? (current.total.partial ? "partial estimate" : "estimated USD") :
                    (current.total.missingTokens ? "tokens · partial" : "tokens"))
                    .foregroundStyle(.secondary)
            }
            if current.rows.isEmpty {
                Text("No records in this period. Select a bar to inspect another period.").foregroundStyle(.secondary)
            }
        }
    }

    private var periodPicker: some View {
        let previous = self.period.advance(self.date, by: -1)
        let next = self.period.advance(self.date, by: 1)
        return HStack(spacing: 4) {
            Button { self.choose(self.period, date: previous) } label: {
                Image(systemName: "chevron.left").frame(width: 20, height: 22)
            }.accessibilityLabel("Previous period").keyboardShortcut(.leftArrow, modifiers: .command)
                .disabled(previous < self.period.start(self.report.first))
            Menu(self.period.label(self.date)) {
                ForEach((self.report.dates[self.period] ?? []).prefix(120), id: \.self) { date in
                    Button(self.period.label(date)) { self.choose(self.period, date: date) }
                }
            }.menuStyle(.borderlessButton).fixedSize().font(.headline)
            Button { self.choose(self.period, date: next) } label: {
                Image(systemName: "chevron.right").frame(width: 20, height: 22)
            }.accessibilityLabel("Next period").keyboardShortcut(.rightArrow, modifiers: .command)
                .disabled(next > self.report.today)
            if self.date != self.period.start(self.report.today) {
                Button("Latest") { self.choose(self.period, date: self.report.today) }.font(.caption)
            }
        }.buttonStyle(.borderless)
    }

    private func keyFigures(_ bucket: MidasInsights.Bucket) -> some View {
        let total = bucket.total
        return HStack {
            self.stat(
                (self.costs ? "Tokens" : "Est. USD") + (total.incomplete(!self.costs) ? " · partial" : ""),
                Style.number(total.value(!self.costs), costs: !self.costs, compact: true))
            Spacer()
            self.stat("Recorded days", String(total.days))
            Spacer()
            let average = total.days > 0 ? total.value(self.costs).map { $0 / Double(total.days) } : nil
            self.stat("Per recorded day", Style.number(average, costs: self.costs, compact: true))
            if self.period == .month, self.date == Period.month.start(self.report.today),
               let amount = self.report.projection(costs: self.costs)
            {
                Spacer()
                self.stat("At this pace", Style.number(amount, costs: self.costs, compact: true))
                    .help("Month-end projection at the recorded daily average, including today so far.")
            }
        }
    }

    private func stat(_ name: String, _ number: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(name).font(.caption).foregroundStyle(.secondary)
            Text(number).font(.headline)
        }.lineLimit(1).minimumScaleFactor(0.75)
    }

    private func comparison(_ c: MidasInsights.Comparison) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                self.stat(self.period.label(c.left.id), Style.number(c.left.total.value(self.costs), costs: self.costs))
                Spacer()
                VStack(alignment: .leading, spacing: 3) {
                    Menu(self.period.label(c.right.id)) {
                        Button("Previous period") { self.baseline = nil }
                        Button("A year earlier") {
                            self.baseline = self.period.advance(
                                self.date,
                                by: self.period == .week ? -52 :
                                    self.period == .month ? -12 : self.period == .quarter ? -4 : -1)
                            if self.period == .day {
                                self.baseline = MidasDayKey.calendar.date(byAdding: .year, value: -1, to: self.date)
                            }
                        }
                        Divider()
                        ForEach(
                            (self.report.dates[self.period] ?? []).filter { $0 < self.date }.prefix(120),
                            id: \.self)
                        { date in
                            Button(self.period.label(date)) { self.baseline = date }
                        }
                    }.menuStyle(.borderlessButton).fixedSize().font(.caption)
                    Text(Style.number(c.right.total.value(self.costs), costs: self.costs)).font(.headline)
                }
                Spacer()
                self.stat("Difference", Style.number(c.difference, costs: self.costs, compact: true))
            }
            if let ordinal = c.matchedDays {
                Text("To date · through day \(ordinal) of each period")
            }
            if self.period == .month || self.period == .week, !c.left.rows.isEmpty, !c.right.rows.isEmpty {
                MidasDailyComparison(
                    pairs: self.report.dayPairs(self.period, comparison: c),
                    costs: self.costs,
                    current: self.period.label(c.left.id),
                    previous: self.period.label(c.right.id))
                { self.choose(.day, date: $0) }
            }
            if c.difference == nil {
                Text("Comparison unavailable. One period has missing records or prices.")
            } else if self.report.providers.count > 1, let (provider, delta) = c.driver {
                let amount = Style.number(abs(delta), costs: self.costs, compact: true)
                Label {
                    Text(
                        "\(Style.name(provider)) had the largest matched provider change, "
                            + "\(delta > 0 ? "up" : "down") \(amount).")
                } icon: {
                    Image(systemName: "chart.line.uptrend.xyaxis").foregroundStyle(Style.color(provider))
                }
            }
            if c.limited { Text("* Coverage is incomplete or differs between periods.").foregroundStyle(.secondary) }
        }.font(.callout).midasCard()
    }

    private func breakdown(_ current: MidasInsights.Bucket, _ comparison: MidasInsights.Comparison) -> some View {
        let ids = current.parts.keys
            .sorted { (current.parts[$0]?.value(self.costs) ?? 0) > (current.parts[$1]?.value(self.costs) ?? 0) }
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Provider").frame(maxWidth: .infinity, alignment: .leading)
                Text(self.costs ? "Est. USD" : "Tokens").frame(width: 112, alignment: .trailing)
                Text("Share").frame(width: 62, alignment: .trailing)
                if self.period != .lifetime { Text("Change").frame(width: 78, alignment: .trailing) }
            }.font(.caption).foregroundStyle(.secondary)
            ForEach(ids, id: \.self) { id in
                let part = current.parts[id]
                let value = part?.value(self.costs)
                let share = (value ?? 0) / max(0.0000001, current.total.value(self.costs) ?? 0)
                let left = comparison.left.parts[id]
                let right = comparison.right.parts[id]
                Button {
                    self.detail = self.detail == id ? nil : id
                } label: {
                    HStack {
                        RoundedRectangle(cornerRadius: 3).fill(Style.fill(id)).frame(width: 10, height: 10)
                        Text(Style.name(id)).fontWeight(.medium).lineLimit(1)
                        Image(systemName: self.detail == id ? "chevron.up" : "chevron.down").font(.caption2)
                            .foregroundStyle(.secondary)
                        Spacer(minLength: 0)
                        if self.showsShareBars, value != nil, let total = current.total.value(self.costs), total > 0 {
                            self.shareBar(id, fraction: share)
                        }
                        Text(Style
                            .number(value, costs: self.costs, compact: true) +
                            (part?.incomplete(self.costs) == true ? "†" : ""))
                            .frame(width: 112, alignment: .trailing)
                        Text(value == nil || current.total.value(self.costs) == 0 ? "—" :
                            share.formatted(.percent.precision(.fractionLength(0))))
                            .frame(width: 62, alignment: .trailing)
                        if self.period != .lifetime {
                            Text(self.delta(left, right)).frame(width: 78, alignment: .trailing)
                        }
                    }.contentShape(Rectangle())
                }.buttonStyle(MidasRowStyle(inset: 5, radius: 6))
                if self.detail == id {
                    let records = current.rows.filter { $0.provider == id }
                    MidasSourceDetail(
                        store: self.store,
                        provider: id,
                        rows: records,
                        costs: self.costs,
                        inspect: { self.inspect(id) },
                        chooseDay: { self.choose(.day, date: $0) })
                }
            }
            if current.total
                .incomplete(self.costs) { Text("† Partial total. Share uses available records.").font(.caption) }
        }
        .onGeometryChange(for: Bool.self) { $0.size.width >= 600 } action: { self.showsShareBars = $0 }
        .midasCard()
    }

    private func shareBar(_ provider: UsageProvider, fraction: Double) -> some View {
        GeometryReader { geometry in
            Capsule()
                .fill(MidasTheme.text.opacity(0.07))
                .overlay(alignment: .leading) {
                    Capsule()
                        .fill(Style.fill(provider))
                        .frame(width: geometry.size.width * min(1, max(0, fraction)))
                }
        }
        .frame(width: 126, height: 6)
        .accessibilityHidden(true)
    }

    private func delta(_ left: MidasInsights.Totals?, _ right: MidasInsights.Totals?) -> String {
        guard let left, let right, let a = left.value(self.costs), let b = right.value(self.costs), b > 0,
              !left.incomplete(self.costs), !right.incomplete(self.costs) else { return "—" }
        return Style.percent((a - b) / b)
    }
}
