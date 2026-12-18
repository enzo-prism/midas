import SwiftUI

/// A fixed pixel silhouette: motion changes its light, never its geometry or layout.
struct MidasPixelCrown: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.midasInteraction) private var interaction
    @State private var pass = 0
    var animated = true
    var gold = false

    var body: some View {
        if self.animated, !self.reduceMotion {
            Reflection(progress: 0, gold: self.gold)
                .keyframeAnimator(initialValue: 0.0, trigger: self.pass) { _, progress in
                    Reflection(progress: progress, gold: self.gold)
                } keyframes: { _ in
                    MoveKeyframe(0)
                    LinearKeyframe(1, duration: 0.84)
                }
                .onAppear { self.pass += 1 }
                .onChange(of: self.interaction) { old, new in
                    if old == .idle, new == .hovered { self.pass += 1 }
                }
        } else {
            Reflection(progress: 0, gold: self.gold)
        }
    }

    struct SparkPixel: Hashable {
        let column: Int
        let row: Int
    }

    static let pixels = [
        "100010001",
        "110111011",
        "111111111",
        "011111110",
        "011111110",
        "000000000",
        "011111110",
    ]

    /// Pixels eligible for the end-of-sweep sparkle: the three teeth of the top row.
    /// Every candidate must stay on a lit cell of ``pixels`` (covered by tests).
    static let sparkCandidates: [SparkPixel] = [
        SparkPixel(column: 0, row: 0),
        SparkPixel(column: 4, row: 0),
        SparkPixel(column: 8, row: 0),
    ]

    /// A three-column reflection passes over the monochrome crown.
    static func sweepOpacity(column: Int, head: Int, colorScheme: ColorScheme) -> Double {
        let trail = head - column
        switch trail {
        case 0:
            return colorScheme == .dark ? 0.85 : 0.5
        case 1:
            return colorScheme == .dark ? 0.4 : 0.22
        case 2:
            return colorScheme == .dark ? 0.16 : 0.08
        default:
            return 0
        }
    }

    static func sparkOpacity(colorScheme: ColorScheme) -> Double {
        colorScheme == .dark ? 0.95 : 0.7
    }

    /// A fractional head keeps the reflected light smooth on the fixed pixel grid.
    static func reflection(column: Int, row: Int, progress: Double, scheme: ColorScheme) -> Double {
        guard progress > 0, progress < 1 else { return 0 }
        let head = progress * 16 - 2 - Double(row) * 0.31
        let left = Int(floor(head))
        let fraction = head - Double(left)
        let start = self.sweepOpacity(column: column, head: left, colorScheme: scheme)
        let end = self.sweepOpacity(column: column, head: left + 1, colorScheme: scheme)
        let sweep = start + (end - start) * fraction
        let tip = SparkPixel(column: column, row: row)
        guard let index = self.sparkCandidates.firstIndex(of: tip) else { return sweep }
        let distance = (progress - (0.59 + Double(index) * 0.13)) / 0.135
        let pulse = max(0, 1 - distance * distance)
        return max(sweep, pulse * pulse * self.sparkOpacity(colorScheme: scheme))
    }

    struct Reflection: View {
        let progress: Double
        var gold = false
        @Environment(\.colorScheme) private var scheme

        var body: some View {
            Canvas { context, _ in
                for (row, cells) in MidasPixelCrown.pixels.enumerated() {
                    for (column, cell) in cells.enumerated() where cell == "1" {
                        let square = Path(CGRect(x: column * 2, y: row * 2 + 2, width: 2, height: 2))
                        context.fill(square, with: .color(self.gold ? MidasTheme.gold : MidasTheme.accent))
                        let light = MidasPixelCrown.reflection(
                            column: column, row: row, progress: self.progress, scheme: self.scheme)
                        if light > 0 {
                            context.fill(
                                square,
                                with: .color((self.gold ? Color.white : MidasTheme.background).opacity(light * 0.67)))
                        }
                    }
                }
            }
            .frame(width: 18, height: 18)
            .accessibilityHidden(true)
        }
    }
}
