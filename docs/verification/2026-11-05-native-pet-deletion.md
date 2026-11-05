# Native Pet Deletion Recovery

Date: 2026-11-05. Baseline: `9af6f6c`. This P1 batch covers native local
pet-tree deletion and durable compensation. It does not finish the entire
offline/sync backlog or claim Android/iOS device acceptance. No personal
account, deployment, push or preview-server restart is authorized by this run.

Status: accepted for this implementation, automation and real-account scope.
Final canonical r1 exited 0 on frozen sources; physical-device/native-UI and
remaining P1 work are explicitly outside this acceptance.

## Implementation

- [Deletion store](../../flutter/lib/services/native_pet_deletion_store.dart):
  v12 adds an account-bound marker, immutable deletion request, full parent and
  weight/expense/event/photo row snapshots, known child IDs and original outbox
  rows. Preparation removes the tree and proven child requests in the same
  transaction as the new parent tombstone. Preserve unknown-owner legacy
  requests; contradictory ownership aborts without changing either tree.
- [Pet repository](../../flutter/lib/repositories/syncing_pet_repository.dart)
  prepares under the existing cache/mutation/push gates. Reopening or repeating
  a pending deletion reuses its immutable request. Local-only tree deletion is
  separate from REST-list cache eviction; omission from a list is not permanent
  deletion proof. No binary files are unlinked by this mutation.
- [Outbox reconciliation](../../flutter/lib/services/drift_sync_change_store.dart)
  confirms only unchanged submitted snapshots. Acceptance atomically dequeues
  and drops the large compensation payload, retaining a minimal marker.
  Definitive rejection, including stale-version conflicts, restores the exact
  rows and original queued sequence/retry/device metadata. Newer/foreign rows,
  newer requests or restoration failures prevent all restoration and retain
  compensation. Unknown HTTP results and incomplete receipts do not restore.
- Child repositories check markers before work and inside commit transactions;
  pending markers defer pull/cursor advancement, confirmed markers consume old
  changes without recreating records. Saved-creation warnings cannot republish
  a suppressed child. Queue clear/replacement cannot bypass these guards.
- [Sync provider](../../flutter/lib/providers/sync_backup_provider.dart) reloads
  pets and existing child notifiers after rejected pet pushes, even when the
  active ID stays unchanged and the next pull is empty. Preserve photo filters
  and stop publication on session/selection replacement or refresh failure.
- Pending compensation disables local orphan-media cleanup, including a
  second check after the confirmation dialog within a database transaction.
  Ordinary record clear/import/logout retain markers. JSON business exports
  are not full recovery images and do not replace the local outbox/compensation.

## Field And Action Matrix

| Fields / action | Source and consumer | Evidence scope |
| --- | --- | --- |
| Pet ID, fields and timestamps | PetRows / native repository / sync push | Snapshot, late reads, session change, exact retries, file reopen |
| Four child tables, check-ins, media metadata and attachments | Existing Drift rows and pending snapshots | Full values restored; owned pending entries removed; unknown/foreign entries protected |
| Request identity, sequence, retry count, last error, device | Existing outbox + PetDeletionRows | Atomic prepare, rejection restore, ACK failure and newer-version protection |
| Marker namespace, pending/confirmed and child IDs | v12 migration / repository / pull applier | Old schema upgrade, sparse child pulls, no-parent legacy compatibility, queue replacement |
| Foreground/background recovery | Same receipt reconciliation after reopening | Accepted/idempotent/rejected/unknown receipts; real stale-version conflict |
| Visible pets and child state | Existing notifiers and current marker/queue state | 20 provider cases; delayed GET after recovery; final-pet and unchanged-ID refresh |
| Cleanup availability | Data management / native cleanup utility | Pending-snapshot scan/execute guard; not a complete storage-cleanup visual audit |
| Native screen interaction and OS lifecycle | Android/iOS application | Not executed in this batch; file-backed VM tests are not device proof |

## Verification

Evidence logs are ignored under `output/playwright/native-pet-delete-*.log`;
the final canonical directory is `output/playwright/native-pet-delete-20261105-r1/`.

| Check | Result |
| --- | --- |
| Full Flutter test runner | 2350 passed, 6 conditional skips; `native-pet-delete-full-r2.log` |
| Full Flutter analyze | No issues; `native-pet-delete-analyze-r2.log` |
| New recovery / child guard / provider suites | 133 passed; `native-pet-delete-review-green.log` |
| Existing catalog mutation and harness checks | 196 passed, 1 real-account conditional skip; focused r3 |
| Session injection on the new transaction boundary | 245 passed; `native-pet-delete-session-r2.log` |
| Script/governance tests | 22 passed; final documentation/whitespace check repeated before commit |
| Final canonical backend | 459 passed; no backend source changes in this batch |
| Canonical Flutter groups | 391 and 1590 passed; fresh release build and dual preview passed |
| Conditional real-account tests | All six executed: config, tags, records, photos, settings and catalog; native bundle also ran six harness checks |
| Authenticated browser journey | Exit 0; 96 Web states (90 rendered, 6 permission redirects), 30 Flutter Web states; not whole-page/all-field visual acceptance |

Final canonical command, using independent ports and disposable databases:

```bash
HAYPET_RUN_WEB_SMOKE=1 HAYPET_RUN_AUTH_JOURNEY=1 \
HAYPET_WEB_PORT_A=15390 HAYPET_WEB_PORT_B=15391 \
HAYPET_API_PORT=19080 HAYPET_MCP_API_PORT=19085 \
HAYPET_PET_CONFIG_API_PORT=19082 HAYPET_USER_TAG_API_PORT=19083 \
HAYPET_VUE_PORT=15377 \
HAYPET_UI_AUDIT_DIR=output/playwright/native-pet-delete-20261105-r1 \
bash scripts/smoke-sync-e2e.sh
```

The catalog real-account scenario now includes actual native deletion of a
cached tree with an unuploaded local weight. A later API edit rejects the
first deletion; reopening restores the complete tree and exact child request.
A new explicit deletion then loses its accepted response, reopens and retries
idempotently; two file clients must contain no children afterward. Its result
is recorded in `native-catalog-sync.json`.

### Real-Account And Visual Evidence

- Native files: user `d49cb919-179e-4a63-8f9d-2e746235add3`, two authenticated
  logins and independent persistent files at backend `http://127.0.0.1:19080`.
  Native deletion pet `3a2c01c1-4c3b-4b36-b8ae-0ea9ac0af42a` verified the real
  version rejection, restoration of its unuploaded weight/outbox, explicit
  second deletion, lost accepted response, exact retry and empty second file.
- Browser: user `a590fcf9-f7f9-4328-9a8b-fed03d2d9a95` on both clients;
  `pet-deletion-journey.json` confirms cancel then confirm, six child-first
  tombstones, active-pet removal without reload, survivor preservation and
  reload readback. `journey-summary.json` is the complete successful run.
- Inspected `pet-delete-web-result.png` and `pet-delete-flutter-realtime.png`:
  the deleted pet is absent and the surviving pet is selected. The solid-color
  uploaded avatar is the preceding profile-media test fixture, not avatar
  artwork acceptance. The confirmation PNG again captures the pre-dialog
  frame and does not prove its final visual state.
- Those screenshots also show an unresolved age-month discrepancy for the
  same survivor (Web 2 years 6 months; Flutter 2 years 7 months). Recorded in
  PLAN as P2; it is not repaired or accepted by this deletion batch.
- Temporary test services exited and their seven ports were released.
  User preview ports 5177/5190 were not restarted. Both implementation agents
  and the bounded independent reviewer are closed. No push/deployment ran.

### Failures Retained

- Focused r1: 16 failures were test assumptions: 15 expected an unwrapped
  SQLite exception instead of the production background-isolate wrapper;
  one compared unspecified business-row order. Trigger error identity and all
  persisted fields remain asserted; outbox sequence remains ordered.
- Focused r2: new deletion/child tests passed, but 12 old catalog cases used
  the raw local-delete helper or assumed all HTTP errors authorize rollback.
  Updated the explicit receipt contract and kept newer legacy-producer
  injection as direct test-only writes, without weakening production guards.
- Independent review reproduced six failures for terminal version conflicts
  and queue replacement bypass. Both paths were fixed; a delayed-GET test
  also verifies that a recovered pet is filtered by current, not stale, state.
- Full r1: 2332 passed, 6 conditional skips, 18 failures. Seventeen old session
  cases assumed parent-only writes or intercepted the retired cache callback;
  injection now occurs after tree/marker/outbox writes before COMMIT and also
  asserts marker rollback. One photo test waited for HTTP while deliberately
  holding the new preflight cache gate; it now asserts no request is issued.
  Full r2 passed all 2350. The first analyze also reported an unused test
  import; the final full analyze is clean.

## Remaining Boundaries

- Remote pet deletion while this device holds never-uploaded children still
  needs explicit recovery/discard UX; it is different from this device's own
  transactional deletion and compensation.
- Parent-before-child queue dependencies, normalized settings merge, offline
  media bytes and native UI/OS lifecycle acceptance remain separate P1 work.
- No physical-device crash/power-loss, Android/iOS screen or background-media
  claim follows from file reopen, SQL failure injection or browser evidence.
- Profile/report visual coverage, storage cleanup across every account and
  viewport, release/deployment and external backup services remain in PLAN.
