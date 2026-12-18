import CodexBarCore
import SwiftUI

enum MidasChartStyle {
    /// Preserve the monochrome status panel.
    private static let tones = [
        MidasTheme.text,
        MidasTheme.adaptive(light: 0x77777B, dark: 0x98989D),
        MidasTheme.adaptive(light: 0x48484B, dark: 0xC6C6CA),
        MidasTheme.adaptive(light: 0xA7A7AD, dark: 0x626268),
        MidasTheme.adaptive(light: 0x8C8C92, dark: 0x78787D),
    ]

    static func panelTone(_ provider: UsageProvider) -> Color {
        switch provider {
        case .codex: self.tones[0]
        case .claude: self.tones[1]
        case .cursor: self.tones[2]
        case .meta: self.tones[3]
        case .gemini: self.tones[4]
        default: self.tones[provider.rawValue.utf8.reduce(0) { $0 + Int($1) } % self.tones.count]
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
    @Environment(\.midasInk) private var ink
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
            .font(.callout).foregroundStyle(MidasTheme.secondaryText)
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
            if self.report.providers.count > 1 {
                ViewThatFits(in: .horizontal) {
                    self.legend.fixedSize()
                    ScrollView(.horizontal) { self.legend }.scrollIndicators(.automatic)
                }
            }
        }
    }

    private var legend: some View {
        HStack(spacing: 14) {
            ForEach(self.report.providers, id: \.self) { provider in
                HStack(spacing: 5) {
                    Circle().fill(Style.fill(provider)).frame(width: 9, height: 9)
                    Text(Style.name(provider)).font(.caption).foregroundStyle(MidasTheme.secondaryText)
                }
            }
        }.padding(.top, 5)
    }

    private func column(_ bar: MidasInsights.Bucket, peak: Double, period: MidasInsights.Period) -> some View {
        let selected = bar.id == self.selected && self.period != .lifetime
        let active = selected || bar.id == self.hover
        let title = period.label(bar.id)
        let amount = bar.total.value(self.costs)
        let label = Style.number(amount, costs: self.costs)
        let parts = self.report.providers.compactMap { id in
            bar.parts[id].map { Style.name(id) + "   " + Style.number($0.value(self.costs), costs: self.costs) }
        }.joined(separator: "\n")
        return Button {
            self.select(bar.id)
        } label: {
            VStack(spacing: 6) {
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    if let amount, amount > 0, peak > 0 {
                        MidasProviderStack(
                            bucket: bar,
                            providers: self.report.providers,
                            costs: self.costs,
                            peak: peak,
                            height: 130)
                    } else if amount != nil {
                        Capsule().fill(.secondary).frame(height: 2)
                    } else {
                        Text("–").foregroundStyle(.tertiary)
                    }
                }
                .frame(height: 130)
                .padding(.horizontal, 3)
                ViewThatFits(in: .horizontal) {
                    if period == .quarter { Text(title).fixedSize() }
                    Text(self.axisLabel(bar.id, period: period))
                }
                .font(.caption.weight(active ? .bold : .medium))
                .foregroundStyle(active ? self.ink : MidasTheme.secondaryText)
                .lineLimit(1).minimumScaleFactor(0.72)
                .padding(.horizontal, 4).frame(height: 19)
                .background(selected ? self.ink.opacity(0.10) : Color.clear, in: Capsule())
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .overlay(alignment: .top) {
            if self.hover == bar.id {
                MidasPixelCrown(animated: false, gold: true)
                    .offset(y: -16).allowsHitTesting(false)
            }
        }
        .buttonStyle(MidasRowStyle(radius: 6))
        .accessibilityLabel("\(title), \(label)")
        .accessibilityValue(parts)
        .accessibilityAddTraits(self.selected == bar.id ? .isSelected : [])
        .help(title + " · " + label + "\n" + parts)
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
    func midasCard() -> some View {
        self.padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .midasSurface()
    }
}

/// The miniature and full charts share a baseline, series order and proportional height.
struct MidasProviderStack: View {
    let bucket: MidasInsights.Bucket
    let providers: [UsageProvider]
    let costs: Bool
    let peak: Double
    let height: CGFloat
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiate
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        VStack(spacing: 0) {
            ForEach(self.providers.reversed(), id: \.self) { provider in
                if let value = self.bucket.parts[provider]?.value(self.costs), value > 0, self.peak > 0 {
                    let length = min(self.height, self.height * value / self.peak)
                    let swatch = MidasChartStyle.swatch(provider)
                    // Keep small initials legible and consistent stack heights in every mode.
                    let solid = self.contrast == .increased || self.differentiate
                    Rectangle()
                        .fill(solid ? AnyShapeStyle(swatch.ink) : AnyShapeStyle(swatch.gradient))
                        .overlay(alignment: .bottom) {
                            if length > 2, self.providers.count > 1 {
                                MidasTheme.surface.frame(height: self.contrast == .increased ? 1.5 : 0.75)
                            }
                        }
                        .overlay {
                            if self.differentiate, length > 15, self.height > 60 {
                                Text(String(MidasChartStyle.name(provider).prefix(2)))
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundStyle(MidasTheme.background)
                                    .lineLimit(1).minimumScaleFactor(0.7)
                            }
                        }
                        .frame(height: length)
                }
            }
        }
        .clipShape(UnevenRoundedRectangle(
            topLeadingRadius: self.height > 60 ? 5 : 2,
            topTrailingRadius: self.height > 60 ? 5 : 2))
        .accessibilityHidden(true)
    }
}
