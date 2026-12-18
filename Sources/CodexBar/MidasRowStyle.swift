import SwiftUI

enum MidasInteraction: Equatable {
    case idle, hovered, pressed

    init(enabled: Bool, hovered: Bool, pressed: Bool) {
        self = !enabled ? .idle : pressed ? .pressed : hovered ? .hovered : .idle
    }

    var strength: Double {
        switch self {
        case .idle: 0
        case .hovered: 0.058
        case .pressed: 0.135
        }
    }

    func scale(compact: Bool, reduceMotion: Bool) -> CGFloat {
        guard compact, !reduceMotion, self == .pressed else { return 1 }
        return 0.95
    }
}

extension EnvironmentValues {
    @Entry var midasInteraction = MidasInteraction.idle
}

/// Keep the tracking area fixed while only the ink and compact controls animate.
struct MidasRowStyle: ButtonStyle {
    var inset: CGFloat = 0
    var radius: CGFloat = 10
    var compact = false
    var inverted = false
    var brackets = false

    func makeBody(configuration: Configuration) -> some View {
        Highlight(configuration: configuration, style: self)
    }

    private struct Highlight: View {
        let configuration: ButtonStyle.Configuration
        let style: MidasRowStyle
        @State private var hovered = false
        @Environment(\.isEnabled) private var enabled

        var body: some View {
            let interaction = MidasInteraction(
                enabled: self.enabled, hovered: self.hovered, pressed: self.configuration.isPressed)
            self.configuration.label
                .modifier(MidasFeedback(style: self.style, interaction: interaction))
                .padding(.horizontal, self.style.inset)
                .contentShape(Rectangle())
                .onHover { self.hovered = $0 }
                .onDisappear { self.hovered = false }
                .padding(.horizontal, -self.style.inset)
        }
    }
}

struct MidasFeedback: ViewModifier {
    let style: MidasRowStyle
    let interaction: MidasInteraction
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        let ink = self.style.inverted ? MidasTheme.background : MidasTheme.text
        let shape = RoundedRectangle(cornerRadius: self.style.radius, style: .continuous)
        let animation: Animation? = self.reduceMotion ? nil : .easeOut(
            duration: self.interaction == .pressed ? 0.06 : 0.14)
        content
            .environment(\.midasInteraction, self.interaction)
            .overlay {
                shape.fill(ink.opacity(self.interaction.strength))
                    .overlay(shape.strokeBorder(
                        ink.opacity(self.interaction.strength * (self.contrast == .increased ? 6 : 1.2)),
                        lineWidth: self.contrast == .increased ? 1.5 : 0.75))
                    .overlay {
                        if self.style.brackets, self.interaction != .idle {
                            MidasCorners().stroke(MidasTheme.gold, lineWidth: 1.5)
                        }
                    }
                    .padding(.horizontal, -self.style.inset)
                    .allowsHitTesting(false)
                    .animation(animation, value: self.interaction)
            }
            .animation(animation) { view in
                view.scaleEffect(self.interaction.scale(compact: self.style.compact, reduceMotion: self.reduceMotion))
            }
    }
}
