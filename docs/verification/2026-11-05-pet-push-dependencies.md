# Pending Pet Push Dependencies

Date: 2026-11-05. Baseline: `53f5e13`. P1 scope: submit pending pet
create/update before their weight, expense, event and photo requests, including
selected-child foreground pushes. Status: accepted for the implementation,
automated and real-account scope below. Final canonical r1 exited 0 on frozen
product/test sources; remaining P1-P7 and native screens are not accepted here.

## Contract And Sources

- [Sync engine](../../flutter/lib/services/sync_engine.dart) owns the existing
  push gate and batches. The queue may place a coalesced pet update after its
  children, so sequence is not proof of dependency order.
- [Creation caller](../../flutter/lib/services/record_creation_sync.dart)
  selects the newly saved child. Its pending pet is included automatically;
  the engine must not translate parent rejection into child rejection and
  trigger local rollback of an unsubmitted record.
- [API client](../../flutter/lib/api/client.dart) exposes a pre-send hook after
  asynchronous authentication lookup. The child batch rechecks current queue
  and session there; actual-submission tracking distinguishes parent errors
  from child attempts. Requests already handed to transport cannot be recalled.
- [Backend](../../server/src/routers/sync/push.py) handles input sequentially
  with existing per-entity receipts and ownership checks. No API/schema or
  second queue is introduced. Vue's server-first APIs remain unchanged.
- [Data contract](../flutter/DATA_CONTRACT.md#pending-pet-dependencies)
  defines dependency selection, receipt validation, concurrent replacement and
  boundaries. Local BeeCount reference `reference/BeeCount-Cloud/src/routers/sync/push.py`
  supplies queue/receipt discipline, not a directly reusable pet dependency
  graph or Hay!Pet ownership contract.

## Action Matrix

| Action / state | Expected behavior | Evidence |
| --- | --- | --- |
| Full or selected child push, pending pet create/update | Parent confirmation/reconciliation precedes a separate child HTTP batch | Four entity types, parent actions and selection modes |
| Child update/delete | Same prerequisite ordering using explicit `pet_id` | Eight focused cases |
| Parent rejected / omitted / malformed / HTTP error / lost response | Do not submit or alter child retry metadata; no synthetic child result | Focused failure cases |
| Parent idempotent receipt | Existing exact reconciliation, then children | Focused; remote later-deletion conflict remains separate |
| Parent or child changed during HTTP | Current parent pending or changed child snapshot blocks stale child | Replacement, removal and retry-metadata cases |
| Partial progress | Successful tree continues; failed tree remains queued | Mixed-parent and second-batch failure cases |
| Session or persistence failure | Stop before child submission | Focused boundary cases, not OS lifecycle proof |
| Pending pet delete | Do not include deletion as a selected-child prerequisite or submit dependent children | Focused; tree cleanup belongs to deletion store |
| Legacy child without parent ID | Do not guess dependency/ownership | Compatibility case; not legacy ownership repair |
| Native file reopen / foreground record creation | Stable IDs and same-account second-client readback | Three real-account scenarios passed; details below |
| Android/iOS screens | No new layout in this batch | Not executed; VM/Flutter Web are not device proof |

## Current Evidence

- `output/playwright/pet-dependency-red.log`: original engine reproduced 43
  failures; 13 cases passed. Failures show child-before-parent or selected-child
  requests excluding the pending pet. No old acceptance test was removed.
- `pet-dependency-focused-r1.log`: 160 passed after implementation.
- `pet-dependency-focused-r2.log`: 168 passed including additional child
  update/delete cases; covers the new suite plus existing engine and receipt
  suites.
- `pet-dependency-analyze-focused.log`: no issues in initial engine/test scope.
- `pet-dependency-native-focused.log`: 65 dependency cases passed, including
  a real file-backed outbox ACK transaction failure and reopen. This is
  SQLite/VM evidence, not a device process-kill test.
- `pet-dependency-full-r1.log`: 2415 passed, 6 conditional skips. This snapshot
  is not final acceptance: independent review subsequently identified parent
  HTTP errors reaching child rollback/retry bookkeeping and token-lookup
  mutations bypassing the second batch's snapshot check.
- `pet-dependency-dispatch-red.log`: all three late-token child/parent/session
  cases failed before the dispatch fix. `pet-dependency-dispatch-green.log`:
  179 passed after dispatch validation and actual-submission tracking. Existing
  multi-account session fixtures emit Drift's generic multiple-instance warning
  from separate `AppDatabase.memory` instances; it is not a runtime test failure.
- `pet-dependency-analyze-r2.log`: five changed API/engine/caller/test items
  have no issues.
- `pet-dependency-creation-focused-r1.log`: 239 passed, 1 conditional real-account
  skip. Includes 48 new file-backed repository tests for three record types
  and photos, parent create/update, HTTP 401/403/422/503, lost response and
  malformed receipt. Child rows and exact outbox/retry metadata survive reopen;
  existing child-request rejection rollback tests remain in place. These 48
  tests were added after review and run with the fix, not executed as a red run.
- `pet-dependency-full-r2.log`: 2466 passed, 6 conditional skips on the final
  source snapshot. `pet-dependency-analyze-final.log`: full analyze clean.
- `pet-dependency-scripts-r1.log`: 22 script/governance checks passed. Final
  documentation/whitespace checks are repeated before commit.
- `output/playwright/pet-dependency-20261105-r1/canonical.log`: completed with
  exit 0. Backend contracts 459 passed; Flutter groups 391 and 1670 passed;
  fresh release build, dual previews and authenticated browser journey passed.
  The backend emitted 3443 existing Starlette/JOSE deprecation warnings; this
  batch does not update those dependencies or claim a warning-free backend.

Final canonical command:

```bash
HAYPET_RUN_WEB_SMOKE=1 HAYPET_RUN_AUTH_JOURNEY=1 \
HAYPET_WEB_PORT_A=15390 HAYPET_WEB_PORT_B=15391 \
HAYPET_API_PORT=19080 HAYPET_MCP_API_PORT=19085 \
HAYPET_PET_CONFIG_API_PORT=19082 HAYPET_USER_TAG_API_PORT=19083 \
HAYPET_VUE_PORT=15377 \
HAYPET_UI_AUDIT_DIR=output/playwright/pet-dependency-20261105-r1 \
bash scripts/smoke-sync-e2e.sh
```

## Real-Account Evidence

`native-catalog-sync.json` records backend `http://127.0.0.1:19080/api/v1`,
user `8b8f1664-dbac-4a10-aeb8-de3c984a3a44`, two independent authenticated logins
and two persistent Drift files. The existing separate control-account
isolation check also passed. These are repository/API tests, not native forms.

| Scenario | Pet ID | Observed result |
| --- | --- | --- |
| Selected child, offline parent create | `ebd0f2c3-0d96-43be-b595-994d2a749217` | Reopened queue kept parent behind child; HTTP sent only pet, reconciled it, then sent the original weight request |
| Selected child, offline parent update | `b061299c-b681-42c1-9040-233b1b7a0d18` | Same order and exact snapshots; unrelated pet/tag requests remained unsubmitted |
| Foreground record with pending offline parent | `5e2f1e78-e137-4a39-9830-59290141ac2a` | Existing create repository returned the stable child, with parent then child requests and no erroneous rollback |

All three cases compare API fields and both file clients after pull/reopen.
The canonical native bundle passed all 10 tests: four real-account suites and
six transport harness tests. Config and tag real-account tests each passed
separately, so none of the six conditional tests remained skipped in canonical.

Inspected browser artifacts `web-created-flutter-observed.png` and
`flutter-created-web-observed.png`: the sequential Web-to-Flutter 44.5 g and
Flutter-to-Web 45.6 g creation steps are visible with the same preset avatar.
These images cover those captured home states only, not every field, internal
scroll area, dialog or native screen. `journey-summary.json` confirms completed
same-account browser acceptance for user `3ce94f3e-79dd-4dc8-afec-faea30cceb93`.
Its rendering sweep covers 96 Web states (90 rendered, 6 expected non-admin
redirects) and 30 Flutter Web tab states, not all actions or animation frames.

All seven temporary test ports were checked and released. The three delegated
review/test tasks are closed; no SDK job remains. No push/deployment or restart
of the user's 5177/5190 preview was performed.

## Remaining Boundaries

- An idempotent pet receipt proves that request was previously accepted, not
  that another device has not since deleted the pet. Never-uploaded child
  recovery/discard and parent tombstone handling remain a separate P1 batch.
- No personal database or account mutation, user-preview restart, push,
  deployment or physical-device acceptance is part of this batch.
- This is not acceptance of all profile fields, reports, offline media bytes,
  settings merge or remaining P1-P7 features.
