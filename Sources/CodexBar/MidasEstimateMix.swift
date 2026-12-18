import CodexBarCore
import SwiftUI

/// A small ring in the panel expands into a chart with a focusable key in Overview.
struct MidasEstimateMix: View {
    let shares: [MidasTotalSpend.Share]
    let currency: String
    var compact = false
    @Environment(\.midasDetailed) private var detailed
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiate
    @Environment(\.midasCrownFocus) private var focus
    @State private var expanded = false
    @State private var hovered: UsageProvider?
    @State private var pinned: UsageProvider?

    private var selection: UsageProvider? {
        if let focus { return focus.selected }
        return self.hovered ?? self.pinned
    }

    private var focused: MidasTotalSpend.Share? {
        self.shares.first { $0.provider == self.selection } ?? self.shares.first
    }

    var body: some View {
        if self.compact {
            self.ring
                .help(self.shares.map(self.description).joined(separator: "\n"))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Estimated API value by provider")
                .accessibilityValue(self.shares.map(self.description).joined(separator: ", "))
        } else {
            HStack(spacing: 20) {
                self.ring
                    .onContinuousHover { phase in
                        if case let .active(point) = phase {
                            let provider = self.hit(point)
                            if self.hovered != provider { self.hovered = provider }
                        } else {
                            self.hovered = nil
                        }
                    }
                    .onTapGesture { point in
                        if let provider = self.hit(point) { self.toggle(provider) }
                    }
                    .accessibilityHidden(true)
                VStack(spacing: 2) {
                    ForEach(self.shares.prefix(4)) { self.key($0) }
                    if self.shares.count > 4 {
                        self.more
                    }
                }
                .frame(width: self.detailed ? 186 : 152)
            }
            .onChange(of: self.hovered) { old, new in
                if let old { self.focus?.point(.ring, old, inside: false) }
                if let new { self.focus?.point(.ring, new, inside: true) }
            }
            .onDisappear {
                if let hovered { self.focus?.point(.ring, hovered, inside: false) }
            }
        }
    }

    private var diameter: CGFloat {
        self.compact ? 64 : self.detailed ? 136 : 120
    }

    private var weight: CGFloat {
        self.compact ? 5 : self.detailed ? 13 : 9
    }

    private func hit(_ point: CGPoint) -> UsageProvider? {
        Self.provider(at: point, diameter: self.diameter, weight: self.weight, shares: self.shares)
    }

    static func provider(
        at point: CGPoint, diameter: CGFloat, weight: CGFloat, shares: [MidasTotalSpend.Share]) -> UsageProvider?
    {
        let x = point.x - diameter / 2
        let y = point.y - diameter / 2
        let distance = hypot(x, y)
        guard distance <= diameter / 2, distance >= diameter / 2 - weight - 6 else { return nil }
        let turn = atan2(x, -y) / (2 * .pi)
        let fraction = turn < 0 ? turn + 1 : turn
        var end = 0.0
        for share in shares {
            end += share.fraction
            if fraction < end { return share.provider }
        }
        return nil
    }

    private func toggle(_ provider: UsageProvider) {
        if let focus { focus.toggle(provider) } else { self.pinned = self.pinned == provider ? nil : provider }
    }

    private var more: some View {
        let rest = self.shares.dropFirst(4)
        let current = rest.first { $0.provider == self.focused?.provider }
        let label = current.map { $0.name + " · " + self.percent($0.fraction) }
            ?? "+\(rest.count) more · " + self.percent(rest.reduce(0) { $0 + $1.fraction })
        return Button { self.expanded.toggle() } label: {
            HStack(spacing: 4) {
                Text(label).lineLimit(1)
                Image(systemName: "chevron.down").font(.caption2)
            }
            .font(.caption).foregroundStyle(MidasTheme.secondaryText)
            .frame(maxWidth: .infinity, minHeight: 22)
        }
        .buttonStyle(MidasRowStyle(radius: 6))
        .accessibilityLabel("Show all providers")
        .accessibilityValue(rest.map(self.description).joined(separator: ", "))
        .popover(isPresented: self.$expanded) {
            ScrollView {
                VStack(spacing: 3) {
                    ForEach(self.shares) { self.key($0) }
                }.padding(10)
            }
            .frame(width: 230, height: min(330, CGFloat(self.shares.count) * 30 + 20))
            .onDisappear { self.hovered = nil }
        }
    }

    private func color(_ provider: UsageProvider) -> Color {
        self.detailed ? MidasChartStyle.fill(provider) : MidasChartStyle.panelTone(provider)
    }

    private var ring: some View {
        let focused = self.focused
        let diameter = self.diameter
        let weight = self.weight
        return ZStack {
            Canvas { context, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                var start = -90.0
                for share in self.shares {
                    let degrees = share.fraction * 360
                    let gap = self.shares.count > 1 ? min(self.compact ? 2.7 : 1.8, degrees * 0.1) : 0
                    var arc = Path()
                    arc.addArc(
                        center: center,
                        radius: (size.width - weight) / 2 - 2,
                        startAngle: .degrees(start + gap),
                        endAngle: .degrees(start + degrees - gap),
                        clockwise: false)
                    let tint = self.color(share.provider)
                    let active = share.provider == focused?.provider
                    let muted = !active && self.selection != nil
                    context.stroke(
                        arc,
                        with: .color(tint.opacity(muted ? 0.52 : 1)),
                        lineWidth: active ? weight + 3 : weight)
                    start += degrees
                }
            }
            if let focused {
                VStack(spacing: 3) {
                    MidasProviderLogo(provider: focused.provider, size: self.compact ? 17 : 25)
                    Text(self.percent(focused.fraction))
                        .font(.system(size: self.compact ? 10 : 18, weight: .semibold)).monospacedDigit()
                    if self.detailed, !self.compact {
                        Text(MidasOverviewMoney.format(focused.amount, currency: self.currency))
                            .font(.system(size: 11, weight: .medium)).monospacedDigit()
                            .foregroundStyle(MidasTheme.secondaryText)
                            .lineLimit(1).minimumScaleFactor(0.7).frame(width: 80)
                    }
                }
            }
        }
        .frame(width: diameter, height: diameter)
    }

    private func key(_ share: MidasTotalSpend.Share) -> some View {
        let active = share.provider == self.focused?.provider
        return Button {
            self.toggle(share.provider)
        } label: {
            HStack(spacing: 6) {
                Circle().fill(self.color(share.provider)).frame(width: 9, height: 9)
                    .overlay {
                        if active, self.differentiate {
                            Image(systemName: "checkmark").font(.system(size: 7, weight: .heavy))
                                .foregroundStyle(MidasTheme.background)
                        }
                    }
                Text(share.name).lineLimit(1)
                Spacer(minLength: 0)
                if (self.focus?.pinned ?? self.pinned) == share.provider {
                    Image(systemName: "pin.fill").font(.system(size: 9)).accessibilityHidden(true)
                }
                Text(self.percent(share.fraction)).monospacedDigit().fixedSize()
            }
            .font(.system(size: 12, weight: active ? .medium : .regular))
            .foregroundStyle(active ? MidasTheme.text : MidasTheme.secondaryText)
            .padding(.horizontal, 7).frame(height: 27)
            .background(self.color(share.provider).opacity(active ? 0.13 : 0), in: RoundedRectangle(cornerRadius: 6))
            .contentShape(Rectangle())
        }
        .buttonStyle(MidasRowStyle(radius: 6))
        .onHover { inside in
            if inside { self.hovered = share.provider } else if self.hovered == share.provider { self.hovered = nil }
        }
        .accessibilityLabel(self.description(share))
        .accessibilityAddTraits((self.focus?.pinned ?? self.pinned) == share.provider ? .isSelected : [])
        .help(self
            .description(share) +
            ((self.focus?.pinned ?? self.pinned) == share.provider ? " · Click to unpin" : " · Click to pin"))
    }

    private func percent(_ fraction: Double) -> String {
        if fraction < 0.001 { return "<0.1%" }
        return fraction.formatted(.percent.precision(.fractionLength(0...1)))
    }

    private func description(_ share: MidasTotalSpend.Share) -> String {
        let amount = MidasOverviewMoney.format(share.amount, currency: self.currency)
        return "\(share.name) · \(amount) · \(self.percent(share.fraction))"
    }
}
