import AppKit
import SwiftUI

/// Adaptive surfaces keep provider hues and the Midas gold readable in both appearances.
enum MidasTheme {
    static let background = MidasTheme.adaptive(light: 0xF5F5F7, dark: 0x101115)
    static let surface = MidasTheme.adaptive(light: 0xFFFFFF, dark: 0x1A1B20)
    static let sidebar = MidasTheme.adaptive(light: 0xEEEEF1, dark: 0x15161A)
    static let text = MidasTheme.adaptive(light: 0x202126, dark: 0xF2F2F6)
    static let secondaryText = MidasTheme.adaptive(light: 0x60616B, dark: 0xAFB0BC)
    static let accent = MidasTheme.adaptive(light: 0x875209, dark: 0xF2C36D)
    static let warning = MidasTheme.adaptive(light: 0xB32631, dark: 0xFF7D76)

    static func adaptive(light: Int, dark: Int) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let rgb = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
            return NSColor(
                srgbRed: CGFloat(rgb >> 16) / 255,
                green: CGFloat((rgb >> 8) & 255) / 255,
                blue: CGFloat(rgb & 255) / 255,
                alpha: 1)
        })
    }
}

extension EnvironmentValues {
    @Entry var midasMeterColor = MidasTheme.accent
}

extension View {
    func midasSurface(tint: Color? = nil, radius: CGFloat = 15) -> some View {
        self.modifier(MidasSurface(tint: tint, radius: radius))
    }
}

private struct MidasSurface: ViewModifier {
    @Environment(\.colorSchemeContrast) private var contrast
    let tint: Color?
    let radius: CGFloat

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: self.radius, style: .continuous)
        content.background {
            shape.fill(MidasTheme.surface)
                .overlay {
                    if let tint {
                        shape.fill(LinearGradient(
                            colors: [tint.opacity(0.105), tint.opacity(0.015), .clear],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing))
                    }
                }
                .overlay(shape.strokeBorder(Color.primary.opacity(self.contrast == .increased ? 0.38 : 0.105)))
        }
    }
}

/// Hover is tracked only by the button under the pointer, independent of the usage store.
struct MidasRowStyle: ButtonStyle {
    var inset: CGFloat = 0
    var radius: CGFloat = 10

    func makeBody(configuration: Configuration) -> some View {
        Highlight(configuration: configuration, inset: self.inset, radius: self.radius)
    }

    private struct Highlight: View {
        let configuration: ButtonStyle.Configuration
        let inset: CGFloat
        let radius: CGFloat
        @State private var hovered = false

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: self.radius, style: .continuous)
            self.configuration.label
                .contentShape(shape)
                .overlay {
                    shape.fill(Color.primary.opacity(self.configuration.isPressed ? 0.11 : self.hovered ? 0.055 : 0))
                        .padding(.horizontal, -self.inset)
                        .allowsHitTesting(false)
                }
                .onHover { self.hovered = $0 }
        }
    }
}

struct MidasQuietButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(minWidth: 28, minHeight: 28)
            .background(
                configuration.isPressed ? Color.primary.opacity(0.1) : .clear,
                in: RoundedRectangle(cornerRadius: 8))
            .contentShape(RoundedRectangle(cornerRadius: 8))
    }
}

/// A single glass layer for navigation; data stays on an opaque, legible system surface.
struct MidasNavigationGlass<Content: View>: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    var forceOpaque = false
    @ViewBuilder let content: Content

    var body: some View {
        if #available(macOS 26, *), !self.reduceTransparency, !self.forceOpaque {
            GlassEffectContainer {
                self.content
                    .glassEffect(.regular, in: .capsule)
            }
        } else {
            self.content
                .background(MidasTheme.surface, in: Capsule())
                .overlay(Capsule().strokeBorder(Color(nsColor: .separatorColor), lineWidth: 0.5))
        }
    }
}

/// Short lists get shorter panels; long lists scroll without moving the total or actions.
enum MidasPanelLayout {
    static let width: CGFloat = 360
    static let maximumHeight: CGFloat = 540

    static func height(providerCount: Int, availableHeight: CGFloat, showsDetail: Bool = false) -> CGFloat {
        let preferred = showsDetail ? self.maximumHeight : min(
            self.maximumHeight,
            190 + CGFloat(max(0, providerCount)) * 120)
        return min(max(276, preferred), max(200, availableHeight - 48))
    }
}

struct MidasRemainingBar: View {
    let percent: Double
    /// Quota bars warn when nearly exhausted; activity bars stay accent at any level.
    var warningWhenLow = true
    @Environment(\.midasMeterColor) private var color
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let fraction = self.percent.isFinite ? min(100, max(0, self.percent)) / 100 : 0
        let ink = self.warningWhenLow && self.percent <= 10 ? MidasTheme.warning : self.color
        let empty = Color.primary.opacity(self.contrast == .increased ? 0.29 : 0.13)
        Canvas { context, size in
            let count = max(1, Int(size.width / 5))
            let step = size.width / CGFloat(count)
            var ticks = Path()
            for index in 0..<count {
                let rect = CGRect(x: CGFloat(index) * step, y: 0, width: max(0, step - 1), height: size.height)
                ticks.addRoundedRect(in: rect, cornerSize: CGSize(width: 0.9, height: 0.9))
            }
            context.fill(ticks, with: .color(empty))
            context.clip(to: Path(CGRect(x: 0, y: 0, width: size.width * fraction, height: size.height)))
            context.fill(ticks, with: .color(ink))
        }
        .frame(height: 6)
        .accessibilityHidden(true)
    }
}
