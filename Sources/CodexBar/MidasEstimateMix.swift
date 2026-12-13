import CodexBarCore
import SwiftUI

/// A small ring in the panel expands into a chart with a focusable key in Overview.
struct MidasEstimateMix: View {
    let shares: [MidasTotalSpend.Share]
    let currency: String
    var compact = false
    @State private var hovered: UsageProvider?
    @State private var pinned: UsageProvider?

    private var focused: MidasTotalSpend.Share? {
        self.shares.first { $0.provider == (self.hovered ?? self.pinned) } ?? self.shares.first
    }

    var body: some View {
        if self.compact {
            self.ring
                .help(self.shares.map(self.description).joined(separator: "\n"))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Estimated API value by provider")
                .accessibilityValue(self.shares.map(self.description).joined(separator: ", "))
        } else {
            HStack(spacing: 18) {
                self.ring.accessibilityHidden(true)
                VStack(spacing: 2) {
                    ForEach(self.shares.prefix(4)) { self.key($0) }
                    if self.shares.count > 4 {
                        let rest = self.shares.dropFirst(4)
                        Text("+\(rest.count) more · " + self.percent(rest.reduce(0) { $0 + $1.fraction }))
                            .font(.caption).foregroundStyle(.secondary)
                            .accessibilityValue(rest.map(self.description).joined(separator: ", "))
                            .help(rest.map(self.description).joined(separator: "\n"))
                    }
                }
                .frame(width: 152)
            }
        }
    }

    private var ring: some View {
        let focused = self.focused
        let diameter: CGFloat = self.compact ? 64 : 120
        let weight: CGFloat = self.compact ? 5 : 9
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
                    let tint = MidasChartStyle.color(share.provider)
                    let active = share.provider == focused?.provider
                    context.stroke(arc, with: .color(tint), lineWidth: active ? weight + 2 : weight)
                    start += degrees
                }
            }
            if let focused {
                VStack(spacing: 3) {
                    MidasProviderLogo(provider: focused.provider, size: self.compact ? 17 : 25)
                    Text(self.percent(focused.fraction))
                        .font(.system(size: self.compact ? 10 : 16, weight: .medium)).monospacedDigit()
                }
            }
        }
        .frame(width: diameter, height: diameter)
    }

    private func key(_ share: MidasTotalSpend.Share) -> some View {
        let active = share.provider == self.focused?.provider
        return Button {
            self.pinned = self.pinned == share.provider ? nil : share.provider
        } label: {
            HStack(spacing: 6) {
                Circle().fill(MidasChartStyle.color(share.provider)).frame(width: 7, height: 7)
                Text(share.name).lineLimit(1)
                Spacer(minLength: 0)
                if self.pinned == share.provider {
                    Image(systemName: "pin.fill").font(.system(size: 9)).accessibilityHidden(true)
                }
                Text(self.percent(share.fraction)).monospacedDigit().fixedSize()
            }
            .font(.system(size: 12, weight: active ? .medium : .regular))
            .foregroundStyle(active ? MidasTheme.text : MidasTheme.secondaryText)
            .padding(.horizontal, 7).frame(height: 27)
            .background(MidasTheme.text.opacity(active ? 0.055 : 0), in: RoundedRectangle(cornerRadius: 6))
            .contentShape(Rectangle())
        }
        .buttonStyle(MidasRowStyle(radius: 6))
        .onHover { inside in
            if inside { self.hovered = share.provider } else if self.hovered == share.provider { self.hovered = nil }
        }
        .accessibilityLabel(self.description(share))
        .accessibilityAddTraits(self.pinned == share.provider ? .isSelected : [])
        .help(self.description(share) + (self.pinned == share.provider ? " · Click to unpin" : " · Click to pin"))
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
