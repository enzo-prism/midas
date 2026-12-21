import AppKit
import CodexBarCore
import SwiftUI

/// Keep the original app pixels separate from the series color used by the charts.
@MainActor
struct MidasProviderLogo: View {
    @Environment(\.midasDetailed) private var midasDetailed
    let provider: UsageProvider
    var size: CGFloat = 28
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let smallIcon = self.size <= 18
        // At sidebar size the Antigravity gradient disappears on light backgrounds.
        // Its standalone A mark has the same silhouette without the white tile.
        let useMark = self.provider == .antigravity && smallIcon
        let hasArtwork = !useMark && MidasProviderLogoLoader.appIconName(
            for: self.provider, dark: self.colorScheme == .dark) != nil
        Group {
            if let image = MidasProviderLogoLoader.image(
                for: self.provider,
                size: self.size,
                dark: self.colorScheme == .dark,
                role: useMark ? .mark : .panel)
            {
                // An automatic mode can draw an SVG's literal white or black fill in a popover.
                // Keep the mask independent of the tint so it follows a live appearance change.
                Image(nsImage: image)
                    .renderingMode(hasArtwork ? .original : .template)
                    .interpolation(.high)
                    .resizable()
                    .scaledToFit()
                    .overlay {
                        if hasArtwork, self.provider != .gemini, self.provider != .higgsfield {
                            // macOS app artwork includes its own system inset.
                            RoundedRectangle(cornerRadius: self.size * 0.18, style: .continuous)
                                .strokeBorder(
                                    MidasTheme.text
                                        .opacity(self.contrast == .increased ? 0.68 : smallIcon ? 0.46 : 0.24),
                                    lineWidth: self.contrast == .increased || smallIcon ? 1 : 0.65)
                                .padding(self.size * 25 / 256)
                                .allowsHitTesting(false)
                        }
                    }
            } else {
                Image(systemName: "square.stack.3d.up")
                    .resizable()
                    .scaledToFit()
                    .padding(self.size * 0.12)
            }
        }
        .foregroundStyle(self.midasDetailed ? MidasChartStyle.color(self.provider) : MidasTheme.text)
        .frame(width: self.size, height: self.size)
        .accessibilityHidden(true)
    }
}

@MainActor
enum MidasProviderLogoLoader {
    enum Role: Hashable {
        case mark, panel, menuBar
    }

    struct CacheKey: Hashable {
        let provider: UsageProvider
        let role: Role
        let size: CGFloat
        let dark: Bool
    }

    private static var cache: [CacheKey: NSImage] = [:]
    private static var templateCache: [String: NSImage] = [:]

    static func resourceName(for provider: UsageProvider, dark: Bool) -> String? {
        switch provider {
        case .codex: "MidasLogo-codex_\(dark ? "dark" : "light")"
        case .cursor: "MidasLogo-grok-bot"
        case .claude: "MidasLogo-claude-ai-icon"
        case .gemini: "MidasLogo-gemini"
        case .meta: "MidasLogo-muse-mark"
        case .localInference: "MidasLogo-nvidia_\(dark ? "dark" : "light")"
        default: nil
        }
    }

    static func appIconName(for provider: UsageProvider, dark: Bool) -> String? {
        switch provider {
        case .codex: dark ? "MidasApp-codex-dark-color" : "MidasApp-codex-light"
        case .claude: "MidasApp-claude"
        case .cursor: "MidasLogo-grok-bot"
        case .meta: "MidasApp-muse"
        case .gemini: "MidasApp-gemini"
        case .openai: "MidasApp-chatgpt"
        case .antigravity: "MidasApp-antigravity"
        case .higgsfield: "MidasApp-higgsfield"
        default: nil
        }
    }

    static func image(for provider: UsageProvider, size: CGFloat, dark: Bool, role: Role = .mark) -> NSImage? {
        let key = CacheKey(provider: provider, role: role, size: size, dark: dark)
        if let cached = self.cache[key] {
            return cached.copy() as? NSImage
        }
        let mark = self.resourceName(for: provider, dark: dark)
        let standard = ProviderDescriptorRegistry.descriptor(for: provider).branding.iconResourceName
        let artwork = role == .panel ? self.appIconName(for: provider, dark: dark) : nil
        // A flattened app tile loses its glyph when tinted by the system menu bar.
        let template = provider == .codex || provider == .meta ? mark ?? standard : standard
        let name = role == .menuBar ? template : artwork ?? mark ?? standard
        guard let image = self.render(resourceName: name, size: size) else { return nil }
        image.isTemplate = role == .menuBar || (artwork == nil && mark == nil)
        self.cache[key] = image
        return image.copy() as? NSImage
    }

    /// A bundled monochrome mark rendered as a template image, so it follows the surrounding text color.
    static func templateImage(named name: String, size: CGFloat) -> NSImage? {
        let key = "\(name)@\(size)"
        if let cached = self.templateCache[key] {
            return cached.copy() as? NSImage
        }
        guard let image = self.render(resourceName: name, size: size) else { return nil }
        image.isTemplate = true
        self.templateCache[key] = image
        return image.copy() as? NSImage
    }

    private static func render(resourceName name: String, size: CGFloat) -> NSImage? {
        let bundle: Bundle = {
            if let url = Bundle.main.url(forResource: "CodexBar_CodexBar", withExtension: "bundle"),
               let resourceBundle = Bundle(url: url)
            {
                return resourceBundle
            }
            if Bundle.main.bundleURL.pathExtension == "app", !UsageStore.isRunningTestsProcess() {
                return Bundle.main
            }
            return Bundle.module
        }()
        // Load bundled artwork without querying installed apps or making network requests.
        if let url = bundle.url(forResource: name, withExtension: "png") {
            guard let image = NSImage(contentsOf: url) else { return nil }
            let canvas = NSSize(width: size, height: size)
            if name == "MidasLogo-muse-mark" {
                let destination = self.contentRect(sourceSize: image.size, canvasSize: size)
                return NSImage(size: canvas, flipped: false) { _ in
                    image.draw(in: destination)
                    return true
                }
            }
            image.size = canvas
            return image
        }
        guard let url = bundle.url(forResource: name, withExtension: "svg"),
              let data = try? Data(contentsOf: url),
              let normalized = self.normalizedSVG(data),
              let source = NSImage(data: normalized),
              source.size.width > 0, source.size.height > 0
        else { return nil }
        let bounds = NSRect(x: 0, y: 0, width: size, height: size)
        let destination = self.contentRect(sourceSize: source.size, canvasSize: size)
        return NSImage(size: bounds.size, flipped: false) { _ in
            source.draw(in: destination, from: .zero, operation: .sourceOver, fraction: 1)
            // The small Augment brackets are subpixel strokes on non-Retina displays.
            if name == "ProviderIcon-augment", size <= 18 {
                source.draw(in: destination, from: .zero, operation: .sourceOver, fraction: 1)
            }
            return true
        }
    }

    /// CoreSVG treats CSS `1em` dimensions as one point. Use the SVG's actual coordinate space.
    static func normalizedSVG(_ data: Data) -> Data? {
        guard let document = try? XMLDocument(data: data), let root = document.rootElement(),
              let raw = root.attribute(forName: "viewBox")?.stringValue
        else { return data }
        let values = raw.split(whereSeparator: { $0.isWhitespace || $0 == "," }).compactMap { Double($0) }
        guard values.count == 4, values.allSatisfy(\.isFinite), values[2] > 0, values[3] > 0 else { return nil }
        for (name, value) in [("width", values[2]), ("height", values[3])] {
            root.removeAttribute(forName: name)
            guard let attribute = XMLNode.attribute(withName: name, stringValue: String(value)) as? XMLNode else {
                return nil
            }
            root.addAttribute(attribute)
        }
        return document.xmlData
    }

    /// Insets protect antialiased boundary pixels and preserve wide/tall provider proportions.
    static func contentRect(sourceSize: NSSize, canvasSize: CGFloat) -> NSRect {
        guard sourceSize.width > 0, sourceSize.height > 0, canvasSize > 0 else { return .zero }
        let inset = canvasSize * 0.08
        let available = canvasSize - 2 * inset
        let scale = min(available / sourceSize.width, available / sourceSize.height)
        let width = sourceSize.width * scale
        let height = sourceSize.height * scale
        return NSRect(x: (canvasSize - width) / 2, y: (canvasSize - height) / 2, width: width, height: height)
    }
}

struct MidasProviderTile: View {
    @Environment(\.midasDetailed) private var midasDetailed
    let provider: UsageProvider
    var size: CGFloat = 34

    var body: some View {
        // Perplexity already has a 10% margin on each side. Avoid shrinking its fine strokes twice.
        let scale: CGFloat = switch self.provider {
        case .cursor, .codex, .claude, .meta, .antigravity, .openai: 1.12
        case .gemini: 0.79
        case .perplexity: self.midasDetailed ? 0.90 : 1
        case .azureopenai, .minimax, .manus, .augment, .bedrock, .abacus:
            self.midasDetailed ? 0.84 : 1
        default: self.midasDetailed ? 0.72 : 0.95
        }
        MidasProviderLogo(provider: self.provider, size: self.size * scale)
            .frame(width: self.size, height: self.size)
            .background {
                if self.midasDetailed, MidasProviderLogoLoader.appIconName(for: self.provider, dark: false) == nil {
                    let tint = MidasChartStyle.fill(self.provider)
                    let shape = RoundedRectangle(cornerRadius: self.size * 0.31, style: .continuous)
                    shape.fill(tint.opacity(0.10)).overlay(shape.strokeBorder(tint.opacity(0.21)))
                }
            }
    }
}
