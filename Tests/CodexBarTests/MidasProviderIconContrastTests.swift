import AppKit
import CodexBarCore
import SwiftUI
import Testing
@testable import CodexBar

/// Render the SwiftUI result, since an opaque white resource is valid even when invisible on the panel.
@MainActor
struct MidasProviderIconContrastTests {
    private static let columns = 5
    private static let width = 184
    private static let height = 48

    private struct Samples: View {
        let providers: [UsageProvider]

        var body: some View {
            VStack(spacing: 0) {
                ForEach(0..<MidasProviderIconContrastTests.rowCount, id: \.self) { row in
                    HStack(spacing: 0) {
                        let start = row * columns
                        ForEach(self.providers.dropFirst(start).prefix(columns), id: \.self) { provider in
                            HStack(spacing: 0) {
                                MidasProviderTile(provider: provider, size: 24).frame(width: 36)
                                MidasProviderLogo(provider: provider, size: 17).frame(width: 28)
                                MidasProviderTile(provider: provider, size: 32)
                                    .environment(\.midasDetailed, true).frame(width: 44)
                                Text(MidasChartStyle.name(provider)).font(.system(size: 10))
                                    .lineLimit(1).minimumScaleFactor(0.75)
                                    .frame(width: 76, alignment: .leading)
                            }
                            .frame(width: CGFloat(width), height: CGFloat(height))
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .foregroundStyle(MidasTheme.text)
            .background(MidasTheme.background)
        }
    }

    private static var rowCount: Int {
        (UsageProvider.allCases.count + self.columns - 1) / self.columns
    }

    @Test func iconsMaintainContrastWhenTheWindowChangesAppearance() throws {
        _ = NSApplication.shared
        let providers = UsageProvider.allCases
        let rect = NSRect(x: 0, y: 0, width: Self.width * Self.columns, height: Self.height * Self.rowCount)
        let window = NSWindow(contentRect: rect, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        let hosting = NSHostingView(rootView: Samples(providers: providers))
        window.contentView = hosting
        hosting.frame = rect
        for (index, name) in [
            NSAppearance.Name.darkAqua,
            .aqua,
            .darkAqua,
            .accessibilityHighContrastAqua,
            .accessibilityHighContrastDarkAqua,
        ].enumerated() {
            window.appearance = NSAppearance(named: name)
            hosting.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.10))
            hosting.layoutSubtreeIfNeeded()
            for scale in [1, 2] {
                let image = try #require(NSBitmapImageRep(
                    bitmapDataPlanes: nil,
                    pixelsWide: Int(rect.width) * scale,
                    pixelsHigh: Int(rect.height) * scale,
                    bitsPerSample: 8,
                    samplesPerPixel: 4,
                    hasAlpha: true,
                    isPlanar: false,
                    colorSpaceName: .deviceRGB,
                    bytesPerRow: 0,
                    bitsPerPixel: 0))
                image.size = rect.size
                hosting.cacheDisplay(in: rect, to: image)
                if scale == 2, let output = ProcessInfo.processInfo.environment["MIDAS_PREVIEW_OUTPUT"] {
                    let png = try #require(image.representation(using: .png, properties: [:]))
                    try png
                        .write(to: URL(fileURLWithPath: output)
                            .appendingPathComponent("providers-\(index).png"))
                }

                let background = Self.luminance(image, 1, 1)
                let dark = name == .darkAqua || name == .accessibilityHighContrastDarkAqua
                #expect(dark ? background < 0.1 : background > 0.8)
                for (position, provider) in providers.enumerated() {
                    let origin = (position % Self.columns * Self.width, position / Self.columns * Self.height)
                    for (center, size) in [(18, 24), (50, 17), (86, 32)] {
                        let x = (origin.0 + center) * scale
                        let y = (origin.1 + Self.height / 2) * scale
                        // Sample the mark, not the detailed tile's outline. A few stray pixels don't count.
                        let radius = size * scale * 3 / 8
                        let minimum = 8 * scale * scale
                        let surface = size == 32 ? Self.luminance(image, x - 13 * scale, y) : background
                        var strong = 0
                        pixels: for row in (y - radius)..<(y + radius) {
                            for column in (x - radius)..<(x + radius) {
                                let ink = Self.luminance(image, column, row)
                                let contrast = (max(ink, surface) + 0.05) / (min(ink, surface) + 0.05)
                                if contrast >= 3 { strong += 1 }
                                if strong >= minimum { break pixels }
                            }
                        }
                        #expect(strong >= minimum, "\(provider) at \(size)pt @\(scale)x in \(name.rawValue) is faint")
                    }
                }
            }
        }
    }

    private static func luminance(_ image: NSBitmapImageRep, _ x: Int, _ y: Int) -> Double {
        guard let rgb = image.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { return 0 }
        func linear(_ component: CGFloat) -> Double {
            component <= 0.04045 ? component / 12.92 : pow((component + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(rgb.redComponent) + 0.7152 * linear(rgb.greenComponent)
            + 0.0722 * linear(rgb.blueComponent)
    }
}
