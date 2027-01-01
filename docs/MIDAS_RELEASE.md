# Midas releases

Midas releases belong exclusively to [enzo-prism/midas](https://github.com/enzo-prism/midas/releases).
The inherited `.mac-release.env`, `Scripts/release.sh`, and `Scripts/sign-and-notarize.sh` target
upstream CodexBar and must not be used unchanged to publish this fork.

## 0.63.1 — Grok Build and Bot usage

[0.63.1, build 165](https://github.com/enzo-prism/midas/releases/tag/v0.63.1-midas.1)
ships from `871618ff`. Unified plans show the weekly limit and each product’s share.
After a saved session expires, Midas checks the account before reconnecting.
The widget and history matched the dashboard across eight days, including four idle days.

Strict lint passed across 1,376 files. The underlying code passed 52 XCTest cases and
4,868 Swift Testing cases in batches, including reruns of four suites after timing failures.
The release checkout passed 206 focused tests and the separate Swift and Python large-history
sync test. Checked light and dark fixtures for the shared limit.
The Python and both Linux [hosted jobs](https://github.com/enzo-prism/midas/actions/runs/53189083649)
passed. The macOS job was still running when this was recorded.

Apple accepted submission `81c4ae16-6682-49ab-a454-cf3d0b40ecc4`. The arm64 app and dSYM
share UUID `902CEC98-E6D9-3C13-8DC7-E281357D7A63`. Verified Developer ID, hardened runtime,
stapling, Gatekeeper and both signed feeds through the latest release. The previous
public key verified the archive. All five draft and public downloads matched the originals.
App ZIP SHA-256 `40bc38c2885e7089627ba6f7d942070c5f081da0a69c3628bfcfd2eb39e97d2e`.

Installed the public download after backing up the previous app, history, sync files and
scan caches. All 1,075 installed files and symlinks matched. History passed its integrity
check and the widget refreshed. Site commit `fb84676` illustrates the shared weekly limit.
Both production homepage downloads matched the verified ZIP.
All 73 browser checks passed locally and in production.

## 0.63.0 — Reset calendar

[0.63.0, build 164](https://github.com/enzo-prism/midas/releases/tag/v0.63.0-midas.1)
ships from `07af40aa`. Choose a day to see its upcoming resets in Limits, filter current
allowances at 10% or less, compare matching limits across accounts and pin one to the menu bar.

The clean release checkout passed strict lint across 1,375 files and 125 targeted tests
in 14 suites. All four [hosted checks](https://github.com/enzo-prism/midas/actions/runs/53050474482)
passed, including the macOS Swift suite and sync integration test, the Python job and
the Linux builds and tests for arm64 and x64.

Apple accepted submission `f5c45cff-1d95-4089-a148-fdfe8eadb7bb`. The arm64 app and
dSYM share UUID `38953207-2522-39D2-8EF8-2E9E9C8E18E5`. Verified Developer ID, hardened
runtime, stapling and Gatekeeper. Both signed feeds resolved through the latest release.
The previous app’s public key verified the update signature. All five draft and public
downloads matched the local files. App ZIP SHA-256
`ad0aaf5120ebc0fc05dd3b936bb252b8147cf81c1f810e47c90f8952a50d9066`.

Installed the public download after backing up the previous app, history database, usage sync
and scan caches. All 1,075 installed files and symlinks matched the archive. The app stayed running and
the history integrity check passed. Site commit
`e7e729b` added an interactive reset calendar and Low filter. Both production download links
returned the verified archive. All 72 browser checks passed locally. During deployment the
homepage script briefly returned a 404. Once the live scripts matched the build, all 72
browser checks passed in a fresh production run.

## 0.62.2 — Fewer full rereads

[0.62.2, build 163](https://github.com/enzo-prism/midas/releases/tag/v0.62.2-midas.1)
ships from `d9c666f4`. Midas rereads Codex sessions for a price change only when a model you
used changed price ([PR #29](https://github.com/enzo-prism/midas/pull/29)). Before, any change
in the public price list could make it unpack every archived session, once for the app and
once for sync.

Strict lint found no violations in 1,372 files on the release source. The full suites ran on
the code of `b7bedecb`, which differs from the release only in the changelog, README and
version, and were not repeated. Swift Testing ran 4,828 app tests, including the 20 standalone
ones, and 29 Linux-target tests; two Claude terminal tests failed under parallel load and
passed when rerun alone. The 52 XCTest cases, 125 Python checks and the hub integration test
passed. The hosted macOS job was still running when this was recorded.

Apple accepted submission `be85cf00-7caf-4a1d-ae27-f9fb2883f0ae`. The arm64 app
and dSYM share UUID `57F04CE7-8680-30CA-B6E8-D7454B578B77`. Verified Developer ID,
hardened runtime, stapling, Gatekeeper, both signed feeds and the archive
signature against the previous installed public key. All five downloaded draft
and public files matched the originals. App ZIP SHA-256
`001bafbf3a2d85047ba2435c3a28bb78b46c3e03b65064054ea336aa5a69deb4`.

The draft archive was installed and launched from Applications before publication, after
backing up the history database, usage sync files, scan caches and previous app. It matches
the public archive. The history database passed its integrity check, and a sync upload
completed about a minute after launch. The Codex caches from 0.62.1 were kept and now record
prices for each model used. No archive was seen being unpacked in the first 10 minutes, in
which Midas wrote 457 MB. The price lists had not changed since the last scan, so this did not
yet exercise a price-list change. The managed usage hub was not upgraded or restarted. Site
commit `c95673a` reached production and its download links return the verified archive. All 71
browser checks passed locally and in production.

## 0.62.1 — Quieter sync

[0.62.1, build 162](https://github.com/enzo-prism/midas/releases/tag/v0.62.1-midas.1)
ships from `87e75f04`. Midas waits up to three minutes for the sync hub to confirm an
upload ([PR #27](https://github.com/enzo-prism/midas/pull/27)) and reads a Gemini
transcript again only after it changes
([PR #28](https://github.com/enzo-prism/midas/pull/28)).

Strict lint found no violations in 1,371 files. The 125 Python checks, with none skipped
on Python 3.11, and 52 XCTest cases passed. Swift Testing ran 4,824 app tests and 29
Linux-target tests, and the hub integration test passed separately. Only the opt-in live
Codex check was skipped. These ran on `38ff2b05`, whose files match the release source.
The app total includes 20 standalone tests that the six-group run leaves out; the release
procedure explains how to run them. The hosted jobs were still running when this was recorded.

Apple accepted submission `9d74f447-f4c9-4057-9411-f664bcbad1d3`. The arm64 app
and dSYM share UUID `55686AE1-3DA6-3E59-A97A-6BCEF79B3747`. Verified Developer ID,
hardened runtime, stapling, Gatekeeper, both signed feeds and the archive
signature against the previous installed public key. All five downloaded draft
and public files matched the originals. App ZIP SHA-256
`e7ec07b7fdb5c3f172141f1836392d6459ad6af441385a6d723558ec8e0a4cee`.

The draft archive was installed and launched from Applications before publication, after
backing up the history database, usage sync files and previous app. It matches the public
archive. The history database passed its integrity check, and a sync upload completed
about a minute after launch. The hub scripts did not change, so the managed usage hub was
not upgraded or restarted. Site commit `83ac612` reached production and its download links
return the verified archive. All 71 browser checks passed locally and in production.

## 0.62.0 — Codex subagents count

[0.62.0, build 161](https://github.com/enzo-prism/midas/releases/tag/v0.62.0-midas.1)
ships from `bd4169de`. Codex subagent sessions count toward tokens and estimates, so
earlier days can rise. The first launch rebuilds the Codex cache once. Shared history
events use less memory, and unchanged logs, timestamps and plan history are no longer
processed again. The release also contains the background work fixes from
[PR #25](https://github.com/enzo-prism/midas/pull/25).

Strict lint found no violations in 1,370 files. The 125 Python checks (11 skipped) and
52 XCTest cases passed. Swift Testing ran 4,800 app tests in six parallel groups and 29
Linux-target tests. Two terminal tests failed in the parallel run and passed when rerun
alone. All four hosted jobs passed on `e1f4b8f7`, whose files match the release source.

Apple accepted submission `88a13099-8f3d-4647-87d5-7dcb4b4bbbf0`. The arm64 app
and dSYM share UUID `024329B6-DAAC-333D-8FB3-BBB22A14139A`. Verified Developer ID,
hardened runtime, stapling, Gatekeeper, both signed feeds and the archive
signature against the previous installed public key. All five downloaded draft
and public files matched the originals. App ZIP SHA-256
`644783e741b28169bf423e7eba74567900c0f39551273d0f6c0ed9e5465258fc`.

The draft archive was installed and launched from Applications before publication, after
backing up the history database, usage sync files and previous app. It matches the public
archive. All 172 local subagent sessions appeared in the usage sync scan cache, and the
history database passed its integrity check. The managed usage hub was
upgraded after publication. The first attempt rolled back because building the new indexes
took longer than the 45-second startup window; the second succeeded. No stored page was lost.
Site commit `1668622` reached production and its
download links return the verified archive. All 71 browser checks passed locally. In
production 70 passed and one scroll position check passed on rerun.

## 0.61.1 — One-click menu bar accounts

[0.61.1, build 160](https://github.com/enzo-prism/midas/releases/tag/v0.61.1-midas.1)
ships from `1889e08d`. Choose Change to see every provider and account in one
list and pick one with a click. Settings → Display uses a single picker for
both. Picking an account keeps the Focus style and leaves sign-in unchanged.

Strict lint found no violations in 1,362 files. The 52 XCTest cases passed.
Swift Testing reported 4,796 and 29 tests in the serial run with usage sync
integration. These ran on `82a2f443`, which differs from the release source
only by a temporary preview workflow. Reviewed eight native renders of the
picker and the pinned card in light, dark and accessible appearances using
synthetic accounts. The picker was not clicked through in the installed app,
and the Settings picker was not checked visually. Hosted Linux and Python jobs
passed. The hosted macOS tests were still running when this was recorded.

Apple accepted submission `98ed2823-f0c2-4bdc-8f48-a3a01517a49d`. The arm64 app
and dSYM share UUID `205E6469-4B13-380D-A623-25D0DEAAEE9F`. Verified Developer ID,
hardened runtime, stapling, Gatekeeper, both signed feeds and the archive
signature against the previous installed public key. All five downloaded draft
and public files matched the originals. App ZIP SHA-256
`805f952d25066b7452237e35e75f66415f6f4e4df45542780e51f2db73e65aea`.

The verified public app launched from Applications. History and usage sync
databases were backed up and passed integrity checks before and after
installation. Site commit `05ee129` reached production. Both live download
buttons link to the verified archive. All 70 browser checks passed locally and
in production.

## 0.61.0 — Higgsfield workspace credits

[0.61.0, build 159](https://github.com/enzo-prism/midas/releases/tag/v0.61.0-midas.1)
ships from `f5ed341d`. Enable Higgsfield in Settings → Providers to see
the plan and remaining credits for the workspace selected in the official CLI.
Focus mode shows a compact count. The expanded balance preserves
fractional credits. Account status supplies no allowance or reset time.

Strict lint found no violations in 1,361 files. The 122 Python checks and
52 XCTest cases passed. Swift Testing reported 4,791 and 29 tests in the
serial run with usage sync integration. The opt-in live Codex check was
skipped. Verified light and dark fixtures and compared the installed
helper’s account identity, plan and balance with Higgsfield CLI 1.2.5.
The check submitted no generation. Hosted CI was in progress at publication.

Apple accepted submission `1b035753-e078-467c-8863-fd0cbd894db8`. The arm64 app
and dSYM share UUID `B190EA83-C8D7-3E84-8419-B24C9B738E2F`. Verified Developer ID,
hardened runtime, stapling, Gatekeeper, both signed feeds and the archive
signature against the previous installed public key. All five downloaded draft
and public files matched the originals. App ZIP SHA-256
`f2920732b968e64184e4e16b404f8270f22471e8bd0f1007c19fde0afd185287`.

The verified public app launched from Applications. History and usage sync
databases passed integrity checks before and after installation. Site commit
`2aaa6c9` reached production. Both live download buttons returned the verified
archive. All 70 browser checks passed locally and in production with analytics
intercepted.

## 0.60.0 — Pinned accounts in the menu bar

[0.60.0, build 158](https://github.com/enzo-prism/midas/releases/tag/v0.60.0-midas.1)
ships from `68ef45f1`. Orbit and the segmented meter follow the same account.
The share strip explains estimated API value. Choose Change to pin an account
without changing sign-in. Presentation mode covers the Midas item and panel.
Separate windows, notifications and Legacy icons stay outside its scope.

Verified account pinning, exact session navigation, keyboard return and
selection, expanded provider meters, and masked accessibility output using
synthetic accounts in a native window. Generated 154 native renders. Checked
short screens, first run, light and dark appearance and presentation mode.
Physical VoiceOver, multi-display behavior, live account probes and keeping
the installed popover open across app changes remain unverified.

Strict lint reported zero violations across 1,357 files. All 122 Python tests
and 135 focused Swift checks passed. Both full serial runs with sync integration
passed 52 XCTest cases each. Swift Testing reported 4,785 and 29 tests per run. Only
the opt-in live Codex check was skipped. After the previous release’s hosted
Intel runner hit a Metal assertion in a layout test, `1cd6a033` switched that
test to offscreen measurement. All 13 presentation tests passed locally.
The hosted Intel rerun was pending at publication.

Apple accepted submission `4b418bf9-6312-410f-8ac1-8a305a38ee8f`. The arm64 app
and dSYM share UUID `1306A0DA-E273-3B2B-ACF6-9AD0847700AC`. Verified Developer ID,
hardened runtime, stapling, Gatekeeper, both signed update feeds and the ZIP
signature against the previous installed public key. All five draft and public
assets matched the originals. App ZIP SHA-256
`65f56759ea99527dd63c219a93852e7acd01340eb3b6605da9e9464eb4ebf6e1`.

The public ZIP launched from Applications. History and usage sync databases
passed integrity checks before and after installation. Site commit `f01d73c`
reached production. Both live download links returned the verified archive.
All 66 browser checks passed locally and again on the live website with
analytics collection intercepted.

## 0.59.0 — Pixel crown and daily usage

[0.59.0, build 157](https://github.com/enzo-prism/midas/releases/tag/v0.59.0-midas.1)
ships from `4b77a7b1`. Overview links the selected provider across the daily
chart, reset countdown and quota cards. The share ring remains available.
The panel uses provider artwork alongside neutral meters. Reduce Motion keeps
selection and refill feedback visible without travel.

Verified day and provider pinning, keyboard and accessibility date adjustments,
token mode, detail and return, reset navigation, coverage and Escape in a native
window with synthetic accounts. Generated 112 native renders and checked the
53 provider marks at 1× and 2×. A full VoiceOver walkthrough remains unverified.

Strict lint reported zero violations in 1,351 files. All 122 Python tests and
107 focused Swift checks passed. Two timing-sensitive menu checks failed under
load and passed on rerun. The full serial run with usage sync integration passed
52 XCTest cases and Swift Testing reported 4,777 and 29 tests. Only the opt-in
live account check was skipped.

Apple accepted submission `b74d7909-278a-4aa3-a7b7-3ca9c7b04f45`. The arm64 app
and dSYM share UUID `631EF252-ECF6-333C-AF9C-19EA59828CEA`. Verified Developer ID,
hardened runtime, stapled ticket, Gatekeeper, both signed Sparkle feeds and the
archive signature against the previous release’s public key. All five draft
and public assets matched the originals. App ZIP SHA-256
`a38235a6b8445fe0ee66f704b867f7e1c82ea80ccdb78c83b78b46ce90c38274`.

The public download launched from Applications. The history and usage sync
databases passed integrity checks before and after installation. Site commit
`93e42be` reached production. Both download links resolved to the verified ZIP.
All 66 browser checks passed locally and again on the production site with
analytics collection intercepted.

## 0.58.2 — Brighter charts

[0.58.2, build 156](https://github.com/enzo-prism/midas/releases/tag/v0.58.2-midas.1)
ships from `ad37abce`. The full window uses saturated chart fills and separate
ink for small labels and icons. History keeps earlier bars vivid, highlights
the selected date and adds share bars when the table is wide enough.

The previous release’s hosted Mac check found faint thin strokes at 1× in light
mode. Reproduced locally and corrected the artwork sizing, ink and tile contrast.
The native test now checks all 53 providers at both 1× and 2× on every run.
The focused run passed 102 tests and generated 123 native renders. Reviewed
quarterly dashboards in light and dark mode, narrow layouts and the monochrome
panel. Strict lint reported zero violations in 1,346 files. All 52 XCTest cases
and 122 Python tests passed. Swift Testing reported 4,770 and 29 tests, including
large-history recovery. Only the opt-in live account check was skipped.

Apple accepted submission `74d93d52-f96f-4bba-a5e7-3ba34d7875e3`. The arm64 app
and dSYM share UUID `F7C6EF11-ECA6-3C95-A6BA-4832CC2198D2`. Developer ID, hardened
runtime, Gatekeeper, ticket and both signed Sparkle feeds verified. All five draft
and public assets matched the originals. The app ZIP verified against the prior
release’s public key. Its SHA-256 is
`3be57a7744d2a3f662d3b10aaafd20c0dbdd980f1148be62655c668050836686`.

The published app launched from Applications. History passed integrity checks
before and after installation. Site commit `2a117ea` reached production. Both
download buttons resolved to the verified archive. All 50 local and 46 live checks
passed. The live run excluded analytics.

## 0.58.1 — Adaptive provider icons

[0.58.1, build 155](https://github.com/enzo-prism/midas/releases/tag/v0.58.1-midas.1)
ships from `5bedb10c`. Monochrome marks follow the active appearance across the
panel, setup and settings. Detailed tiles retain provider colors. Grok Bot keeps
its two-tone artwork with an adaptive outline.

The focused run passed 101 tests and produced 127 native renders. The icon test
checks all 53 providers at three sizes against their rendered backgrounds while
one window switches appearances, including both increased-contrast modes.
Strict lint reported zero violations in 1,346 files. All 52 XCTest cases and
122 Python tests passed. Swift Testing reported 4,769 and 29 tests, including
the large-history recovery integration. Only the opt-in live account check was
skipped.

Apple accepted submission `445467cb-0082-4ce4-a151-786f2c3db933`. The arm64 app
and dSYM share UUID `05DA0B67-BA61-3948-9307-F1F19F2F41BA`. Developer ID, hardened
runtime, Gatekeeper, ticket and both signed Sparkle feeds verified. All five draft
and public assets matched the originals. The app ZIP verified against the prior
release’s public key. Its SHA-256 is
`89be317a807a3e4a3d44f55041d3bcf94d1ae946195ae09ceec8343b8c4f532e`.

The published app launched from Applications. History passed integrity checks
before and after installation. Site commit `b758fce` reached production and both
download buttons resolved to the verified archive. All 50 local and 46 live checks passed.
The live run excluded analytics.

## 0.58.0 — Color by provider

[0.58.0, build 154](https://github.com/enzo-prism/midas/releases/tag/v0.58.0-midas.1)
ships from `f8835c85`. The full window tracks providers by color across estimates,
capacity and history. The status panel retains its monochrome appearance.

The focused run passed 105 tests and generated 116 native renders. Reviewed light,
dark, increased-contrast, wide and narrow fixtures. Tests cover provider contrast,
ring selection, panel color isolation and reporting-day gaps. Strict lint reported
zero violations in 1,345 files. All 52 XCTest cases and 122 Python tests passed.
The Swift Testing runs reported 4,768 and 29 tests, including large-history recovery.
Only the opt-in live account check was skipped.

Apple accepted submission `7c83f635-4e3c-4462-a907-46cf0f69091a`. The arm64 app and
dSYM share UUID `BA202312-D8B6-3074-82B0-CC55C241A3B7`. Developer ID, hardened
runtime, Gatekeeper, ticket and both signed Sparkle feeds verified. All five draft
and public assets matched the originals. The app ZIP verified against the prior
release’s public key. Its SHA-256 is
`d062713353c6c0370898c779dfcd48e79810d238e0f0ed1af1de3463f69357cb`.

The published app launched from Applications. Local history passed integrity checks
before and after installation. Site commit `531c2fc` reached production. All 50
local and 46 live checks passed. The live run excluded analytics. Both download
buttons linked to the verified archive.

## 0.57.1 — Crown and controls

[0.57.1, build 153](https://github.com/enzo-prism/midas/releases/tag/v0.57.1-midas.1)
ships from `46e17dba`. The panel and sidebar crowns glint on entry and hover.
Reduce Motion leaves the controls still and preserves contrast feedback.

Reviewed native renders in both appearances and captured the crown through open,
hover, press and release. Strict lint reported zero violations in 1,343 files.
All 52 XCTest cases and 122 Python tests passed. The Swift Testing runs reported
4,764 and 29 tests, including the large-history integration. Only the opt-in live
account check was skipped.

Apple accepted submission `2adfcfc1-9255-43ff-8d4c-81ef57b8e1a6`. The arm64 app and
dSYM share UUID `A8F57D2F-895B-3E42-9EA2-8FE0C7172D05`. Developer ID, hardened
runtime, Gatekeeper, ticket and both signed Sparkle feeds verified. All five draft
and public assets matched the originals. The app ZIP verified against the prior
release’s public key. Its SHA-256 is
`e9b32b6790ac379a87d364d4cbfb570ea37e7ee871827b6a3194cab3084e6ccb`.

The published app launched from Applications. Local history passed integrity checks
before and after installation. Site commit `cd8c064` reached production. All 50
local and 46 live checks passed. The live run excluded analytics. Both download
buttons linked to the verified archive.

## 0.57.0 — Monochrome and Liquid Glass

[0.57.0, build 152](https://github.com/enzo-prism/midas/releases/tag/v0.57.0-midas.1)
ships from `166214b7`. The panel and Overview use monochrome typography, capacity bars,
and a shared provider ring. Navigation uses Liquid Glass on macOS 26, with solid controls
on earlier systems and when Reduce Transparency is enabled.

Native fixtures produced 108 renders including compact and wide windows. The focused
run passed 91 tests. Lint reported zero violations in 1,342 files. All 52 XCTest cases,
29 Linux compatibility cases on this Mac, and 122 Python tests passed. The first
4,761-test Swift Testing run missed one synthetic watchdog stall. All six watchdog
tests passed three times in isolation. The identical 4,761-test bundle passed on rerun,
including large-history recovery. Only the live account probe was skipped.

Apple accepted submission `dfd81603-ce6a-44a0-83e8-f7c60729af2c`. The arm64 app and
dSYM share UUID `ADBBBBDE-B2DB-3F16-AD43-E8A04F8DC54B`.
Developer ID, hardened runtime, Gatekeeper, the notarization ticket, and both signed
Sparkle feeds verified. All five draft and public assets matched the originals.
The archive verified against the prior release’s public key. Its SHA-256 is
`027da360065d4d9908c2999cf36dc63b9db6fe2ef1f2866d719415c3345b6777`.

The published app launched from Applications. Local history passed integrity checks
before and after installation. Site commit `917af54` reached production. All 50 local
and 46 live site checks passed. The live run excluded analytics. Both live download
buttons linked to the verified archive.

## 0.56.1 — Grok Bot identity

[0.56.1, build 151](https://github.com/enzo-prism/midas/releases/tag/v0.56.1-midas.1)
ships from `6e5ec1e9`. Midas displays Grok Bot for the existing `cursor` connection.
The installed icon matched the signed Grok Bot 1.11.1 app asset byte for byte. The
monochrome mark uses the official product page’s paths. The Grok provider stays separate.

Local lint reported zero violations across 1,342 files. All 221 focused tests passed.
The full run passed 52 XCTest cases and two Swift Testing runs listing 4,790 tests,
including the large-history integration. Only the live account probe was skipped.
All 122 Python tests passed. Native previews covered both appearances and compact layouts.

Apple accepted submission `049719c2-8b55-4d4d-add7-24dd73c65285`. The arm64 executable
and dSYM share UUID `18FF54E0-6931-3BE7-8235-218476A1D78E`. The Developer ID, hardened
runtime, ticket, Gatekeeper assessment and both Sparkle feeds verified. All five draft
and public assets matched the originals. The ZIP signature verified with the previous
release’s Sparkle public key. The app ZIP SHA-256 is
`a5e4221ac1255b803c4d22a8e22186e82f4cfc38866ecfb5af0a5b2be9c257be`.

The public app launched from Applications. The local history database passed read-only
integrity checks before and after installation.
Site commit `6717e4e` reached production. All 50 local and 46 live browser tests passed.
Live tests excluded analytics. Both download buttons served the verified ZIP, and the
demo icon matched the app asset.

## 0.56.0 — A new Overview and provider breakdown

[0.56.0, build 150](https://github.com/enzo-prism/midas/releases/tag/v0.56.0-midas.1)
ships from `b1d17b7c`. The menu bar panel and Overview show how providers contribute
to estimated API value. The chart requires matching currencies and periods. Billed
charges stay separate.

Local lint reported zero violations across 1,342 files. The final test run passed
52 XCTest cases and two Swift Testing runs listing 4,790 tests, including the large
history integration. The live account probe was the only skip. All 122 Python tests
passed. Native fixtures produced 88 renders including narrow windows, light and dark
appearance, and accessibility settings.

Apple accepted submission `f3c6a7a8-e9d8-40ca-a825-ecfa1804c430`. The arm64 executable
and dSYM share UUID `29F1ABB4-C9A1-3AF6-966E-C59B9754286B`. The Developer ID, hardened
runtime, ticket, Gatekeeper assessment, and both signed Sparkle feeds verified.
The draft and public copies of all five assets matched the originals. The archive
verified against the previous release’s public key. The app ZIP SHA-256 is
`8ca2b9ed1a0a974222de2727c623206813096639e4b03ee43a5a0cae033cf375`.

The verified public app launched from Applications and passed signature verification.
Local history passed read-only integrity checks before and after the update.
Website commit `0db2ffe` reached production. All 50 local browser tests and 46 live
tests passed. The live run excluded analytics. Both download buttons on midas-ai.dev
linked to the same verified archive.

## 0.55.0 — Account limits and daily comparisons

[0.55.0, build 149](https://github.com/enzo-prism/midas/releases/tag/v0.55.0-midas.1)
ships from `e4caed79`. Limits sorts account windows by next reset or remaining percentage.
Monthly history filters by provider and compares weeks or months day by day.
Partial token totals no longer drive percentage changes or forecasts.

Local verification covered 1,341 files with zero lint violations. Two Swift test runs
listed 4,788 tests in total, with two gated skips. The large-history integration then
passed separately with two 75,000-record histories, a lost commit response, and cache
restore. The live account probe stayed off. All 122 Python tests passed. Native fixtures
covered light and dark appearance, narrow windows, and accessibility settings.

Apple accepted submission `6af6ff13-4cd5-4fd9-adc4-9a276a90a866`. The arm64 executable and
dSYM share UUID `A6CA7A7E-8644-3B60-A559-95A01AEB67DF`. Developer ID, hardened runtime,
notarization ticket, Gatekeeper, and both Sparkle feeds verified. All five draft and
public assets matched the originals. The archive signature verified against the public
key in the prior release. The app ZIP SHA-256 is
`5974776276bf2649ba0c31d9ca6fad6334d5f390ab66173a814f857d541f9449`.

The public bundle launched from Applications and passed signature verification again.
The local history database passed read-only integrity checks before and after installation.
Site commit `e02bbf5` reached production on midas-ai.dev. All 50 local browser tests and
46 production tests passed. The production run excluded analytics. Both live download
buttons pointed to the same verified archive.

## 0.54.0 — Usage dashboard and local history

[0.54.0, build 148](https://github.com/enzo-prism/midas/releases/tag/v0.54.0-midas.1)
ships from `4819e8d9`. See [setup](MIDAS_SETUP.md#comparing-months) for comparison
rules, source coverage, local attribution, retention, and encrypted backup behavior.

The final source passed `make check` with zero lint violations across 1,336 files.
Two serial Swift runs succeeded. The full suite listed 4,780 tests, with 4,778 executed
and two gated tests skipped per run. We then ran the large-history integration separately
with the shipped Python 3.12 runtime. It passed with two 75,000-record histories, a lost
commit response, and cache restore. The live Codex account probe stayed off.
The standalone Python suite passed 111 tests with 11 skips. A separate focused run
passed 262 tests with the large integration initially gated. Native fixtures covered light and dark appearance,
the narrow dashboard, monthly table, plan entry, and archive settings.

Apple accepted submission `9e55dcb9-698c-489d-b948-be4936b57337`. The arm64 executable and dSYM
share UUID `607DE201-4529-3DBD-9A02-ED638811FA5F`. Developer ID, hardened runtime, ticket,
Gatekeeper, and Sparkle signatures verified. All five draft and unauthenticated public assets
matched local files, including both signed XML feeds through their latest URLs.
The app ZIP SHA-256 is `995c886633d5f2deda00ba99a3c35081a2b407ca625469bac15e2965fd492cc7`.

The Mac Studio runs the verified public bundle from Applications. A read-only SQLite
integrity check passed. Daily token counts and estimates for the full widget overlap
matched the local archive. Keep checking the overlap after sync and account changes.
Site commit `2b7340b` reached production on midas-ai.dev. All 50 local and 46 production
browser tests passed. Production excluded the analytics spec. The live link delivered the
same signed archive.

## 0.53.0 — Monthly usage across providers

[0.53.0, build 147](https://github.com/enzo-prism/midas/releases/tag/v0.53.0-midas.1)
ships from `e5bff438`. Monthly history combines recorded tokens and estimated API spend across
providers, compares the current month through matching days, and flags gaps and missing pricing.
The provider view adds calendar-month filtering and lazy daily rows.

Local verification included light, dark, and narrow native fixtures, expanding and collapsing
months, and switching metrics. All 4,767 Swift tests passed serially after a timing-sensitive
animation failure in parallel. The release rerun passed 101 focused tests and `make check`.

Apple accepted submission `8131acb7-4e08-4ce8-b63e-07a14747b1bd`. The executable and dSYM share arm64
UUID `C660FD0F-2071-3CB7-8C2D-1B99676B4349`. Developer ID, stapling, Gatekeeper, and the Sparkle key
and signatures verified. Draft and unauthenticated public downloads matched all local checksums.
Both latest feeds matched their signed originals. The app archive SHA-256 is
`f7cc89ad647328d2fc32514a16dce645d19ceff0013a92e42dd64b455106a98d`.

The Mac Studio runs the verified public bundle in Applications. The previous 0.52.2 installation
and three 0.52.1 build copies went to the Trash. Site commit `1a7888d` reached production on
midas-ai.dev. All 50 local browser tests passed after isolating the development analytics script.
The 46 production checks excluded the analytics spec. The live download matched the signed ZIP.

## 0.52.2 changes: Reliable Gemini rolling usage

Gemini usage could drop its rolling 5-hour and weekly pools or fall back to fake 100%-left model rows
whenever `RetrieveUserQuotaSummary` hit a transient hiccup, remote OAuth fallback returned only
model-level quotas (or an unconsumed `cloudcode-pa` response while `daily-cloudcode-pa` held real
usage), `agy` 1.5.25 printed its transient `"Signing in..."` banner before silent login completed, or
Antigravity desktop was closed for more than two refreshes.

Desktop Antigravity probing now tries local `hub_*.json` descriptors newest-first and retries
`RetrieveUserQuotaSummary` once on transient failures. Remote OAuth fallback prefers `paidTier` plan
names (`Google AI Pro`) and checks `daily-cloudcode-pa` before settling for unconsumed full quotas.
`agy` CLI probing ignores the transient `"Signing in..."` startup banner unless `"Select login
method:"` appears. `UsageStore` now persists the last matching Gemini snapshot to
`~/Library/Application Support/Midas/gemini-snapshot.json` (mode `0600`) for cold launches, retains
unexpired 5-hour and weekly rolling windows across partial model-only refreshes (guarded by Google
account and expiry, without fabricating history samples), and preserves last-known Gemini usage across
non-mismatch errors while Antigravity is closed. This release also ships the earlier `main` changes
since 0.52.1: combined spend sharing with the menu bar and companion feed (`a2d1077d`, `37b6d4f6`)
and Gemini connection, usage-sync, and utilization-history improvements (`af4487c5`).

The binary identifies source `77e8d5c3` on `main`. `make check` passed with zero violations across
1,317 files (0/1,318 requiring formatting). The focused Gemini/Antigravity/Z.ai suite passed 245 tests
in 16 suites; the full suite ran 4,726 tests and the 3 timing-sensitive parallel-load suites
(`ClaudeOAuthCredentialsStoreSecurityCLITests`, `PathBuilderTests`, `StatusItemAnimationSignatureTests`)
passed 60/60 when rerun in isolation.

Apple notarization `1266c2f3-caaf-40cf-bc29-282fea1bfda5` was Accepted. The app and dSYM share arm64
UUID `8B5288C1-C156-3376-91FD-386B5EBFBD1E`. Deep strict signing, stapling, Gatekeeper, archive
signing, and both signed XML feeds passed (with the Keychain Sparkle public key matching
`SUPublicEDKey`). Archive SHA-256:
`985524fdffd4d8b626f81e1eb519b313dd6f63725e96ed4d8bf16f5e4263920b`.

Downloaded draft assets, anonymous public assets, and both actual `/releases/latest/download/` feeds
matched `SHA256SUMS.txt` before the website was updated. Published as
[`v0.52.2-midas.1`](https://github.com/enzo-prism/midas/releases/tag/v0.52.2-midas.1). The public
bundle is installed and running at `/Applications/Midas.app` on the Mac Studio (writing live
`gemini-snapshot.json` with `Google AI Pro` 5-hour and weekly rolling pools); 0.52.1 (build 145) was
moved to the Trash and temporary staging files were removed. Website source `20e5b17` reached
production on `midas-ai.dev`. All 50 local and 39 production browser checks passed (the analytics spec
was skipped in production), and the live download link retrieves the exact archive above.

## 0.52.1 changes: ElevenLabs stays signed in

The ElevenLabs CLI deletes its Keychain login whenever a token refresh is rejected, and a refresh
token works once. On the Mac Studio the app, `CodexBarCLI usage --provider all` from the midas-web
collector, and the collector's own direct `elevenlabs` calls all ran the CLI every few minutes, so
the session expired into a refresh race and the login disappeared within a day. Midas could also
cancel a CLI run mid-refresh when a newer refresh replaced it.

ElevenLabs and Suno CLI runs now take an exclusive `flock` on
`~/Library/Caches/Midas/locks/<cli>.lock` (`ProviderCLIRunLock`) and run in a detached task, so a
cancelled refresh never kills the CLI; the ElevenLabs CLI timeout is 60 seconds. The midas-web
collector (`enzo-prism/midas-web` `574bc90`, installed in `~/.config/midas-web`) takes the same
lock through `perl` for its direct ElevenLabs and Suno calls; a Swift test runs that exact command
against `ProviderCLIRunLock`.

The binary identifies source `d87f113b` on `main`. `make check` passed with zero violations across
1,314 files. The full suite ran 4,716 tests at a load average near 160; the only failures were the
main-thread hang watchdog and a merged-icon animation test, and both suites (12 tests) passed when
rerun alone.

Apple notarization `ed9422e6-4bbe-4063-a99e-65f214858d77` was Accepted. The app and dSYM share
arm64 UUID `B89919B1-D8D5-3CE4-B1FB-ACC6D4396F37`. Deep strict signing, stapling, Gatekeeper,
archive signing, and both signed XML feeds passed. Archive SHA-256:
`9445505e10c2f278078cc761d543546353036580f387720a6e99680d75259bdf`.

Downloaded draft assets, anonymous public assets, and both actual `/releases/latest/download/`
feeds matched the prepared checksums before the website was updated. Published as
[`v0.52.1-midas.1`](https://github.com/enzo-prism/midas/releases/tag/v0.52.1-midas.1). The public
bundle is installed and running at `/Applications/Midas.app` on the Mac Studio; 0.52.0 and the
repo-root package were moved to the Trash. Website source `98ac480` reached production on
`midas-ai.dev`. All 50 local and 39 production browser checks passed (the analytics spec was
skipped in production), and the live download link retrieves the archive above.

## 0.52.0 changes: Suno usage and ElevenLabs without an API key

**ElevenLabs** gains a `CLI` source that reads `elevenlabs user subscription get --format json`
from the signed-in official ElevenLabs CLI, so no API key is needed. `Auto` tries a saved key first
and falls back to the CLI when there is none or it is rejected. The CLI runs with API-key variables
removed; an expired OAuth session (exit 2, 401 JSON) shows as signed out. See `docs/elevenlabs.md`.

**Suno** is a new provider (off by default) that reads `suno credits --json --no-browser --quiet`:
monthly credits with the renewal date, downloads used, plan, and top-up credits. See `docs/suno.md`.
Credit-count providers now show "used / limit credits" beside the reset time.

The release also carries the Gemini fixes first shipped privately as 0.51.1 (build 143): Gemini
sign-in on Antigravity 2.34+ and Gemini rolling limits (`c46880fe`).

The binary identifies source `f38797b7` on `main` (merge `672d4fab`). `make check` passed. The new
ElevenLabs CLI, Suno, and count-detail menu tests passed; the full suite ran while the Mac Studio
load average was 57–116, and the only failures were timing-sensitive tests (path builder,
subprocess runner, Codex login, Antigravity, status menu, Claude OAuth security CLI, hang
watchdog) that all passed when rerun in isolation.

Apple notarization `e1b7c7fa-2b26-4147-a433-be5e8da45dd1` was Accepted. The app and dSYM share
arm64 UUID `5AD6EF3B-DDA3-3F02-8D51-2CCAA5A226EF`. Deep strict signing, stapling, Gatekeeper,
archive signing, and both signed XML feeds passed. Archive SHA-256:
`9a78fb0850aca0e2696e66bd2c6d0b628bdb57fd75ddc465b91b2d7f4ebba564`.

Downloaded draft assets, anonymous public assets, and both actual `/releases/latest/download/`
feeds matched the prepared checksums before the website was updated. Published as
[`v0.52.0-midas.1`](https://github.com/enzo-prism/midas/releases/tag/v0.52.0-midas.1). The public
bundle is installed and running at `/Applications/Midas.app` on the Mac Studio with ElevenLabs and
Suno enabled, and the 0.51.1 builds 142 and 143 plus the repo-root package were moved to the Trash.
Website source `7b1d23d` reached production on `midas-ai.dev`. All 43 local and 39 production
browser checks passed (the analytics spec was skipped in production), and the live download link
retrieves the archive above.

## 0.51.0 changes: Gemini provider and local Gemini spend

Midas now supports **Gemini** as a first-class provider with Google account pinning
(`accountEmail` / `CODEXBAR_GEMINI_ACCOUNT_EMAIL`), multi-source fallback (`Gemini CLI`,
Antigravity desktop local probe, Google OAuth remote API, and `agy` CLI), Gemini-only quota
siloing (rolling 5-hour and 7-day weekly limits plus deduplicated per-model rows in details),
full-color Gemini branding, and local Gemini API-equivalent spend estimates from Antigravity
conversation transcripts priced via `models.dev` Google Gemini rates (with released Gemini 2.5
fallbacks). See `docs/gemini.md`.

The binary identifies source `b927572d` on `main`. `make check` passed with zero violations across
1,303 files, and the focused Gemini, Midas, Cost, and CLI Swift suites (689 tests across 88 suites)
passed.

Apple notarization `41af681e-cc69-41ec-82df-73df4d69dfc5` was Accepted. The app and dSYM share
arm64 UUID `08552456-F687-3882-AE74-DF196B5A9412`. Deep strict signing, stapling, Gatekeeper,
archive signing, and both signed XML feeds passed. Archive SHA-256:
`db68f43b5c0fad18e4f6e46302eb371dfe9be48b147317bc9fa9028fe8ecdd08`.

Downloaded draft assets, anonymous public assets, and both actual `/releases/latest/download/`
feeds matched the prepared checksums before the website was updated. Published as
[`v0.51.0-midas.1`](https://github.com/enzo-prism/midas/releases/tag/v0.51.0-midas.1). The public
bundle is installed and running at `/Applications/Midas.app` on the Mac Studio, and stale local
Midas app copies were removed. Website source `c43e200` reached production on `midas-ai.dev`. All
25 local and 25 production browser checks passed, and the live download link retrieves the archive
above.

## 0.50.1 changes: Cursor spend on unified plans

Cursor stopped writing unified-plan usage to `get-filtered-usage-events` on 2026-10-13, so the
30-day Cursor figure had fallen to $0.17 (three requests). Midas now reads the dashboard's v2 feed
(`v2/usage-status`, `v2/query-daily-usage`): tokens and billed cost per day are exact, and
plan-included usage is valued at the current week's rate per included token, an estimate for
earlier days. The daily query accepts at most 31 days and intermittently answers 500, so it is read
in 30-day windows with retries, and a unified account never falls back to the usage-events list.
See `docs/cursor.md`. Merged as [PR #22](https://github.com/enzo-prism/midas/pull/22).

Before publication the signed build was run on the Mac Studio: its own Cursor snapshot moved from
$0.17 and 167,681 tokens to $2,693.31 and 7.08B tokens over 26 active days, with $27.41 billed.
The first candidate (`80952fde`) still showed $0.17 because the unwindowed daily query hit a 500;
it was never published.

The binary identifies source `9d1851ea`, which `main` was fast-forwarded to. `make check` passed
with zero violations. The full Swift suite ran 4,672 app tests and 29 collector tests; the only
failure was the timing-sensitive `StatusItemAnimationSignatureTests`, which passed in an isolated
rerun. The Cursor and cost-fetcher suites (161 tests) passed on the final commit.

Apple notarization `6025902c-25d1-4f27-a8fc-cb1acfc89be0` was Accepted. The app and dSYM share
arm64 UUID `9425E168-EA36-3F88-8CA1-255094F8E2F7`. Deep strict signing, stapling, Gatekeeper,
archive signing, and both signed XML feeds passed. Archive SHA-256:
`48ef2cea93f19302cf7bcfa7b09a2c1c8ea1fbeb0b3d803ad76ced6166d37da7`.

Downloaded draft assets, anonymous public assets, and both actual `/releases/latest/download/`
feeds matched the prepared checksums before the website was updated. Published as
[`v0.50.1-midas.1`](https://github.com/enzo-prism/midas/releases/tag/v0.50.1-midas.1). The public
bundle is installed and running at `/Applications/Midas.app` on the Mac Studio; its binary matches
the public archive. Website source `2fc3f87` reached production on `midas-ai.dev`. All 23 local and
23 production browser checks passed, and the live download link retrieves the archive above.

## 0.50.0 changes: Claude limit resets, Cursor weekly pool, Codex spend accuracy

Claude's usage response carries saved limit resets when asked for them (`?cedar_ember=1`). Midas
now shows how many are available, which limit each refills, and when they expire, plus
usage-credit state, usage by product, and Fable's share of the week. Saved resets are never cached
or synced. On Cursor's unified plans (2026-10-12) the shared weekly pool is the headline limit and
Orbit ring; the monthly total, which always read 100% left, is hidden. Codex spend prices Fast
usage from each rollout's `thread_settings_applied` tier and reads compressed rollouts
(`.jsonl.zst`) with a bundled zstd decoder (facebook/zstd 1.5.7, BSD; its license ships in
`Contents/Resources/ThirdPartyLicenses`). All changes merged as
[PR #21](https://github.com/enzo-prism/midas/pull/21).

Live readings before publication, on the Mac Studio: Claude showed 3 available resets with the
kinds and expiries claude.ai listed; Cursor showed the weekly pool with the dashboard's reset;
the 30-day Codex estimate moved from $919.04 to $1,415.55 (Fast pricing, then 26 compressed
rollouts). Known gap: Codex subagent rollouts share their parent's `session_id` and are still
dropped as already-seen sessions.

The binary identifies source `6d8bf07c`, which `main` was fast-forwarded to. `make check` passed
with zero violations. The full Swift suite ran 4,666 app tests and 29 collector tests on a heavily
loaded machine (load average above 60); the only failures were the timing-sensitive
`PathBuilderTests` and `StatusItemAnimationSignatureTests`, which passed in isolated reruns. Linux
CLI builds and the usage-sync Python checks passed in CI; the macOS `lint-build-test` job was still
queued when the release was published.

Apple notarization `1fc6d903-b467-4a81-9371-d25e48b8c0f0` was Accepted. The app and dSYM share
arm64 UUID `61B47F3E-0FDC-3CD0-8BF2-477B1CE03502`. Deep strict signing, stapling, Gatekeeper,
archive signing, and both signed XML feeds passed. Archive SHA-256:
`4d061cf18587bd19170f25638ece8cd8498fb253b755a7c8eb92df2fca2fd76a`.

Downloaded draft assets, anonymous public assets, and both actual `/releases/latest/download/`
feeds matched the prepared checksums before the website was updated. Published as
[`v0.50.0-midas.1`](https://github.com/enzo-prism/midas/releases/tag/v0.50.0-midas.1). The public
bundle is installed and running at `/Applications/Midas.app` on the Mac Studio; its binary matches
the public archive. Website source `0b4b652` reached production on `midas-ai.dev`. All 23 local and
23 production browser checks passed, and the live download link retrieves the archive above.

## 0.49.5 changes: Claude Ultra limits and available Codex resets

Verified Claude Ultra accounts (formerly Max 20x) have had no 5-hour limit since October 30,
2026. They now show only the weekly limit, with a note explaining why; the same applies whenever
Claude reports no 5-hour window ([PR #18](https://github.com/enzo-prism/midas/pull/18)).

Codex reset credits again headline the available count. OpenAI reports
`applicable_available_count` as 0 whenever no limit needs a reset, so the 0.49.3 headline read
"0 usable now" for accounts holding available credits. Two connected accounts held two and one
available credits while showing zero. The row now reads "2 available", appends "· N usable now"
only when OpenAI reports a positive applicable count, and the tooltip states applicability
([PR #20](https://github.com/enzo-prism/midas/pull/20)). Test UserDefaults suites no longer
write into `~/Library/Preferences` ([PR #19](https://github.com/enzo-prism/midas/pull/19)).

The binary identifies source `fe38f9fb` (PRs #18, #19, and #20 merged into `main`). On the
merged tree, the full Swift suite ran 4,648 app tests and 29 collector tests twice. The first run
failed only `ClaudeOAuthKeychainAccessGateTests`, which reads process-global state; the second run
failed only the known timing-sensitive `StatusItemAnimationSignatureTests`. The keychain suite
passed three isolated reruns. `make check` passed with zero violations.

Apple notarization `8b4cbf4e-d2ec-44cd-a7ae-7e2f2a051813` was Accepted. The app and dSYM share
arm64 UUID `19E46891-951B-3FB3-B69E-6AE79E1E2324`. Deep strict signing, stapling, Gatekeeper,
archive signing, both signed XML feeds, and the embedded Midas public-key match passed. Archive
SHA-256: `e9897b22c264a42efd706b6853e052d0294cff5f8c15bf12184d3c308278ee5b`.

Downloaded draft assets, anonymous public assets, and both actual `/releases/latest/download/`
feeds matched the prepared checksums before the website was updated. Published as
[`v0.49.5-midas.1`](https://github.com/enzo-prism/midas/releases/tag/v0.49.5-midas.1). The public
bundle is installed and running at `/Applications/Midas.app` on the Mac Studio; its binary matches
the public archive. Website source `072cffc` reached production Ready as
`dpl_BhbxUberV31A9RgRVx83KCqphSYL` on `midas-ai.dev`. All 23 local and 23 production browser
checks passed, and the live download link retrieves the archive above.

## 0.49.4 changes: editable account labels

Saved Codex and other provider accounts now have a permanent **Settings → Providers → Account
labels** editor. Names save automatically, Reset restores the default, and single saved accounts
can display a custom label. Explicit duplicate labels are preserved; automatic names still
use identity-based disambiguation. Privacy mode hides both account identities and custom names.
Aliases remain local preferences and do not change credentials, account IDs, quotas, or usage history.

The binary identifies source `7f79af04`. The full Swift test run passed 4,632 app cases and 29
collector cases; the additional single-account accessibility regression passed with its focused
suite. `make check` passed. Native Codex settings verified editing, persistent storage, and Reset
against the installed production-identity bundle. Usage sync remained healthy across five histories.

Apple notarization `0fbbc6e3-29f8-4062-b35c-8721e4e09cb6` was Accepted. The app and dSYM share arm64 UUID
`6FD93B82-AC1E-3972-9EC2-FEFDECE51B0B`. Deep strict signing, stapling, Gatekeeper, archive signing, both signed XML feeds,
and the embedded Midas public-key match passed. Archive SHA-256:
`309232f7edc88376201fb72d3aaf36a48a71573fd051c834c0bd7a3fa9c309af`.

Anonymous public archives and both actual `/releases/latest/download/` feeds matched the
prepared checksums before the website version and download links were updated. Published as
[`v0.49.4-midas.1`](https://github.com/enzo-prism/midas/releases/tag/v0.49.4-midas.1).

Website source `c75bcb9` reached production Ready as
`dpl_HvqtUXhm4VpbiWcogECv8FF4jtbv` on `midas-ai.dev`. All 21 local and 21 production browser
checks passed, including the updated search/social metadata and structured app data. The legacy
site host redirects with HTTP 308; a missing route returns HTTP 404.

## 0.49.3 changes: reset applicability and account scope

Codex now preserves both unused reset inventory (`available_count`) and current applicability
(`applicable_available_count`). The former headline discarded applicability and called unused
inventory "Banked resets" / "available". A live account returned one unused monthly credit but
zero applicable credits. The row now says "Reset credits: 0 usable now", retains the unused
inventory and expiry in its details, and shows "unused" when applicability is unknown.
Old cached snapshots remain readable without inventing current applicability.

The compact overview, alternate overview, and provider detail keep quota, reset state, identity,
and stale warnings scoped to the same Codex account. Aggregate spend remains provider-level.
The exact binary identifies source `812055164`. The canonical suite passed 4,637 Swift Testing
cases and 52 XCTest cases in 45 bounded groups, with no failures or timeouts. Strict lint and
synthetic light/dark native fixtures passed. An earlier aggregate run had contention-related
timing failures; the final grouped run passed every suite.

Apple notarization submission `4d5b999c-8ac1-4158-8eab-d821d09a5c8f` was Accepted. The app and
dSYM share arm64 UUID `1506B7BE-299A-3592-9D43-43F80628C885`. Deep strict signatures, stapling,
and Gatekeeper checks passed. The archive and both XML feeds verify with the Midas signing
account, whose public key matches the app's embedded key. Downloaded draft assets, anonymous
public assets, and both actual latest-feed URLs match the prepared checksums.
Archive SHA-256: `0b815deb70e855320548aff00c940f85d33ed0a1fde027b0f98cbc9ade90d867`.

The public bundle is installed and running at `/Applications/Midas.app`. Fresh app-written
snapshots retain unused/applicable counts separately, including one unused and zero applicable
for the reported account. Two superseded 0.49.2 bundles and three temporary bundles were moved
to recoverable Trash. App data, source, signed release archives, and matching debug symbols remain.

Website commit `fa9eda9` reached production Ready as `dpl_GkgmDq6fKGASW4XBky4RvyijK5Sr`.
All 18 production browser checks passed at `midas-ai.dev`; both live download links retrieve
the verified archive. Remote CI for the source commit is tracked separately in
[run 40463754139](https://github.com/enzo-prism/midas/actions/runs/40463754139).

## 0.49.2 changes: exhausted Meta plans

Version 0.49.2 (build 134) fixes the Meta card reading "100% left" while dev.meta.ai reported the
weekly limit used up. On an exhausted plan Meta answers the probe turn with HTTP 429, and `muse serve`
publishes no usage; Midas now parses the "Subscription quota exhausted … resets at <ISO time>" reason
into a blocked reading (both windows fully used until that time) instead of falling back to the
local busiest-day heuristic. Launch-time cache pruning now keeps `meta-subscription-usage-v1.json`
and `zai-model-usage-v1.json`. Failed probes record `lastFailureAt` and back off for the cache
interval, resuming the stored probe session instead of opening a new Muse session per refresh.
Meta/cache tests (67) and the Meta|Zai|CostUsage|Midas sweep (856) pass; strict lint passes.
A live check against the exhausted account returned both windows 100% used with Meta's reset time
and made no further probe on rerun. The exact binary identifies source `5364b1456`.

Apple notarization submission `4b7a3687-e3de-46d1-813b-6eb06508f963` was Accepted. The app and
dSYM share arm64 UUID `2B45F626-75AB-3AC3-A634-2E268238AE06`. Deep strict signature, stapled
ticket, and Gatekeeper checks passed. The archive and both XML feeds were signed and verified with
`sign_update --account enzo-prism-midas`; downloaded draft assets matched `SHA256SUMS.txt`, and the
anonymous public archive plus both `/releases/latest/download/` feeds matched the signed files.
Archive SHA-256: `b0bea9ac8ae884bf928fdd42de9c68e4e1d86a5299a3c6df10924ca99e5ea182`.
The public notarized bundle is installed on the Mac mini; on launch it wrote a blocked Meta
reading (both windows 100% used until 2026-10-26T00:00:00Z) to the plan cache.
Website commit `84c8c4c` is live at `midas-ai.dev`; all 18 browser checks pass against production
and the live download link returns the archive above.

## 0.49.1 changes: choose the menu-bar account

Version 0.49.1 (build 133) adds a persistent menu-bar account choice per provider, independent
of the active CLI login. The circle follows the selected account's quota; aggregate spend is
unchanged. Codex free accounts with an explicit monthly allowance use a monthly label.
The exact binary identifies source `3c5d89b4f`. The canonical full Swift test suite passed in
45 bounded suite groups, and strict lint passed with zero violations. Selection, persistence,
privacy, removed-account, refresh-cap, stale/error, and monthly/weekly period regressions pass.
Two separate saved Codex accounts returned fresh, error-free app-written usage snapshots;
the ambient CLI authorization file was unchanged. Native live menu automation timed out, so
these checks do not claim a live click-through. The public Apple Silicon release is
[v0.49.1-midas.1](https://github.com/enzo-prism/midas/releases/tag/v0.49.1-midas.1).

Apple notarization submission `d2a17feb-2d3e-49cd-8c15-cc543124a115` was Accepted.
The app and dSYM share arm64 UUID `E9DB2FFA-CF67-34CE-94AE-AFE3E5E441A3`.
Deep strict signature, stapled ticket and Gatekeeper checks passed. Downloaded draft assets,
anonymous public downloads, archive verification against the embedded Sparkle public key,
both XML signatures, and both actual latest-feed routes match. A native Sparkle information
probe using the 0.49.0 (132) host discovered 0.49.1 (133) at the public archive URL.
Archive SHA-256: `619da8f2f5aee0e390d204465a912dab50a03c2755ad226fa598ca8c47348d2d`.

The identical public notarized bundle is installed on the Mac mini. Local nicknames and circle
selection survived. At publication, remote [CI run 39590867857](https://github.com/enzo-prism/midas/actions/runs/39590867857)
had passed Linux x64/arm64 builds, tests and smoke checks, Python contracts, and macOS lint;
macOS integration/full tests were still running separately from the completed local full suite.

Website commit `6f62ce9bc39948b6eae9e891eb675f64a37a778f` reached production Ready as
`dpl_56UCmZYdExvNWzCU9GxaHPZLhSH5` at `midas-ai.dev`. The site build and all 18 live
browser checks passed. Both public download links select the verified 0.49.1 archive;
a download followed from the live page matches the published SHA-256 above.

## Current distribution

Use the [latest stable release](https://github.com/enzo-prism/midas/releases/latest) to
identify the published archive. `version.env` identifies the build selected in the source tree.

0.37.0 (build 109) was the first build with
Midas’s own identity: bundle identifier `com.designprism.midas`, `Midas.app` with a `Midas` executable, team
`L49MKXGVM4`, its own app group, Keychain services, `~/Library/*/Midas` folders, and Sparkle feed.
Everything is defined once in `Sources/CodexBarCore/MidasIdentity.swift` and mirrored by
`Scripts/package_app.sh`.

0.36.0 (build 108) was the last CodexBar-identity build.
The downloadable app is for Apple Silicon Macs running macOS 14 or later.

### Update feeds after 0.37.0

Sparkle refuses to install an update whose bundle identifier differs from the running app, so
0.33.3–0.36.0 clients cannot update themselves to 0.37.0. Every latest stable release therefore
ships two feeds, both written by `Scripts/make_midas_appcast.py`:

- `Midas-appcast-arm64-v2.xml` — the real feed for the Midas identity (0.37.0+): signed enclosure.
- `Midas-appcast-arm64.xml` — the legacy feed (`--informational`): no enclosure, a link to the
  release page, and a note asking for a one-time manual download. Keep publishing it until the
  0.35.x install base is gone.

Installed Midas reads `/releases/latest/download/<feed>`. Users who install 0.37.0 manually keep
their settings (adopted on first launch) and update automatically from then on. Widgets must be
re-added once because the app identity changed.

## 0.49.0 changes: durable incremental sync

Version 0.49.0, build 132, retains canonical event identities in private pages and
exchanges only changed history pages through the existing Tailscale hub. Expected-base
revisions, durable outboxes and explicit applied receipts protect interrupted uploads,
restored backups and peer cache recovery. Checked, accepted, applied and peer-received
states are separate from source coverage. Old aggregate history remains preserved with
its uncertainty; source absence never deletes history.

The app bundles a managed hub helper and relocatable Python runtime, with database
backup, migration rehearsal, health checks and code rollback. The hub retains legacy
collector support. See [operations](SYNC_OPERATIONS.md) and [protocol](SYNC_V2_PROTOCOL.md).
[PR #17](https://github.com/enzo-prism/midas/pull/17) merged after the exact release
commit `d7e852b9a0cf35208359549b19feb97d359a75ec` passed
[all four CI jobs](https://github.com/enzo-prism/midas/actions/runs/39527235096):
4,607 macOS unit tests, the actual 150,000-event Swift/Python wire fixture,
121 Python tests, and Linux x64/arm64 build, test and smoke checks. Eight synthetic
native sync fixtures covered setup, waiting, combined and offline states in light/dark.
The binary embeds source `0bb9b4357`; subsequent changes affect tests and CI only.

Apple notarization submission `480ffa29-8144-4eb4-8d2c-6bb7cbf48a0e` was Accepted.
App and dSYM share arm64 UUID `CB0E0CDB-5E2A-3164-BA7A-AE8809B6ED19`.
The public app passed deep strict signature, stapled-ticket and Gatekeeper checks.
Anonymous downloads matched all five prepared assets; the archive and both XML
signatures verified against the app's embedded Sparkle key, and both actual latest
feed routes returned build 132. Published October 20, 2026; archive SHA-256:
`e56e5b225a1b1d8474e9788eb2eeac61a66fca811ecc45b60d37dd0248f884ad`.

The identical public binary was installed and restarted on both Macs. Their durable
numeric records matched, fresh mutual receipts covered all current heads, and
baseline event/day identities and tokens were retained. Tailscale and connection
identities remain unchanged. Legacy peers without v2 applied receipts remain unconfirmed;
opaque historical aggregate overlap remains explicitly uncertain.

## 0.48.4 changes: complete cross-Mac sync history

Version 0.48.4, build 130, fixes busy Macs sharing only their newest days. A publication holds
32 MiB / 100,000 records; heavy Claude Code use exceeded it, so the exporter and retention step
discarded older events (a MacBook Pro shared only ~10 days, 74,128 records excluded). Older
provider days now publish as device-scoped day rollups in the unchanged wire format. See
[usage sync](MIDAS_USAGE_SYNC.md#merge-and-recovery).

Sync ledger/exporter/coordinator/hub/collector suites (150 tests) and strict lint passed. A real
76,329-event publication reduced to 19,798 events (7.8 MB) with identical per-provider tokens,
costs, and daily series. On the Mac mini hub, the installed build's publication was accepted and
excluded records fell from 3,892 to 69.

Apple notarization submission `f5ec4b4e-a63f-4697-a51d-0c66bd897f8c` was Accepted.
App and dSYM share arm64 UUID `BA9AC796-555A-3148-9467-EEFA58871323`; source commit `536ddeadf`.
Stapling, Gatekeeper, archive verification against the embedded Sparkle public key,
both signed XML feeds, downloaded draft assets, anonymous public downloads, and both latest
feed URLs passed. Published October 20, 2026; archive SHA-256:
`10744a28fb001c002cf678f3afbab4028635fed28f38fa3802da57ddc32cb920`.
The Mac mini runs the verified public bundle. Website commit `fa26077` is live on
midas-ai.dev; all 18 production browser checks passed and the download link resolves to the
verified archive. MacBook Pro receipt through Sparkle is verified separately from its hub publication.

## 0.48.3 changes: selected OpenAI account

Version 0.48.3, build 129, adds an optional local Codex account filter. Quotas, cloud
history, menus, setup previews, and widgets honor the selected identity. Missing or
mismatched accounts cannot fall back to another login. Mixed-account local and shared
Codex totals are excluded while scoped; saved accounts and other providers remain intact.
Single-account refresh retains verified identity when the quota response omits email.
See [setup](MIDAS_SETUP.md#limit-codex-to-one-openai-account).

The exact source `e20f0e760` passed 4,629 local tests in 525 suites and 44 bounded groups,
with no test failures or runner timeouts. Strict lint passed with zero violations. Synthetic
Codex light/dark provider fixtures were rendered and inspected. Remote CI is tracked separately
in [run 39156445988](https://github.com/enzo-prism/midas/actions/runs/39156445988).

Apple notarization submission `afad4fa0-0c1a-4f6f-853e-16248a69429a` was Accepted.
App and dSYM share arm64 UUID `5C1F26A8-9DF2-3D7F-9FFC-25550B06CF4D`.
Stapling, Gatekeeper, archive verification against the embedded Sparkle public key,
both signed XML feeds, downloaded draft assets, anonymous public downloads, and both latest
feed URLs passed. Published October 18, 2026; archive SHA-256:
`57c9df5bf92aa3b638ae21407addde49509b67a6e689b14a6c0fad7136a0365b`.

The installed 0.48.2 app discovered 0.48.3 through Sparkle, installed it, and relaunched.
About shows 0.48.3 (129); the running installed binary matches the verified public archive.
The selected-account setting survived and live Codex quota/reset readings remained scoped.
Website commit `4c122d9` reached production Ready as `dpl_2U7UwAwEohYZqS31J7VCWCHp2dnw`;
all 18 production browser checks passed, and both live download links resolve to the verified archive.

## 0.48.2 changes: AI Spend heading

Version 0.48.2, build 128, replaces the overview heading with **AI Spend** in both the
menu panel and Usage window. Its help text explains the public API-rate estimate basis.
Unavailable-value accessibility uses the same label. Amounts, recorded tokens, independent
quotas, source coverage, and billed-charge exclusions are unchanged. The canonical package
passed 4,623 tests across 524 suites in 44 bounded groups, with no failures or shard timeouts.
Strict lint passed with zero violations; 60 native synthetic fixtures were rendered and the
new heading was inspected.

The signed binary identifies source `9cd5d1298`. Apple notarization submission
`103230b8-c8b5-4393-8bb8-8cd9c5b6f4be` was Accepted; app and dSYM share arm64 UUID
`6F0FC0C7-98DA-3545-A65B-5DCAE87B1B0E`. Stapling, Gatekeeper, archive and both XML feed
signatures, downloaded draft assets, anonymous public assets, and both latest feeds passed.
Published October 18, 2026, with archive SHA-256
`be7985471fc2430c53e12e11f915f097b9c923736dfa21215adccf095e75e8aa`.

The identical public bundle is running at `/Applications/Midas.app` on the release Mac mini.
About shows 0.48.2 (128); Sparkle reports it is newest. Five superseded 0.48.1 installer ZIPs,
the previous installed app, and three transient current app copies were moved to recoverable
Trash with hash readback. Source, app state, release evidence, and crash symbols remain.
Website commit `bb8f8db` reached production Ready as `dpl_HkLpJ11WbTjXf4D9Fqw9RAae15G8`.
All 18 production browser checks passed, and the live-page download matches the public archive.

## 0.48.1 changes: quieter overview and compact Meta

Version 0.48.1, build 127, removes the inline Partial total row and repeated partial-estimate
badges. The compact panel moves estimate coverage to **More actions → Estimate details…**;
Usage retains a neutral details control, and provider details keep source qualifications.
Accounting flags, exact dollar totals, currencies, billed exclusions, and unavailable values
are unchanged.

Meta's recorded-activity fallback uses two compact columns with percentage left, a neutral bar,
and a short busiest-day/week caption. Full token/request breakdowns remain in provider details,
tooltips, and accessibility. Without a recorded baseline, it shows token count and No baseline
without a capacity bar. Provider-reported Meta quota/reset readings keep their existing layout.
The canonical package passed 4,571 Swift Testing tests and all 52 XCTest tests
across 524 suites in 44 bounded shards, without failures or shard timeouts. Strict lint
passed with zero violations. Sixty synthetic native fixtures cover light/dark and accessibility
appearances, including compact Cursor/Meta rows and missing-baseline states. Native layout
measurements verify that Meta fits the same space as two Claude limits.

The signed binary identifies source `66d5a193f`. Apple notarization submission
`c88ed560-d219-4d5a-a626-330a327bd0a2` was Accepted. App and dSYM share arm64 UUID
`7CCEAF5A-E64E-3D6F-96DB-42CB786CE80A`. Stapling, Gatekeeper, embedded Sparkle key,
archive and both XML feed signatures, downloaded draft assets, anonymous public assets, and
both actual latest-feed URLs passed verification. The release was published October 17, 2026
(October 18 UTC). Archive SHA-256:
`bca8b2fcd9f2b5c2bf00053504dd50aa997c10c7ae08827dfd006a4c867c4f84`.

The identical public bundle is running at `/Applications/Midas.app` on the release Mac mini.
About shows 0.48.1 (127); Sparkle's live check reports it is the newest available version.
Five superseded 0.48.0 installer/notarization ZIPs (134.3 MiB), the old installed app, and
three verified transient app copies were moved to recoverable Trash with checksum readback.
Source, settings, provider state, release evidence, and crash symbols were retained.
Website commit `b9086dc` reached production Ready as `dpl_At6A4DbU8LfFdsukBsCmDdiTwE9K`.
All 18 browser checks passed against `midas-ai.dev`. Both live download links select 0.48.1,
and an archive downloaded through the live page matches the signed public SHA-256.

## 0.48.0 changes: native macOS redesign

Version 0.48.0, build 126, adopts a compact native menu-bar panel, system typography,
SF Symbols, semantic system colors, and macOS 26 Liquid Glass navigation controls.
Reduce Transparency and older macOS versions use an opaque navigation surface.
The panel is 360 points wide, with a dynamic height capped at 540 points. Exact dollar
amounts, independent account allowances, reset times, and estimate coverage remain visible.
Usage history and Settings use native split-view sidebars. Coverage and sync status open
inside the panel; direct menus keep common actions short.

This integrates on top of 0.47.1: shared usage, both-account history, DGX Spark pricing
coverage and token totals, and memory improvements are preserved. Local API-equivalent
value remains an estimate, not a bill; billed provider charges stay separate.

The canonical package passed 4,569 Swift Testing tests and all 52 XCTest tests across
524 suites, using the repository's bounded suite runner (44 groups, no failures or timeouts).
Strict lint passed with zero violations. The 82 Python hub/collector tests passed with nine
existing skips, and native light/dark/accessibility render fixtures were inspected. A synthetic
wheel fixture now clears inherited modifier flags, preventing a held Shift key from turning its
vertical event into a horizontal one; production scrolling is unchanged.

The signed binary identifies source `ff062967f`. Apple notarization submission
`d9e4c376-ec76-4925-bc2a-2fee5ed32725` was Accepted. The app and dSYM share arm64 UUID
`8BFBF2DC-0E57-3EEF-978E-339043D98C2A`. Stapling, Gatekeeper, the embedded Sparkle key,
both XML feed signatures, the archive signature, and downloaded draft and anonymous public
asset checks passed. The release was published October 17, 2026 (October 18 UTC), with archive
SHA-256 `e73ebc67debb354dfd3619eb137b6f49aecb106df123d5a9a831bbcff06df623`.

The same public bundle is installed at `/Applications/Midas.app` on the release Mac mini.
Its running executable matches the downloaded binary; About shows 0.48.0 (126), and Sparkle's
live check confirms it is the newest available version. Twelve superseded installer/notarization
ZIPs and three old app/preview bundles were moved to recoverable Trash with hash readback;
source, preferences, provider state, release evidence, and crash symbols were retained.

Website commit `e846d43` reached production Ready as `dpl_HuKx7AdGSU34AkpwxaFDm4vNaqk6`.
All 18 production browser tests passed; both public download links point to the verified archive,
and a download followed from `midas-ai.dev` matches its SHA-256.

Full Xcode is available at `/Volumes/PortableSSD/Xcode/Xcode-27.0.0.app/Contents/Developer`;
set `DEVELOPER_DIR` per command rather than changing the machine's selected developer tools.
This full canonical validation supersedes the initial CLT-only preview workaround.

## 0.47.1 changes: shared-history performance

Version 0.47.1, build 125, reduces shared-history allocation and recurring UI-thread
work without changing usage totals, account scope, source identities, or estimated
pricing coverage. Identical records skip canonical JSON; the ledger accumulates
compact day/model totals; export reuses bounded bookkeeping; publication validation
reuses UTC day boundaries; and stable ID hashing avoids per-byte formatting.

The coordinator restores one decoded cache and moves recurring merge/encode/atomic
write work to a serial worker with cancellation and generation checks. An unchanged
Codex scan skips the full cache rewrite, and cache freshness is bound to file
identity. Codec/scan autorelease pools and bounded network buffer ownership reduce
transient allocation. Bounded envelope/publication encoding and size-only byte counting
avoid whole-history encoder graphs on saves, uploads, and peer validation. See [memory footprint](MIDAS_MEMORY.md) for profiling details
and invariants. The final fixed-corpus comparison reduced peak physical footprint
from 626.9 to 321.2 MiB with identical snapshots and about 18% less elapsed work.
A separate envelope-encoding comparison reduced its peak from 585.6 to 253.5 MiB.
These results apply to the measured workloads; intermediate samples can be higher.

Build 125 passed all 4,568 Swift tests in 516 suites, the 82 Python hub/collector tests,
and strict lint. Linux arm64 and x64 CI passed for the released source. The signed
archive identifies source `d83d70d70`; Apple notarization submission
`2837865c-f321-44f5-a9a3-1c6f1dbc9704` was Accepted. The app and dSYM share arm64 UUID
`6658FCC8-6449-36C2-9526-E625508B5BFA`. Stapling, Gatekeeper, the embedded Sparkle key,
both XML feed signatures, the archive signature, and downloaded draft and
anonymous public asset checks passed.

The public archive was published as
[`v0.47.1-midas.2`](https://github.com/enzo-prism/midas/releases/tag/v0.47.1-midas.2)
on October 17, 2026 (local release date). Its SHA-256 is
`80c60fa54306ee5c798a179b1d702124d95ae5d90e43479fa6fb8ece1c475415`.
The public bundle is installed on the release Mac. Installation on any other Mac
requires its own version/checksum receipt. The marketing repository
`bf65627` was deployed to `midas-ai.dev` as
`dpl_7nPAUYEvxzvj96AvLuV8nCzA5Kbh`; all 18 production browser checks passed,
and both immutable download links point to the verified archive.

## 0.46.2 changes: Meta scan streaming

Version 0.46.2, build 123, removes the largest memory spike found in the October 15
profile (see [memory footprint](MIDAS_MEMORY.md)): `MuseSessionLogScanner` loaded whole
Muse `session.jsonl` files via `readToEnd()` and fully JSON-parsed every line on each
Meta refresh. It now streams with `CostUsageJsonl.scan`, a `model_completed` byte
prefilter, `Data`-level parsing, and per-line/per-file autoreleasepools. On the profile
machine (1.7 GB of Muse logs) the startup footprint peak dropped from 3.59 GB to
129 MB and steady footprint sits near 50 MB; Meta totals are unchanged.

Build 123 passed the full suite except the known PathBuilder timing flake (also failing
on the untouched base under full-suite load; passes in isolation), `make check`,
Developer ID signing, notarization (submission `d42192b2-bb82-46ea-8b72-04781798512e`,
Accepted), stapling, Sparkle archive/feed signature checks, and downloaded draft and
public asset verification (SHA-256
`de8684bebb8cc21979afacc8894e8f598cfb8e7933f0949ac3b592bb8196ebb8`). The binary
identifies source commit `45b377da1`. The marketing site was updated to 0.46.2 and its
production download was verified against the same checksum.

## 0.46.1 changes: retained-window cost scans and sync recovery

Version 0.46.1, build 122, cuts cost-scan work and keeps usage sync connected:

- Claude/Codex/Pi scans only force a full reparse on backward window expansion; Claude
  scans retain the union of requested and cached windows (bounded, never truncating the
  request), skip cache rebuild/re-encode when nothing changed, and memoize built
  reports by content fingerprint. Repeat scans over 4.4 GB of logs drop from ~26 s to
  under a second. Claude cache artifact is now `claude-v6.json`.
- Offscreen dashboard WebViews are capped at 2 idle entries; a memory-pressure monitor
  evicts them and returns free malloc pages; usage-sync completion also relieves.
- Sync compares archived iCloud identity tokens correctly and preserves the folder and
  offline history through temporary identity outages.

Build 122 passed the full suite except the known PathBuilder timing flake, `make check`,
Developer ID signing, notarization (submission `d4e23901-eb95-4daa-b94c-265217388fc9`,
Accepted), stapling, Sparkle archive/feed signature checks, and downloaded draft and
public asset verification (SHA-256
`6400a0516dead43f5cbeccc4b106ec115e4512a2c9be20a12a2e8b60513356ee`). The binary
identifies source commit `78a82258f`. It was superseded by 0.46.2 the same day.

## 0.47.0 changes: DGX Spark and private hub sync

Build 124 adds a dedicated NVIDIA-branded DGX Spark card with rolling 30-day UTC tokens and
cache-aware hosted API-equivalent value for verified Qwen3.8-Flash-Next measurements. The
versioned Lyceum comparison uses $0.20 uncached input, $0.05 cached input, and $0.50 output
per million tokens; the local NVIDIA NVFP4 variant can differ from hosted inference. Values
are estimates rather than charges or measured savings. Legacy or incomplete records remain
unpriced, and runtime counters are collected prospectively without invented historical dates.

Private Tailscale hub transport reuses the validated deduplication ledger, durable offline retry,
and per-device credentials. It does not require iCloud identity. Both Macs derive totals from
the same shared source set; each OpenAI account's verified cloud history and quota remain
separate from recorded-event totals. Per-provider freshness cannot be refreshed by an unrelated
device's publication. See [hub setup](MIDAS_TAILSCALE_HUB.md) for data and coverage rules.

Source, collector fixtures, native render fixtures, signed artifacts, notarization, public release,
and website deployment are separate release gates. Record publication evidence only after each
gate succeeds.

Build 124 passed 4,536 Swift tests in 512 suites, all 82 Python collector/hub tests,
and `make check`. Ten native synthetic fixtures cover the Spark card and detail in light and
dark appearances, including waiting, unpriced, stale, and mixed price-coverage states. Live Spark records were received
by the private hub with the verified public model and separate input/output/cache deltas; retained
unclassified history stayed unpriced. These checks do not by themselves prove binary publication
or an update on another Mac.

The signed Apple Silicon archive was published on October 17, 2026 as
[`v0.47.0-midas.1`](https://github.com/enzo-prism/midas/releases/tag/v0.47.0-midas.1).
It identifies source commit `a7c061162`. Notarization submission
`79fd1c81-6106-46c6-8dd5-26a606391b23` was Accepted. Stapling, Gatekeeper, matching arm64
dSYM UUIDs, archive verification against the app's embedded Sparkle public key, both signed
feeds, and downloaded draft/public asset checks passed. The app ZIP's SHA-256 is
`fe5dac2287cb5bb2456befb9dde20ed075fb8c19ef059e4478869a5dbc191de0`.
The marketing repository's `0de36e1` was deployed to `midas-ai.dev` as
`dpl_FNqjaypMZrEupJU6QUAGwmQcum9C`; all 18 public-site browser checks passed.
The public bundle was installed and its three-device receipt verified on the release Mac.
Another Mac's installation still requires its own version/checksum receipt.

## 0.46.0 changes: Meta plan usage

Version 0.46.0, build 121, replaces the recorded-activity estimate with Meta's own
plan windows:

- `MetaSubscriptionUsage` parses the Muse host's MSP `SubscriptionUsage` payload
  (current-window used percent, duration, and reset; weekly used percent and reset;
  opaque tier id; observation stamp) and persists on `UsageSnapshot.metaUsage`.
  `MetaSubscriptionFetchStrategy` runs before the local-log strategy, combines the
  windows with local token totals for spend, and falls back when unobserved.
- `MetaUsageProbe` / `MetaMSPClient` spawn `muse serve`, resume Midas's dedicated
  "Midas usage check" session (created and named on first use), try `usage/read`,
  and otherwise send one minimal prompt to trigger `usage/changed`.
  `MetaSubscriptionUsageCache` throttles probes to one per 55 minutes and keeps the
  last reading through failures. Two pipe bugs found in live testing are fixed by
  design: SIGPIPE is ignored before writing to the child, stderr goes to the null
  device, and reads use a readability-handler line stream (`readData(ofLength:)`
  blocks for a full buffer on pipes).
- Air and the legacy card render **Current usage** / **Weekly limit** as quota bars
  (% left, reset countdowns, show-used preference honored, both pinned in the
  overview) whenever `metaUsage` is present; the 0.45 activity bars remain the
  fallback. Orbit still excludes Meta. Live verification: `codexbar usage
  --provider meta` reported source `muse-usage` with Current 12% left (resets in
  1h 3m) and Weekly 71% left (resets in 5d 16h), matching the account's usage page.

Build 121 passed the focused Meta suites (54 tests), `make check`, Developer ID
signing, notarization (submission `9e6c2d83-5cd1-48ca-8b36-1cfe337f49ad`, Accepted),
stapling, Sparkle archive/feed signature checks, and downloaded draft and public
asset verification (SHA-256 `becbc04d51cfa22e95f4a4fc1ab2cb058c067afbe8bc7495bd79cb9676b8e951`).
The binary identifies source commit `fa2b3a2b1`. The full suite showed only the known
PathBuilder timing flake, which pass in isolation. The marketing site was updated to
0.46.0 and production serves the new download.

## 0.45.0 changes: Meta usage left

Version 0.45.0, build 120, makes Meta bars show how much usage is left:

- `MetaActivityWindow` gains `remainingPercent` (100 minus the used share),
  `remainingTokens`, and `hasBaseline`. Air (`MidasActivityBar`, detail hero) renders
  remaining with the shared `MidasRemainingBar` warning when headroom is low; the
  legacy menu card shows percent left (or used, following `usageBarsShowUsed`) with
  tokens left in the trailing label.
- Copy always names the baseline ("vs busiest day/week", "Left estimated vs busiest
  recorded day/week · Meta reports no plan limit") because Meta publishes no quota,
  limit, or reset. No baseline keeps the bar empty instead of reading as full.
  Menu-bar rings and Orbit are unchanged: Meta keeps its neutral ring.
- Focused coverage in `MetaActivityBarsTests` covers draining (idle 100% left,
  busiest 0% left, no-baseline), Air "% left" presentation, and the legacy card in
  both show-left and show-used modes. The anti-fabrication contracts in
  `MidasMetaPresentationTests` (no quota hero/metrics, no % in the summary) still pass.

Build 120 passed the focused Meta suites, `make check`, Developer ID signing,
notarization (submission `091654fe-ebf5-443a-aa94-bd0078c0b4f1`, Accepted), stapling,
Sparkle archive/feed signature checks, and downloaded draft and public asset
verification (SHA-256 `80eb1b80b4ae62f1517e1cc2001708d27f008ac9cb26154fb75473602bb8d3ba`).
The binary identifies source commit `7d635d55b`. Full-suite runs showed only timing
flakes (login-runner, Antigravity HTTPS, PathBuilder) that pass in isolation, the same
pattern recorded for 0.44.0. The marketing site was updated to 0.45.0 and its production
download was verified against the same checksum.

## 0.44.0 changes: Meta activity bars

Version 0.44.0, build 119, gives Meta Claude-style bars without inventing a quota:

- `MetaActivitySnapshot` records Today / Last 7 days / Last 30 days Muse tokens and
  requests plus busiest-day and busiest-rolling-week totals, persisted on
  `UsageSnapshot.metaActivity`; `MetaActivitySnapshot(tokenSnapshot:)` derives the same
  windows from token history when only that is available.
- Air overview and provider detail render `MidasActivityBar` rows (detail hero is Last
  7 days) with the shared `MidasRemainingBar` capsule in activity tone; the legacy menu
  card shows the same Today / Last 7 days rows. Labels read "N% of busiest day/week";
  no percent-left, reset, or menu-bar quota ring is produced for Meta.
- Focused coverage lives in `MetaActivityBarsTests`; the anti-fabrication contracts in
  `MidasMetaPresentationTests` (no hero, no quota metrics, no % in the summary) still pass.

Build 119 passed the focused Meta suites and lint, Developer ID signing, notarization
(submission `047758b0-3b49-4d9f-af85-00550a2f6fe5`, Accepted), stapling, Sparkle archive/feed
signature checks, and downloaded draft and public asset verification. The binary identifies
source commit `a7c7ac71e`. Three AppKit menu-timing tests flaked under full-suite parallel
load and passed when their suites were rerun; they are unrelated to this change.

## 0.43.0 changes: usage sync

Private shared-folder usage sync combines recorded Codex, Claude Code, Muse Code, and verified
Cursor account history across Macs. The selected scope also supplies monthly comparisons,
spend history, menu-bar totals, and widgets. See [usage sync](MIDAS_USAGE_SYNC.md).
Build 118 passed 4,487 local tests and lint, Developer ID signing, notarization, stapling,
Sparkle archive/feed signature checks, and downloaded draft and public asset verification.
The binary identifies source commit `08a899aea`; later publication metadata edits are documentation only.
Source changes and synthetic two-device tests do not establish MacBook installation or real
iCloud delivery. Check that separately after connecting both devices.

## 0.42.0 changes

Version 0.42.0, build 117, adds calendar-month comparisons to Spend history:

- `MidasMonthlySpend` groups validated daily records into 6 or 12 contiguous calendar months.
  It retains missing versus zero values, rejects conflicting daily duplicates, and compares only
  compatible recorded days. Current-month comparisons stop both periods at the same ordinal day.
- `MidasMonthlySpendView` uses native Swift Charts with hover selection, month navigation,
  costs/tokens controls, and accessible monthly records. Both Overview and provider pages use the
  full provider snapshot, independent of the daily-history filter.
- A user-initiated longer-history action sets the existing 365-day setting and refreshes supported
  sources. It does not enable logging, change accounts, or switch Codex sources.
- API/cloud day keys use UTC; local transcript history uses the Mac's reporting calendar.
  Codex cloud's 30-day and Mistral's current-month limits remain explicit.

See [monthly spend](MIDAS_MONTHLY_SPEND.md) for data boundaries, comparison semantics, and
synthetic native preview verification. Provider costs retain their source meaning; the chart does
not turn a subscription usage estimate into a bill or persist a new historical ledger.

## 0.41.2 changes

Version 0.41.2, build 116, adds independent Claude account connections:

- An isolated temporary sign-in session verifies the email before a checked save. Nicknames,
  reconnect, failed-save rollback, and privacy masking use the existing account settings.
- Saved accounts refresh with their own credentials, including when the source selector is CLI.
  They cannot silently fall back to shared browser, CLI, or Keychain credentials.
- Account display rejects stale credential results and mismatched returned identities. Limits,
  reset times, freshness, and connection errors stay with the corresponding account.
- The overview pins 5-hour and all-models weekly limits; model-specific limits stay in details.
  Local Claude Code dollar estimates remain provider-wide.

Two separate accounts were signed in, identity-verified, saved, and read back with distinct live usage
in the local release app. Public documentation and release assets must not include their emails,
credentials, configuration, or usage screenshots. See [setup](MIDAS_SETUP.md#multiple-claude-accounts).

## 0.41.1 changes

Orbit selects only the provider’s weekly allowance (Cursor’s total monthly allowance), with
no session, model-only, or pool fallback. Missing/non-finite readings stay unknown. Low-quota
attention uses the same selected allowance; provider errors and service incidents remain visible.
The panel and other menu-bar modes retain their existing limit selection.

Packaging accepts `MIDAS_SWIFTPM_SCRATCH_PATH` and `MIDAS_WIDGET_DERIVED_DATA_PATH`
to place rebuildable compilation artifacts separately from internal signed release outputs.

## 0.41.0 changes

Version 0.41.0, build 114 (PRs #12–#16):

- `CodexOAuthRefreshCoordinator` single-flights Codex token rotation per `auth.json`;
  `CodexOAuthCredentialsStore.save` forces 0600; credits reuse the usage response
  (`rememberCodexUsageCredits`).
- `MidasSpendPeriod` computes ranges in the source's reporting time zone (local scans vs UTC cloud/billed).
- Cursor spend carries its owner (`CostUsageTokenSnapshot.accountEmail`, cost scope `cursor:<account>`);
  `CursorSpendSnapshotCache` only stores owned values.
- Grok Bot: lenient `CursorSandUsageStatus` decoding, retried dashboard calls, `grokBotUnavailableReason`,
  `UsageStore.retainingCursorGrokBot`, and the `MidasLogo-grok` template mark.
- Provider registration macros removed (upstream `faab45eb9`, `30506ca7f`, `22a07ef22`); Linux CLI CI is green.

## 0.40.0 changes

Version 0.40.0, build 113:

- `MidasCursorLimits` pins Cursor's dashboard trio (`cursor-pool-models`, `cursor-pool-other`,
  `cursor-grok-bot`) in the overview.
- `CursorSandUsageStatus.allowance` reads `includedLimitZero` and `sandTrialExpiresAt`.
- `CursorUsageEventsFetcher` retries pagination races and widens the model aliases used for
  omitted-cost events.
- `CursorSpendSnapshotCache` (`cursor-spend-v1.json`) hydrates the last good Cursor estimate at launch.
  The store keeps it, labeled last known, through refresh failures.

## 0.39.0 changes

Version 0.39.0, build 112, surfaces Claude's model-only weekly limits (today, Fable). It ports upstream
CodexBar #1851 and its all-models follow-up (`limits[]` `weekly_scoped` rows from the OAuth and web APIs,
`ClaudeScopedWeeklyLimitMapper`) and upstream's CLI "Current week (<Model>)" parsing, with a tolerant
all-models filter. `MidasClaudeLimits` pins `claude-weekly-scoped-*` bars as "<Model> weekly limit". The
CLI reset matcher accepts "Reset"/"Resets" without breaking compact captures.

## 0.38.0 changes

Version 0.38.0, build 111, makes Claude dollars visible. The Claude local-log token snapshot is now
`CostProvenance.listPriceEstimate` (it was `.unknown`, which Midas treats as not displayable). The
built-in Claude table adds the Claude 5 family, and rows carry the fast-mode, US-only-inference, and
web-search modifiers. The Claude cache version moves to `claude-v5.json`, which triggers one local
rescan. Unpriced rows are counted per day so period totals are disclosed as partial. Claude pricing
now lives in `CostUsagePricing+Claude.swift`, outside the Codex parser hash. The previous Codex
producer key stays compatible, so Codex caches are not rebuilt.

## 0.37.1 changes

Version 0.37.1, build 110, adopts cache items from the CodexBar-era cache service
(`com.steipete.codexbar.cache`) into `com.designprism.midas.cache` on first use. 0.37.0 adopted only
the main Keychain service, so cached browser sessions such as `cookie.cursor` were orphaned and
Cursor showed Needs attention. Each item is attempted once; macOS may ask to allow the read.

## 0.37.0 changes

Version 0.37.0, build 109, moves Midas to its own product identity and adopts pre-0.37.0 data on
first launch (preferences, storage folders, app group, and lazily the Keychain items). See
[the changelog](../CHANGELOG.md).

## 0.36.0 changes

Version 0.36.0, build 108:

- **Claude limits:** the Air overview pins Claude's **5-hour limit** and **Weekly limit** bars
  (`MidasClaudeLimits`), titled by window length.
- **Anthropic provider:** organization billed spend via the Admin API (`CostProvenance.vendorBilled`),
  shown per provider and excluded from the estimate total.
- **Settings:** now an AppKit window owned by the app delegate (`SettingsWindowController`), replacing the
  hidden SwiftUI keepalive window that macOS 27 could tear down, which left Settings clicks with no effect.

## 0.35.4 changes

Version 0.35.4, build 107, updates Sparkle to 2.10.0 (Golden Gate compatibility release)
and KeyboardShortcuts to 3.1.0 (Swift 6.3 release-build crash fix), and clears the
format/lint gate. No behavior changes.

## 0.35.3 changes

Version 0.35.3, build 106, expands the spend-period list and estimate-coverage details inline so
Last 30 days → This month and Partial total do not abort on macOS 27, hydrates cached Codex
weekly usage when managed accounts omit `workspaceAccountID`, and offers the public signed ZIP
from Check for Updates when Sparkle cannot run. Period math is unchanged.

## 0.35.2 changes

Version 0.35.2, build 105, adds per-account Codex banked reset counts, explicit missing and stale
reading states, and fresh menu-bar pop-up anchoring on every opening. The published archive and
signed update feed passed public checksum, signature, and notarization verification.

## 0.35.1 changes

Version 0.35.1, build 104, is published as `v0.35.1-midas.1`. It improves the spend-period dropdown
with direct anchoring, distinct interaction states, date previews, keyboard controls, and validated
historical-month choices. See [setup](MIDAS_SETUP.md#choosing-a-spend-period).

## 0.35.0 changes

See [the changelog](../CHANGELOG.md) and [setup and estimate coverage](MIDAS_SETUP.md).
This release combines the focused spend design, multi-account Codex cloud usage, automatic
pricing and optional iCloud calibration sharing, and resumable three-step onboarding.

## 0.33.6 changes

- Brighten the pixel crown with a crisp highlight, warm trail, and a single-point sparkle.
- Give the crown a longer rest between loops; Reduce Motion keeps it static.

## 0.33.5 changes

- Size menu-bar items to their visible content, removing unused horizontal space.
- Preserve readable amounts and provider indicators across Orbit, Ledger, Focus, and Constellation.

## 0.33.4 changes

- Sharper native SF typography across the panel, provider details, and Usage window.
- A gold pixel crown with a subtle looping shimmer in the panel header; Reduce Motion keeps it static.
- A fixed footer for Favorite provider and Check for Updates, with an explicit selector label.

## 0.33.3 changes

- Switch the menu-bar circle provider directly from the panel’s provider dropdown.
- Add a visible Check for Updates action using Sparkle’s standard signed download/install flow.
- Ship Orbit, the selected-provider ring, and concise 30-day token-count tooltips.

## 0.33.2 changes

- Replaces “Estimated spend” with “Token spend (API rates)” in provider cards, totals,
  menu-bar tooltips, and accessibility descriptions.
- Keeps provider-metered values distinct and preserves the explanation that API-rate values
  are estimates, not billed charges. Usage calculations and remaining-capacity behavior are unchanged.
- Validated with 34 focused presentation/layout tests, strict lint, and light/dark native fixtures.

## Release procedure

1. Run `make check` and the relevant native/menu regression tests. Inspect light/dark native fixtures.
   For Swift Testing, set `SWIFT_TESTING=1` (also accepted by usage-store startup detection);
   `SWIFT_TESTING_ENABLED=1` can additionally be set for compatibility with older harnesses.
   Test stores skip automatic provider detection, token-source scans, automatic background
   refreshes, and implicit prior-spend scans. Manual fixture callbacks remain available.
   Do not replace fixture checks with live provider probes.
   When the suite is split into groups by the names in `swift test list`, tests declared outside a
   suite are left out: they are listed in backticks, such as ``CodexBarTests.`copilot catalog entry
   exists`()``, and a `CodexBarTests.<name>` filter does not match them. After grouping, compare the
   list with the group filters and run every unmatched test with one more `--filter` that joins the
   names, without backticks or parentheses, with `|`. There were 20 such tests in 0.62.1.
2. Set the next build number in `version.env` and commit the reviewed source. Build from that exact
   commit so `CodexGitCommit` identifies the release. Push `main` only after the source and release
   actions have been approved; do not force-push or replace published tags/assets.
3. Confirm `security find-identity -v -p codesigning` lists a valid **Developer ID Application**
   identity with its private key. Apple Development and Apple Distribution identities are not
   substitutes for outside-the-App-Store distribution. Stop binary publication if it is missing.
   Build with `APP_TEAM_ID` and `APP_IDENTITY` matching the installed Midas developer signature:
   Set `MIDAS_HUB_PYTHON_ROOT` to a verified standalone Python tree containing `bin/python3`;
   release packaging verifies and bundles that runtime for sync management. Use:
   `MIDAS_HUB_PYTHON_ROOT=/path/to/runtime APP_TEAM_ID=... APP_IDENTITY='Developer ID Application: ...' ./Scripts/package_app.sh release`.
   Use `release` for installation and distribution: `debug` intentionally uses the separate
   `com.designprism.midas.debug` identity and defaults. Rebuildable caches can use
   `MIDAS_SWIFTPM_SCRATCH_PATH` and `MIDAS_WIDGET_DERIVED_DATA_PATH` on a verified build volume;
   keep `MIDAS_APP_STAGE`, `MIDAS_APP_OUTPUT`, signed archives, and credentials internal and encrypted.
4. Verify with `codesign --verify --deep --strict Midas.app` and inspect the timestamp/team.
5. Create a temporary ZIP using `ditto --norsrc -c -k --keepParent`, then submit it with
   `asc notarization submit --file <zip>`. Use `asc notarization status --id <id>` until accepted.
6. Staple with `xcrun stapler staple Midas.app`, then run `xcrun stapler validate` and
   `spctl --assess --type execute --verbose Midas.app`.
7. Create a new final ZIP of the stapled app and a SHA-256 checksum. Never reuse the unstapled ZIP
   for distribution. Prepare the release against the exact tested commit in `enzo-prism/midas`
   with an explicit architecture label. Include license notices and the existing bundled credits.
8. Sign the final app ZIP using Sparkle’s `sign_update --account enzo-prism-midas`.
   The private key remains in the login Keychain; never export it into the repository.
   Generate `Midas-appcast-arm64-v2.xml` using `Scripts/make_midas_appcast.py` with that signature,
   the exact version/build/tag, and the final archive, and `Midas-appcast-arm64.xml` with
   `--informational` for pre-0.37.0 clients. Include both feeds in **every** latest stable
   GitHub release: installed Midas reads `/releases/latest/download/<feed>`.
   Verify the archive signature with `sign_update --account enzo-prism-midas --verify` before publishing.
   Sign the XML feed too with `sign_update --account enzo-prism-midas <feed.xml>`, then verify it
   using `--verify`. Generate final checksums after signing. Upload the archive, feed, checksums,
   and matching dSYM as a draft; verify downloaded draft assets before publishing it as latest.
   Never replace a release asset after signing it. Do not publish Intel archives on this feed.
9. Download the published asset, verify its SHA-256, and inspect the extracted app signature/ticket.
   Extract into a clean temporary directory outside Documents to avoid File Provider metadata
   modifying signed bundles. Restart the local app from the same validated bundle and confirm its process remains running.

Keep signed archives and signing credentials on internal encrypted storage. Do not publish logs,
provider account data, keys, or local settings. A source push, a signed build, an accepted Apple
submission, and a verified public download are separate verification steps.

## Website publication

The marketing site is a separate repository at `enzo-prism/midas-site` (Vercel project
`midas-by-prism`, production domain `midas-ai.dev`). Verify its actual Git remote before pushing.
Update version labels, download URLs, and the Updates entry only after the matching GitHub
archive is public and verified. Build and test the site, deploy production, then follow the
public download link and confirm it retrieves the exact signed archive. Do not advertise a
release candidate as available while notarization or signing is blocked.
