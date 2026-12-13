import CodexBarCore
import SwiftUI

/// A small strip in the popover. The full window offers the same data with a focusable key.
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
            self.strip
        } else {
            HStack(spacing: 18) {
                self.ring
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
                .frame(width: 146)
            }
        }
    }

    private var strip: some View {
        Canvas { context, size in
            var x: CGFloat = 0
            for share in self.shares {
                let width = size.width * share.fraction
                let rect = CGRect(x: x, y: 0, width: max(0, width - min(2, width * 0.1)), height: size.height)
                context.fill(
                    Path(roundedRect: rect, cornerRadius: 2),
                    with: .color(MidasChartStyle.color(share.provider)))
                x += width
            }
        }
        .frame(height: 5)
        .help(self.shares.map(self.description).joined(separator: "\n"))
        .accessibilityLabel("Estimated API value by provider")
        .accessibilityValue(self.shares.map(self.description).joined(separator: ", "))
    }

    private var ring: some View {
        let focused = self.focused
        return ZStack {
            Canvas { context, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                var start = -90.0
                for share in self.shares {
                    let degrees = share.fraction * 360
                    let gap = self.shares.count > 1 ? min(1.5, degrees * 0.06) : 0
                    var arc = Path()
                    arc.addArc(
                        center: center,
                        radius: size.width / 2 - 7,
                        startAngle: .degrees(start + gap),
                        endAngle: .degrees(start + degrees - gap),
                        clockwise: false)
                    let tint = MidasChartStyle.color(share.provider)
                    let active = share.provider == focused?.provider
                    context.stroke(arc, with: .color(tint.opacity(active ? 1 : 0.74)), lineWidth: active ? 11 : 8)
                    start += degrees
                }
            }
            if let focused {
                VStack(spacing: 3) {
                    MidasProviderLogo(provider: focused.provider, size: 20)
                    Text(self.percent(focused.fraction))
                        .font(.system(size: 15, weight: .semibold)).monospacedDigit()
                }
            }
        }
        .frame(width: 100, height: 100)
        .accessibilityHidden(true)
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
                Text(self.percent(share.fraction)).monospacedDigit().fixedSize()
            }
            .font(.system(size: 12, weight: active ? .medium : .regular))
            .foregroundStyle(active ? MidasTheme.text : MidasTheme.secondaryText)
            .padding(.horizontal, 7).frame(height: 24)
            .background(Color.primary.opacity(active ? 0.065 : 0), in: RoundedRectangle(cornerRadius: 6))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { inside in
            if inside { self.hovered = share.provider } else if self.hovered == share.provider { self.hovered = nil }
        }
        .accessibilityLabel(self.description(share))
        .accessibilityAddTraits(self.pinned == share.provider ? .isSelected : [])
        .help(self.description(share))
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
