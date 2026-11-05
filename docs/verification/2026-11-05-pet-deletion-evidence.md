# Remote Pet Deletion Evidence

Date: 2026-11-05. Baseline: `601e160`. P1 prerequisite batch: a bounded,
authenticated deletion-proof lookup. Accepted for the implementation,
automated and real-account API scope below; this is not the native conflict
recovery/discard implementation or UI acceptance.

## Scope And Contract

- [Lookup route](../../server/src/routers/sync/pull.py) accepts 1-100 explicit
  pet IDs and returns minimal deletion envelopes with `Cache-Control: no-store`.
  Existing `/sync/pull` response shape and cursor semantics are unchanged.
- [Shared predicate](../../server/src/services/pet_lifecycle.py) requires no
  current pet row, the latest own pet log to be a deletion, and no foreign pet
  history. It evaluates these conditions in one SELECT with no autoflush;
  exact child receipts and the lookup use the same predicate.
- [Data contract](../flutter/DATA_CONTRACT.md#remote-pet-deletion-evidence)
  distinguishes proof from missing rows/404 and forbids copying the proof's
  change ID into the normal pull cursor. Native preservation must precede any
  later local removal; this batch does not implement that removal.
- Vue continues to delete through [pets API](../../frontend/src/api/pets.ts)
  and [pet store](../../frontend/src/stores/pet.ts). Flutter's existing API and
  repository paths remain unchanged; its real-account test exercises the new
  endpoint directly, not a user-facing recovery workflow.
- Local BeeCount reference
  `reference/BeeCount-Cloud/src/routers/sync/pull.py` informed bounded reads and
  non-mutating response enrichment. Its ledger model is not copied.

## Acceptance Matrix

| Action / state | Expected result | Evidence |
| --- | --- | --- |
| REST or sync deletion of parent/children | Minimal parent proof matches the actual last tombstone | Authenticated API fixtures and real HTTP |
| First child-only page | Explicitly requested parent proof is available ahead of its normal page | API pagination checks and real HTTP |
| Live, unknown, foreign or ambiguous history | Indistinguishable empty proof list | API failure-closed matrix |
| Latest log is create/update, even with older clock | No stale deletion proof | Stream-order test |
| Duplicate IDs and 1/200-character boundaries | Preserve first-requested order; no UUID-only restriction | Query tests |
| Missing/blank/oversize IDs, more than 100 IDs | Reject whole request | 422 boundary tests |
| Missing/invalid authentication | Reject without exposing a pet identity | 401 tests |
| 100 IDs or empty helper input | One SELECT or zero SQL; never write/flush | SQL observer and pending-ORM-state tests |
| Lookup before normal replay | Keep all stored tables and cursor unchanged | Full DB snapshot and replay checks |
| Flutter pending children and recovery UI | Remain deferred until a dedicated client batch | Not implemented/accepted here |
| Android/iOS screens and OS lifecycle | No platform behavior changes in this batch | Not executed |

## Checks

- New backend suite: 48 passed, 28.35 seconds, as reported by the scoped test
  agent. It wrote only `server/tests/test_pet_deletion_evidence.py`.
- Existing pet deletion and pet/tag lifecycle preflight: 170 passed. This ran
  before the final single-SELECT refinement, so final evidence must come from
  the complete suite below, not this preflight alone.
- Focused Flutter analyze for the changed catalog real-account test: no issues.
- Script/governance tests: 22 passed, recorded in
  `output/playwright/pet-deletion-evidence-20261105-r1/script-tests.log`.
- Full backend regression: 1021 passed, exit 0, 548.90 seconds. See
  `output/playwright/pet-deletion-evidence-20261105-r1/backend-full.log`.
  Its 4931 existing Starlette/JOSE deprecation warnings are not hidden or
  described as a warning-free backend.
- Canonical r1: exit 0. Required backend contracts 507 passed; Flutter groups
  391 and 1670 passed; config and tag real-account cases each passed; the
  native repository/transport bundle passed all 10 tests. None of the six
  conditional real-account tests stayed skipped in this run. Flutter sync
  analyze, fresh release build, dual preview and browser journey passed.
  See `output/playwright/pet-deletion-evidence-20261105-r1/canonical.log`.
  This batch did not separately rerun the entire standalone Flutter suite.
- Independent read-only review found no actionable new issue in the predicate,
  route, backend tests or Dart HTTP test additions. Media reviewer and test
  author completed their assigned scopes; all three subagents are closed.
  Final whitespace and script/governance checks are repeated before commit.

Canonical command (repository root):

```bash
HAYPET_RUN_WEB_SMOKE=1 HAYPET_RUN_AUTH_JOURNEY=1 \
HAYPET_WEB_PORT_A=15390 HAYPET_WEB_PORT_B=15391 \
HAYPET_API_PORT=19080 HAYPET_MCP_API_PORT=19085 \
HAYPET_PET_CONFIG_API_PORT=19082 HAYPET_USER_TAG_API_PORT=19083 \
HAYPET_VUE_PORT=15377 \
HAYPET_UI_AUDIT_DIR=output/playwright/pet-deletion-evidence-20261105-r1 \
bash scripts/smoke-sync-e2e.sh
```

## Real Account And Browser Evidence

`native-catalog-sync.json` records API origin `http://127.0.0.1:19080/api/v1`,
user `26a3c24f-4afe-488b-aac7-c6a68b295c6b`, two independent authenticated
logins and two file-backed Drift clients. Each scenario confirms identical
proofs before the parent tombstone page, unchanged pending data/pull responses
and denial to a separate control account:

| Deletion entry | Pet ID |
| --- | --- |
| REST | `e8cc1fbb-91dd-4132-88db-4e41c1bc86f7` |
| Sync push | `70eb3458-3099-4756-bb26-9c9344b76e7a` |
| Native repository | `01dfa74a-3a2b-4e66-8f3c-cb21b68a9b93` |

The browser journey uses a different isolated account,
`d4180252-6c58-42c5-8f7b-8118f3cbc229`, shared by its Vue and Flutter Web
clients against `http://127.0.0.1:19080`. `journey-summary.json` reports
`ok: true`; it is not the same account as the repository test above.
The existing online delete journey also retained the survivor and removed the
active deleted pet without reloading Flutter. This does not prove offline
conflict recovery.

Inspected this run's `web-created-flutter-observed.png` (44.5 g),
`flutter-created-web-observed.png` (45.6 g) and
`pet-delete-flutter-realtime.png` (survivor profile). The latter's green avatar
is the intentionally uploaded `#19b564` file fixture, not a preset illustration.
The broader automated page sweep is render coverage, not complete visual,
CRUD, permission, animation or physical-device acceptance.

All test processes exited. The seven temporary ports were confirmed released;
the user's 5177/5190 previews were not restarted.

## Remaining Work

The native client still needs durable, account-bound preservation of pending
work, cursor-safe deletion handling, recovery to a surviving pet and confirmed
discard actions. Plain `pet_id` replacement is unsafe: new record/photo IDs,
owned media reupload, canonical attachment lookup, check-in task links and
lesson audio IDs need explicit remapping. Missing originals must retain the
recovery item. The media read path still has a public `/uploads` mount; private
recovery must address that bypass with P4, not claim authorization from a
successful public download. These findings are retained in the shared contract
and PLAN, not a second roadmap.

No user preview restart, personal-account mutation, push or deployment is part
of this batch. Only disposable test databases/accounts are used.
