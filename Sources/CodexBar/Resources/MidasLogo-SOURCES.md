# Midas provider marks

Bundled from the public SVGL catalog on 2026-09-04. No runtime network requests.

- https://svgl.app/library/codex_light.svg
- https://svgl.app/library/codex_dark.svg
- https://svgl.app/library/claude-ai-icon.svg
- https://svgl.app/library/meta.svg

Updated 2026-12-12:

- Grok Bot's [macOS app](https://cursor.com/download/bot), version 1.11.1, supplied the unmodified 256 px icon in `MidasLogo-grok-bot.png` (icon.icns, 128 pt @2x). The [Grok Bot product page](https://grok.com/product/bot) supplied the three paths of its `grok-bot-mark` for `ProviderIcon-cursor.svg`. The template combines the paths with even-odd fill so the eyes remain transparent. The filename tracks the stable provider ID. The separate Grok provider retains its own logo.

Added 2026-10-17:

- https://svgl.app/library/nvidia-icon-light.svg and https://svgl.app/library/nvidia-icon-dark.svg → `MidasLogo-nvidia_light.svg`, `MidasLogo-nvidia_dark.svg`, and `ProviderIcon-nvidia.svg`. NVIDIA eye and wordmark geometry and viewBox are unchanged. Both paths use black or white for the monochrome appearance variants; the menu-bar mark is a template image. The local inference card uses a separate NVIDIA green accent. NVIDIA is a trademark of NVIDIA Corporation; brand reference: https://www.nvidia.com/en-us/about-nvidia/legal-info/logo-brand-usage/.

Added 2026-11-24:

- https://svgl.app/library/suno.svg → `ProviderIcon-suno.svg` (SVGL catalog entry "Suno", linking https://suno.com/). Path geometry and viewBox unchanged; the `class` attribute was dropped and fill set to `currentColor` for the monochrome template image. Suno is a trademark of Suno, Inc.
- ElevenLabs "11" symbol from the ElevenLabs brand kit (https://elevenlabs.io/brand, black SVG downloaded 2026-11-16 for zTokens) → `ProviderIcon-elevenlabs.svg`, replacing the inherited three-bar stand-in. The two bars keep their original coordinates; only the viewBox was cropped to a centered square with even padding. ElevenLabs is a trademark of Eleven Labs, Inc.

Source catalog: https://svgl.app/ · repository: https://github.com/pheralb/svgl
Provider marks remain the property of their respective owners. Brand references: https://openai.com/codex/, https://cursor.com/brand, https://claude.ai/, https://about.meta.com/brand/resources/.

Other providers reuse the existing bundled monochrome provider marks as adaptive template images.

Codex compatibility adjustment: the original compact elliptical-arc path syntax triggers a CoreSVG parsing error and truncates the lower outline. Both Codex variants retain the original design, with arcs converted to equivalent absolute cubic Bezier curves (fontTools svgLib, six decimal places) and numeric 24-point dimensions. Full square geometry and centered alpha bounds are regression-tested in AppKit.

Updated 2026-12-17

The provider views use original app artwork when available, bundled locally for offline use. The status item still uses a separate monochrome mark for system tinting. The app does not inspect installed applications.

- Codex uses the light and dark color PNGs shipped with ChatGPT for Mac 26.1212.42035 in `Contents/Resources/icon-codex-*.png`. The separate OpenAI entry uses the ChatGPT icon from `electron.icns`. [OpenAI desktop app and Codex icon](https://help.openai.com/en/articles/20001276-moving-to-the-new-chatgpt-desktop-app)
- Claude Desktop 19.9903.1 supplied `electron.icns`. Antigravity 2.40.1 supplied `icon.icns`. Both use the 256-pixel rendition.
- Grok Bot 1.12.1 has the same 256-pixel artwork as the existing Grok Bot asset.
- Muse 18.1 supplied its 256-pixel `AppIcon.icns` rendition and the separate `MuseWelcomeLogo` glyph from the app's asset catalog. Muse usage continues to use the existing Meta provider ID.
- [Gemini artwork from SVGL](https://svgl.app/library/gemini.svg) was rendered at its original 296 × 298 size with resvg 2.6.2 to preserve the SVG filters. The SVG alpha mask uses an equivalent presentation attribute for resvg. No renderer dependency is required at runtime.

Added 2026-12-21

- [Higgsfield](https://higgsfield.ai/) supplied the [192 px site icon](https://higgsfield.ai/icon.png)
  for `MidasApp-higgsfield.png`. The separate `ProviderIcon-higgsfield.svg` template uses the static
  stroke from the header glyph, with padding for the menu bar.
