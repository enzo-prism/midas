import CodexBarCore
import SwiftUI

/// One instance per usage window. Only the chart, its keys and the highlighted
/// views observe pointer movement. Nothing here owns or refreshes a provider.
@MainActor
@Observable
final class MidasCrownFocus {
    enum Source: Hashable { case card, sidebar, legend, ring, reset }
    struct Target: Equatable {
        let source: Source
        let provider: UsageProvider
    }

    private(set) var hover: Target?
    private(set) var pinned: UsageProvider?
    var pinnedDay: Date?
    var showsRing = false
    var showsTokens = false
    var selected: UsageProvider? {
        self.hover?.provider ?? self.pinned
    }

    func point(_ source: Source, _ provider: UsageProvider, inside: Bool) {
        let target = Target(source: source, provider: provider)
        if inside {
            if self.hover != target { self.hover = target }
        } else if self.hover == target {
            self.hover = nil
        }
    }

    func toggle(_ provider: UsageProvider) {
        self.pinned = self.pinned == provider ? nil : provider
    }

    func clear() {
        self.hover = nil
        self.pinned = nil
        self.pinnedDay = nil
    }

    func leave() {
        self.hover = nil
    }
}

extension EnvironmentValues {
    @Entry var midasCrownFocus: MidasCrownFocus?
    @Entry var midasMeterFocus = false
}

extension View {
    func midasHighlight(_ provider: UsageProvider, source: MidasCrownFocus.Source) -> some View {
        self.modifier(MidasLinkedHighlight(provider: provider, source: source))
    }
}

private struct MidasLinkedHighlight: ViewModifier {
    let provider: UsageProvider
    let source: MidasCrownFocus.Source
    @Environment(\.midasCrownFocus) private var focus
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast
    @FocusState private var keyboard: Bool

    func body(content: Content) -> some View {
        let active = self.focus?.selected == self.provider
        let color = MidasChartStyle.color(self.provider)
        content
            .environment(\.midasMeterFocus, active)
            .background {
                if self.source != .card {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(color.opacity(active ? 0.11 : 0))
                        .allowsHitTesting(false)
                }
            }
            .overlay {
                MidasCorners()
                    .stroke(color, lineWidth: self.contrast == .increased ? 3 : 2)
                    .padding(self.reduceMotion || active ? 1 : -3)
                    .opacity(active ? 1 : 0)
                    .animation(self.reduceMotion ? nil : .easeOut(duration: 0.12), value: active)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .onHover { self.focus?.point(self.source, self.provider, inside: $0) }
            .focused(self.$keyboard)
            .onChange(of: self.keyboard) { _, focused in
                self.focus?.point(self.source, self.provider, inside: focused)
            }
            .onDisappear { self.focus?.point(self.source, self.provider, inside: false) }
    }
}

struct MidasCorners: Shape {
    func path(in rect: CGRect) -> Path {
        let edge = min(8, rect.height / 4)
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + edge))
        path.addLine(to: rect.origin)
        path.addLine(to: CGPoint(x: rect.minX + edge, y: rect.minY))
        path.move(to: CGPoint(x: rect.maxX - edge, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - edge))
        return path
    }
}

/// A silent, static silhouette until the user points to the crown.
struct MidasCastle: View {
    let pass: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private static let rows = [
        "     +                      .        +   ",
        "                ·    ┝╸                  ",
        "  .                 ╱│╲          ·      ",
        "              ┝╸   ╱▓▓▓╲    ┝╸          ",
        "        +    ╱│╲   ▐░█░▌   ╱│╲      .   ",
        "            ╱▓▓▓╲ ▟█▒▒▒█▙ ╱▓▓▓╲         ",
        "    ▗▙      ▐▒█▒▌ ▐░█░█░▌ ▐▒█▒▌    ▗▟▙  ",
        "  ▗▟▓▓▙▖  ▗▄▟███▙▄▟█████▙▄▟███▙▄▖ ▗▟█▓▓▙ ",
        "▗▟▓▒░▓█▟██▓▓██▒▒█▓█░█░█░█▓█▒▒███▙███▓░▒▓▙",
        "▓▒░░░▒▓█▓░▒█▓▓▓▒▒▓█▀   ▀█▓▒▒▓▓▓███▓▒░░░▒▓",
        "░░░▒▒▓▓▒▒▓███▓▓▓▓▓█     █▓▓▓██████▓▒░░░░░",
        "░▒░░░▒▓▒▒░░▒▒▓█▓████▓▒▓████▓▓▒░░▒▒░░▒▒░░░",
        "   ░░░▒▒░░░   ░▒▒▓▓█████▓▒░░   ░░░▒▒▒░░  ",
        "        ░░   ░  ░▒░░▒▓▒▒░░   ░░    ░     ",
    ]

    var body: some View {
        Canvas { context, size in
            let step = min(size.width / 42, 5)
            for (row, line) in Self.rows.enumerated() {
                context.opacity = row < 10 ? 0.65 : 0.15 * Double(14 - row)
                let text = Text(line).font(.system(size: step * 1.62, design: .monospaced))
                    .foregroundColor(MidasTheme.gold)
                context.draw(text, at: CGPoint(x: size.width / 2, y: 10 + CGFloat(row) * 7))
            }
        }
        .frame(height: 110)
        .overlay {
            if !self.reduceMotion {
                Color.clear.keyframeAnimator(initialValue: 0.0, trigger: self.pass) { _, t in
                    Canvas { context, size in
                        guard t > 0, t < 1 else { return }
                        for pixel in 0..<10 {
                            let x = size.width * (0.06 + t * 0.82) - Double(pixel) * 3
                            let y = 42 - t * 40 + Double(pixel)
                            context.opacity = sin(t * .pi) * (1 - Double(pixel) / 10)
                            let point = CGRect(x: x.rounded(), y: y.rounded(), width: 2, height: 2)
                            context.fill(Path(point), with: .color(MidasTheme.gold))
                            if pixel == 0 {
                                context.fill(Path(point.insetBy(dx: -2, dy: 0)), with: .color(MidasTheme.gold))
                                context.fill(Path(point.insetBy(dx: 0, dy: -2)), with: .color(MidasTheme.gold))
                            }
                        }
                    }
                } keyframes: { _ in
                    MoveKeyframe(0)
                    LinearKeyframe(1, duration: 0.82)
                }
            }
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct MidasRowChevron: View {
    @Environment(\.midasInteraction) private var interaction
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Image(systemName: "chevron.right")
            .font(.system(size: 9, weight: .semibold))
            .foregroundStyle(self.interaction == .idle ? MidasTheme.secondaryText : MidasTheme.text)
            .offset(x: !self.reduceMotion && self.interaction == .hovered ? 2 : 0)
            .animation(self.reduceMotion ? nil : .easeOut(duration: 0.12), value: self.interaction)
            .accessibilityHidden(true)
    }
}
