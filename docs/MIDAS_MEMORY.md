---
summary: Why Midas could report gigabytes of memory, the measured causes, and the scan/cache invariants that keep the footprint small.
read_when:
  - Investigating memory, footprint, or scan-cost reports.
  - Changing cost-usage scanning, caching, refresh cadence, or WebView retention.
---

# Midas memory footprint

## After 0.61.1: repeated background work

A December 21 profile of 0.61.1 averaged a third of a CPU core over 82 minutes,
with a 2.5 GB median footprint and 24 GB written. Three causes, and the rule each fix adds:

- Compressed Codex sessions that repeat an already counted session were inflated
  in full on every scan and then dropped. The session id is now read first, and
  an unchanged repeat is remembered in the Codex cache. Totals are unchanged.
- Sync re-encoded every page of saved history to discover that none had changed.
  `MidasUsagePageMemo` keeps a digest of each page's rows and skips pages whose
  file is untouched since this process verified it. A new stored field must be
  added to `MidasUsagePageFingerprint`; a test counts the fields.
- Decoded peer history was evicted by its own superseded revisions, then decoded
  again. The cache now holds one checkpoint per device, up to one million records.

These caches are capped and `MidasUsageMemoryCaches.removeAll()` drops them under
memory pressure. History already in canonical order is merged in one pass; rows in
any other order still take the identity path.

On the hub, SQLite reads through a whole BLOB to reach a later column, so storing
one new page read every stored page. Keep recurring lookups on `V2_INDEXES`.

### Daily burst after a price list refresh

On December 25 macOS reported 34 GB written in 8.5 hours, three quarters of it from inflating Codex
archives, although no archive had changed. The models.dev list covers hundreds of providers and is
fetched daily; any price change in it made every Codex cost look stale. The app and sync keep separate
caches, so both reread every archive. Costs now go stale only when a rate of a model in the cache
changes. See [model pricing](model-pricing.md#lookup-rules).

### Smaller events and fewer repeated parses

A December 24 heap and CPU profile of the same build held eleven event arrays (765 MB)
plus 214 MB of 64-character id strings. Each fix keeps the published JSON unchanged:

- `MidasUsageRowID` keeps a hex digest as 32 bytes inside the event instead of a
  separate string, and optional counts and amounts no longer spend 16 bytes each.
  `MidasUsageSyncCompactStorageTests` guards the size of one event.
- Codex subagents marked as repeats made each scan inflate and parse their parents.
  They are now sessions of their own (see `docs/codex.md`) and read once.
- `ParsedLogCache` keeps parsed Muse and Gemini usage per file until that file changes. Gemini
  transcripts were the largest remaining cost in a December 24 profile of 0.62.0: every sync and
  usage refresh parsed all of them, including conversation text that holds no usage.
- `MidasTimestamp` computes the common timestamp shape directly. Never create a
  date formatter per value; anything unusual still goes through a shared formatter.
- The Antigravity check skips process lines that name neither `antigravity` nor `agy`
  before copying or matching them; compiler command lines can be megabytes long.
- Plan history rewrites only the provider whose readings changed.

## 0.47.1: shared-history allocation and scan persistence

The October 17 profile of 0.47.0 found a physical footprint of 1.1–1.6 GB,
with a 1.7 GB high-water mark after about 30 minutes. `leaks --noContent`
reported zero leaked bytes. The heap instead contained large JSON buffers,
several complete event arrays, and allocator fragmentation from repeated sync
processing. This is a different workload from the earlier session-scanner issue:
shared history now includes several devices and many copied events.

The fixes preserve the existing numeric schema, source identities, byte limits,
offline outbox, and pricing coverage:

- Startup reuses the decoded cache rather than reading and decoding it twice.
- Large saved snapshots and hub/folder publications use structural scanning and
  bounded decoding: at most 512 rows and 256 KiB per decoder batch. Metadata,
  keys, and individual rows are capped at 64 KiB, including unknown extension
  fields; oversized extensions are rejected. This avoids a whole-history
  Foundation JSON index while preserving normal generated snapshots and outboxes.
- Saved envelopes, uploads, and canonical publication-size validation use a bounded
  encoder and a shared byte-emission path. Size-only validation counts bytes
  without constructing a full publication buffer; escaping and size limits remain
  compatible with Foundation JSONEncoder.
- Recurring history retention, ledger aggregation, and atomic cache writes run on
  one worker actor, with cancellation and connection-generation checks before
  applying results. Startup restoration still performs one synchronous decode
  and merge; this change does not claim asynchronous startup restoration.
- Ledger deduplication skips canonical JSON for identical records, uses typed
  identities, and accumulates compact day/model totals instead of retaining a
  second corpus of values. Valid record ordering and floating-point sum order
  remain deterministic.
- Export retains one event/size/heap-position table, reuses an encoder, rejects
  copied prefixes before encoding, and reuses compiled model-name validation.
- Publication validation calculates each distinct UTC day once. Stable ID hashing
  writes hexadecimal bytes directly and remains compatible with published IDs.
- Explicit autorelease pools bound codec, per-file export, and entire scan work.
  Network receive buffers reserve only a validated Content-Length and release
  their retained bytes immediately after completion.
- An unchanged Codex scan does not encode and rewrite its whole numeric cache.
  A bounded 16-path clean-scan stamp preserves throttling and includes file
  identity, size, and modification time so atomic replacement cannot inherit
  freshness from the previous file. Force refresh bypasses this throttle.

Validation covers exact ID vectors, UTC boundary timestamps, nil/zero and
overflow totals, copied sessions, capped exporter replacement, unchanged cache
writes, active appends/deletions, atomic cache replacement, slow disk writes,
disconnect cancellation, and offline restart. A fixed private numeric corpus is
also compared across both builds; source logs, credentials, and account
identities are not included in public profiling artifacts.

For future checks, compare physical footprint and its high-water mark across
several complete collection/exchange cycles. RSS alone omits compressed pages,
and a smaller live heap alone does not prove the allocator released its pages.

### Fixed-corpus release comparison

Three interleaved fresh-process runs of 0.47.0 and the final 0.47.1 release
(source `d83d70d70`) used the same fixed numeric corpus and observation time.
The probe decodes shared history, merges the ledger, retains an unchanged local
publication, and encodes that publication. Both versions produced the same
golden snapshot SHA-256 and encoded publication size in every run. No source
logs, account identities, or credentials are needed in the published results.

The following are medians. Memory is physical footprint in MiB (1,048,576 bytes),
not RSS. Phase samples follow autorelease-pool drainage. The sampled lifetime
high-water mark includes result verification; kernel counters and final samples
are not captured atomically.

| Physical footprint | 0.47.0 | 0.47.1 |
| --- | ---: | ---: |
| Sampled lifetime high-water mark | 626.9 MiB | 321.2 MiB |
| After decode | 528.5 MiB | 168.0 MiB |
| After merge | 163.0 MiB | 259.1 MiB |
| After unchanged-history retention | 283.9 MiB | 290.9 MiB |
| Final process sample | 209.1 MiB | 321.4 MiB |

| Elapsed time | 0.47.0 | 0.47.1 |
| --- | ---: | ---: |
| Decode | 1.04 s | 1.57 s |
| Merge | 0.52 s | 0.34 s |
| Retain unchanged local history | 1.44 s | 0.48 s |
| Encode publication | 0.33 s | 0.34 s |
| Sum of the four measured phases | 3.33 s | 2.72 s |

The measured peak falls about 49% and total elapsed work about 18%. Bounded
decoding takes longer; merge and retention are faster. Some intermediate and
final samples are higher, so this result is not evidence that every allocation
phase or settled sample is smaller. The timing total is the median of each
run's phase sum; these are elapsed timings, not CPU-time samples.

A second three-pair comparison isolates whole-envelope persistence encoding.
Both modes use the same final-build bounded decoder and the same publication
and pending-outbox values. Only encoding differs: Foundation's previous
whole-envelope JSONEncoder path versus bounded encoding. Both outputs have the
same byte count and decode to identical publications and outbox values.

| Envelope comparison | Whole-envelope encoder | Bounded encoder |
| --- | ---: | ---: |
| Peak before round-trip verification | 585.6 MiB | 253.5 MiB |
| Encode elapsed time | 1.04 s | 0.95 s |
| End-of-encoding sample | 379.3 MiB | 253.5 MiB |

These probes exclude raw session-log scans, provider polling, network exchanges,
UI/widgets, and cache fsync. They do not establish a whole-app memory budget,
long-uptime behavior, or a speedup for every workload. Retained numeric history
still consumes memory; bounded codecs control temporary indexing and encoder
graphs rather than removing history.

### Live app observation

The final signed, notarized build was installed at the normal Applications path
and observed through repeated live exchanges with three devices. Existing
multi-account tracking, the private connection, rolling 30-day scope, and combined
totals remained enabled. No usage source was disabled to obtain these results.

| Observation | 0.47.0 warm process | First candidate `7359f7fe6` | Final `d83d70d70` |
| --- | ---: | ---: | ---: |
| Window | 180 s | 480 s | 480 s |
| Samples, approximately every 250 ms | 701 | 1,891 | 1,892 |
| Median physical footprint | 1,434.2 MiB | 914.4 MiB | 441.9 MiB |
| Highest sampled footprint | 1,631.4 MiB | 1,326.7 MiB | 778.8 MiB |
| Final sample | 740.2 MiB | 329.9 MiB | 394.7 MiB |

The final kernel lifetime high-water counter was 778.9 MiB. The earlier 0.47.0
process already had about 30 minutes of uptime when its shorter observation
started. Both candidates were fresh launches. Provider responses, active usage,
and refresh phases can differ, so these observations are not a controlled
whole-app A/B benchmark or evidence about longer uptime. The fixed-corpus tests
above provide the matched comparison. `leaks --noContent` found zero leaked bytes
in the final live process; allocator fragmentation remains possible between
refreshes even with a smaller temporary workload.

### Test isolation

The full serial Swift Testing run passed 4,568 tests across 516 suites. After
repeated suite-heavy runs on the same signed-in user, that user's `cfprefsd` had
exhausted its directory descriptors, temporarily making existing preferences unreadable. The
on-disk settings remained intact; restarting only the affected user's daemon
restored access. Prefer a dedicated test user or VM for full-suite repetition,
and hermetic or in-memory defaults in test fixtures.

## Earlier scanner profiles

Why Midas could sit at 1.8 GB in Activity Monitor, what actually caused it, and the
invariants that keep the menu bar process small. Profiled October 15, 2026 against a
machine with 2.2 GB of Claude session logs (1,562 files), 2.2 GB of Codex rollout logs
(321 files), 1.7 GB of Muse session logs (1,122 files), and an 84 MB Codex trace DB.

## Symptoms vs. live memory

The running 0.46.0 process (29 h uptime) reported:

- Physical footprint **1,801 MB**, peak **4,953 MB** (`footprint`, `phys_footprint_peak`).
- `Malloc Small` dirty **1,640 MB** across ~2,490 regions.
- Live heap only **~28 MB** in ~170k allocations (`heap`, `leaks`: 0 leaks).

So there was no leak and no large retained model. The reported footprint was freed
malloc pages that stayed dirty or swapped because the allocator could not unmap
fragmented regions: a few live bytes per 16 KB page pin the whole page, and
`malloc_zone_pressure_relief` cannot reclaim partially live regions (verified
empirically: relief released 0 bytes after scans whose live set was 2 MB inside a
256 MB zone). Under system pressure the same process later purged to **118 MB**
without restarting, confirming the residue theory.

The fix is therefore not "free more" — it is **allocate less, less often, and drain
autorelease pools so transients never interleave with long-lived objects**.

## What allocated

Measured with a temporary probe driving `CostUsageScanner.loadDailyReport` over the
real logs (scratch cache, 30-day window), footprint sampled at 50 ms:

| Scan                     | Before     | After      |
| ------------------------ | ---------- | ---------- |
| Claude cold (first scan) | 25.9 s     | 25.7 s     |
| Claude warm (unchanged)  | 0.8 s      | 0.2 s      |
| Claude window slide +1 d | ~26 s (full reparse) | 0.8 s |
| Claude 60 d after 30 d   | 26.8 s (full reparse) | 0.2 s |
| Codex warm               | 8.5 s      | 7.9 s      |

Live bytes after every scan were ~2 MB once pools drained; without an explicit pool,
each Claude scan left ~145 MB of autoreleased JSON graphs alive until the thread
pool happened to drain. Reports were identical before and after (same day entries).

Drivers, in order:

0. **The Meta session-log scanner read whole files.** `MuseSessionLogScanner.loadSummary`
   loaded each Muse `session.jsonl` with `readToEnd()` (up to 140 MB per file here,
   1.7 GB total) and fully JSON-parsed every line, including multi-MB `retained_frame`
   lines, on every Meta refresh — no streaming, prefilter, pools, or cache. After the
   cost-scanner fixes shipped in 0.46.1, a fresh launch still ramped linearly to a
   **3.59 GB** footprint peak in ~21 s inside `appendResponses`. This was the largest
   single spike and much of the original residue.
1. **Window slides forced full reparses.** `requestedWindowExpandsCache` treated the
   daily forward slide of the rolling window as an expansion and set
   `forceFullScan`, bypassing per-file mtime/size freshness and incremental offsets.
   Alternating 30-day and 60-day (prior-period) requests evicted each other's rows
   via `pruneDays`, so each width reparsed the whole corpus. Up to ~3 full
   2.2 GB Claude reparses per day, each peaking at several hundred MB.
2. **Every scan rebuilt everything.** The full cache JSON (12 MB for Claude) was
   decoded, day aggregates rebuilt from all retained rows, the cache re-encoded and
   rewritten, and every retained row repriced — even when no file had changed.
3. **Autorelease accumulation.** Per-line pools existed inside the JSONL reader, but
   per-file work (cache dictionary churn, row merges, report building) ran in the
   enclosing pool for thousands of files at a time.
4. **Secondary retention.** One offscreen `WKWebView` per account data store with no
   count cap (each keeps a WebContent process), relief scheduled before the async
   usage-sync export scan ran, and no response to system memory-pressure warnings.

## Fix shipped in 0.46.2

- **Streaming Meta scanner.** `appendResponses` now streams via `CostUsageJsonl.scan`
  with a `model_completed` byte prefilter (the marker also appears inside stringified
  `record_json` children), parses from `Data` without String round-trips, and drains
  an autoreleasepool per line and per file. Measured on this machine after the fix:
  startup peak **129 MB** (was 3.59 GB), steady footprint **~50 MB**, RSS ~164 MB
  (was ~2 GB). The sync exporter's Meta path already streamed and was left as-is.

## Fixes shipped in 0.46.1

- **Backward-only full scans.** `requestedWindowExpandsBackward` gates
  `forceFullScan` for Claude, Codex, and Pi. A forward slide cannot add rows to an
  unchanged file, so freshness/incremental paths are sufficient.
- **Retained-window union (Claude).** Scans parse against the union of the requested
  and cached windows (`retainedScanRange`); only the cached-side extension is clipped
  to 92 scan days, and the retained window always covers the full requested window
  (requests up to 365 days are never truncated). Current-30d and prior-60d fetches
  share one cache; rows that age out of the union are pruned. Claude cache artifact
  bumped to `claude-v6.json` for one clean rebuild.
- **Dirty-tracked persistence (Claude).** A scan that parsed nothing skips the day
  rebuild and the whole-cache re-encode/write.
- **Report memoization.** Built reports are memoized under a content fingerprint of
  every builder input (day aggregates, repricing-relevant row fields, range, pricing
  stamp). Repeat refreshes over an unchanged cache skip reconciliation and repricing.
- **Per-file autoreleasepools** in the Claude, Codex, and Pi scan loops, and around
  cache JSON decode/encode.
- **WebView retention cap.** At most 2 idle dashboard WebViews are kept; LRU eviction
  never touches busy entries.
- **Pressure response.** `MemoryPressureMonitor` evicts cached WebViews and returns
  free malloc pages on `.warning`/`.critical`; usage-sync completion also relieves.

Regression gates live in `Tests/CodexBarTests/CostUsageRetainedWindowTests.swift`
(same-size/same-mtime mutation proves no reparse occurs), alongside the existing
`CostUsagePerformanceGateTests`.

## Invariants for future work

- Never let a window-width change invalidate per-file work: widen the retained
  window, don't reparse. Only a backward expansion beyond the retained window, a
  parser/pricing change, or an explicit force may reparse unchanged files.
- Any loop over session files drains an autoreleasepool per file.
- Session logs are streamed (`CostUsageJsonl.scan`) with a byte-level prefilter before
  any JSON parsing; never `readToEnd()` a session log — files reach hundreds of MB.
- Numeric cost-cache reads/writes still use whole-file JSON; keep them rare
  (dirty-tracked). Shared-history publications use bounded row decoding; do not
  reintroduce a whole-history Foundation index on that path.
- New retained caches need a hard entry cap and an eviction path on memory pressure.
- `malloc_zone_pressure_relief` is best-effort cosmetics, not a budget tool. If
  footprint matters, measure `phys_footprint` high-water during the work itself.

## Known follow-ups

- Codex warm refresh still takes ~8 s on this machine (priority-turn trace scan plus
  incrementally parsing active rollout files). It is CPU/energy, not retained memory.
- Cold scans peak at ~200–350 MB transiently, dominated by `JSONSerialization`
  object graphs per candidate line. A field-extractor fast path (as Codex already
  has for some shapes) could cut this further.
- The models.dev pricing catalog (~1.6 MB JSON) is decoded whole and retained;
  pruning it to providers/models actually seen would trim steady-state live bytes.
