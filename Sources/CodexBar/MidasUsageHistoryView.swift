import Charts
import SwiftUI

struct MidasUsageHistoryView: View {
    let model: MidasCostPresentation
    let showsCosts: Bool
    let isRefreshing: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            VStack(alignment: .leading, spacing: 8) {
                Text(self.showsCosts ? self.model.money(self.model.totalCost) : self.number(self.model.totalTokens))
                    .font(.system(size: 38, weight: .medium))
                    .monospacedDigit()
                    .textSelection(.enabled)
                Text(self.showsCosts ? self.model.costLabel : "Recorded tokens")
                    .font(.callout)
                    .foregroundStyle(MidasTheme.secondaryText)
            }
            if self.showsCosts {
                Text(self.model.explanation).font(.callout).foregroundStyle(MidasTheme.secondaryText)
                if let apiValue = self.model.totalAPIEquivalent {
                    LabeledContent("Standard API-equivalent value", value: self.model.money(apiValue))
                }
                if let metered = self.model.meteredTotal {
                    VStack(alignment: .leading, spacing: 4) {
                        LabeledContent("Provider-metered consumption", value: self.model.money(metered))
                        Text("\(self.model.meteredPeriod) · full source window, independent of the period filter")
                            .font(.caption).foregroundStyle(MidasTheme.secondaryText)
                    }
                }
            }
            if self.hasChartValues {
                MidasDailyChart(model: self.model, showsCosts: self.showsCosts)
            } else {
                ContentUnavailableView(
                    "No recorded history",
                    systemImage: "chart.bar.xaxis",
                    description:
                    Text("Recorded activity will appear here when it is available for this period."))
                    .frame(minHeight: 140)
            }
            VStack(alignment: .leading, spacing: 8) {
                Text(self.model.coverage)
                if let updated = self.model.updatedAt {
                    Text("Source updated \(updated.formatted(date: .abbreviated, time: .shortened))")
                }
                if self.isRefreshing { Label("Refreshing · showing saved records", systemImage: "arrow.clockwise") }
            }
            .font(.caption)
            .foregroundStyle(MidasTheme.secondaryText)
            if !self.model.models.isEmpty { self.modelTable }
            if !self.model.days.isEmpty { self.dailyTable }
        }
    }

    private var hasChartValues: Bool {
        self.model.days.contains { self.showsCosts ? $0.cost != nil : $0.tokens != nil }
    }

    private func number(_ value: Int?) -> String {
        value?.formatted() ?? "Unavailable"
    }

    private var modelTable: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("By model").font(.system(size: 17, weight: .semibold))
            Text("Available model records · totals may not cover all daily activity")
                .font(.caption).foregroundStyle(MidasTheme.secondaryText)
            Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 12) {
                GridRow {
                    Text("Model")
                    Text(self.showsCosts ? self.model.currency : "Tokens")
                }.font(.caption).foregroundStyle(MidasTheme.secondaryText)
                ForEach(self.model.models) { item in
                    GridRow {
                        Text(item.id).frame(maxWidth: .infinity, alignment: .leading)
                        Text(self.showsCosts ? self.model.money(item.cost) : self.number(item.tokens))
                            .monospacedDigit().gridColumnAlignment(.trailing)
                    }
                }
            }
            .textSelection(.enabled)
        }
    }

    private var dailyTable: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Daily records").font(.system(size: 17, weight: .semibold))
            LazyVStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Date").frame(maxWidth: .infinity, alignment: .leading)
                    Text("Tokens").frame(width: 140, alignment: .trailing)
                    Text(self.showsCosts ? self.model.currency : "Requests").frame(width: 128, alignment: .trailing)
                }.font(.caption).foregroundStyle(MidasTheme.secondaryText)
                ForEach(self.model.days.reversed()) { day in
                    HStack {
                        Text(day.id).frame(maxWidth: .infinity, alignment: .leading)
                        Text(self.number(day.tokens)).frame(width: 140, alignment: .trailing)
                        Text(self.showsCosts ? self.model.money(day.cost) : self.number(day.requests))
                            .frame(width: 128, alignment: .trailing)
                    }
                    .monospacedDigit()
                    .lineLimit(1).minimumScaleFactor(0.7)
                }
            }
            .textSelection(.enabled)
        }
    }
}

/// Quantize pointer updates to reporting days, keeping the tables and account views outside the hover path.
struct MidasDailyChart: View {
    let model: MidasCostPresentation
    let showsCosts: Bool
    @Environment(\.midasFill) private var midasFill
    @State private var selection: Date?

    private var selectedDay: Binding<Date?> {
        Binding(get: { self.selection }, set: { value in
            let day = value.map { Self.reportingCalendar.startOfDay(for: $0) }
            if self.selection != day { self.selection = day }
        })
    }

    static func reading(on date: Date, days: [MidasCostPresentation.Day]) -> MidasCostPresentation.Day? {
        let date = Self.reportingCalendar.startOfDay(for: date)
        var low = 0
        var high = days.count
        while low < high {
            let middle = (low + high) / 2
            if days[middle].date < date { low = middle + 1 } else { high = middle }
        }
        guard low < days.count, days[low].date == date else { return nil }
        return days[low]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(self.showsCosts ? self.model.costLabel : "Daily tokens").fontWeight(.medium)
                Spacer()
                if let selection {
                    Text(selection.formatted(Self.axisDateFormat)).foregroundStyle(.secondary)
                    if let day = Self.reading(on: selection, days: self.model.days), self.chartValue(day) != nil {
                        Text(self.showsCosts ? self.model.money(day.cost) : day.tokens?.formatted() ?? "—")
                            .fontWeight(.semibold).monospacedDigit()
                    } else {
                        Text("No record").foregroundStyle(.secondary)
                    }
                }
            }
            .font(.callout)
            Chart {
                ForEach(self.model.days) { day in
                    if let value = self.chartValue(day) {
                        BarMark(x: .value("Day", day.date, unit: .day), y: .value(self.axisLabel, value))
                            .foregroundStyle(self.midasFill.gradient)
                            .cornerRadius(3)
                            .opacity(self.selection == nil || day.date == self.selection ? 1 : 0.55)
                        if value == 0 {
                            PointMark(x: .value("Day", day.date, unit: .day), y: .value(self.axisLabel, 0))
                                .symbolSize(18).foregroundStyle(self.midasFill).accessibilityHidden(true)
                        }
                    }
                }
                if let selection {
                    RuleMark(x: .value("Day", selection, unit: .day))
                        .foregroundStyle(MidasTheme.text.opacity(0.6))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                        .annotation(position: .overlay, alignment: .top) {
                            MidasPixelCrown(animated: false, gold: true)
                                .padding(2).background(MidasTheme.background, in: RoundedRectangle(cornerRadius: 4))
                                .allowsHitTesting(false)
                        }
                        .accessibilityHidden(true)
                }
            }
            .chartXSelection(value: self.selectedDay)
            .chartYAxisLabel(self.axisLabel)
            .chartXAxisLabel("Recorded date")
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: 5)) { value in
                    AxisGridLine()
                    AxisTick()
                    AxisValueLabel {
                        if let date = value.as(Date.self) {
                            Text(date.formatted(Self.axisDateFormat))
                        }
                    }
                }
            }
            .chartYAxis { AxisMarks(position: .leading) }
            .environment(\.calendar, Self.reportingCalendar)
            .environment(\.timeZone, Self.reportingCalendar.timeZone)
            .frame(height: 210)
            .accessibilityLabel(self.showsCosts ? self.model.costLabel : "Daily token usage")
            .accessibilityValue("\(self.model.days.count) recorded days. Daily values are listed below.")
        }
    }

    /// Date-only source records use neutral UTC plotting coordinates in MidasCostPresentation.
    /// Keep chart binning and labels in the same zone, including on Pacific-time Macs.
    private static let reportingCalendar = MidasDayKey.calendar

    private static var axisDateFormat: Date.FormatStyle {
        var format = Date.FormatStyle().month(.abbreviated).day()
        format.calendar = Self.reportingCalendar
        format.timeZone = Self.reportingCalendar.timeZone
        return format
    }

    private var axisLabel: String {
        self.showsCosts ? self.model.currency : "Tokens"
    }

    private func chartValue(_ day: MidasCostPresentation.Day) -> Double? {
        self.showsCosts ? day.cost : day.tokens.map(Double.init)
    }
}
