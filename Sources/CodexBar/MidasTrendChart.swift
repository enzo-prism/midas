import CodexBarCore
import SwiftUI

enum MidasChartStyle {
    private static let codex = MidasTheme.adaptive(light: 0x2265BF, dark: 0x75AFFF)
    private static let claude = MidasTheme.adaptive(light: 0xC05026, dark: 0xF3926C)
    private static let cursor = MidasTheme.adaptive(light: 0x087D6A, dark: 0x5BD1B1)
    private static let gemini = MidasTheme.adaptive(light: 0x7456CC, dark: 0xB19CFF)
    private static let meta = MidasTheme.adaptive(light: 0x147EA6, dark: 0x68CDF5)
    static func color(_ provider: UsageProvider) -> Color {
        switch provider {
        case .codex: self.codex
        case .claude: self.claude
        case .gemini: self.gemini
        case .cursor: self.cursor
        case .meta: self.meta
        case .localInference: MidasDGXSparkStyle.green
        default: [.mint, .cyan, .brown, .yellow, .green][provider.rawValue.utf8.reduce(0) { $0 + Int($1) } % 5]
        }
    }

    static func name(_ provider: UsageProvider) -> String {
        provider == .localInference ? "DGX Spark" : ProviderDefaults.metadata[provider]?.displayName ?? provider
            .rawValue
    }

    static func number(_ value: Double?, costs: Bool, compact: Bool = false) -> String {
        guard let value, value.isFinite else { return "—" }
        if compact, abs(value) >= 1000 {
            return (costs ? "$" : "") + value
                .formatted(.number.notation(.compactName).precision(.significantDigits(1...3)))
        }
        if costs {
            if value > 0, value < 0.01 { return "<$0.01" }
            return value.formatted(.currency(code: "USD"))
        }
        return value.formatted(.number.precision(.fractionLength(0)))
    }

    static func percent(_ change: Double?) -> String {
        guard let change else { return "—" }
        return change
            .formatted(.percent.precision(.fractionLength(0...1)).sign(strategy: .always(includingZero: false)))
    }
}

struct MidasTrendChart: View {
    let report: MidasInsights
    let period: MidasInsights.Period
    let selected: Date
    let costs: Bool
    let select: (Date) -> Void
    @State private var hover: Date?
    @Environment(\.accessibilityReduceMotion) private var reducedMotion
    private typealias Style = MidasChartStyle

    var body: some View {
        let period = self.period == .lifetime ? MidasInsights.Period.year : self.period
        let dates = self.report.dates[period] ?? []
        let index = dates.firstIndex(of: self.selected) ?? 0
        let offset = min(max(0, dates.count - 12), max(0, index - 9))
        let bars = dates.dropFirst(offset).prefix(12).reversed().map { self.report.bucket(period, $0) }
        let peak = bars.compactMap { $0.total.value(self.costs) }.max() ?? 0
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(self.period == .lifetime ? "By year" :
                    self.report.providers.count == 1 ? Style.name(self.report.providers[0]) : "Provider mix")
                    .font(.headline)
                Spacer()
                if let hover {
                    let bar = self.report.bucket(period, hover)
                    Text(period.label(hover) + "   " + Style.number(bar.total.value(self.costs), costs: self.costs))
                        .monospacedDigit()
                } else {
                    Text("Peak  " + Style.number(peak, costs: self.costs, compact: true))
                }
            }
            .font(.callout).foregroundStyle(.secondary)
            HStack(alignment: .bottom, spacing: 3) {
                ForEach(bars) { bar in
                    self.column(bar, peak: peak, period: period)
                        .frame(maxWidth: bars.count < 6 ? 68 : .infinity)
                }
            }
            .frame(height: 155)
            .frame(maxWidth: .infinity)
            .background(alignment: .top) {
                VStack(spacing: 0) {
                    Divider()
                    Spacer()
                    Divider()
                    Spacer()
                    Divider()
                }.frame(height: 130)
            }
            .animation(self.reducedMotion ? nil : .easeOut(duration: 0.16), value: self.costs)
        }
    }

    private func column(_ bar: MidasInsights.Bucket, peak: Double, period: MidasInsights.Period) -> some View {
        let active = bar.id == self.selected || bar.id == self.hover || self.period == .lifetime
        let title = period.label(bar.id)
        let amount = bar.total.value(self.costs)
        let label = Style.number(amount, costs: self.costs)
        return Button {
            self.select(bar.id)
        } label: {
            VStack(spacing: 6) {
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    if let amount, amount > 0, peak > 0 {
                        VStack(spacing: 0) {
                            ForEach(self.report.providers.reversed(), id: \.self) { provider in
                                let value = bar.parts[provider]?.value(self.costs) ?? 0
                                if value > 0 {
                                    Rectangle().fill(Style.color(provider))
                                        .frame(height: min(130, 130 * (value / peak)))
                                }
                            }
                        }
                        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 5, topTrailingRadius: 5))
                        .opacity(active ? 1 : 0.72)
                    } else if amount != nil {
                        Capsule().fill(.secondary).frame(height: 2)
                    } else {
                        Text("–").foregroundStyle(.tertiary)
                    }
                }
                .frame(height: 130)
                .padding(.horizontal, 3)
                Text(self.axisLabel(bar.id, period: period))
                    .font(.caption.weight(active ? .bold : .regular))
                    .foregroundStyle(active ? Color.primary : .secondary)
                    .lineLimit(1).minimumScaleFactor(0.72)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title), \(label)")
        .help(title + " · " + label + "\n" + self.report.providers.compactMap { id in
            bar.parts[id].map { Style.name(id) + "   " + Style.number($0.value(self.costs), costs: self.costs) }
        }.joined(separator: "\n"))
        .onHover { inside in
            if inside { self.hover = bar.id } else if self.hover == bar.id { self.hover = nil }
        }
    }

    private func axisLabel(_ date: Date, period: MidasInsights.Period) -> String {
        let cal = MidasDayKey.calendar
        let month = cal.component(.month, from: date)
        switch period {
        case .month: return cal.shortMonthSymbols[month - 1]
        case .day, .week: return "\(month)/\(cal.component(.day, from: date))"
        case .quarter: return "Q\((month - 1) / 3 + 1)"
        default: return period.label(date)
        }
    }
}

extension View {
    func midasCard(tint: Color? = nil) -> some View {
        self.padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .midasSurface(tint: tint)
    }
}
