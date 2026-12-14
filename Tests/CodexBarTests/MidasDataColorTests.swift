import AppKit
import CodexBarCore
import SwiftUI
import Testing
@testable import CodexBar

@MainActor
struct MidasDataColorTests {
    @Test func colorsStayDistinctAndReadableForOverviewProviders() throws {
        let providers: [UsageProvider] = [.codex, .claude, .cursor, .gemini, .elevenlabs, .meta, .localInference, .suno]
        for appearance in [NSAppearance.Name.aqua, .darkAqua] {
            let native = try #require(NSAppearance(named: appearance))
            native.performAsCurrentDrawingAppearance {
                let surface = Self.luminance(MidasTheme.surface)
                let palette = providers.map { MidasChartStyle.color($0) }
                #expect(Set(palette.map { Self.luminance($0) }).count == providers.count)
                for color in palette {
                    let mark = Self.luminance(color)
                    let contrast = (max(mark, surface) + 0.05) / (min(mark, surface) + 0.05)
                    #expect(contrast >= 4.5)
                }
            }
        }
    }

    @Test func providerFillsHaveContrastOnBothChartSurfaces() throws {
        for appearance in [NSAppearance.Name.aqua, .darkAqua] {
            let native = try #require(NSAppearance(named: appearance))
            native.performAsCurrentDrawingAppearance {
                for provider in UsageProvider.allCases {
                    let swatch = MidasChartStyle.swatch(provider)
                    for surface in [MidasTheme.surface, MidasTheme.background] {
                        let paper = Self.luminance(surface)
                        for color in [swatch.fill, swatch.base, swatch.ink] {
                            let value = Self.luminance(color)
                            let ratio = (max(value, paper) + 0.05) / (min(value, paper) + 0.05)
                            #expect(ratio >= 3, "\(provider) in \(appearance.rawValue)")
                        }
                    }
                }
            }
        }
    }

    @Test func detailTintsDoNotEscapeIntoPanel() {
        var environment = EnvironmentValues()
        environment.midasSeries = .claude
        #expect(environment.midasInk == MidasTheme.text)
        #expect(environment.midasFill == MidasTheme.text)
        environment.midasDetailed = true
        #expect(environment.midasInk == MidasChartStyle.color(.claude))
        #expect(environment.midasFill == MidasChartStyle.fill(.claude))
        environment.midasSeries = nil
        #expect(environment.midasInk == MidasChartStyle.activity)
        #expect(MidasChartStyle.color(.cursor) != MidasChartStyle.color(.grok))
    }

    @Test func hitTestingFollowsSharesClockwiseFromNoonAndIgnoresCenter() {
        let shares: [MidasTotalSpend.Share] = [
            .init(provider: .claude, name: "Claude", amount: 1, fraction: 0.25),
            .init(provider: .codex, name: "Codex", amount: 3, fraction: 0.75),
        ]
        func hit(_ x: CGFloat, _ y: CGFloat) -> UsageProvider? {
            MidasEstimateMix.provider(at: CGPoint(x: x, y: y), diameter: 100, weight: 10, shares: shares)
        }
        #expect(hit(80, 20) == .claude)
        #expect(hit(80, 80) == .codex)
        #expect(hit(20, 20) == .codex)
        #expect(hit(50, 50) == nil)
        #expect(hit(0, 0) == nil)
    }

    @Test func chartReadsReportingDaysWithoutFillingGaps() throws {
        let date = try #require(MidasDayKey("2026-09-04")?.date)
        let next = date.addingTimeInterval(172_800)
        let days: [MidasCostPresentation.Day] = [
            .init(id: "2026-09-04", date: date, tokens: 0, requests: nil, cost: nil, apiEquivalent: nil),
            .init(id: "2026-09-06", date: next, tokens: 813, requests: nil, cost: nil, apiEquivalent: nil),
        ]
        #expect(MidasDailyChart.reading(on: date.addingTimeInterval(86399), days: days)?.tokens == 0)
        #expect(MidasDailyChart.reading(on: date.addingTimeInterval(86400), days: days) == nil)
        #expect(MidasDailyChart.reading(on: next, days: days)?.tokens == 813)
        #expect(MidasDailyChart.reading(on: next, days: []) == nil)
    }

    private static func luminance(_ color: Color) -> Double {
        guard let rgb = NSColor(color).usingColorSpace(.sRGB) else { return 0 }
        func linear(_ component: CGFloat) -> Double {
            component <= 0.04045 ? component / 12.92 : pow((component + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(rgb.redComponent) + 0.7152 * linear(rgb.greenComponent) + 0.0722 *
            linear(rgb.blueComponent)
    }
}
