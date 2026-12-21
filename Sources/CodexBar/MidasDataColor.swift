import CodexBarCore
import SwiftUI

extension EnvironmentValues {
    /// Opt in at the window boundary. The status panel and onboarding share many of these views.
    @Entry var midasDetailed = false
    @Entry var midasSeries: UsageProvider?
    var midasFill: Color {
        guard self.midasDetailed else { return MidasTheme.text }
        return self.midasSeries.map(MidasChartStyle.fill) ?? MidasChartStyle.fillForActivity
    }

    var midasInk: Color {
        guard self.midasDetailed else { return MidasTheme.text }
        return self.midasSeries.map(MidasChartStyle.color) ?? MidasChartStyle.activity
    }
}

extension MidasChartStyle {
    /// Small text and fine icons need deeper ink than a bar or legend dot on a white surface.
    struct Swatch {
        let ink: Color
        let fill: Color
        let base: Color

        init(_ ink: Int, _ fill: Int, _ base: Int, _ dark: Int, _ darkBase: Int) {
            self.ink = MidasTheme.adaptive(light: ink, dark: dark)
            self.fill = MidasTheme.adaptive(light: fill, dark: dark)
            self.base = MidasTheme.adaptive(light: base, dark: darkBase)
        }

        var gradient: LinearGradient {
            LinearGradient(colors: [self.fill, self.base], startPoint: .top, endPoint: .bottom)
        }
    }

    /// Assign once by provider, independent of period, rank and filter order.
    private static let palette: [UsageProvider: Swatch] = {
        let other = [
            Swatch(0x632490, 0xA74BE9, 0x8F2FDE, 0xD086FF, 0xAE5BFA),
            Swatch(0x005459, 0x009D9D, 0x008587, 0x33E4E2, 0x00BBBE),
            Swatch(0x922D06, 0xFA5516, 0xE94508, 0xFFA64F, 0xFF7B2E),
            Swatch(0x475B00, 0x829600, 0x668200, 0xD1ED4B, 0xB0D32F),
            Swatch(0x941051, 0xEA358F, 0xCE1475, 0xFF82CB, 0xF950AE),
            Swatch(0x15438E, 0x347AF7, 0x1755EA, 0x79BFFF, 0x4596FF),
            Swatch(0x005737, 0x009E66, 0x00855C, 0x46ECA2, 0x12C985),
            Swatch(0x784009, 0xCE7200, 0xB95B00, 0xFFC056, 0xFFA01A),
        ]
        var colors = Dictionary(uniqueKeysWithValues: UsageProvider.allCases.map { provider in
            let index = provider.rawValue.utf8.reduce(0) { ($0 * 31 + Int($1)) % other.count }
            return (provider, other[index])
        })
        colors[.claude] = Swatch(0xBF3504, 0xFF5320, 0xFA3D39, 0xFF905A, 0xFF6435)
        colors[.codex] = Swatch(0x006850, 0x00A17A, 0x00966B, 0x29EDBD, 0x04C89B)
        colors[.cursor] = Swatch(0x7021DC, 0x974BFF, 0x7D32FA, 0xC18CFF, 0xA363FF)
        colors[.gemini] = Swatch(0x104BCE, 0x387CFF, 0x2459FA, 0x79B5FF, 0x558AFF)
        colors[.localInference] = Swatch(0x466D00, 0x60A000, 0x419500, 0xC3F34C, 0x92D923)
        colors[.meta] = Swatch(0x00648F, 0x0097D3, 0x0084CF, 0x40DBFF, 0x08B6FA)
        colors[.elevenlabs] = Swatch(0x8F5400, 0xD27300, 0xC86600, 0xFFD448, 0xFFB629)
        colors[.suno] = Swatch(0xAE1460, 0xF2398B, 0xDB2075, 0xFF83BC, 0xFF509F)
        colors[.higgsfield] = Swatch(0x475B00, 0x829600, 0x668200, 0xD1ED4B, 0xB0D32F)
        colors[.grok] = Swatch(0x384799, 0x5866E8, 0x4750CA, 0xA8A5FF, 0x797AFF)
        return colors
    }()

    private static let general = Swatch(0x2447D8, 0x416BFF, 0x294DEB, 0x87A8FF, 0x557AFF)
    static let activity = general.ink
    static let fillForActivity = general.fill
    static let reference = MidasTheme.adaptive(light: 0x69748A, dark: 0x929FB7)

    static func swatch(_ provider: UsageProvider) -> Swatch {
        self.palette[provider] ?? self.general
    }

    static func color(_ provider: UsageProvider) -> Color {
        self.swatch(provider).ink
    }

    static func fill(_ provider: UsageProvider) -> Color {
        self.swatch(provider).fill
    }
}
