# Pet Deletion Lifecycle

Date: 2026-11-05. Baseline: `5456342`. Scope: server REST/sync parent
deletion, child tombstones and exact accepted-request recovery. This is a
separate P1 batch, not completion of native pending-child conflict handling.
No push, release, deployment or personal-account modification is performed.

Source anchors: [lifecycle](../../server/src/services/pet_lifecycle.py),
[record receipts](../../server/src/services/record_sync.py),
[photo receipts](../../server/src/services/photo_sync.py),
[Flutter pull](../../flutter/lib/providers/sync_backup_provider.dart),
[file-backed journey](../../flutter/test/catalog_sync_real_account_smoke_test.dart)
and [browser journey](../../scripts/smoke-authenticated-sync-journey.mjs).

## Implementation

- The existing REST and sync entrypoints share `pet_lifecycle.py`. Delete
  weight, expense, event and photo rows in the business transaction, including
  check-in children, course media and inactive record attachment projections.
- Flush photo deletion before record deletion so the record projection hook
  cannot generate a second attachment tombstone. Emit one child tombstone per
  removed row, with its pet ID and a version newer than row/history clocks.
  Append the parent tombstone last; broadcast only after the outer commit.
- Retain uploaded files for existing orphan-media maintenance. Pet deletion
  must not unlink a binary that another record could still reference.
- Accepted exact child requests can recover a lost response after the parent
  is deleted. Ownership and explicit same-account parent tombstones are checked
  before acknowledging; retries do not replay rows or emit more change events.
  Fresh writes and uncertain/foreign legacy ownership are rejected.
- Native record-delete payloads retain their pet ID; server record tombstones
  retain verified provenance even when the record predates sync history.
  Photos use the same provenance requirement. An absent row's unknown delete
  requires an owned pet ID; request data cannot claim unproven old tombstones.
  Existing legacy rows also check foreign parent history before receipts.
- Flutter now reloads its existing pet notifier before requesting child data
  or advancing the cursor. A cascade may span pages with the parent last;
  child tombstones trigger the same selection refresh. Removing the final pet
  clears media state. Failed refresh and account replacement retain the cursor.

## Field And Action Matrix

| Fields / action | Source and consumer | Required evidence |
| --- | --- | --- |
| Pet ID, owner and delete action | Pet API and sync router; shared lifecycle service | Both entrypoints, unauthorized/foreign requests, parent resurrection |
| Child IDs, pet_id and deletion clocks | Weight/expense/event/photo models and sync logs | One tombstone each; parent last; future row/history clocks |
| Attachments, check-ins and course media | Photo projection hook and existing business tables | Active/inactive projections, task children, actual uploaded bytes retained |
| Exact create/update/delete request identity | Account-scoped request fingerprint and historical ownership | Lost response, later parent deletion, repeat without writes, negative ownership cases |
| Business rows and stream transaction | Existing savepoint and outer transaction | Photo/record flush, child/parent log, commit failure and neighbor-item isolation |
| Flutter file cache and pending receipts | Existing SyncEngine, Drift outbox and SyncPullApplier | Same real user with two logins; queue reopen, exact retry, target pull and file reopen |
| Web delete confirmation and Flutter Web selection | SettingsView and existing account realtime providers | Cancel, confirm, selected pet disappears without document reload, sibling survives, reload |
| Native pending-child recovery UI | Native repository and sync-detail workflow | Not implemented or accepted by this batch |

## Verification

Status: accepted for this server lifecycle and Flutter refresh scope. Final
canonical r4 exited 0 on the frozen implementation; no native-device claim.

| Check | Result / evidence |
| --- | --- |
| Full backend `.venv/bin/python -m pytest tests -q --tb=short` (from server) | 973 passed; r2 `backend-full.log`; no server changes afterward |
| Full Flutter via `scripts/run-flutter-test.sh` | 2217 passed, 6 conditional skips; r1 `flutter-full.log`; Flutter sources unchanged afterward |
| Full Flutter analyze | Clean; r1 `flutter-analyze.log`; scoped analyze also clean in r4 |
| Final canonical | 459 backend contracts, Flutter groups of 391 and 1457 passed; fresh release build, dual preview and authenticated journey completed |
| Conditional real-account tests | All six actually executed: config, tags, records, photos, settings and catalog; native bundle also ran six response-loss harness checks |
| Script governance | 22 passed; final documentation/whitespace check required before commit |
| Browser state smoke | 96 Web states (90 rendered, 6 permission redirects) and 30 Flutter Web states; not all fields, scroll content or visual states |

Final command from the repository root:

```bash
HAYPET_RUN_WEB_SMOKE=1 HAYPET_RUN_AUTH_JOURNEY=1 \
HAYPET_WEB_PORT_A=15290 HAYPET_WEB_PORT_B=15291 \
HAYPET_API_PORT=18980 HAYPET_MCP_API_PORT=18985 \
HAYPET_PET_CONFIG_API_PORT=18982 HAYPET_USER_TAG_API_PORT=18983 \
HAYPET_VUE_PORT=15277 \
HAYPET_UI_AUDIT_DIR=output/playwright/pet-delete-20261105-r4 \
bash scripts/smoke-sync-e2e.sh
```

Evidence is ignored under `output/playwright/pet-delete-20261105-r1/` through
`r4/`. The seven temporary ports were released after exit. All batch subagents
were closed; the user's 5177/5190 preview was not restarted.

### Real Accounts

- Backend: `http://127.0.0.1:18980`; all accounts belong to isolated disposable
  databases and authenticate through the real API, not mock tokens.
- File clients: `a40e0abb-3e88-4e67-9215-3d561117edfb`, with two logins and two
  persistent Drift files. REST and sync each remove four submitted children
  plus the attachment projection, then the parent. Drop an accepted response,
  reopen the queue, retry exactly without new changes, reject fresh requests,
  pull into both files and reopen again. See r4 `native-catalog-sync.json`.
- Browser clients: `7acbc3af-48fb-43e4-b789-a2233e0be91f`, verified on both
  clients. Cancel leaves the pet and stream unchanged; confirm emits exactly
  six child-first tombstones. Flutter removes the active pet without document
  reload and shows the unchanged survivor; both clients verify 404 child routes
  and reload state. See r4 `pet-deletion-journey.json` and `journey-summary.json`.
- Inspected the Web result and Flutter realtime result screenshots: the
  deleted entry is absent and the survivor is selected. The confirmation PNG
  captures an early animation frame without the visible modal; it is **not**
  evidence of the modal's visual final state. Cancel/confirm actions passed,
  but stable confirmation-overlay capture remains a P2 visual follow-up.

### Failures Retained

- r1: four Flutter refresh tests failed before the production fix. Final
  focused runs reached 341 passed; final-pet and session replacement cases
  are included in the full 2217. The initial server full run was deliberately
  interrupted around 39% after legacy provenance review, not accepted.
- Record provenance review finished with 302 focused tests passed; legacy
  deletes now retain verified parent IDs and reject unproven/foreign history.
- r2 photo review: eight failures and one pass reproduced unknown-delete and
  foreign-parent-history holes. The first full photo rerun also caught changed
  null-create error precedence; the corrected photo suite passed all 65.
- r2 canonical: backend, Flutter and file-client checks passed, but the browser
  test queried a ChoiceChip as plain text. Actual screenshot/semantics showed
  a checkbox with an accessible name. This canonical run failed overall.
- r3 canonical: selection succeeded; the selected-hero assertion omitted the
  default avatar's initial from the accessible name. It also failed overall.
- r4: validate selectors against both captured DOM shapes first, including
  normalized whitespace and avatar initials, then rerun the unchanged full
  canonical workflow successfully. The snapshot check is harness diagnosis,
  not a substitute for that final authenticated UI run.

## Remaining Boundaries

The following list records the server batch's boundary at its own acceptance.
Subsequent local-tree compensation evidence is tracked separately in the
[native deletion batch](2026-11-05-native-pet-deletion.md); remaining work is
authoritative in [PLAN](../PLAN.md).

- Local native pet deletion still needs atomic tree/outbox cancellation and
  safe restoration after definitive rejection; late child writes/readbacks
  must not recreate orphans. Existing compensation snapshots are in memory;
  restart-safe rejection recovery requires persistent compensation state, not
  only restoring the parent. This batch's file replay is not that path.
- Truly unuploaded child records after remote parent deletion need explicit
  recovery/discard actions, not indefinite failed queues. Legacy child
  tombstones without pet_id cannot be assigned to a parent by guessing.
- Pending parent creation must precede child submission, including selected-ID
  foreground pushes and coalesced queue ordering.
- Android/iOS device UI, offline media bytes and all P1-P7 features remain
  separate acceptance work. Browser and file-backed tests do not prove them.
