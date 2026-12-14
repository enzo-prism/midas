import AppKit
import SwiftUI

/// Keep the chrome neutral. Window charts and provider surfaces share a separate data palette.
enum MidasTheme {
    static let background = MidasTheme.adaptive(light: 0xF8F8F9, dark: 0x0D0D0E)
    static let surface = MidasTheme.adaptive(light: 0xFFFFFF, dark: 0x19191A)
    static let sidebar = MidasTheme.adaptive(light: 0xEFEFF0, dark: 0x141415)
    static let text = MidasTheme.adaptive(light: 0x111112, dark: 0xF6F6F7)
    static let secondaryText = MidasTheme.adaptive(light: 0x626266, dark: 0xB1B1B6)
    static let accent = MidasTheme.text
    static let warning = MidasTheme.adaptive(light: 0xAC302A, dark: 0xFF8980)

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

extension View {
    func midasSurface(providerTint: Bool = false) -> some View {
        self.modifier(MidasSurface(providerTint: providerTint))
    }
}

private struct MidasSurface: ViewModifier {
    @Environment(\.midasDetailed) private var midasDetailed
    @Environment(\.midasInk) private var midasInk
    @Environment(\.colorSchemeContrast) private var contrast

    let providerTint: Bool

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        content.background {
            shape.fill(MidasTheme.surface)
                .shadow(color: .black.opacity(0.035), radius: 6, y: 2)
                .overlay {
                    if self.providerTint, self.midasDetailed, self.contrast != .increased {
                        shape.fill(LinearGradient(
                            stops: [
                                .init(color: self.midasInk.opacity(0.13), location: 0),
                                .init(color: self.midasInk.opacity(0.035), location: 0.43),
                                .init(color: .clear, location: 0.88),
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing))
                    }
                }
                .overlay(shape.strokeBorder(MidasTheme.text.opacity(self.contrast == .increased ? 0.42 : 0.085)))
        }
    }
}

/// A single glass layer for navigation; data stays on an opaque, legible system surface.
struct MidasNavigationGlass<Content: View>: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    var forceOpaque = false
    @ViewBuilder let content: Content

    var body: some View {
        if #available(macOS 26, *), !self.reduceTransparency, !self.forceOpaque, self.contrast != .increased {
            GlassEffectContainer {
                self.content
                    .background(MidasTheme.text.opacity(0.045), in: Capsule())
                    .glassEffect(.regular, in: .capsule)
                    .overlay {
                        Capsule().strokeBorder(
                            LinearGradient(
                                colors: [.white.opacity(0.24), .clear, MidasTheme.text.opacity(0.07)],
                                startPoint: .top,
                                endPoint: .bottom),
                            lineWidth: 0.75)
                            .allowsHitTesting(false)
                    }
            }
        } else {
            self.content
                .background(MidasTheme.sidebar, in: Capsule())
                .overlay(Capsule().strokeBorder(Color(nsColor: .separatorColor), lineWidth: 0.5))
        }
    }
}

/// The selection slides locally. Data changes and list updates never inherit its animation.
struct MidasGlassPicker<Value: Hashable>: View {
    let label: String
    let values: [Value]
    @Binding var selection: Value
    let width: CGFloat
    var forceOpaque = false
    let title: (Value) -> String
    @Namespace private var indicator
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var focus: Value?

    var body: some View {
        MidasNavigationGlass(forceOpaque: self.forceOpaque) {
            HStack(spacing: 0) {
                ForEach(self.values, id: \.self) { value in
                    let active = self.selection == value
                    Button {
                        self.selection = value
                    } label: {
                        Text(self.title(value))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(active ? MidasTheme.background : MidasTheme.text)
                            .frame(width: self.width, height: 26)
                            .background {
                                if active {
                                    Capsule().fill(MidasTheme.text)
                                        .matchedGeometryEffect(id: "selection", in: self.indicator)
                                }
                            }
                            .contentShape(Capsule())
                    }
                    .buttonStyle(MidasRowStyle(radius: 13, inverted: active))
                    .focused(self.$focus, equals: value)
                    .accessibilityAddTraits(active ? .isSelected : [])
                    .onKeyPress(keys: [.leftArrow, .rightArrow]) { press in
                        guard let index = self.values.firstIndex(of: value) else { return .ignored }
                        let next = index + (press.key == .leftArrow ? -1 : 1)
                        guard self.values.indices.contains(next) else { return .handled }
                        self.selection = self.values[next]
                        self.focus = self.selection
                        return .handled
                    }
                }
            }
            .padding(3)
            .animation(self.reduceMotion ? nil : .snappy(duration: 0.2), value: self.selection)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(self.label)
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
    @Environment(\.midasFill) private var midasFill
    @Environment(\.midasDetailed) private var midasDetailed
    let percent: Double
    /// Quota bars warn when nearly exhausted; activity bars stay accent at any level.
    var warningWhenLow = true
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let fraction = self.percent.isFinite ? min(100, max(0, self.percent)) / 100 : 0
        let ink = self.warningWhenLow && self.percent <= 10 ? MidasTheme.warning : self.midasFill
        Capsule()
            .fill(MidasTheme.text.opacity(self.contrast == .increased ? 0.26 : 0.105))
            .overlay(alignment: .leading) {
                GeometryReader { geometry in
                    Capsule().fill(ink)
                        .frame(width: geometry.size.width * fraction)
                }
            }
            .frame(height: self.contrast == .increased ? 6 : self.midasDetailed ? 5 : 4)
            .accessibilityHidden(true)
    }
}
