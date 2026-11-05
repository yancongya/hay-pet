# Native Remote Pet Deletion Preservation

Date: 2026-11-05. Baseline: `d162e06`. P1 preservation batch accepted at the
automation and isolated real-account levels. This batch preserves pending native work after a proven remote pet
deletion. Recovery to another pet, confirmed discard UI and binary recovery
remain separate required work.

## Scope

- Schema v13 adds an account-bound remote-deletion table without changing the
  local intentional-deletion receipt/compensation table. Upgrades retain the
  existing queue, settings, local deletion markers and microsecond timestamps.
- [Proof client](../../flutter/lib/services/pet_deletion_evidence.dart)
  validates requested IDs, batches at 100 and rejects partial/malformed,
  foreign, duplicate or stale-session results. A 404 is an upgrade error, not
  authority to remove data.
- [Coordinator](../../flutter/lib/services/native_remote_pet_deletion_recovery.dart)
  reserves the existing push lock, reads candidate parents under the existing
  cache gate, requests proof and captures current rows in one Drift transaction.
  [Store](../../flutter/lib/services/native_remote_pet_deletion_store.dart)
  commits the proof, cached tree and original outbox before removing live rows
  and only the exact captured queue entries. No new sync engine is introduced.
- [Shared tree snapshot](../../flutter/lib/services/native_pet_tree_snapshot.dart)
  also serves local intentional deletion; it retains dependency context and
  rejects a request whose claimed pet disagrees with cached ownership.
- [Sync provider](../../flutter/lib/providers/sync_backup_provider.dart)
  preflights native push and checks deletion evidence after a pull page arrives,
  before applying child tombstones, including child-first pages with no pending
  work yet. Each applier deletion rechecks whole-pet pending dependencies inside
  its cache transaction. Proof lookup does not advance the cursor. Web's
  server-first repositories use the no-op recovery adapter.
- [Sync details](../../flutter/lib/screens/settings/sync_detail_screen.dart)
  uses existing settings components to show ordinary pending and preserved
  counts separately. Reads fail independently and old-session results cannot
  populate the new account. No placeholder recovery action is added.
- Suppression markers survive snapshot discard and block old pulls, REST
  refreshes and writes from reviving the removed tree. Pending snapshots block
  ordinary global queue replacement/clear and orphan-media cleanup.

## Acceptance Matrix

| Surface / field or action | Source | Required behavior / evidence |
| --- | --- | --- |
| Proof identity, version and timestamp | Authenticated deletion API | Strict envelope; no authority from 404 or omitted IDs |
| Parent of a pending child | Outbox `pet_id` or cached row owner | Explicit ownership; legacy unknown requests remain untouched |
| Preserved name and pending counts | v13 snapshot and original requests | Correct per-pet/type counts; separate from ordinary queue |
| Cached dependencies and outbox bytes | Account Drift database | Capture before removal; identical after file reopen |
| Account/session switch | Captured session and namespace | Late success/failure cannot expose another account |
| Child-first deletion pages | Existing pull/applier | Preserve before apply, then advance only the normal cursor |
| Concurrent edit / SQL failure | Existing push/cache gates and transaction | Capture current rows; full rollback on failure |
| Surviving pet | Existing repositories and sync | Continue push/pull without clearing preserved work |
| Empty/error/long-name summary | Shared settings components | Widget assertions at 375px and 1x/2x text scaling |
| Web deletion and Flutter online readback | Existing canonical browser journey | Real account regression, not native recovery UI proof |
| Restore/discard interaction and native devices | Not implemented/executed in this batch | Must remain unverified |

## Verification Progress

- Developmental focused r1: 401 passed, one stale schema-version assertion
  failed. Its expected version was updated from 12 to 13.
- Developmental focused r2: 447 passed, one new provider-test failure. The
  fake pet response omitted required timestamps; repaired the fixture, without
  relaxing the production parser or acceptance assertion.
- Focused r3: 474 passed, one real-account test conditionally skipped, two
  widget failures. They exposed a real account-switch ordering bug: the session
  listener could read dependent providers before their invalidation propagated.
  The summary now clears synchronously and defers reads until propagation ends.
- UI/provider rerun: 80 passed. Full Flutter analyze: no issues.
- First full Flutter run: 2748 passed, six conditional real-account tests
  skipped, 31 failures from four remaining v12 assertions in the historical
  migration suite. Frozen old-schema fixtures were not changed. Migration and
  remote-preservation rerun, including media-cleanup protection: 109 passed.
- Independent review found two real gaps: new sibling pending work could appear
  after candidate collection, and an indefinitely stalled proof request could
  hold the push lock. Added incoming-deletion candidates, transactional
  whole-pet dependency checks and a 15-second total proof timeout with a late
  response guard. Seven new regression scenarios cover the two timing windows,
  legacy owner resolution, no-pending cascades and lock release. The reviewer
  rechecked these changes and found no remaining actionable issue in that scope.
- The first review-fix run hit `No space left on device` and a SQLite open
  failure; it is not a pass. SIGINT released its compiler processes, but Flutter
  returned zero despite the reporter failure. The shared runner now rejects
  reporter failure markers and disk-full diagnostics even with exit zero; two
  wrapper regressions were added. Script/governance tests: 24 passed.
- After the user's explicit permission, removed only this project's generated
  `.dart_tool/flutter_build`, `build/test_cache` and three
  `build/*.cache.dill.track.dill` files. No tracked files or active handles were
  found there. `build/web`, dependencies and account data were retained. Disk
  availability recovered to about 1.5 GiB; no global cache or Trash was purged.
  Review-fix rerun with one test worker: 261 passed. Canonical Flutter groups
  also now use one worker to limit temporary disk use.
- Per the user's cleanup request, redundant focused-run logs are removed once
  their failure causes and results are summarized here. Permanent regression
  tests and the final acceptance evidence are retained.
- First final full suite: 2787 passed, six conditional real-account tests
  skipped; full analyze passed. Canonical r1 passed backend 507, Flutter
  contract groups 391/1991, config/tag real-account tests and a fresh Web build,
  but stopped at the new catalog real-account scenario. The new test required
  cursor advancement on the terminal empty page. The existing backend uses
  `has_more = len(changes) == limit`, so an exactly full final page is followed
  by an empty page with an unchanged cursor; production pull already handles
  this contract. The test now asserts exactly three advancing deletion pages
  and the terminal empty page without relaxing data-preservation assertions.
  Real-account catalog recheck: seven passed. No product source changed for
  this test correction. Canonical r1 is not accepted as a complete run.
- Final rerun directory: `output/playwright/remote-preservation-20261105-r2/`.
  Flutter full suite: **2787 passed, six conditional real-account tests
  skipped**, exit 0 (3:17). Full analyze: no issues. Script/governance tests:
  **24 passed**. Whitespace check passed.
- Final canonical r2 completed with exit 0. Backend contract group: **507
  passed**; Flutter contract groups: **391 and 1991 passed**. The config and tag
  real-account tests passed; the native record/photo/settings/catalog bundle
  passed all ten tests, including its four conditional real-account cases.
  Thus all six full-suite conditional cases actually ran against isolated
  backends. Backend warnings were dependency deprecations from Starlette and
  python-jose, not failed assertions; this was not a new full-backend run.
- The same canonical run passed MCP SDK/SSE real-account checks, a fresh release
  Web build, two Flutter Web startup checks and the authenticated browser
  journey. Browser audits reported no automated errors in **96 Web states**
  (90 rendered, six non-admin redirects) and **30 Flutter Web tab states**.
  These are bounded first-viewport checks, not full UI acceptance.

## Real-Account Evidence

All paths below are relative to the final r2 evidence directory. The native
file-database scenario and browser journey use different disposable accounts;
the two clients within each scenario are verified as the same account.

- `native-catalog-sync.json`: API `http://127.0.0.1:19080/api/v1`, account
  `973e4d5a-4534-4180-9ea3-6a1a5285f418`, two independent logins and file-backed
  clients. The new `remote_delete_unsent_child_preservation` case retained exact
  queue bytes, cached uploaded-attachment metadata and deletion proof after
  database reopen. Three child-first deletion pages and a terminal empty page
  were consumed, ordinary queue clear was blocked, a surviving pet's record
  synced to the second client, and stale full pull did not resurrect the tree.
  A separate control account could not read the target deletion evidence.
- `journey-summary.json`: origin `http://127.0.0.1:19080`, account
  `c7b2d369-5988-4890-bf50-59331c1d7a61`. Both clients performed weight form
  create/edit and attachment operations with API/reload readback. The existing
  Web delete confirmation was cancelled and then confirmed; Flutter Web removed
  the active deleted pet without reloading and kept the survivor unchanged.
  Profile-media upload/crop/relogin and account A/B/A checks also passed their
  existing scope. This is online UI evidence, not native recovery interaction.
- Actually viewed `web-created-flutter-observed.png`,
  `flutter-created-web-observed.png`, `bidirectional-form-edits.png`,
  `pet-delete-flutter-realtime.png` and `pet-delete-web-result.png`. The weight
  values and surviving pet were visible. Green avatar/cover pixels in the last
  screenshots are the deliberately uploaded test image, not missing avatars.
  The deletion confirmation screenshot was not accepted as a visual end-state.
- Screenshot review found an existing P2 gap: an event seeded with
  `record_type=checkin` but without `event_category=checkin_record` renders the
  raw `checkin` subtitle in Web details. The source is
  [DetailsView.vue](../../frontend/src/views/DetailsView.vue), its event-label
  fallback and shared `RecordRow`. Track localized legacy/unknown-category
  fallback separately; no claim of complete page localization is made here.

Final commands (from the repository root, except analyze):

```bash
bash scripts/run-flutter-test.sh --concurrency=1 --reporter expanded
# From flutter/: flutter analyze
python3 -m unittest discover -s scripts/tests -v
HAYPET_RUN_WEB_SMOKE=1 HAYPET_RUN_AUTH_JOURNEY=1 \
HAYPET_WEB_PORT_A=15390 HAYPET_WEB_PORT_B=15391 \
HAYPET_API_PORT=19080 HAYPET_MCP_API_PORT=19085 \
HAYPET_PET_CONFIG_API_PORT=19082 HAYPET_USER_TAG_API_PORT=19083 \
HAYPET_VUE_PORT=15377 \
HAYPET_UI_AUDIT_DIR=output/playwright/remote-preservation-20261105-r2 \
bash scripts/smoke-sync-e2e.sh
git diff --check
```

## Cleanup

- All test sessions completed and all seven isolated test ports were released.
  The temporary focused-recheck backend/database was removed. No preview was
  restarted, and all previously assigned subagents were already closed.
- With no tracked files or open handles in the approved paths, removed the
  regenerated `.dart_tool/flutter_build` (about 50 MiB) and `build/test_cache`
  (about 93 MiB). No matching `build/*.cache.dill.track.dill` remained.
  Preserved `build/web`, dependencies, source, account data and permanent tests.
- Removed duplicate developmental/full/analyze/script logs from r1 and the four
  isolated service logs in `/tmp`. Keep r1's failed `canonical.log` and passing
  `catalog-recheck.log`; final logs, JSON and screenshots remain in r2 (about
  13 MiB). Earlier failure causes/results are summarized above rather than
  retained as multiple redundant logs. No global cache or Trash was cleared.

## Remaining Boundaries

The full recovery workflow still needs new entity IDs, owned-media reupload,
canonical attachment lookup and explicit check-in/lesson dependency remapping.
Missing binaries must retain the recovery item. Metadata or a `local://` URL
does not prove the original bytes exist. The public `/uploads` mount must be
addressed with P4; adding an authenticated alternative alone is insufficient.

No physical-device, simulator, restored-media or native recovery-screen visual
acceptance is inferred from SQLite or widget tests. No personal account,
user preview restart, push, deployment or NAS/Tunnel change is part of this batch.
