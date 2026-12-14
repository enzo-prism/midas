import CodexBarCore
import SwiftUI

struct MidasArchiveTable: View {
    @Environment(\.midasInk) private var midasInk
    @Environment(\.midasFill) private var midasFill
    let report: MidasInsights
    let select: (Date) -> Void
    @Binding var costs: Bool
    var provider: UsageProvider?
    @State private var expanded: Date?
    private typealias Style = MidasChartStyle

    var body: some View {
        let months = self.report.dates[.month] ?? []
        let peak = months.compactMap { self.report.bucket(.month, $0).total.value(self.costs) }.max() ?? 0
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(self.provider.map(Style.name) ?? "Combined usage").font(.title2.bold())
                Spacer()
                Picker("Compare", selection: self.$costs) {
                    Text("Tokens").tag(false)
                    Text("Est. USD").tag(true)
                }.labelsHidden().pickerStyle(.segmented).frame(width: 160)
            }
            HStack {
                Text("Month")
                Spacer()
                Text("Tokens").frame(width: 108, alignment: .trailing)
                Text("Est. USD").frame(width: 96, alignment: .trailing)
                Text("Change").frame(width: 77, alignment: .trailing)
            }.font(.caption).foregroundStyle(.secondary)
            LazyVStack(spacing: 0) {
                ForEach(months, id: \.self) { date in
                    let bucket = self.report.bucket(.month, date)
                    let comparison = self.report.compare(
                        .month,
                        start: date,
                        to: MidasInsights.Period.month.advance(date, by: -1),
                        costs: self.costs)
                    Divider()
                    Button {
                        self.expanded = self.expanded == date ? nil : date
                    } label: {
                        HStack {
                            Image(systemName: self.expanded == date ? "chevron.down" : "chevron.right")
                                .font(.caption2).frame(width: 10)
                            Text(MidasInsights.Period.month.label(date)).fontWeight(.medium)
                                .foregroundStyle(date == months.first ? self.midasInk : Color.primary)
                                .fixedSize(horizontal: true, vertical: false)
                            GeometryReader { geo in
                                let fraction = peak > 0 ? (bucket.total.value(self.costs) ?? 0) / peak : 0
                                Capsule().fill(self.midasFill).frame(width: geo.size.width * fraction)
                            }.frame(height: 7)
                            self.values(bucket.total)
                            Text(Style
                                .percent(comparison.change) +
                                (comparison.change != nil && comparison.limited ? "*" : ""))
                                .frame(width: 77, alignment: .trailing)
                        }.frame(height: 38).contentShape(Rectangle())
                    }.buttonStyle(MidasRowStyle(radius: 8))
                    if self.expanded == date {
                        self.details(bucket, comparison)
                    }
                }
            }
            Text(
                "Current month compares matching days. * Coverage differs or is incomplete. "
                    + "† Partial total. A dash means a value or comparison is unavailable.")
                .font(.caption).foregroundStyle(.secondary)
        }.lineLimit(2).minimumScaleFactor(0.75).monospacedDigit().midasCard()
    }

    private func values(_ total: MidasInsights.Totals) -> some View {
        Group {
            Text((total.tokens?.formatted() ?? "—") + (total.missingTokens && total.tokens != nil ? "†" : "")).frame(
                width: 108,
                alignment: .trailing)
            Text(Style.number(total.usd, costs: true) + (total.partial && total.usd != nil ? "†" : ""))
                .frame(width: 96, alignment: .trailing)
        }.lineLimit(1).minimumScaleFactor(0.66)
    }

    private func details(_ bucket: MidasInsights.Bucket, _ change: MidasInsights.Comparison) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            ForEach(self.report.providers, id: \.self) { id in
                if let part = bucket.parts[id] {
                    HStack {
                        Circle().fill(Style.fill(id)).frame(width: 8, height: 8)
                        Text(Style.name(id)).lineLimit(1)
                        Spacer()
                        self.values(part)
                        Text("\(part.days) days").frame(width: 77, alignment: .trailing)
                    }
                }
            }
            HStack {
                Text("Change  " + Style.number(change.difference, costs: self.costs))
                Spacer()
                Button("Explore month") { self.select(bucket.id) }.buttonStyle(.link)
            }
        }.font(.callout).padding(.vertical, 10)
    }
}
