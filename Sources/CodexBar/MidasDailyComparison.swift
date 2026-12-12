import Foundation
import SwiftUI

extension MidasInsights {
    struct DayPair: Identifiable {
        let id: Int
        let date: Date
        let amount: Double?
        let baseline: Double?
    }

    /// Compare by day number. Don't drift into the next month, bridge a gap or imply a missing day was zero.
    func dayPairs(_ period: Period, comparison: Comparison) -> [DayPair] {
        guard period == .month || period == .week else { return [] }
        let start = comparison.left.id
        let reference = comparison.right.id
        let until = period.advance(start, by: 1)
        let previousEnd = period.advance(reference, by: 1)
        let count = comparison.matchedDays ?? Int(max(
            until.timeIntervalSince(start), previousEnd.timeIntervalSince(reference)) / 86400)
        func amount(_ date: Date, end: Date) -> Double? {
            guard date < end, let total = self.groups[.day]?[date]?.total,
                  !total.incomplete(comparison.costs) else { return nil }
            return total.value(comparison.costs)
        }
        return (0..<max(0, count)).map { index in
            let day = Period.day.advance(start, by: index)
            let previous = Period.day.advance(reference, by: index)
            return DayPair(
                id: index + 1,
                date: day,
                amount: amount(day, end: until),
                baseline: amount(previous, end: previousEnd))
        }
    }
}

struct MidasDailyComparison: View {
    let pairs: [MidasInsights.DayPair]
    let costs: Bool
    let current: String
    let previous: String
    let choose: (Date) -> Void
    @State private var hover: Int?
    private typealias Style = MidasChartStyle

    var body: some View {
        let peak = self.pairs.flatMap { [$0.amount, $0.baseline] }.compactMap(\.self).max()
        let focused = self.pairs.first { $0.id == self.hover }
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 12) {
                self.legend(self.current, value: focused?.amount, color: MidasTheme.accent)
                self.legend(self.previous, value: focused?.baseline, color: .secondary)
                Spacer(minLength: 0)
                if let focused {
                    Text("Day \(focused.id)").fontWeight(.medium)
                } else {
                    Text("Peak  " + Style.number(peak, costs: self.costs, compact: true)).foregroundStyle(.secondary)
                }
            }.font(.caption).lineLimit(1).minimumScaleFactor(0.8)
            HStack(alignment: .bottom, spacing: 0) {
                ForEach(self.pairs) { pair in
                    self.column(pair, peak: peak ?? 0)
                }
            }
            .frame(height: 84, alignment: .bottom)
            .background {
                VStack { Divider(); Spacer(); Divider(); Spacer(); Divider() }
            }
            HStack(spacing: 0) {
                ForEach(self.pairs) { pair in
                    let tick = self.pairs.count <= 14 || pair.id == 1 || pair.id.isMultiple(of: 5)
                    Text(tick ? String(pair.id) : "")
                        .font(.caption2).lineLimit(1).minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity)
                }
            }.foregroundStyle(.secondary).accessibilityHidden(true)
            Text("Choose a day to inspect it. A dash means zero. Gaps mean missing or partial data.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(.vertical, 6)
    }

    private func legend(_ label: String, value: Double?, color: Color) -> some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 8, height: 8)
            Text(label)
            if self.hover != nil { Text(Style.number(value, costs: self.costs, compact: true)).bold() }
        }
    }

    private func column(_ pair: MidasInsights.DayPair, peak: Double) -> some View {
        let label = "Day \(pair.id) · \(self.current)  " + Style.number(pair.amount, costs: self.costs)
            + " · \(self.previous)  " + Style.number(pair.baseline, costs: self.costs)
        return Button {
            self.choose(pair.date)
        } label: {
            HStack(alignment: .bottom, spacing: 1) {
                self.bar(pair.amount, peak: peak, color: MidasTheme.accent)
                self.bar(pair.baseline, peak: peak, color: .secondary.opacity(0.65))
            }
            .frame(maxWidth: 36, maxHeight: .infinity, alignment: .bottom)
            .padding(.horizontal, 1)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .background(self.hover == pair.id ? Color.primary.opacity(0.08) : Color.clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(pair.amount == nil)
        .onHover { inside in
            if inside { self.hover = pair.id } else if self.hover == pair.id { self.hover = nil }
        }
        .help(label)
        .accessibilityLabel(label)
        .accessibilityHint("Show recorded usage for this day")
    }

    private func bar(_ value: Double?, peak: Double, color: Color) -> some View {
        let ratio = peak > 0 ? (value ?? 0) / peak : 0
        return RoundedRectangle(cornerRadius: 2)
            .fill(value == nil ? Color.clear : color)
            .frame(height: value == 0 ? 1 : max(3, 82 * ratio))
    }
}
