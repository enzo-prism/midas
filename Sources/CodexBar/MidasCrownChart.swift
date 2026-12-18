import CodexBarCore
import SwiftUI

/// Uses the same neutral day keys as monthly history, including its omissions.
struct MidasCrownSeries {
    let days: [MidasInsights.Bucket]
    let providers: [UsageProvider]
    let hasCosts: Bool
    let hasTokens: Bool
    let peakUSD: Double
    let peakTokens: Double

    init?(report: MidasInsights, period: MidasSpendPeriod) {
        guard let range = period.range(now: report.today, timeZone: .gmt),
              let start = MidasDayKey(range.start)?.date,
              let end = MidasDayKey(range.end)?.date else { return nil }
        let count = Int(end.timeIntervalSince(start) / 86400) + 1
        guard (1...31).contains(count) else { return nil }
        let days = (0..<count).map {
            report.bucket(.day, MidasInsights.Period.day.advance(start, by: $0))
        }
        let rows = days.flatMap(\.rows)
        let priced = days.compactMap(\.total.usd)
        let tokens = days.compactMap(\.total.tokens)
        self.hasCosts = !priced.isEmpty && rows.allSatisfy { $0.estimate == nil || $0.currency == "USD" }
        self.hasTokens = !tokens.isEmpty
        guard self.hasCosts || self.hasTokens else { return nil }
        self.days = days
        self.peakUSD = priced.max() ?? 0
        self.peakTokens = Double(tokens.max() ?? 0)
        let recorded = Set(rows.map(\.provider))
        self.providers = report.providers.filter(recorded.contains)
    }

    func value(_ day: MidasInsights.Bucket, provider: UsageProvider?, costs: Bool) -> String {
        if costs ? !self.hasCosts : !self.hasTokens { return "Unavailable" }
        let totals = provider.map { day.parts[$0] } ?? day.total
        guard let totals, let value = totals.value(costs) else { return "No record" }
        let partial = totals.incomplete(costs) || (provider == nil && day.parts.count < self.providers.count)
        return MidasChartStyle.number(value, costs: costs, compact: true)
            + (costs ? "" : " tokens") + (partial ? " · partial" : "")
    }

    func index(_ date: Date?, moving step: Int) -> Int {
        guard let date, let index = self.days.firstIndex(where: { $0.id == date }) else {
            return step < 0 ? self.days.count - 1 : 0
        }
        return min(self.days.count - 1, max(0, index + step))
    }

    func spark(_ provider: UsageProvider) -> [Double?] {
        let recent = self.days.suffix(7)
        let values = recent.map { $0.parts[provider]?.value(false) }
        let peak = values.compactMap(\.self).max() ?? 0
        return values.map { $0.map { peak > 0 ? $0 / peak : 0 } }
    }
}

struct MidasCrownChart: View {
    let series: MidasCrownSeries
    let focus: MidasCrownFocus
    var order: [UsageProvider] = []
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiate
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovered: Date?
    @State private var cursor: Date?
    @State private var stamp = 0
    @FocusState private var keyboard: Bool

    private var costs: Bool {
        self.series.hasCosts && (!self.focus.showsTokens || !self.series.hasTokens)
    }

    private var selected: Date? {
        // Accessibility can adjust the chart before macOS transfers keyboard focus.
        // A real focus exit clears the cursor in onChange.
        self.hovered ?? self.cursor ?? self.focus.pinnedDay
    }

    private var index: Int? {
        guard let selected else { return nil }
        return self.series.days.firstIndex { $0.id == selected }
    }

    private var peak: Double {
        self.costs ? self.series.peakUSD : self.series.peakTokens
    }

    private func date(_ day: Date) -> String {
        let cal = MidasDayKey.calendar
        let month = cal.component(.month, from: day)
        return "\(cal.shortMonthSymbols[month - 1]) \(cal.component(.day, from: day))"
    }

    private var readout: String {
        let name = self.focus.selected.map(MidasChartStyle.name)
        if let index {
            let day = self.series.days[index]
            let value = self.series.value(day, provider: self.focus.selected, costs: self.costs)
            return [name, self.date(day.id), value].compactMap(\.self).joined(separator: " · ")
        }
        let title = name ?? "Daily history"
        return title + " · " + (self.costs ? "Est. USD" : "Tokens")
    }

    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 5) {
                if self.focus.pinnedDay != nil {
                    Button {
                        self.focus.pinnedDay = nil
                        self.cursor = nil
                    } label: { Image(systemName: "pin.fill") }
                        .buttonStyle(.plain).foregroundStyle(MidasTheme.gold)
                        .accessibilityLabel("Unpin day")
                }
                Text(self.readout)
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(self.index == nil ? MidasTheme.secondaryText : MidasTheme.text)
                    .lineLimit(1).minimumScaleFactor(0.8)
                    .help(self.readout)
                Spacer(minLength: 1)
                if self.series.hasTokens, self.series.hasCosts {
                    Button { self.focus.showsTokens.toggle() } label: {
                        Image(systemName: self.costs ? "dollarsign.circle" : "number.circle")
                            .frame(width: 24, height: 22)
                    }
                    .buttonStyle(MidasRowStyle(radius: 5, compact: true))
                    .help(self.costs ? "Show daily tokens" : "Show daily estimated API value")
                    .accessibilityLabel(self.costs ? "Show daily tokens" : "Show daily estimated API value")
                }
            }.frame(height: 22)
            self.plot
        }
        .onChange(of: self.series.days.first?.id) { self.resetCursor() }
        .onChange(of: self.keyboard) { _, focused in
            if !focused { self.cursor = nil }
        }
        .onDisappear { self.hovered = nil }
    }

    private var plot: some View {
        GeometryReader { geometry in
            let step = geometry.size.width / CGFloat(self.series.days.count)
            let height = geometry.size.height - 40
            ZStack(alignment: .topLeading) {
                self.bars(step: step, height: height)
                if let index {
                    let day = self.series.days[index]
                    let value = day.total.value(self.costs) ?? 0
                    let fraction = self.peak > 0 ? min(1, value / self.peak) : 0
                    MidasChartCursor(stamp: self.stamp)
                        .position(x: (CGFloat(index) + 0.5) * step, y: 10 + height * (1 - fraction))
                        .animation(self.reduceMotion ? nil : .easeOut(duration: 0.105), value: index)
                }
            }
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                switch phase {
                case let .active(point):
                    if let index = self.hit(point.x, step: step) {
                        let day = self.series.days[index].id
                        if self.hovered != day { self.hovered = day }
                    }
                case .ended:
                    self.hovered = nil
                }
            }
            .onTapGesture { point in
                if let index = self.hit(point.x, step: step) {
                    self.keyboard = true
                    self.pin(self.series.days[index].id)
                }
            }
        }
        .frame(height: 120)
        .focusable()
        .focused(self.$keyboard)
        .onKeyPress(.leftArrow) { self.move(-1); return .handled }
        .onKeyPress(.rightArrow) { self.move(1); return .handled }
        .onKeyPress(keys: [.return, .space]) { _ in
            if let day = self.selected ?? self.series.days.last?.id { self.pin(day) }
            return .handled
        }
        .onKeyPress(.escape) { self.resetCursor(); self.focus.clear(); return .handled }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Daily history, \(self.costs ? "estimated US dollars" : "tokens")")
        .accessibilityValue(self.readout)
        .accessibilityHint("Use left and right arrows to inspect dates. Return pins a day. Escape clears selection.")
        .accessibilityAdjustableAction { self.move($0 == .increment ? 1 : -1) }
        .accessibilityAction {
            if let day = self.selected ?? self.series.days.last?.id { self.pin(day) }
        }
        .help("Recorded days only. Gaps mean no record. A dash means zero. Click to pin a day.")
    }

    private func hit(_ x: CGFloat, step: CGFloat) -> Int? {
        guard step > 0, x.isFinite, x >= 0 else { return nil }
        let i = Int(x / step)
        return self.series.days.indices.contains(i) ? i : nil
    }

    private func resetCursor() {
        self.hovered = nil
        self.cursor = nil
        self.focus.pinnedDay = nil
    }

    private func pin(_ day: Date) {
        self.cursor = nil
        self.focus.pinnedDay = self.focus.pinnedDay == day ? nil : day
        if self.focus.pinnedDay != nil, !self.reduceMotion { self.stamp += 1 }
    }

    private func move(_ step: Int) {
        let index = self.series.index(self.selected, moving: step)
        self.hovered = nil
        self.keyboard = true
        self.cursor = self.series.days[index].id
    }

    private func bars(step: CGFloat, height: CGFloat) -> some View {
        let focus = self.focus.selected
        let selected = self.index
        let pinned = self.focus.pinnedDay
        let costs = self.costs
        let peak = self.peak
        let order = self.order + self.series.providers.filter { !self.order.contains($0) }
        let solid = self.differentiate || self.contrast == .increased
        return Canvas { context, size in
            let width = max(1, min(32, floor(step * 0.74)))
            let baseline = height + 21
            for row in 0...3 {
                let y = baseline - height * CGFloat(row) / 3
                let rule = CGRect(x: 0, y: y, width: size.width, height: 1)
                context.fill(Path(rule), with: .color(MidasTheme.text.opacity(0.09)))
            }
            var lastLabel: CGFloat = -60
            for (index, day) in self.series.days.enumerated() {
                let x = (CGFloat(index) + 0.5) * step
                if selected == index {
                    let guide = CGRect(x: x - step / 2, y: 19, width: step, height: height + 5)
                    context.fill(Path(guide), with: .color(MidasTheme.gold.opacity(0.12)))
                }
                if day.id == pinned {
                    let mark = CGRect(x: x - 3, y: baseline + 2, width: 6, height: 2)
                    context.fill(Path(mark), with: .color(MidasTheme.gold))
                }
                var y = baseline
                if day.total.value(costs) == 0 {
                    let dash = CGRect(x: x - width / 2, y: baseline - 2, width: width, height: 2)
                    context.fill(Path(dash), with: .color(MidasTheme.secondaryText))
                }
                for provider in order {
                    guard peak > 0, let value = day.parts[provider]?.value(costs), value > 0 else { continue }
                    let length = height * min(1, value / peak)
                    let opacity = focus == nil || focus == provider ? 1.0 : 0.2
                    let color = solid ? MidasChartStyle.color(provider) : MidasChartStyle.fill(provider)
                    let ink = color.opacity(opacity)
                    var remaining = length
                    while remaining > 0 {
                        let block = min(5, remaining)
                        let rect = CGRect(x: x - width / 2, y: y - block, width: width, height: block)
                        context.fill(Path(rect), with: .color(ink))
                        y -= min(6, remaining)
                        remaining -= 6
                    }
                }
                let last = index == self.series.days.count - 1
                let point = min(size.width - 20, max(20, x))
                if last || (point - lastLabel > 54 && point < size.width - 66), point - lastLabel > 38 {
                    let label = Text(self.date(day.id)).font(.system(size: 10, design: .monospaced))
                        .foregroundColor(MidasTheme.secondaryText)
                    context.draw(label, at: CGPoint(x: point, y: baseline + 13))
                    lastLabel = point
                }
            }
        }
    }
}

struct MidasChartCursor: View {
    let stamp: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        MidasPixelCrown(animated: false, gold: true)
            .overlay {
                if !self.reduceMotion {
                    Color.clear.keyframeAnimator(initialValue: 0.0, trigger: self.stamp) { _, t in
                        Canvas { context, _ in
                            guard t > 0, t < 1 else { return }
                            context.opacity = 1 - t
                            for x in [-1.0, 1.0] {
                                for y in [-1.0, 1.0] {
                                    let rect = CGRect(
                                        x: 8 + x * (8 + t * 8),
                                        y: 8 + y * (4 + t * 6),
                                        width: 2,
                                        height: 2)
                                    context.fill(Path(rect), with: .color(MidasTheme.gold))
                                }
                            }
                        }
                    } keyframes: { _ in
                        MoveKeyframe(0)
                        LinearKeyframe(1, duration: 0.32)
                    }
                }
            }
            .allowsHitTesting(false).accessibilityHidden(true)
    }
}
