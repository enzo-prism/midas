import CodexBarCore
import SwiftUI

/// A refresh can also switch accounts, repeat a cached reading, or correct an
/// estimate. Only a later observation spanning the old reset confirms a refill.
struct MidasMeterReading: Equatable {
    let id: MidasLimits.Entry.ID
    let updated: Date?
    let reset: Date?
    let percent: Double
    let stale: Bool

    init(id: MidasLimits.Entry.ID, updated: Date?, reset: Date?, percent: Double, stale: Bool) {
        self.id = id
        self.updated = updated
        self.reset = reset
        self.percent = percent
        self.stale = stale
    }

    init(_ metric: MidasQuotaMetric, item: MidasProviderPresentation, accountID: String? = nil) {
        self.init(
            id: .init(provider: item.provider, account: accountID ?? item.account, window: metric.id),
            updated: item.updatedAt,
            reset: metric.rateWindow?.resetsAt,
            percent: metric.remainingPercent,
            stale: item.isStale || item.error != nil || metric.isLastKnown || metric.statusText != nil)
    }

    init(_ entry: MidasLimits.Entry, outdated: Bool) {
        self.init(
            id: entry.id,
            updated: entry.updated,
            reset: entry.metric.resetsAt,
            percent: entry.metric.remainingPercent,
            stale: entry.lastKnown || outdated)
    }

    func confirmsRefill(from old: Self, now: Date) -> Bool {
        guard self.id == old.id, !self.stale, !old.stale,
              let before = old.updated, let after = self.updated, let reset = old.reset, let next = self.reset,
              before < reset, reset <= after, after <= now, now < next,
              now.timeIntervalSince(after) <= 900,
              (0...100).contains(old.percent), (0...100).contains(self.percent) else { return false }
        return self.percent > old.percent
    }
}

struct MidasRemainingBar: View {
    @Environment(\.midasFill) private var midasFill
    @Environment(\.midasDetailed) private var detailed
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.midasMeterFocus) private var focused
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var sweep = 0
    @State private var refill = 0
    @State private var previous = 0.0
    let percent: Double
    var warningWhenLow = true
    var pinned = false
    var reading: MidasMeterReading?

    var body: some View {
        let previousFraction = self.previous
        let highContrast = self.contrast == .increased
        let fraction = self.percent.isFinite ? min(100, max(0, self.percent)) / 100 : 0
        let stale = self.reading?.stale == true
        let low = self.warningWhenLow && self.percent <= 10
        let ink = stale ? MidasTheme.secondaryText : low ? MidasTheme
            .warning : (self.pinned ? MidasTheme.gold : self.midasFill)
        let height: CGFloat = self.detailed || self.pinned ? 7 : self.contrast == .increased ? 6 : 4
        Group {
            if self.reduceMotion || stale {
                Self.meter(fraction, ink: ink, contrast: highContrast, stale: stale)
            } else {
                Self.meter(fraction, ink: ink, contrast: highContrast, stale: false)
                    .keyframeAnimator(initialValue: 1.0, trigger: self.refill) { _, progress in
                        let steps = (progress * 25).rounded(.down) / 25
                        let value = previousFraction + (fraction - previousFraction) * steps
                        Self.meter(progress >= 1 ? fraction : value, ink: ink, contrast: highContrast, stale: false)
                    } keyframes: { _ in
                        MoveKeyframe(0)
                        CubicKeyframe(1, duration: 0.43)
                    }
                    .overlay {
                        if self.detailed, !low {
                            self.reflection(fraction)
                        }
                    }
            }
        }
        .frame(height: height)
        .mask {
            if self.detailed || self.pinned {
                Canvas { context, size in
                    let n = max(1, min(40, Int((size.width / 9).rounded())))
                    let step = size.width / CGFloat(n)
                    for index in 0..<n {
                        let rect = CGRect(
                            x: CGFloat(index) * step,
                            y: 0,
                            width: max(1, step - 1.5),
                            height: size.height)
                        context.fill(Path(rect), with: .color(.white))
                    }
                }
            } else {
                Capsule()
            }
        }
        .onChange(of: self.focused) { _, active in
            if active, !self.reduceMotion, !stale, !low { self.sweep += 1 }
        }
        .onChange(of: self.reading) { old, new in
            guard !self.reduceMotion, let old, let new,
                  new.confirmsRefill(from: old, now: Date()) else { return }
            self.previous = old.percent / 100
            self.refill += 1
        }
        .accessibilityHidden(true)
    }

    private nonisolated static func meter(_ fraction: Double, ink: Color, contrast: Bool, stale: Bool) -> some View {
        Canvas { context, size in
            let track = CGRect(origin: .zero, size: size)
            let fill = CGRect(x: 0, y: 0, width: size.width * fraction, height: size.height)
            if stale {
                context.stroke(Path(track.insetBy(dx: 0.5, dy: 0.5)), with: .color(ink), lineWidth: 1)
                context.fill(Path(fill), with: .color(ink.opacity(0.4)))
            } else {
                context.fill(Path(track), with: .color(MidasTheme.text.opacity(contrast ? 0.26 : 0.105)))
                context.fill(Path(fill), with: .color(ink))
            }
        }
    }

    private func reflection(_ fraction: Double) -> some View {
        Color.clear.keyframeAnimator(initialValue: 0.0, trigger: self.sweep) { _, t in
            Canvas { context, size in
                guard t > 0, t < 1 else { return }
                let width = size.width * fraction
                let x = (width + 60) * t - 30
                let rect = CGRect(x: 0, y: 0, width: width, height: size.height)
                context.fill(Path(rect), with: .linearGradient(
                    Gradient(colors: [.clear, .white.opacity(0.72), .clear]),
                    startPoint: CGPoint(x: x - 28, y: 0),
                    endPoint: CGPoint(x: x + 28, y: 0)))
            }
        } keyframes: { _ in
            MoveKeyframe(0)
            LinearKeyframe(1, duration: 0.42)
        }
    }
}
