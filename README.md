# Midas 🎚️ — May your tokens never run out.

> Every AI coding limit, in your menu bar.

> **Midas is its own project.** It started as a fork of
> [steipete/CodexBar](https://github.com/steipete/CodexBar) (MIT-licensed — all credit to
> Peter Steinberger and contributors) and is now developed, versioned, signed, and shipped
> separately at [enzo-prism/midas](https://github.com/enzo-prism/midas). Upstream releases,
> Homebrew, and codexbar.app references further down this file describe the original CodexBar
> project, not Midas.

[Download Midas for Apple Silicon](https://github.com/enzo-prism/midas/releases/latest) · [Setup guide](docs/MIDAS_SETUP.md) · [Release history](docs/MIDAS_RELEASE.md)

## Midas 0.63.1 — Grok Build and Grok Bot usage

On a unified plan, open **Grok Build & Bot** to see the weekly allowance left and how much
Grok Build, Grok Bot and Bugbot each used. Connect through **Grok Bot** in Settings.
If a saved session expires, Midas checks that the signed-in account matches before reconnecting.

## Midas 0.63.0 — Reset calendar

Open **Limits** (⌘2) and choose a day to see which allowances reset. **Low** finds current
limits at 10% or less. Expand a row to see the other limits on that account and compare the
same window across accounts. Pin an allowance to the menu bar without changing your sign-in.

## Midas 0.62.2 — Fewer full rereads

Midas rereads archived Codex sessions for a price change only when a model you used changed
price, so it writes less to your disk.

Version 0.62.1 reads a Gemini transcript again only after it changes, and waits longer for a
busy sync hub to confirm an upload.

Version 0.62.0 changed how Codex usage is counted. Codex subagent sessions now count toward tokens and estimates, so earlier days can rise.
It also uses less memory and processor time in the background. Its first launch rebuilds
the local Codex history once.

Version 0.61.1 added one-click menu bar accounts: choose **Change** in the Midas panel to see
every provider and account with its remaining capacity. It never changes your sign-in.

Version 0.61.0 added Higgsfield plan and workspace credits.
[Connect the Higgsfield CLI](docs/higgsfield.md).

### A closer look at the menu bar

Open **Overview** (⌘1) and point to a provider to follow its color from the sidebar
to the daily bars and remaining limits. Click a provider name below the chart and a
day to pin both. Use the arrow keys to compare dates and Escape to clear the pins.
Click a card to inspect an account, then press ⌘[ to return to that card.

![Pinned Claude usage on a sample day in the native Mac window](docs/screenshots/midas-overview-dark.png)

The headline shows the providers’ estimate. The daily chart uses recorded history,
which may cover fewer days. Use the pie button to see the original share ring.
Open **Next reset** to see the account and limit behind a countdown.
[Learn how to read Overview](docs/MIDAS_SETUP.md#reading-the-overview).

### The menu bar panel

The ring tracks the pinned account’s remaining capacity. The gold strip shows
each provider’s share of the estimate. Choose **Change** to monitor another
account. Click **Next reset** or a row in **Limits** to see that exact window.
Use the pushpin to keep the panel open or **…** to hide amounts and account names.
[Explore menu bar styles and shortcuts](docs/MIDAS_SETUP.md#using-the-menu-bar).
These examples use fictional accounts. See the [appearance checks](docs/MIDAS_AIR.md#checking-provider-icons)
for instructions on checking every provider.

| Light mode | Dark mode |
| --- | --- |
| <img src="docs/screenshots/midas-panel-light.png" width="360" alt="Light panel with Codex, Claude and Grok Bot app icons"> | <img src="docs/screenshots/midas-panel-dark.png" width="360" alt="Dark panel with the same example accounts and Codex’s dark icon"> |

## Midas 0.58.2 — Brighter charts

Open **Monthly history** (⌘3) and choose **Quarter** to compare provider usage.
Each bar keeps its color as you change the selection. The highlighted date marks
the period you’re reading. Wider windows also show a bar for each provider’s share.

## Midas 0.58.1 — Adaptive provider icons

Provider marks adjust to the active appearance when switching modes with the panel open.

## Midas and CodexBar

Everything macOS, users, or other apps can observe belongs to Midas. Swift module names are the
one place the CodexBar lineage is still visible in code, on purpose: keeping them lets upstream
fixes be reviewed and merged. `Sources/CodexBarCore/MidasIdentity.swift` is the single source of
truth for the product identity and records the inherited identifiers for attribution and migration.

| Surface | Midas | Inherited from CodexBar (read-only) |
| --- | --- | --- |
| App bundle / executable | `Midas.app` / `Midas` | — |
| Bundle identifier | `com.designprism.midas` (`.debug` for debug builds) | `com.steipete.codexbar` |
| Signing team | `L49MKXGVM4` (Lorenzo Quaid Sison) | `Y5PE65HELJ` |
| App group | `L49MKXGVM4.com.designprism.midas` | `L49MKXGVM4.com.steipete.codexbar` |
| Keychain services | `com.designprism.midas`, `com.designprism.midas.cache` | `com.steipete.CodexBar` |
| Storage folders | `~/Library/{Application Support,Caches,Logs}/Midas` | `…/CodexBar` |
| Log subsystem | `com.designprism.midas` | `com.steipete.codexbar` |
| Update feed | `Midas-appcast-arm64-v2.xml` on the latest GitHub release | `Midas-appcast-arm64.xml` (informational only) |
| Swift targets / helpers | `CodexBar`, `CodexBarCore`, `CodexBarCLI`, `CodexBarWidget`, `Contents/Helpers/CodexBarCLI` | inherited names, not identity |

Midas 0.37.0 adopts data written by earlier Midas builds (which still used the CodexBar identity)
on first launch, without touching an upstream CodexBar install on the same Mac. See
[the changelog](CHANGELOG.md) for the one-time manual update step.

## Midas 0.58.0 — Color by provider

Follow each provider from the estimate ring to its card, limits and history.
Click a slice to pin its value. Hover over a day in the provider chart for an
exact reading. The panel keeps a neutral scale for its meters.

## Midas 0.57.1 — Crown and controls

Hover over the crown to see it catch the light. Click it to open Overview.
Click a provider beside the estimate ring to pin its share while you explore.
With Reduce Motion, controls respond with a change in contrast and stay still.

## Midas 0.57.0 — Monochrome for Mac

Midas follows your Mac’s light or dark appearance. Liquid Glass controls on macOS 26
adapt to Reduce Transparency. Click the small ring beside the estimate to open the
[provider breakdown](docs/MIDAS_SETUP.md#reading-the-overview).

## Midas 0.56.1 — Grok Bot

Look for **Grok Bot** and the bot face where you previously saw Cursor. The shared
account, history and sign-in stay connected. The [provider guide](docs/cursor.md)
explains the monthly model pools and weekly bot allowance.

## Midas 0.56.0 — A new look for Overview

Click the crown in the menu bar panel to open **Overview**. The ring shows each provider’s
share of estimated API value. Hover over a name for the amount or click to keep that
provider in focus. The [setup guide](docs/MIDAS_SETUP.md#reading-the-overview) explains
when the breakdown appears.

## Midas 0.55.0 — Account limits and daily comparisons

Choose **Limits** in the menu bar to see upcoming resets and compare remaining allowances.
**Open limits** adds search and an even-use pace per hour or day. In **Monthly history**,
select a provider to filter both views, or choose a day in a weekly or monthly comparison
to inspect it. See [the setup guide](docs/MIDAS_SETUP.md#checking-the-next-reset).

## Midas 0.54.0 — Usage history and subscription value

Open **Monthly history → Monthly table** for one row per month across providers. Expand a row
and choose **Explore month** for a breakdown by provider, day, and model. The dashboard supports
day, week, month, quarter, year, and lifetime views. Use **Value** to compare your monthly plan
prices with estimated API usage. Billed reports stay separate.

**History & alerts** controls local retention, encrypted backups, CSV and JSON exports, and
optional notifications. The local archive grows from available records. It cannot recover days
that a source never supplied. See [history and privacy](docs/MIDAS_SETUP.md#comparing-months)
for coverage, comparisons, and what stays on this Mac.

## Midas 0.51.0: Gemini provider and local Gemini spend

Version **0.51.0, build 140** adds first-class Gemini support in Midas with account-pinned Google AI
Pro quota tracking (5-hour and weekly rolling limits, deduplicated per-model details, and full-color
Gemini branding), multi-source fallback (Gemini CLI, Antigravity desktop, Google OAuth, and `agy`
CLI), and local Gemini API-equivalent token spend estimates from local transcripts. See
[docs/gemini.md](docs/gemini.md).

Release: [v0.51.0-midas.1](https://github.com/enzo-prism/midas/releases/tag/v0.51.0-midas.1).
Apple Silicon, macOS 14 or later; Developer ID signed, Apple notarized, with signed Sparkle feeds.

## Midas 0.50.1: Cursor spend on unified plans

Version **0.50.1, build 139** fixes Cursor spend for accounts on Cursor's unified plans, where the
30-day figure had fallen to a few cents. Midas reads Cursor's daily usage feed: tokens and billed
cost are exact, and plan-included usage is valued at the current week's rate per token, so earlier
days are approximate. See [docs/cursor.md](docs/cursor.md).

Release: [v0.50.1-midas.1](https://github.com/enzo-prism/midas/releases/tag/v0.50.1-midas.1).
Apple Silicon, macOS 14 or later; Developer ID signed, Apple notarized, with signed Sparkle feeds.

## Midas 0.50.0: closer to what each vendor reports

Version **0.50.0, build 138** brings the readings in line with what Claude, Cursor, and Codex
report today.

- **Claude limit resets.** The Claude row shows saved limit resets (for example **3 available**),
  which limit each one refills, and when they expire. Account details add usage-credit state,
  this week's usage by product, and Fable's share of the weekly limit. Resets are redeemed in
  Claude under Settings › Usage.
- **Cursor weekly pool.** On Cursor's unified plans the shared weekly pool is the headline limit
  and the menu-bar ring, with its weekly reset. Legacy monthly plans are unchanged.
- **Codex spend.** Fast usage is priced at the Fast rate, and sessions that Codex has compressed
  (`.jsonl.zst`) are read again, using the bundled zstd decoder (BSD license,
  `Sources/CZstdDecoder/LICENSE`).

Release: [v0.50.0-midas.1](https://github.com/enzo-prism/midas/releases/tag/v0.50.0-midas.1).
Apple Silicon, macOS 14 or later; Developer ID signed, Apple notarized, with signed Sparkle feeds.
See [the changelog](CHANGELOG.md) and [release verification](docs/MIDAS_RELEASE.md).

## Midas 0.49.4: your accounts, your labels

Version **0.49.4, build 136** adds a permanent **Settings → Providers → Account labels** editor.
Rename saved Codex and other provider accounts without changing their connections, quotas,
or usage history. Names save automatically on this Mac; **Reset** restores the default.
Custom labels also appear for single saved accounts, and privacy mode hides names and aliases.

Release: [v0.49.4-midas.1](https://github.com/enzo-prism/midas/releases/tag/v0.49.4-midas.1).
Apple Silicon, macOS 14 or later; Developer ID signed, Apple notarized, with signed Sparkle feeds.

## Midas 0.49.3: accurate Codex reset availability

Version **0.49.3, build 135** distinguishes unused reset credits from credits that apply to
the account's current limits. An account with one unused credit and zero applicable credits
now shows **0 usable now**, with inventory and expiry retained in details. Older snapshots
say **unused** until applicability is known. Single-account quota, identity, and reset state
stay together throughout the interface.

Published as [v0.49.3-midas.1](https://github.com/enzo-prism/midas/releases/tag/v0.49.3-midas.1),
Developer ID signed, notarized, and available through both Midas update feeds.

## Midas 0.49.2: exhausted Meta plans

Version **0.49.2, build 134** shows a Muse Code plan that Meta reports as exhausted as fully used
until its reset time, instead of estimating remaining usage from local activity. The saved plan
reading survives relaunches, and failed plan checks back off for an hour and reuse one Muse session.
Published as [v0.49.2-midas.1](https://github.com/enzo-prism/midas/releases/tag/v0.49.2-midas.1),
with Developer ID signing, Apple notarization, and signed Sparkle feeds.

## Midas 0.49.1: choose the menu-bar account

Version **0.49.1, build 133** adds account selection under **More actions → Menu-bar provider**.
Choose a saved Codex or other supported provider account for the remaining-usage circle.
The choice is remembered per provider and does not switch the active CLI login or change
combined spend totals. Connected accounts keep their own quotas, reset times, and errors.
Codex uses a weekly allowance when reported, or an explicitly reported monthly allowance.
Missing selected accounts stay unavailable instead of displaying another account's balance.

Published as [v0.49.1-midas.1](https://github.com/enzo-prism/midas/releases/tag/v0.49.1-midas.1),
with Developer ID signing, Apple notarization, and signed Sparkle feeds. See
[account selection](docs/MIDAS_SETUP.md#choose-the-menu-bar-account) and
[release verification](docs/MIDAS_RELEASE.md).

## Midas 0.48.3: selected OpenAI account

**0.48.3, build 129** is published as
[v0.48.3-midas.1](https://github.com/enzo-prism/midas/releases/tag/v0.48.3-midas.1).
An optional local account filter keeps Codex quotas, resets, cloud history, menus, and
widgets tied to one OpenAI identity. Missing accounts never fall back to another login.
Mixed-account local and shared totals are excluded while scoped; saved connections and
other providers remain unchanged. See [setup](docs/MIDAS_SETUP.md#limit-codex-to-one-openai-account).

## Midas 0.48.2: AI Spend

**0.48.2, build 128** is published as
[v0.48.2-midas.1](https://github.com/enzo-prism/midas/releases/tag/v0.48.2-midas.1).
The total's heading is **AI Spend**. Help text and
**More → Estimate details** retain its meaning as estimated value at API rates; amounts,
coverage, missing-data handling, and separate billed spend are unchanged.

## Midas 0.48.1: a cleaner usage overview

**0.48.1, build 127** is published as
[v0.48.1-midas.1](https://github.com/enzo-prism/midas/releases/tag/v0.48.1-midas.1).
The overview removes inline **Partial total** and
**Partial estimate** notices, keeping attention on dollar values and remaining usage. Open
**More → Estimate details** for source coverage, missing history, and pricing limitations. When Meta
has recorded activity instead of observed plan limits, its overview uses a compact summary;
the full activity breakdown remains in provider details. Accounting and missing-data rules are
unchanged.

## Midas 0.48.0: a compact native Mac interface

The native redesign is available in **0.48.0, build 126**, published as
[v0.48.0-midas.1](https://github.com/enzo-prism/midas/releases/tag/v0.48.0-midas.1).
The menu-bar panel is narrower and sizes to its content, with the total fixed above scrolling
provider rows. Each provider keeps its dollar estimate, independent usage limits, percentage
left, and reset time visible. A native date menu selects the spend period; coverage and sync
details open inside the panel with a Back button.

SF Pro typography, SF Symbols, system colors, and the Mac's accent replace custom interface
styling. On macOS 26 and later, one Liquid Glass capsule groups navigation actions, with a
solid fallback for Reduce Transparency and older macOS versions. Usage and Settings use native
sidebars. macOS 14 remains supported.

Token value remains an estimate, with recorded tokens shown separately. Missing
data stays unavailable, coverage details remain available, and billed Anthropic spend stays outside
the estimate sum. Separate account limits, DGX Spark pricing coverage, private usage sync, and
the 0.47.1 history-performance improvements retain their existing rules. See
[Midas Air](docs/MIDAS_AIR.md) for behavior and verification boundaries; use
[GitHub Releases](https://github.com/enzo-prism/midas/releases/latest) for the published version.

## Midas 0.47.1: shared-history performance

Large shared histories now decode and encode in bounded batches. Recurring sync
merges and saves run away from the UI thread, duplicate records skip canonical JSON,
and unchanged Codex scans avoid whole-cache rewrites. Token totals, account scope,
offline history, and estimated pricing coverage keep the same counting rules. See
[memory profiling](docs/MIDAS_MEMORY.md) for the causes, validation, and remaining limits.

## Midas 0.47.0: DGX Spark and private network usage sync

Midas can combine supported numeric usage through a private Mac mini hub over Tailscale.
The overview pairs estimated AI token value with recorded token totals for the last 30 UTC days
in combined scope. Each device has its own revocable connection, with durable offline history,
duplicate reconciliation, and last-sync status. Both Macs calculate totals from the same shared
source set, independently of their local provider display preferences.

A lightweight Spark collector records new vLLM runtime tokens without reading conversations.
DGX Spark has its own NVIDIA-branded card with recorded tokens for the last 30 UTC days and a
cloud API-equivalent estimate for verified Qwen3.8-Flash-Next measurements. Input, cached input,
and output use separate published reference rates. Unknown models, missing token classes, and
older unclassified records remain unpriced. The estimate is neither a bill nor measured savings.
Missing history and unsupported mobile consumer-app usage remain unavailable. See
[Tailscale hub setup](docs/MIDAS_TAILSCALE_HUB.md) for collection and coverage details.

## Midas 0.46.0: Meta plan usage, for real

Meta bars now show Meta's own numbers: **Current usage** and **Weekly limit** as
**% left**, with the exact reset time for each window — the same readings as the Meta
Model API usage page. Midas asks the Muse host for its last-observed subscription
usage (one minimal check prompt at most once an hour, in a dedicated "Midas usage check"
session), and keeps the recorded-activity estimate only as a fallback when no plan
reading is available. See [Meta usage bars](docs/meta.md#usage-bars).

## Midas 0.45.0: Meta usage left

Meta bars now read like every other provider's: **% left**, draining as you use Muse.
Meta publishes no plan limit, so "left" is measured against your busiest comparable
recorded window (busiest day for **Today**, busiest rolling week for **Last 7 days**) and
every bar names that baseline, with tokens used, tokens left, and request counts. Bars warn
when headroom runs low, the legacy menu card follows the show-used preference, and menu-bar
rings still mean remaining capacity only for providers that report one (Meta keeps its
neutral ring). See [Meta usage bars](docs/meta.md#usage-bars).

## Midas 0.44.0: Meta activity bars

Meta now shows Claude-style bars in Midas Air and the legacy menu card: **Today** and
**Last 7 days** of recorded Muse tokens, with request counts. Each bar is scaled to the
busiest comparable recorded window (busiest day / busiest rolling week) and labeled as a
share of that window. Meta reports no quota, limit, or reset, so Meta never appears as
percent left, and menu-bar rings still mean remaining capacity only for providers that
report one. See [Meta usage bars](docs/meta.md#usage-bars).

## Midas 0.43.0: usage across Macs

Connect the same private iCloud Drive folder in Settings → Sync on each Mac. Midas merges
recorded Codex and Claude sessions and Muse Code token logs, and counts each Cursor account
day once. Spend history, monthly comparisons, the menu bar, and widgets use the selected
local or combined usage scope. Credentials and transcripts stay on their original Mac.

Meta AI / the Muse consumer app currently has no verified numeric usage source in Midas.
Its usage remains unavailable; Muse Code coverage is a separate integration.
See [cross-device usage](docs/MIDAS_USAGE_SYNC.md) for setup, privacy, and verification limits.

## Midas 0.42.0

Open **Spend history** to compare each provider's recorded cost or token totals month by month.
Choose 6 or 12 months, inspect a bar or the monthly records, and compare month-to-date activity
with the same days of the previous month. Missing history stays unavailable. Supported sources
can load a longer history window; Codex cloud currently supplies 30 days and Mistral its current month.

See [comparing months](docs/MIDAS_SETUP.md#comparing-months) for controls and coverage,
and [monthly spend architecture](docs/MIDAS_MONTHLY_SPEND.md) for calculation rules.

## Midas 0.41.2

Connect separate Claude accounts under **Settings → Providers → Claude → Add Claude account**.
Midas verifies the signed-in email before saving, then refreshes each account independently and shows
separate usage limits, reset times, and connection status. Nickname accounts **Personal** and **Business**
if useful. Claude's overview keeps the 5-hour (when the plan has one; verified Ultra does not) and
all-models weekly limits prominent; model-specific
limits stay in account details. Claude Code dollar estimates still describe local activity once per provider.

See [multiple Claude accounts](docs/MIDAS_SETUP.md#multiple-claude-accounts) for sign-in and reconnect steps.

## Midas 0.41.0

Cursor's Grok Bot bar stays put, with a Grok mark: a missed refresh keeps the last known value or says
Unavailable instead of dropping the row. Cursor spend stays with the account that produced it, spend periods
use your Mac's calendar days, and Codex sign-in no longer races on token refresh.

## Midas 0.40.0

Cursor gets three bars, like Claude: **Cursor Models**, **Other Models**, and **Grok Bot weekly**, straight
from Cursor's usage dashboard. Cursor's spend estimate also stays put: Midas shows the last good value at
launch and through failed refreshes, labeled last known, and retries reads that change mid-page.

## Midas 0.39.0

Claude's Fable-only weekly limit gets its own bar. When Claude reports a separate weekly limit for a
model, the overview shows it as **Fable weekly limit** beside the 5-hour and weekly limits, with % left
and reset time, from the OAuth, web, or Claude Code `/usage` source.

## Midas 0.38.0

Claude now has dollars. Claude Code activity on this Mac shows as **Estimated inference spend** at
Anthropic API rates and counts toward the total. The estimate covers the Claude 5 family (built in, so no
network catalog is needed), 1-hour and 5-minute cache writes, discounted cache reads, fast mode,
US-only inference, and web searches. Days with a model Midas cannot price show as partial. See
[Claude cost usage](docs/claude.md#cost-usage-local-log-scan).

## Midas 0.37.0

Midas now ships under its own bundle identifier, app name, storage, Keychain services, and Sparkle
feed. It includes everything from 0.36.0:

- **Claude 5-hour and weekly limits:** the Air panel always shows both Claude subscription
  limits as bars with % left and reset times.
- **Anthropic provider:** track Anthropic API organization spend and token usage with an Admin
  API key, alongside Claude subscription limits. Billed spend appears on its own row and is kept
  out of the estimated-spend total. See [Anthropic](docs/anthropic.md).
- **Settings opens reliably on macOS 27:** Settings is now a regular app-owned window, fixing
  clicks that silently did nothing after Midas had been running for a while.

It also includes the inline spend-period list and estimate-coverage details in the Air panel,
cached Codex weekly usage and banked resets when workspace ids are missing, per-account banked
reset counts, refreshed menu-bar pop-up anchoring, a focused monthly spend overview, separate
usage bars and reset times for connected Codex accounts, cloud account activity, automatic Codex
dollar estimates, optional iCloud pricing-sample sharing, and a three-step onboarding flow.

- **Start here:** [Connect your services and accounts](docs/MIDAS_SETUP.md).
- **Download:** [Latest signed Midas release](https://github.com/enzo-prism/midas/releases/latest).
  Source versions can be newer than the latest published binary; check the release's version.
- **Understand estimates:** dollars represent estimated inference value, not subscription fees
  or billed charges. Missing history remains unavailable, and partial totals are disclosed.
- **Build:** [Fork quick start](docs/FORK_QUICK_START.md).
- **Architecture:** [Midas Air](docs/MIDAS_AIR.md).
- **Publish:** [Midas release procedure](docs/MIDAS_RELEASE.md).

Midas uses native SwiftUI surfaces with prominent estimated dollars, remaining usage, and reset
times. Details and advanced settings stay out of the main overview. Orbit pairs the total with a
favorite provider's capacity ring. The period selector supports calendar periods and the last
30 days. **Spend history** opens the resizable usage window. Its **Month by month** chart compares
calendar months for each provider, with costs or tokens, 6- and 12-month views, hover details,
and accessible monthly records. Current-month comparisons use the same elapsed days in the
previous month; incomplete or conflicting records suppress comparisons. Missing months stay
unavailable. **Load up to 12 months** expands the supported history window without changing
the default automatically; Codex cloud currently supplies only 30 days.

Open Settings to run **Set up Midas**, or **Continue setup** if you paused. Signed Apple Silicon
builds use Midas's own Sparkle update feed; **Check for Updates** is available from the panel's
More actions menu and Settings → About. Builds older than 0.33.3 need one manual upgrade.
Right-click the menu-bar item for the original provider actions and account controls.

### Upstream CodexBar reference

The badges, screenshots, and installation links below describe upstream CodexBar. To build Midas,
use the fork quick start above; installing the upstream Homebrew cask does not install Midas.

[![Latest release](https://img.shields.io/github/v/release/steipete/CodexBar?style=flat-square&color=0a0a0c)](https://github.com/steipete/CodexBar/releases/latest)
[![macOS 14+](https://img.shields.io/badge/macOS-14%2B-0a0a0c?style=flat-square)](https://github.com/steipete/CodexBar/releases/latest)
[![Homebrew](https://img.shields.io/badge/brew-steipete%2Ftap%2Fcodexbar-orange?style=flat-square)](https://github.com/steipete/homebrew-tap)
[![AUR](https://img.shields.io/aur/version/codexbar-cli?style=flat-square&color=1793d1)](https://aur.archlinux.org/packages/codexbar-cli)
[![License: MIT](https://img.shields.io/badge/license-MIT-6e5aff?style=flat-square)](LICENSE)
[![Site](https://img.shields.io/badge/site-codexbar.app-16d3b4?style=flat-square)](https://codexbar.app)

<a href="https://codexbar.app"><img src="docs/social.png" alt="CodexBar — every AI coding limit in your menu bar. 40+ providers." width="100%" /></a>

Tiny macOS 14+ menu bar app that keeps **AI coding-provider limits visible** and shows when each window resets. Codex, OpenAI, Claude, Grok Bot, Gemini, Copilot, Grok, GroqCloud, ElevenLabs, Suno, Higgsfield, Deepgram, z.ai, MiniMax, Kiro, Vertex AI, Augment, OpenRouter, LLM Proxy, Codebuff, Command Code, AWS Bedrock, and many newer coding providers. One status item per provider, or Merge Icons mode with a provider switcher. No Dock icon, minimal UI, dynamic bar icons.

<img src="codexbar.png" alt="CodexBar menu popover with provider tiles, usage bars, and reset countdowns" width="520" />

## Why

- **Plan around resets.** Per-provider session, weekly, and monthly windows with countdowns to the next reset — stop guessing whether to start that long task.
- **Credits, spend, and cost scans.** Credit balances, Admin API spend dashboards, provider billing summaries, and local cost scans where the source exposes enough detail.
- **Live status.** Provider status polling surfaces incident badges in the menu and an indicator overlay on the bar icon.
- **Privacy-first.** Reuses existing provider sessions — OAuth, device flow, API keys, browser cookies, local files — so no passwords are stored.

## Install

### Requirements
- macOS 14+ (Sonoma)

### GitHub Releases
Download: <https://github.com/steipete/CodexBar/releases>

### Homebrew
```bash
brew install --cask codexbar
```

### CLI Tarballs (macOS/Linux)
Homebrew formula (Linux today):
```bash
brew install steipete/tap/codexbar
```
Arch Linux AUR package:
```bash
yay -S codexbar-cli
```
Or download release tarballs from GitHub Releases:
- macOS: `CodexBarCLI-v<tag>-macos-arm64.tar.gz`, `CodexBarCLI-v<tag>-macos-x86_64.tar.gz`
- Linux: `CodexBarCLI-v<tag>-linux-aarch64.tar.gz`, `CodexBarCLI-v<tag>-linux-x86_64.tar.gz`

### First run
- Open Settings → Providers and enable what you use.
- Install/sign in to the provider sources you rely on: CLIs, browser sessions, OAuth/device flow, API keys, local app files, or provider apps depending on the provider.
- Optional: Settings → Providers → Codex → OpenAI cookies (Automatic or Manual) to add dashboard extras.

### Set API keys from the CLI
Provider toggles and API keys live in `~/.codexbar/config.json`. You can script the same provider list that Settings → Providers uses:

```bash
codexbar config providers
codexbar config enable --provider grok
codexbar config disable --provider cursor
```

For API-key providers, store a key without opening Settings:

```bash
printf '%s' "$ELEVENLABS_API_KEY" | codexbar config set-api-key --provider elevenlabs --stdin
```

`set-api-key` trims the piped value, stores it with restrictive config-file permissions, and enables the provider by default. Use `--no-enable` to only save the key, or `--api-key <key>` for one-off local scripts where shell history is not a concern.
See [CLI configuration](docs/cli-configuration.md) for the full flow.

## Providers

- [Codex](docs/codex.md) — OAuth API or local Codex CLI, plus optional OpenAI web dashboard extras. Midas also tracks on-demand rate-limit reset credits (count + per-credit expiries) via the OAuth source.
- [OpenAI](docs/openai.md) — Admin API key usage/cost graphs with legacy credit-balance fallback.
- [Claude](docs/claude.md) — OAuth API, browser cookies, or CLI PTY fallback; session and weekly usage where available.
- [Anthropic](docs/anthropic.md) — Admin API key for organization billed spend and token usage (Claude Console), alongside Claude subscription limits.
- [Grok Bot](docs/cursor.md) — Browser session cookies for plan + usage + billing resets.
- [OpenCode](docs/opencode.md) — Browser cookies for workspace subscription usage.
- [OpenCode Go](docs/opencode.md) — Browser cookies for Go usage windows.
- [Alibaba Coding Plan](docs/alibaba-coding-plan.md) — Web cookies or API key for coding-plan quotas.
- [Alibaba Token Plan](docs/alibaba-token-plan.md) — Bailian browser/manual cookies for token-plan credits.
- [Gemini](docs/gemini.md) — OAuth-backed quota API using Gemini CLI credentials (no browser cookies).
- [Antigravity](docs/antigravity.md) — Local language server probe (experimental); no external auth.
- [Droid](docs/factory.md) — Browser cookies + WorkOS token flows for Factory usage + billing.
- [Copilot](docs/copilot.md) — GitHub device flow + Copilot internal usage API.
- [Devin](docs/devin.md) — Chrome localStorage session or manual Bearer token for daily and weekly quotas.
- [z.ai](docs/zai.md) — API token for quota + MCP windows.
- [Manus](docs/manus.md) — Browser `session_id` auth for credit balance, monthly credits, and daily refresh tracking.
- [MiniMax](docs/minimax.md) — API token, cookie header, or browser cookies for coding-plan usage.
- [T3 Chat](docs/providers.md#t3-chat) — Browser cookies capture for Base and Overage usage buckets.
- [Kimi](docs/kimi.md) — Auth token (JWT from `kimi-auth` cookie) for weekly quota + 5‑hour rate limit.
- [Kimi K2 (unofficial)](docs/kimi-k2.md) — Legacy API key flow for credit-based usage totals.
- [Kilo](docs/kilo.md) — API token with CLI-auth fallback for Kilo Pass usage.
- [Kiro](docs/kiro.md) — CLI-based usage; monthly credits + bonus credits.
- [Vertex AI](docs/vertexai.md) — Google Cloud gcloud OAuth with token cost tracking from local Claude logs.
- [Augment](docs/augment.md) — Augment CLI or browser cookies for credits tracking and usage monitoring.
- [Amp](docs/amp.md) — Browser cookie-based authentication with Amp Free usage tracking.
- [Ollama](docs/ollama.md) — API key access plus browser cookies for Ollama Cloud usage windows.
- [JetBrains AI](docs/jetbrains.md) — Local XML-based quota from JetBrains IDE configuration; monthly credits tracking.
- [Warp](docs/warp.md) — API token for GraphQL request limits and monthly credits.
- [ElevenLabs](docs/elevenlabs.md) — Signed-in ElevenLabs CLI or API key for character credits and voice slot usage.
- [Higgsfield](docs/higgsfield.md) — Available plan credits from the signed-in Higgsfield CLI.
- [Suno](docs/suno.md) — Signed-in Suno CLI for monthly credits, downloads and renewal date.
- [OpenRouter](docs/openrouter.md) — API token for credit-based usage tracking across multiple AI providers.
- [Windsurf](docs/windsurf.md) — Browser localStorage session import or local SQLite cache for plan usage.
- Perplexity — Account usage credits from Perplexity usage data.
- [Xiaomi MiMo](docs/mimo.md) — Browser cookies for balance and token-plan usage.
- [Doubao](docs/doubao.md) — API key for Volcengine Ark request-limit probes.
- [Abacus AI](docs/abacus.md) — Browser cookie auth for ChatLLM/RouteLLM compute credit tracking.
- Mistral — Browser cookies for monthly spend tracking.
- [DeepSeek](docs/deepseek.md) — API key for credit balance tracking (paid vs. granted breakdown).
- [Moonshot / Kimi API](docs/moonshot.md) — API key for Moonshot/Kimi API account balance tracking.
- [Venice](docs/venice.md) — API key for DIEM or USD balance tracking.
- [Codebuff](docs/codebuff.md) — API token (or `~/.config/manicode/credentials.json`) for credit balance + weekly rate limit.
- [Crof](docs/crof.md) — API key for dollar credit balance and request quota tracking.
- [Command Code](docs/command-code.md) — Browser cookies for monthly USD credits from Command Code billing.
- [StepFun](docs/stepfun.md) — Username + password login for Step Plan rate limits (5‑hour + weekly windows) and subscription plan name.
- [AWS Bedrock](docs/bedrock.md) — AWS access keys or a named AWS profile (SSO/assume-role via the AWS CLI) for Cost Explorer usage and monthly budget tracking.
- [Grok](docs/grok.md) — Grok CLI billing RPC plus grok.com browser-session fallback.
- [GroqCloud](docs/groqcloud.md) — API key for Enterprise Prometheus request/token/cache-hit metrics.
- [Meta](docs/meta.md) — Local Muse session-log token scan plus optional `META_API_KEY`.
- [LLM Proxy](docs/llm-proxy.md) — API key + base URL for aggregate proxy quota stats and provider breakdowns.
- [Deepgram](docs/deepgram.md) — API key usage summaries across speech, agent, token, and TTS metrics.
- Open to new providers: [provider authoring guide](docs/provider.md).

## Icon & Screenshot
The menu bar icon is a tiny usage meter. Bar meaning is provider-specific, and errors/stale data can dim the icon or
show an incident indicator.

## Features
- Multi-provider menu bar with per-provider toggles (Settings → Providers).
- Provider-specific usage meters with reset countdowns.
- Optional Codex web dashboard enrichments (code review remaining, usage breakdown, credits history).
- Inline spend and usage charts for API-backed providers such as OpenAI, Claude Admin API, OpenRouter, z.ai, MiniMax, Mistral, and AWS Bedrock.
- Configurable cost-usage scans for Codex + Claude, plus reused chart UI for supported provider histories.
- Provider status polling with incident badges in the menu and icon overlay.
- Merge Icons mode to combine providers into one status item + switcher.
- Display controls for provider icons, labels, bars, reset-time style, and highest-usage auto-selection.
- Refresh cadence presets (manual, 1m, 2m, 5m, 15m).
- Bundled CLI (`codexbar`) for scripts and CI (including `codexbar cost --provider codex`, `claude`, or `both` for local cost usage); macOS and Linux CLI builds available.
- WidgetKit widgets for supported providers.
- Optional session quota notifications and weekly-reset confetti.
- Privacy-first: on-device parsing by default; browser cookies are opt-in and reused (no passwords stored).

## Privacy note
Wondering if CodexBar scans your disk? It doesn’t crawl your filesystem; it reads a small set of known locations (browser cookies/local storage, provider config files, local JSONL logs) when the related features are enabled. Provider tokens and token-account settings live in `~/.codexbar/config.json` with restrictive file permissions. See the discussion and audit notes in [issue #12](https://github.com/steipete/CodexBar/issues/12).

## macOS permissions (why they’re needed)
- **Full Disk Access (optional)**: only required to read Safari cookies/local storage for web-based providers. If you don’t grant it, use another supported browser, manual cookies/API keys, OAuth, or CLI/local sources where that provider supports them.
- **Keychain access (prompted by macOS)**:
  - Chromium cookie import needs the browser “Safe Storage” key to decrypt cookies.
  - Claude OAuth bootstrap may read the Claude CLI Keychain item when CodexBar has no usable cached credentials.
  - CodexBar may use Keychain for browser cookie decryption, cached cookie headers, and OAuth/device-flow credentials where those sources require it.
  - **How do I prevent those keychain alerts?**
    - Open **Keychain Access.app** → login keychain → search the prompted item (for Claude OAuth, usually “Claude Code-credentials”).
    - Open the item → **Access Control** → add `Midas.app` under “Always allow access by these applications”.
    - Prefer adding just CodexBar (avoid “Allow all applications” unless you want it wide open).
    - Relaunch CodexBar after saving.
    - Reference screenshot: ![Keychain access control](docs/keychain-allow.png)
  - **How to do the same for the browser?**
    - Find the browser’s “Safe Storage” key (e.g., “Chrome Safe Storage”, “Brave Safe Storage”, “Microsoft Edge Safe Storage”).
    - Open the item → **Access Control** → add `Midas.app` under “Always allow access by these applications”.
    - This removes the prompt when CodexBar decrypts cookies for that browser.
  - **Last resort — stop all Keychain reads entirely**: if "Always Allow" doesn't stick (e.g., macOS resets the ACL after a Chromium update or a `partition_id` reset), open **CodexBar → Settings → Advanced → Keychain access** and enable **Disable Keychain access**. CodexBar will no longer touch the Keychain. Browser-cookie-based providers will be skipped, but Claude/Codex OAuth via the CLI still works (it reads `~/.codex` / `~/.claude` config files, not the Keychain).
- **Files & Folders prompts (folder/volume access)**: CodexBar launches provider CLIs and local probes for some providers. If those helpers read a project directory or external drive, macOS may ask CodexBar for that folder/volume (e.g., Desktop or an external volume). This is driven by the helper’s working directory, not background disk scanning.
- **What we do not request in the background**: no Screen Recording or Accessibility permissions; user-triggered helper actions may ask macOS for Automation permission to open Terminal. No passwords are stored (browser cookies are reused when you opt in).

## Docs
- Providers overview: [docs/providers.md](docs/providers.md)
- Provider authoring: [docs/provider.md](docs/provider.md)
- Issue labeling guide: [docs/ISSUE_LABELING.md](docs/ISSUE_LABELING.md)
- UI & icon notes: [docs/ui.md](docs/ui.md)
- CLI reference: [docs/cli.md](docs/cli.md)
- Configuration: [docs/configuration.md](docs/configuration.md)
- CLI configuration: [docs/cli-configuration.md](docs/cli-configuration.md)
- Widgets: [docs/widgets.md](docs/widgets.md)
- Architecture: [docs/architecture.md](docs/architecture.md)
- Refresh loop: [docs/refresh-loop.md](docs/refresh-loop.md)
- Status polling: [docs/status.md](docs/status.md)
- Sparkle updates: [docs/sparkle.md](docs/sparkle.md)
- Packaging: [docs/packaging.md](docs/packaging.md)
- Development: [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md)
- Release checklist: [docs/RELEASING.md](docs/RELEASING.md)
- Changelog: [CHANGELOG.md](CHANGELOG.md)

## Getting started (dev)
- Clone the repo and open it in Xcode or run the scripts directly.
- Launch once, then toggle providers in Settings → Providers.
- Install/sign in to provider sources you rely on (CLIs, browser cookies, OAuth/device flow, API keys, or local app/config files).
- Optional: set OpenAI cookies (Automatic or Manual) for Codex dashboard extras.

## Build from source
Requires macOS 14+ and Swift 6.2+.

```bash
./Scripts/package_app.sh        # builds Midas.app in-place
CODEXBAR_SIGNING=adhoc ./Scripts/package_app.sh  # ad-hoc signing (no Apple Developer account)
open Midas.app
```

Dev loop:
```bash
./Scripts/compile_and_run.sh
./Scripts/compile_and_run.sh --test  # also run swift test before packaging/relaunching
make check                           # SwiftFormat + SwiftLint
make docs-list                       # list docs with frontmatter summaries
```

CLI install:
```bash
# after installing Midas.app in /Applications
./bin/install-codexbar-cli.sh
```

## Related
- ✂️ [Trimmy](https://github.com/steipete/Trimmy) — “Paste once, run once.” Flatten multi-line shell snippets so they paste and run.
- 🧳 [MCPorter](https://mcporter.dev) — TypeScript toolkit + CLI for Model Context Protocol servers.
- 🧿 [oracle](https://askoracle.dev) — Ask the oracle when you're stuck. Invoke GPT-5 Pro with a custom context and files.

## Looking for a Windows version?
- [Win-CodexBar](https://github.com/Finesssee/Win-CodexBar)

## Linux desktop integration?
- [codexbar-waybar](https://github.com/Marouan-chak/codexbar-waybar) — Waybar custom module + GTK4 popover for Hyprland / Sway / other Wayland compositors, built on top of the bundled Linux CLI.
- [Codexbar GNOME](https://extensions.gnome.org/extension/9841/codexbar/) — GNOME Shell extension that brings CodexBar usage into the desktop panel.
- [noctalia-codex-usage](https://github.com/rayoplateado/noctalia-codex-usage) — Noctalia/Quickshell plugin that shows Codex 5-hour and weekly usage limits, built on top of the bundled Linux CLI.


## Status bar & terminal integration
- [showy-quota](https://github.com/enieuwy/showy-quota) — always-on AI plan quota strips for SketchyBar, tmux, and Zellij (standalone WASM plugin), built on `codexbar serve` / the bundled CLI.

## Credits
Inspired by [ccusage](https://github.com/ryoppippi/ccusage) (MIT), specifically the cost usage tracking.

## License
MIT • Peter Steinberger ([steipete](https://twitter.com/steipete))
