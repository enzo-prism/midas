import CodexBarCore
import SwiftUI

extension EnvironmentValues {
    /// Opt in at the window boundary. The status panel and onboarding share many of these views.
    @Entry var midasDetailed = false
    @Entry var midasSeries: UsageProvider?
    var midasInk: Color {
        guard self.midasDetailed else { return MidasTheme.text }
        return self.midasSeries.map(MidasChartStyle.color) ?? MidasChartStyle.activity
    }
}

extension MidasChartStyle {
    /// Keep provider identity independent of rank, filters and the current account.
    private static let palette: [UsageProvider: Color] = {
        let other = [
            MidasTheme.adaptive(light: 0x8952BD, dark: 0xD09DFA),
            MidasTheme.adaptive(light: 0x007575, dark: 0x40D6D5),
            MidasTheme.adaptive(light: 0xAB4C24, dark: 0xFFA169),
            MidasTheme.adaptive(light: 0x596623, dark: 0xBDD470),
            MidasTheme.adaptive(light: 0xAB3B77, dark: 0xF992C2),
            MidasTheme.adaptive(light: 0x3463A5, dark: 0x91BFFF),
            MidasTheme.adaptive(light: 0x176E52, dark: 0x58CD9C),
            MidasTheme.adaptive(light: 0x995926, dark: 0xF6C18E),
        ]
        var colors = Dictionary(uniqueKeysWithValues: UsageProvider.allCases.map { provider in
            let index = provider.rawValue.utf8.reduce(0) { ($0 * 31 + Int($1)) % other.count }
            return (provider, other[index])
        })
        colors[.codex] = MidasTheme.adaptive(light: 0x00785E, dark: 0x46DEB4)
        colors[.claude] = MidasTheme.adaptive(light: 0xB44C1D, dark: 0xFF9563)
        colors[.cursor] = MidasTheme.adaptive(light: 0x8042CA, dark: 0xC19AFF)
        colors[.gemini] = MidasTheme.adaptive(light: 0x345ACB, dark: 0x799FFF)
        colors[.elevenlabs] = MidasTheme.adaptive(light: 0x906100, dark: 0xF6CB58)
        colors[.meta] = MidasTheme.adaptive(light: 0x007297, dark: 0x54CEFF)
        colors[.localInference] = MidasTheme.adaptive(light: 0x537414, dark: 0xAFE261)
        colors[.suno] = MidasTheme.adaptive(light: 0xAD386B, dark: 0xFF8CB5)
        colors[.grok] = MidasTheme.adaptive(light: 0x4B627C, dark: 0xAEBCD3)
        return colors
    }()

    static let activity = MidasTheme.adaptive(light: 0x315ECB, dark: 0x83AEFF)
    static let reference = MidasTheme.adaptive(light: 0x69748A, dark: 0x929FB7)

    static func color(_ provider: UsageProvider) -> Color {
        self.palette[provider] ?? self.activity
    }
}
