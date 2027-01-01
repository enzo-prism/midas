---
summary: "Cursor provider data sources: browser cookies or stored session; usage + billing via cursor.com APIs."
read_when:
  - Debugging Cursor usage parsing
  - Updating Cursor cookie import or session storage
  - Adjusting Cursor provider UI/menu behavior
---

# Grok Build and Grok Bot (provider ID `cursor`)

Select **Grok Bot** to connect the shared dashboard account. Midas shows **Grok Build & Bot** on
unified plans. The separate Grok provider has its own identity and data source.

## Data sources + fallback order

A saved account first uses its own session. If rejected, Midas checks cached and stored sessions,
then Chrome, and requires the email from `/api/auth/me` to match the saved account before replacing
its session. Automatic recovery stores only recognized session cookies. Labels without a verifiable
email require explicit reconnection. Open the dashboard in Chrome to renew an expired web session.

Automatic mode uses the following sources.

1) **Cached cookie header** (preferred)
   - Stored after successful browser import.
   - Midas Keychain cache (account `cookie.cursor`).

2) **Browser cookie import**
   - Cookie order from provider metadata (default: Safari → Chrome → Firefox).
   - Domain filters: `cursor.com`, `cursor.sh`.
   - Cookie names required (any one counts):
     - `WorkosCursorSessionToken` or `sso`
     - `__Secure-next-auth.session-token`
     - `next-auth.session-token`

3) **Stored session cookies** (fallback)
   - Captured by the "Add Account" WebKit login flow.
   - Login teardown uses `WebKitTeardown` to avoid Intel WebKit crashes.
   - Stored at: `~/Library/Application Support/Midas/cursor-session.json`.

Manual option:
- Preferences → Providers → Cursor → Cookie source → Manual.
- Paste the `Cookie:` header from a cursor.com request.

## API endpoints
- `GET https://cursor.com/api/usage-summary`
  - Plan usage (included), on-demand usage, billing cycle window.
- `GET https://cursor.com/api/auth/me`
  - User email + name.
- `GET https://cursor.com/api/usage?user=ID`
  - Legacy request-based plan usage (request counts + limits).

## Cookie file paths
- Safari: `~/Library/Cookies/Cookies.binarycookies`
- Chrome/Chromium forks: `~/Library/Application Support/Google/Chrome/*/Cookies`
- Firefox: `~/Library/Application Support/Firefox/Profiles/*/cookies.sqlite`

## Local storage footprint
When **Settings → Advanced → Track provider local storage** is enabled, CodexBar measures:
- `~/Library/Application Support/Cursor`
- `~/Library/Application Support/Caches/cursor-updater`
- `~/.cursor`
- `~/Library/Caches/Cursor`
- `~/Library/Caches/com.todesktop.230313mzl4w4u92`
- `~/Library/Caches/com.todesktop.230313mzl4w4u92.ShipIt`
- `~/Library/Caches/cursor-compile-cache`
- `~/Library/HTTPStorages/com.todesktop.230313mzl4w4u92`

The storage detail lists measured paths and their sizes. CodexBar does not delete Cursor data.

## Snapshot mapping
- Primary: plan usage percent (included plan).
- Secondary: Auto + Composer usage percent.
- Tertiary: API (named model) usage percent.
- Bot row: `individualUsage.botUsage` (fallback `teamUsage.botUsage`) renders a "Bot" card row when the API reports a bot limit.
- Models row: `individualUsage.modelSplit` (`cursorModelCents` / `nonCursorModelCents`) renders a "Models" card row showing the Cursor-served share of reported model spend.
- Provider cost: Extra usage USD. A capped individual budget wins; team accounts without a user cap use the shared team on-demand budget.
- Reset: billing cycle end date.

## Unified plans (weekly pool)

The `unified_*` memberships share one weekly limit across Grok Build, Grok Bot and Bugbot.
The monthly plan block in `usage-summary` may still report zero usage throughout the week.

- For these memberships Midas reads `GET /api/dashboard/v2/usage-status?scope=user`. The weekly
  meter uses `weeklyIncludedUsage.usedCents / budgetCents` with that week's `resetsAt`.
- The line below the meter shows the share each product used, based on
  `weeklyIncludedUsageByProduct[].cents` divided by the same budget. The product key `cursor`
  means Grok Build. Missing or inconsistent contributions leave the meter intact without a split.
  Product shares never create additional limits, resets or spending entries.
- Additional usage uses the separate `monthlyUsage` amount, limit and reset.
- If the weekly budget is unusable, Midas tries the older weekly figure from
  `get-sand-usage-status`. A transient failure can retain a reading for the same account until
  reset, marked last known. Sync preserves the observation time of account history.

Legacy monthly plans keep the behavior below.

## Dashboard pools (Cursor Models / Other Models / Grok Bot)

The menu card and `codexbar usage --provider cursor` show usage-left rows in
dashboard language, from the same endpoints as cursor.com/dashboard/usage:

- `POST /api/dashboard/get-current-period-usage` (`{}` body) → **Cursor Models**
  (auto bucket %) and **Other Models** (API %) pools, resetting at
  `billingCycleEnd`.
- `POST /api/dashboard/get-sand-usage-status` (`{}` body) → **Grok Bot** weekly
  % with `nextResetTimestampUtc`. Absent for plans without the Grok feature.
  Current responses report the allowance as `includedLimitZero` (older ones used
  `hasNonZeroIncludedLimit`) plus `sandTrialExpiresAt` for trials
  (`CursorSandUsageStatus.allowance`):
  - An included allowance shows the weekly bar with its reset.
  - An unexpired trial shows "Grok Bot (trial)", which ends at `sandTrialExpiresAt` and does not reset
    weekly (`UsageFormatter` renders "Trial ends …" verbatim).
  - A zero allowance with no live trial is hidden.
  - Payloads with neither field keep showing any reported percent.
  - `hasAvailableUsage: false` reads as exhausted (100% used), even if the percent lags.
  - Decoding is lenient: percents as numbers or numeric strings, dates as ISO-8601 or epoch
    seconds/milliseconds, flags as booleans or 0/1.

Both calls are best-effort with the web session cookies and never fail the Cursor refresh. Each is
retried once after a transient failure (8 s timeout per attempt), and its raw answer or failure is
appended to the snapshot's debug JSON (`--- get-sand-usage-status ---`).

- A 4xx other than 401/403/408/429 means the plan omits the feature (or a team account needs a
  teamId body): that row is hidden.
- A transport error, 5xx, auth failure, or undecodable body means Grok Bot usage is **unavailable**
  (`CursorStatusSnapshot.grokBotUnavailableReason`). The Grok Bot row stays, marked unavailable
  (`usageKnown: false`), instead of silently disappearing.
- In the app, an unavailable reading keeps the last good Grok Bot value for the same account, marked
  last known, until that week's reset (`UsageStore.retainingCursorGrokBot`). Trials are not carried forward.
`sand-*` spend belongs to the Grok Bot window; `autoBucketModels` defines the
Cursor Models pool; everything else counts toward Other Models.

## Cost estimate (`codexbar cost --provider cursor`)

Billing-cycle spend in real billed dollars: plan + on-demand + bot spend, with a
per-bucket breakdown (Bot row only when the API reports a bot quota). Cursor
reports spend, not tokens, so there are no token counts — and no pricing table
is involved. Requires a Cursor web session (browser cookies or manual header);
with cookies off it explains how to enable them. Included in the
multi-provider TOTAL at face value.

## Spend on unified plans (v2 daily feed)

Unified plans stopped writing to `get-filtered-usage-events` on 2026-10-13, so Midas reads the
endpoints the dashboard now uses (`CursorDailyUsageFetcher`):

- `GET /api/dashboard/v2/usage-status?scope=user`: `weeklyIncludedUsage` (`usedCents`, `budgetCents`,
  `periodStart`, `resetsAt`) and this month's billed additional usage.
- `POST /api/dashboard/v2/query-daily-usage` (`scope: user`, ISO `startTime`/`endTime`,
  `groupBy: ["product"]`): per UTC day and product, `tokens`, `includedTokens`, and `contractedCost`
  (what Cursor billed).

Tokens and billed cost are exact. Plan-included usage has a dollar value only for the current week,
so each day's included tokens are valued at **this week's value per included token**
(`usedCents` divided by the included tokens since `periodStart`; the day the week began counts for
the share after the start time). Earlier days are therefore approximate: a different model or cache
mix that week would have had a different rate. A week needs at least 1M included tokens and $0.25 of
included value before its rate is used; until then the last observed rate
(`cursor-included-rate-v1.json`, kept 21 days) applies. With no rate at all, days with included usage
have no dollar value and the total shows as partial. `meteredCostUSD` is the billed amount only.

The daily query accepts at most 31 days and intermittently answers 500 while it computes an uncached
window, so Midas reads 30-day windows newest first, retries each up to three times, and stops once
two consecutive windows are empty. If a unified account's daily data still cannot be read, the fetch
fails (the last good figure is kept as last known) instead of falling back to the usage-events list,
which would report almost nothing.

The daily rows are per product (`cursor`, `grok-bot`, `bugbot`), not per model: the v2 feed has no
model dimension. Accounts the v2 feed does not serve (no `weeklyIncludedUsage`) keep the usage-events
path below. A 401 or 403 from the v2 feed is a sign-in failure, as on the other endpoints.

## Midas spend estimate reliability

- `CursorUsageEventsFetcher` re-reads the whole window (3 attempts in total) when
  `totalUsageEventsCount` moves between pages, which happens while Cursor is in use. Hitting the
  200-page safety cap is not retried.
- Events without `totalCents` are priced from list rates. Mode suffixes that don't change the per-token
  price (`-thinking`, `-max`, reasoning effort) are tried stripped. Claude ids are also tried in catalog
  form: `claude-4.5-sonnet` becomes `claude-sonnet-4-5` and `claude-opus-4.8` becomes `claude-opus-4-8`.
  `-fast` is kept because it changes OpenAI pricing.
- The last good token snapshot is saved to
  `~/Library/Caches/Midas/cost-usage/cursor-spend-utc-v2.json` (`CursorSpendSnapshotCache`), keyed by
  account email and history window. It is shown at launch before cursor.com answers. When a refresh
  fails, it is kept with a token error, so Midas labels it last known. That doesn't apply when the cookie
  source is off or the signed-in account differs.

## Key files
- `Sources/CodexBarCore/Providers/Cursor/CursorStatusProbe.swift`
- `Sources/CodexBar/CursorLoginRunner.swift` (login flow)
