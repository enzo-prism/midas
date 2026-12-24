---
summary: "Codex provider data sources: OpenAI web dashboard, Codex CLI RPC, credits, and local cost usage."
read_when:
  - Debugging Codex usage/credits parsing
  - Updating OpenAI dashboard scraping or cookie import
  - Changing Codex CLI RPC or diagnostic PTY behavior
  - Reviewing local cost usage scanning
---

# Codex provider

Codex has three automatic usage data paths (OAuth API, web dashboard, CLI RPC) plus a manual CLI PTY diagnostic parser and a local cost-usage scanner.
The OAuth API is the default app source when credentials are available; web access is optional for dashboard extras.

## Midas compact preview

The Codex compact icon shows one centered bar for weekly usage remaining. The provider
switcher indicator uses the same weekly value, regardless of the “show used” setting.
A missing weekly window stays unavailable; session usage and purchased credits never
replace it. The detailed usage card and other providers keep their existing behavior.

## Data sources + fallback order

### App default selection (debug menu disabled)
1) OAuth API (auth.json credentials).
2) CLI RPC through `codex app-server`.
3) If OpenAI web extras are enabled and a matching OpenAI web session is available (Automatic or Manual cookies),
   dashboard extras load as a separate follow-up refresh and the source label becomes `primary + openai-web`.

Usage source picker:
- Preferences → Providers → Codex → Usage source (Auto/OAuth/CLI).

### CLI default selection (`--source auto`)
1) OpenAI web dashboard (when available).
2) Codex CLI RPC through `codex app-server`.

### OAuth API (preferred for the app)
- Reads OAuth tokens from `~/.codex/auth.json` (or `$CODEX_HOME/auth.json`).
- Refreshes access tokens when `last_refresh` is older than 8 days.
- Calls `GET https://chatgpt.com/backend-api/wham/usage` (default) with `Authorization: Bearer <token>`.
- `rate_limit.primary_window` / `secondary_window` map to the session/weekly lanes.
- `additional_rate_limits[]` (model-specific limits such as GPT-5.3-Codex-Spark) map to named
  `UsageSnapshot.extraRateWindows` entries (Spark uses a stable `codex-spark` id / `Codex Spark` title).
  When the field is absent, the snapshot is unchanged.
- `rate_limit_reset_credits` (`available_count` / `applicable_available_count`) seeds the
  `UsageSnapshot.codexResetCredits` count. The usage body carries counts only — no expiries.

### Rate-limit reset credits (Midas)

Available inventory and current applicability are separate: `available_count` may be positive
while `applicable_available_count` is zero. OpenAI reports zero applicable credits whenever no
limit currently needs a reset, so applicability alone hid credits the account still holds.
Midas persists both and headlines the available count ("2 available"). A positive applicable
count is appended ("2 available · 1 usable now"); the tooltip states applicability, including
when it is zero or unknown (old cached snapshots).

- After the OAuth usage fetch, Midas makes a best-effort companion call to
  `GET https://chatgpt.com/backend-api/wham/rate-limit-reset-credits` (same Bearer token and
  `ChatGPT-Account-Id` headers; base URL resolved exactly like the usage URL) and maps
  `credits[]` (id, status, granted/expiry timestamps, title) to per-credit expiries.
- The companion call never fails the refresh: when it errors, the snapshot falls back to the
  usage-body `available_count` with `hasPerCreditExpiries: false`, and surfaces state that
  expiry times are unavailable rather than implying there are none. When the usage body
  reports no counts either, the snapshot stays nil (unknown) instead of a misleading zero.
- Non-OAuth Codex sources (CLI RPC, web dashboard) report no reset data and leave the field nil.
- Display: the Codex menu card shows a "Rate Limit Resets" row (`N available`, plus
  `· M usable now` when OpenAI reports a positive applicable count, plus every
  credit's expiration date and countdown, soonest first, directly in the tab); `codexbar usage` prints the count plus
  one line per credit; `--format json` includes the snapshot; provider diagnostics export the
  count and whether expiries are known.

### OpenAI web dashboard (optional, off by default)
- Enable it in Preferences -> Providers -> Codex -> OpenAI web extras.
- It exists for dashboard-only extras such as code review remaining, usage breakdown, and credits history.
- It is intentionally opt-in because it loads `chatgpt.com` in a hidden WebView and can materially increase battery or network usage.
- OpenAI web battery saver is a separate toggle. When enabled, routine background/settings-driven refreshes are reduced, but explicit manual refreshes still run.
- OpenAI web battery saver currently defaults to off.
- Preferences → Providers → Codex → OpenAI cookies (Automatic or Manual).
- URL: `https://chatgpt.com/codex/settings/usage`.
- Uses an off-screen `WKWebView` with a per-account `WKWebsiteDataStore`.
  - Store key: deterministic UUID from the normalized email.
- WebKit store can hold multiple accounts concurrently.
- Cookie import (Automatic mode, when WebKit store has no matching session or login required):
  1) Safari: `~/Library/Cookies/Cookies.binarycookies`
  2) Chrome/Chromium forks: `~/Library/Application Support/Google/Chrome/*/Cookies`
  3) Firefox: `~/Library/Application Support/Firefox/Profiles/*/cookies.sqlite`
  - Domains loaded: `chatgpt.com`, `openai.com`.
  - No cookie-name filter; we import all matching domain cookies.
- Cached cookies: Keychain cache `com.steipete.codexbar.cache` (account `cookie.codex`, source + timestamp).
  Reused before re-importing from browsers.
- Manual cookie header:
  - Paste the `Cookie:` header from a `chatgpt.com` request in Preferences → Providers → Codex.
  - Used when OpenAI cookies are set to Manual.
- Account match:
  - Signed-in email extracted from `client-bootstrap` JSON in HTML (or `__NEXT_DATA__`).
  - If Codex email is known and does not match, the web path is rejected.
- Web scrape payload (via `OpenAIDashboardScrapeScript` + `OpenAIDashboardParser`):
  - Rate limits (5h + weekly) parsed from body text.
  - Credits remaining parsed from body text.
  - Code review remaining (%).
  - Usage breakdown chart (Recharts bar data + legend colors).
  - Credits usage history table rows.
  - Credits purchase URL (best-effort).
- Errors surfaced:
  - Login required or Cloudflare interstitial.

### Codex CLI RPC (automatic CLI source)
- Launches local RPC server: `codex -s read-only -a on-request app-server`.
- JSON-RPC over stdin/stdout:
  - `initialize` (client name/version)
  - `account/read`
  - `account/rateLimits/read`
- RPC reads are bounded: initialization has a longer startup budget, and normal requests have a shorter per-method
  timeout. On timeout, CodexBar terminates the child `codex app-server` process so the stdout reader unwinds instead
  of leaving refresh stuck indefinitely.
- Provides:
  - Usage windows (primary + secondary) with reset timestamps.
  - Credits snapshot (balance, hasCredits, unlimited).
  - Account identity (email + plan type) when available.
- App-server errors are terminal for the CLI strategy, except when Codex includes a recoverable `wham/usage` JSON body in the error text.
- If macOS blocks or quarantines the `codex` executable, CodexBar records the launch failure and skips background CLI
  launches for 30 minutes. Use a manual refresh after reinstalling or unblocking `codex` to retry immediately.
- If managed Codex account login fails after macOS moved `codex` to Trash, first confirm `codex --version` works in
  Terminal. Check `which -a codex` for stale duplicate installs, then run
  `npm install -g --include=optional @openai/codex@latest` before retrying Add Account.

### Codex CLI PTY diagnostics (`/status`)
- Manual/debug parser only; automatic background refresh and `CodexBarCLI usage --source cli` do not launch bare Codex TUI.
- Kept for explicit diagnostics/parser coverage because bare `codex` TUI can start interactive auth and open browser tabs.
- Parses rendered `/status` output:
  - `Credits:` line
  - `5h limit` line → percent + reset text
  - `Weekly limit` line → percent + reset text
- Detects update prompts and surfaces a "CLI update needed" error.

## Account identity resolution (for web matching)
1) Latest Codex usage snapshot (from RPC, if available).
2) `~/.codex/auth.json` (JWT claims: email + plan).
3) OpenAI dashboard signed-in email (cached).
4) Last imported browser cookie email (cached).

## Credits
- Web dashboard fills credits only when OAuth/CLI do not provide them.
- CLI RPC: `account/rateLimits/read` → credits balance.
- CLI PTY diagnostics can still parse `Credits:` from saved/manual `/status` output.

## Cost usage (local log scan)
- Source files:
  - Native Codex logs:
    - `~/.codex/sessions/YYYY/MM/DD/*.jsonl`
    - `~/.codex/archived_sessions/*.jsonl` (flat; date inferred from filename when present)
    - Compressed rollouts (`*.jsonl.zst`) in either location. Codex compresses older sessions in place and
      macOS has no zstd decoder, so `CodexRolloutArchive` uses the bundled reference decoder
      (`Sources/CZstdDecoder`, facebook/zstd 1.5.7, BSD). An archive is decompressed to a private
      temporary file only while it is parsed and the copy is deleted afterwards; no plain mirror is kept.
      When both `X.jsonl` and `X.jsonl.zst` exist the plain file is counted, once. An unreadable archive
      contributes no usage and is logged.
    - Or `$CODEX_HOME/sessions/...` + `$CODEX_HOME/archived_sessions/...` if `CODEX_HOME` is set.
  - Supported pi sessions:
    - `~/.pi/agent/sessions/**/*.jsonl`
- Scanner:
  - Native Codex logs parse `event_msg` token_count entries and `turn_context` model markers; when both are present,
    `turn_context` is authoritative for the model bucket.
  - Fast (priority) usage: each rollout's `thread_settings_applied` events carry
    `thread_settings.service_tier`. Usage after a `priority` setting is marked Fast until the tier changes,
    and the tier is carried across incremental scans. Fast rows use the built-in priority rates where a
    model has them (GPT-5.4, GPT-5.5) and otherwise the standard price times the model's API Fast
    multiplier (2x for GPT-5.6 Sol/Terra/Luna, GPT-6 Astra, and GPT-6.1 Sol). The older trace-database
    lookup (`~/.codex/logs_2.sqlite`) still applies when it has data.
  - A rollout is identified by its own `payload.id`. `payload.session_id` names the whole tree, so
    subagents share it with their parent. Their usage counts once, under the subagent's own id, and
    session activity groups it with the parent.
  - `subagent_history_start_ordinal` marks where a subagent's own history begins. Token counts before it
    are copied from the parent and only set the starting point; the parent file is not read for them.
  - pi sessions count assistant-message usage rows and attribute `openai-codex` assistant usage to Codex.
  - pi assistant usage is bucketed by assistant-turn timestamp, so mixed-model pi sessions can contribute to multiple
    days/models correctly.
- Cache:
  - Native + merged provider cache: `~/Library/Caches/CodexBar/cost-usage/codex-v2.json`
  - pi session cache: `~/Library/Caches/CodexBar/cost-usage/pi-sessions-v1.json`
- Window: configurable 1-365 day rolling history, with a 60s minimum refresh interval.

## Key files
- Reset credits: `Sources/CodexBarCore/Providers/Codex/CodexResetCredits.swift`,
  `CodexOAuthUsageFetcher.fetchResetCredits`, `CodexReconciledState.resetCredits`
- Web: `Sources/CodexBarCore/OpenAIWeb/*`
- CLI RPC + diagnostic PTY parser: `Sources/CodexBarCore/UsageFetcher.swift`,
  `Sources/CodexBarCore/Providers/Codex/CodexStatusProbe.swift`
- Cost usage: `Sources/CodexBarCore/CostUsageFetcher.swift`,
  `Sources/CodexBarCore/PiSessionCostScanner.swift`,
  `Sources/CodexBarCore/PiSessionCostCache.swift`,
  `Sources/CodexBarCore/Vendored/CostUsage/*`
