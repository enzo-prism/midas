# Getting started with Midas

Midas puts estimated inference spend, remaining usage, and reset times in your menu bar.
Download the signed Apple Silicon app from [Midas releases](https://github.com/enzo-prism/midas/releases/latest).
The public app requires macOS 14 or later. Extract the ZIP and move the app to Applications;
the bundle is **Midas.app**.

## Three short steps

1. **Services:** choose any combination of Codex, Claude, Grok Bot, Gemini and Meta. You do not need a Codex account to use Midas.
2. **Accounts:** connect the accounts you use. Codex supports multiple separate OpenAI sign-ins.
   Claude supports separate verified account sign-ins and independent usage rows.
   Grok Bot uses the existing sign-in at cursor.com. Meta reads Muse Code activity on this Mac.
3. **Overview:** preview estimates for the selected period, then choose **Open Midas**.

Fresh installations open setup automatically. Existing users can choose **Set up Midas** in
Settings. **Set up later** returns to the menu bar; **Continue setup** remembers your step,
including after restarting. Optional account names, connection help, and estimate settings
remain collapsed until needed. Privacy mode hides account identities in setup.

## Appearance and provider icons

Midas follows your Mac’s light or dark appearance. Codex has distinct light and dark
icons. Claude and Grok Bot use the same artwork as their Mac apps. Look for Muse’s
blue M on the **Meta** entry. The small system status item uses a monochrome mark.
[Compare both appearances](../README.md#the-menu-bar-panel).

In the full window, match the color beside a provider’s name to its slice of the
estimate ring and its daily bars. Hover over the slice to read the amount and
percentage. For stronger borders and solid navigation controls, open **System Settings →
Accessibility → Display** and turn on **Increase contrast**.

## Using the menu bar

- **Orbit** shows the all-provider estimate and one provider’s remaining
  capacity. The ring belongs to the account under **Pinned in menu bar**.
  Choose **Change** to list every provider and account with its remaining
  capacity. One click pins an account or follows the current one. A pin never
  changes the signed-in account. A dashed ring means capacity is unavailable.
- The segmented gold meter repeats that allowance. The thin strip under the
  estimate instead breaks down each provider’s share of estimated value.
  Click **Coverage** or **Partial history** for details.
- Open **Limits** (⌘2), choose a sort order and inspect an account’s exact
  window. Use ↑ and ↓ followed by Return. ⌘[ goes back. The provider’s
  weekly or monthly allowance remains separate from a selected session.
- The pushpin keeps this panel open until dismissal. Escape or a second click
  closes it. Use ⌘R to refresh. Hover the item for details. Option-click opens
  Usage and right-click opens provider actions.
- **…** offers Settings (⌘,), provider actions, updates and full provider
  meters. **Hide amounts and account names** masks the item and panel, including
  their accessible descriptions, until Reveal or quit. While masked, secondary
  clicks return to the panel. Separate windows and notifications stay unchanged.
  The existing **Hide spend in the menu bar** option still masks the item alone.
- **Settings → Display** has a menu shortcut recorder, one picker for
  the provider and account in the menu bar and actual-size style examples. **Crown**
  is icon-only. **Focus** shows a provider’s reading. **Ledger** shows an
  estimate and a change for comparable current-month USD data. **Constellation**
  can show up to three providers in selection order. **More styles** keeps
  Minimal, Compact, Live and Legacy available.
- A last-known balance may have changed. Retry the affected provider or use
  Refresh. When a reset passes, wait for a fresh reading to confirm capacity.

## Reading the overview

Click **Midas** beside the crown in the menu bar panel to open **Overview** (⌘1).
In the full window, use **Limits** (⌘2), **Monthly history** (⌘3), **Value** (⌘4)
or **History & alerts** (⌘5).

Click the estimated value or share strip in the panel to open Overview. Point to a provider or click
its name under the daily chart to pin it. Point to a day to see its value. Click
to pin the day independently. Arrow keys move the crown, Return pins the selected
date and Escape clears both pins. Press ⌘[ from provider detail to return to its card.

The daily chart follows the selected reporting period. Use the dollar or number
button to switch between estimated US dollars and tokens when both are available.
A gap means no record. A dash at the baseline means zero. The chart reads saved
history and may differ from the headline estimate. No chart appears for an empty
period. The seven smaller bars show recent recorded token activity.

Use the pie button beside the estimate to switch to the provider share ring.
Click a slice or a provider name to pin its share. Click again to release it.
Choose **more** to see the full list. In a narrow window, click the ring to open
the key. When daily history is unavailable, the ring still appears if shares exist.

The breakdown appears when at least two providers have positive estimates and included
estimates share a period and currency. Billed amounts and credit balances stay separate.
Click the information icon beside **Estimated API value** to see what contributes to a partial total.

## Checking the next reset

Open **Next reset** from Overview or choose **Limits** in the menu bar panel.
A passed deadline shows a pending update until the provider confirms a new reading.
A short refill marks a confirmed increase for that specific account and window.
Sort by **Next reset**, **Least left**, or **Most left**.
Each row belongs to one account and one limit. A session can reset while a weekly limit still
applies. In the panel, click the low count to see limits with the least remaining first.

Choose **Open limits** to compare accounts in the larger Usage window.

- Click a day to see its resets. The chart counts the next reported reset for each current
  limit in the next seven local calendar days, starting today. It does not repeat a session
  every five hours. **All** includes later resets and limits without a reported time.
- **Low** shows current limits with 10% or less remaining. **Last known** shows older readings
  and updates still awaiting confirmation. Press ⌘F to search by provider, account or limit.
- Expand a row to check the other limits on that account, even if the filter hid them.
  Midas also shows current readings for the same window on other accounts with that provider.
  Equal percentages on different plans can represent different amounts of work.
- Use **Refresh** to check the provider again. The pin button names the allowance the menu
  bar can display. Pinning leaves your sign-in alone. After opening the provider, use ⌘[
  to return to the selected limit.

**Even pace** divides the remaining
percentage of the original allowance across the time left. For example, 30% remaining over
three days gives 10% of the allowance per day. This assumes equal use. For windows under a
day Midas shows an hourly rate, and under an hour it omits the rate. Unknown durations or
reset dates also leave the rate blank.

Reset times use your Mac’s clock. Old readings, connection errors and passed resets appear
under **Last known** until refreshed. Midas never assumes an allowance has refilled.
Activity estimates, trial expirations, gradual refills and saved reset credits stay separate.

## Accounts, computers, and estimates

- **Account labels:** open **Settings → Providers**, select Codex or another provider with
  saved accounts, then edit **Account labels**. Labels save automatically and appear in the
  menu and account details. Use up to 40 characters, leave a field blank, or choose **Reset**
  to restore its default name. Labels are local to this Mac and are not included in usage sync.
  Renaming never changes a sign-in, account identity, selected account, quota, or recorded usage.
  **Hide personal info** hides custom labels too; turn it off to use the editor.
- **Multiple Codex accounts:** enable **Settings → Display → Track all connected accounts** to
  refresh and show each account's quota together. With tracking off, the overview follows the
  selected account. Local spend history describes activity recorded on this Mac; selecting a
  different account does not move that history into its separate sign-in directory.
- **Codex:** Midas saves a dedicated connection for each account, separate from the active Codex
  CLI login. Available cloud activity from those accounts is combined across computers, with
  each account's remaining usage and reset time kept separate. Cloud availability depends on
  private ChatGPT analytics endpoints, which can change independently of Midas; this is not
  an official OpenAI billing API integration. Quota percentages are never converted into token counts.
- **Reset credits:** each Codex account shows how many reset credits OpenAI reports as
  available. When a credit can reset one of the account's current limits, the row adds
  **usable now**; while no limit needs a reset, it shows the available count alone. Hover or
  expand account details for applicability and each credit's expiry. **Unavailable** means
  no count was reported. Stale counts say **last known**. The account name, quota, and reset
  count always refer to the same account. Reset credits are separate from scheduled quota
  resets and do not change with the spend period.
- **Automatic Codex dollars:** Midas estimates a blended dollar-per-token rate from recent
  priced local Codex history and applies it to available cloud token totals. This is an
  approximation of inference value at API rates, not an OpenAI bill or a precise cloud model
  breakdown. Without a usable sample, the dollar amount stays unavailable. A custom rate or
  tokens-only display is available under **Codex estimate options**.
- **Optional pricing-sample sharing:** Macs on the same iCloud Drive account can share derived pricing
  samples when enabled in Midas on each Mac. Records contain a rate, token counts, timestamps,
  a device identifier, and a hashed account-set identifier. They do not contain prompts,
  emails, or login credentials. Midas selects a valid matching sample; it does not add samples
  together or use iCloud as an account-login service. Stale samples expire after 24 hours.
- **Grok Bot** connects the shared account, previously labeled Cursor. On unified plans,
  **Grok Build & Bot** shows one weekly limit and the share used by each product.
  The ring shows the remaining allowance. The shares below it show usage against the same budget.
  If the session has expired, open the usage dashboard in Chrome with the matching account and refresh.
  Estimates cover the account. On plans with separate pools, **First-party models**
  and **Other Models** reset monthly. **Grok Bot weekly** has its own reset.
  **Grok Bot trial** shows the end date. Plans without a bot allowance omit that bar.
  If the service does not report the two pools, the plan's Total
  takes their place. Total always drives the menu-bar ring and stays in the provider details.
  Account estimates come from cursor.com on each refresh. Midas keeps the last good estimate, labeled
  last known, when a refresh fails, and shows it right after launch instead of waiting for
  cursor.com. Available quota does not guarantee an API-equivalent dollar estimate.
- **Claude:** the overview always shows two subscription limits: the **5-hour limit** and the
  **Weekly limit**, each with % left and its reset time. Verified Ultra accounts (formerly Max 20x)
  have no 5-hour limit since October 30, 2026, so they show only the weekly limit, with a note
  saying why; the same applies whenever Claude reports no 5-hour window. Model-specific weekly limits, such as Fable,
  appear in account details with their own remaining percentage and reset time. The all-models
  weekly limit still applies to that usage. Each saved Claude account refreshes separately without
  needing the Codex **Track all connected accounts** option.
  **Claude dollars** value Claude Code activity on this Mac at Anthropic API rates and count
  toward the estimated total: per-model input, output, 5-minute and 1-hour cache writes, and
  cache reads, plus fast mode, US-only inference (`inference_geo: "us"`, 1.1x), and web
  searches ($10 per 1,000). Claude Code on a subscription is not billed per token, so this is
  the API-equivalent value of your usage, not a charge. Days with a model Midas cannot price
  are shown as a partial total. Only local transcripts count; Claude Code prunes old
  transcripts (its `cleanupPeriodDays` setting), so older periods can be empty.
- **Anthropic API:** add an organization Admin API key (`sk-ant-admin…`) under
  **Settings → Providers → Anthropic** to see billed API spend and token usage. Billed spend is
  labeled **Billed API spend** and is not added to the estimated total. See [Anthropic](anthropic.md).
- **Meta:** Midas reads Muse Code terminal logs. They describe this Mac unless usage Sync is enabled.
  Meta AI / the Muse consumer app currently has no verified numeric usage source; its usage stays
  unavailable. Midas does not invent a remaining quota when the provider does not report one.
- **DGX Spark:** connect the private usage hub and install its prospective vLLM collector. The
  NVIDIA-branded card always shows recorded tokens for the last 30 UTC days. Its cloud API
  equivalent uses the verified model's published hosted rates, including cached input as a subset
  of input. It is an estimate, not a bill, electricity cost, or measured savings. Unknown models
  and incomplete measurements remain unpriced; collector gaps are disclosed. The combined total
  still follows your chosen spend period. See [Spark runtime setup](MIDAS_TAILSCALE_HUB.md#spark-local-runtime-metrics).

The period selector offers calendar periods and a rolling 30-day view. The total includes only
available estimates for the selected period. Missing data is excluded and disclosed as partial;
it is never treated as zero. Different currencies are not silently converted.

## Combine usage across Macs

For Macs and Linux machines connected through Tailscale, select **Tailscale hub** in
**Settings → Sync** and use the enrolled device's private connection file. This transport does
not depend on iCloud identity. Each device keeps its own revocable usage credential; prompts
and provider sign-in credentials stay local. See [private hub setup](MIDAS_TAILSCALE_HUB.md).
For shared-folder sync, use these steps:

1. Create a private folder such as **iCloud Drive/Midas Usage**. On Macs signed into the same Apple
   Account, iCloud Drive can deliver that folder to both Macs.
2. Open **Settings → Sync** on each Mac and choose the same folder. Give each Mac a distinct name.
3. Keep **Sync usage from this Mac** and **Show combined usage** enabled. Connect the providers
   normally on each Mac and keep Midas running to share new measurements.
4. Click **Sync now** on both Macs after iCloud delivers the files. Check that both list the other
   device and display the same recorded totals for the same UTC period.

Codex, Claude Code, and Muse Code session events are combined without counting copied sessions
twice. Grok Bot account history is counted once per verified account/day. Combined spend replaces
the normal local/cloud source; Codex cloud totals are not added to local session events. Switching
**Show combined usage** off restores this Mac's normal source while sharing continues. Account
sign-ins, quota percentages, and reset times remain local.

Shared history uses UTC days and retains up to 365 days of available records, including the last
received history during a folder outage. Missing source history stays unavailable. **Saved from
this Mac** confirms a local write; **Received on this Mac** confirms a peer publication was read.
Neither confirms the other Mac is online. iCloud delivery can take time.

Only numeric usage, costs, public model names, opaque event/account IDs, and device labels enter
the chosen folder. Credentials, prompts, transcripts, raw emails, and source paths stay local.
The shared JSON is readable to anyone with folder access, so keep the folder private. Disconnecting
stops sharing and keeps existing shared files. See [usage sync](MIDAS_USAGE_SYNC.md) for coverage,
deduplication, privacy, recovery, and verification details.

## Choose the menu-bar account

Open **More actions → Menu-bar provider**, then choose a provider and an account.
The selection is remembered separately for each provider. **Follow current account** follows the
provider's active account. Account choices include both the nickname and identity; Hide personal
information replaces those labels with account numbers.

The circle uses that account's remaining allowance: Codex's weekly limit, or its explicitly
reported monthly allowance when no weekly limit exists. A missing account or unavailable quota
stays unavailable instead of showing another account's balance. A failed refresh marks retained
usage as last known. Changing this choice does not switch the Codex or Claude CLI login, and
combined spend totals keep their existing scope. Connected accounts continue refreshing even
when the account chosen for the circle differs from the active login.

An optional Codex email filter below still restricts which accounts are available. Remove it
if you want to choose between all saved Codex logins.

## Limit Codex to one OpenAI account

The optional local preference `midasCodexAccountEmailFilter` limits Codex to a normalized
OpenAI email address. Set it in the `com.designprism.midas` defaults domain, then restart Midas.
Only matching accounts appear in Codex usage, including cached quota rows and cloud history.
If that account is unavailable, Midas does not fall back to another OpenAI login.

With this filter enabled, Codex spend and token totals use account-verified cloud history.
Combined device history and ambient local session logs are excluded because they cannot
reliably identify the OpenAI account that produced every event. Cloud history may have a
shorter reporting window or unavailable dollar estimates. Other providers retain their existing
usage scope. Saved connections and shared-history contributions are preserved.

Remove the preference and restart to restore the normal multi-account behavior.

## Multiple Claude accounts

1. Open **Settings → Providers → Claude → Add Claude account**.
2. Sign in to the account you want to connect. If Google sign-in stalls in the embedded window,
   cancel, reopen **Add Claude account**, and choose **Continue with email** instead.
3. For email sign-in, open Claude's email link. If it displays a verification code, enter that code
   in the embedded sign-in window using **Enter verification code**.
4. Click Midas's **Continue** button below the web page. Check the verified email, optionally choose
   a nickname, and click **Save account**. Saving also enables Claude in the panel.
5. Repeat for the other account. Each attempt uses a separate temporary web session.

Both accounts remain listed under **Claude accounts**. Select an account in settings to inspect its
usage, email, plan, and latest refresh. The main Claude display keeps each account's limits separate.
A failed credential cannot fall back to another account's browser, CLI, or Keychain identity.

To reconnect an expired account, use **Add Claude account** and sign in to the same email. Midas shows
**Reconnect account** and preserves the existing organization selection. A failed save leaves the
verified sign-in available for retry. If embedded authentication is unavailable, the manual session-key
or OAuth-token field remains available. Do not share the credential file or commit it to source control.

These connections do not change the active Claude Code login. Claude Code dollar estimates cover
recorded activity, combined across Macs when Sync is enabled, and appear once per provider rather
than as an account-by-account bill.

## If data is missing

Refresh usage once, then inspect the provider's connection status. A connected account can
still have history pending or unavailable. Codex weekly remaining and banked resets should appear
from the last successful cache even before a live OAuth refresh finishes; **Waiting for first
update** with **Unavailable** resets while spend already shows means identity matching failed
to hydrate that cache. For Codex, use the account's reconnect action if its
connection has expired. If tokens appear but dollars do not, inspect Codex estimate options:
automatic pricing needs a usable priced sample, or you can supply your own blended rate.
Finishing setup does not wait for every provider request; background refresh continues.

## Choosing a spend period

Use the spend period menu next to **AI Spend** to choose **This month**, **Last 30 days**, or
a recorded month. Each provider uses its source calendar. Shared history and cloud reports use
UTC, while local transcript scans use this Mac’s time zone. Open **Estimate details** to see
which providers contribute to the total.

Recorded months come from valid daily history for displayed providers. A selected historical
month remains selectable if its cached history disappears. Recorded history can be incomplete,
and changing the spend period does not change provider quota reset schedules.

## Comparing months

Open **Monthly history** from the main Midas panel or the Usage window sidebar. **Compare
monthly totals** in Overview opens the same view. Browsing history leaves the menu bar’s
spend period unchanged.

Select a provider above the charts to filter the dashboard and monthly table together.
**All providers** restores combined history. Changing the filter leaves your accounts,
notifications, budget and menu bar totals alone. The token or USD selection follows you
between these views.

In **Dashboard**, click a bar or use Command–Left and Command–Right to move between periods.
Choose **Day**, **Week** (Monday start), **Month**, **Quarter**, **Year**, or **All**. Click the
comparison date to choose a previous period, a year earlier (52 weeks for a weekly comparison),
or another earlier period. The largest matched change uses providers observed on both sides.
For weeks and months, the paired bars compare daily amounts in the selected period and
the comparison period. Hover for both values or click to inspect the selected period’s day.
A missing or partial reading leaves a gap. Incomplete token counts stay labeled and do not
feed token projections or percentage changes for the affected totals.

Select a calendar square to inspect a day. Gray means recorded zero and blank means unavailable.

The monthly projection uses the daily average including today so far. It requires at least four
days, every day through today for each contributing provider, and complete prices for USD.
It disappears on the last day of the month. A spike means yesterday reached at least twice the
average of at least seven recorded days in the preceding 14 days.

In **Monthly table**, each row shows recorded tokens and estimated USD for a calendar month,
newest first. Choose **Tokens** or **Est. USD** to change the bars and percentage column.
Click a row to see the
absolute change, then inspect each provider’s contribution and recorded days. Click again to
collapse the breakdown. The provider set follows Overview, including its sync and account
filters. Bills and metered balances stay separate. An estimate can cover fewer sources or days
than the token count. A dagger (†) marks a partial estimate. Spend changes are withheld
when either comparison period has unpriced records.

The current month appears first. Its change compares both months through the latest recorded
day, capped at the prior month’s length. For example, on March 31 the March total still includes
all recorded days, while the comparison stops on the 28th or 29th. Completed months compare
their recorded subtotals. An asterisk flags differences in coverage or incomplete records.
A dash means no value or no comparison, including a zero denominator. A gap never counts as
zero, and a change never skips over a missing month. A 365-day window can include parts of
13 calendar months.

Choose **Explore month** to open that period in the dashboard. Expand a provider to inspect
model totals, reported days, and any estimate revisions. When the same recorded token and model
counts are repriced, the breakdown can show the first complete estimate alongside the latest.
The total uses the latest accepted source value.

### Local details and privacy

**Inspect devices** shows individual reports before cross-device deduplication. Copies can
overlap. Use the combined total for actual recorded usage. **Explore projects and sessions on
this Mac** uses the local Codex or Claude scanner cache where attribution exists. Filter by
model and click a directory label for sessions, or group by agent or hour. Directory names
can coincide. The detail may cover only a subset of a shared period. Codex account filters
and cloud-only history exclude unverified local sessions. **Hide Personal Info** hides local
and device details. Project and session labels stay out of shared publications and backups.

### Value and alerts

Enter a monthly USD plan price per provider in **Value**. Ratios divide this month’s API
estimate by a positive monthly price. A partial estimate has no ratio. A ratio does not
establish savings. Reported charges remain in their source currency.

Use **History & alerts** to opt into the weekly recap, token spikes, connection failures,
10%-remaining notices, and daily or local session USD thresholds. macOS notification
permission is required. A session threshold checks one session’s recorded cost for the day
on this Mac. It uses the available Codex and Claude caches at most every five minutes on
refresh and skips project lookup. Each alert type fires at most once a day.

In **Settings → Display → More styles**, Minimal shows the amount, Compact adds a change when the current
month has comparable USD coverage, and Live adds up to two provider readings.

### Retention, export, and restore

The local SQLite archive at `~/Library/Application Support/Midas/analytics/history.sqlite`
keeps daily usage for the current sources beyond their rolling windows. It defaults to
lifetime retention starting with available history. Shared records use workspace identity.
Local and cloud records use their source and available account scope. Records outside the
current scope stay out of the displayed totals. Shortening retention to 365 or 730 days
after confirmation prunes the analytics archive across all scopes on this Mac. Original
logs, provider reports, and shared records remain intact.

In **History & alerts**, export the visible daily reports as unencrypted CSV or JSON, or
choose **Encrypted backup** and enter a passphrase of at least 12 characters twice. The
backup uses PBKDF2-HMAC-SHA256 and AES-GCM. Keep the passphrase separately. To restore,
enter it once, choose **Restore backup**, and select the .midas file. Only missing days for
matching sources are inserted in a single transaction. The active retention limit still
applies. Backups exclude plan prices, settings, credentials, and source transcripts.

### Inspecting a provider

Open a provider in the sidebar or choose **Spend history** from its panel. Under **Month by month**,
choose **Costs** or **Tokens** and a six- or twelve-month window. Hover over a bar, use the
previous and next buttons, or select a month in **Monthly records**. Provider comparisons require
matching recorded days or two complete months. They omit estimates with unpriced activity.
The separate **History period** picker filters daily and model details to a recorded month,
the last seven or 30 days, or all available records.

Estimates, provider metering, and billed API costs retain their source labels. Each provider is
shown separately in its original currency. Local records describe activity captured on this Mac;
they do not establish a complete account bill. Source date keys keep their reporting calendar:
UTC for shared usage, Grok Bot, OpenAI API, Anthropic API, Mistral, Codex cloud, and billed cost reports;
local calendar dates for this Mac's transcript history.

History defaults to 30 days. **Load up to 12 months** sets the existing history window to 365
days and requests a refresh. Local transcript providers require local cost history to be enabled;
connected OpenAI and Anthropic API reports can load longer history independently. Provider retention and source
availability still apply, and the first month may be partial. Codex cloud currently supplies only
30 days, and Mistral currently supplies only its current UTC month, so the chart leaves older
months unavailable for these sources. This control does not enable local cost
history when it is off or switch Codex between cloud and local sources.
