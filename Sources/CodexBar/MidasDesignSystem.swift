import AppKit
import SwiftUI

/// Neutral chrome lets typography carry the hierarchy. Reserve color for attention.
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
    func midasSurface() -> some View {
        self.modifier(MidasSurface())
    }
}

private struct MidasSurface: ViewModifier {
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        content.background {
            shape.fill(MidasTheme.surface)
                .shadow(color: .black.opacity(0.035), radius: 6, y: 2)
                .overlay(shape.strokeBorder(MidasTheme.text.opacity(self.contrast == .increased ? 0.42 : 0.075)))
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
                    .buttonStyle(.plain)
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
    let percent: Double
    /// Quota bars warn when nearly exhausted; activity bars stay accent at any level.
    var warningWhenLow = true
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let fraction = self.percent.isFinite ? min(100, max(0, self.percent)) / 100 : 0
        let ink = self.warningWhenLow && self.percent <= 10 ? MidasTheme.warning : MidasTheme.text
        Capsule()
            .fill(MidasTheme.text.opacity(self.contrast == .increased ? 0.26 : 0.105))
            .overlay(alignment: .leading) {
                GeometryReader { geometry in
                    Capsule().fill(ink)
                        .frame(width: geometry.size.width * fraction)
                }
            }
            .frame(height: self.contrast == .increased ? 6 : 4)
            .accessibilityHidden(true)
    }
}
