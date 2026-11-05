# Native Pet And Tag Durability

Date: 2026-11-05. Baseline: `f88d427`. Scope: P1 native pet/user-tag
mutations, exact backend receipts, REST catalog change streams and creation
recovery UI. `4af5a5b` contains the delegated receipt portion; the integrated
working tree is the acceptance target, not that partial commit in isolation.
No push, release, deployment or personal-account mutation is authorized here.

## Implementation

- Native pet/tag CRUD now reserves the existing push gate, commits the stable
  entity and outbox in the same account-scoped Drift transaction, and submits
  that exact change. Pending creation edits keep the UUID and create action.
  Reads retain their existing entity-specific pending/merge protections.
- Definitive rejection restores only the unchanged attempted row/outbox pair.
  Unknown transport results retain durable work; a post-commit internal error
  carries the existing ID through `SavedRecordCreation`. Old-account HTTP
  completions cannot publish into a replacement session.
- Backend ownership checks precede exact historical receipts. The original
  request is acknowledged without replay after later edit/delete; equal-time
  different payloads remain conflicts. Pet REST writes now append a canonical
  snapshot/tombstone transactionally, then broadcast. REST pet/tag timestamps
  advance beyond current rows and historical clocks.
- Providers recover and deduplicate persisted creations. Existing pet forms,
  album tag management and lesson tag management reuse their controls and
  error presentation, block duplicate saves and retain inputs on rejection.
- Native tag deletion remains idempotent when a history-only tombstone arrives
  before its row. Full regression reproduced the error in both pending-pull and
  cursor-refresh tests; the real-account case now also covers offline creation
  followed by deletion before the first successful upload.
- Pet REST drafts and sync snapshots send an absent/cleared species as `""`,
  matching the existing backend string contract. Other nullable fields still
  send null. The response-loss harness only drops an HTTP 200 with nonempty,
  all-accepted receipts; rejection/malformed/error responses reach the client
  unchanged, with no false claim that a server commit occurred.

## Field And Action Matrix

| Surface / fields | Backend and client sources | Evidence boundary |
| --- | --- | --- |
| Pet ID, name, complete draft snapshot, UTC version | Pet schemas and sync push; Vue pet API/store; native Drift/SyncingPetRepository | File/repository CRUD, exact retry and REST readback; not all profile fields through forms |
| Tag ID, scope, name, icon, color, sort, enabled, version, deleted_at | Shared tag service; Vue userTags store; native Drift/SyncingUserTagRepository | Atomic CRUD, tombstones, reopen, second file client and ownership |
| Creation error and retry UI | PetNotifier/UserTagNotifier, existing profile/album/lesson controls | Provider and widget saved-warning/rejection/double-click tests |
| Pending work and account session | Same AppDatabase and DriftSyncChangeStore; existing SyncEngine gate | Separate reader visibility, write failures, A/B isolation, response loss and changed pending snapshots |
| Other client later edits/deletes | Exact account-scoped request fingerprint and existing append-only stream | Backend contracts and real-HTTP file-client smoke |
| Vue/Flutter Web UI | Existing authenticated browser journey | Only its recorded forms, media, account changes and screenshot viewports; does not execute native Drift factories |
| Android/iOS | Native device workflow | Not performed by these host file-backed tests |

Field-level acceptance is deliberately narrower than the lifecycle coverage:

| Fields | Create/edit | Refresh/reopen | Relogin/cross-client |
| --- | --- | --- | --- |
| Pet ID/name and mutation timestamps | Backend contracts and native real-HTTP CRUD; creation recovery widget tests | Exact retries and two file databases passed | Same-user native logins passed; independent API name edit reached Vue without reload, not a name-form edit |
| Species omitted/empty, null color, separate personality/habit arrays | Dart serialization regression and six backend REST/sync cases; real minimal native draft passed | Backend readback and full sync snapshots checked | All corresponding profile form controls remain unverified |
| Tag ID/name/deleted state | Native real-HTTP CRUD and offline create/edit/delete passed | Source reopen and target-file pull passed | Same-user logins and control-account isolation passed |
| Tag scope/icon/color/sort/enabled/version | Backend/native automated contracts | File-backed automated coverage | This batch's real-HTTP smoke asserts identity/name/deletion, not every metadata field through both forms |
| Avatar/media and attached tag UI | Existing real-account picker/upload/tag journey passed | Vue refresh and Web/Flutter relogin/readback passed | Actual decoded pixels and tag chips checked; not all profile fields or native UI |
| Save failure, duplicate clicks, retry | 15 Provider/widget tests cover pet/profile/album/lesson recovery | Stable-ID recovery and input retention tested | Controlled widget sessions only; native-device UI remains unverified |

## Verification

Intermediate evidence: `output/playwright/catalog-durable-20261105-r1/` (ignored).
The first focused run had 585 passes and one missed-tap test failure: focus
scrolling moved Save outside the viewport before retry. The test now scrolls
to the actual button again and treats missed hit tests as fatal. The corrected
focused run passed 586 cases. The later post-COMMIT test initially counted an
unrelated seeded pending item; it now selects the tested local ID and explicitly
checks that unrelated work remains unchanged. Failed-run logs are retained.

Full analyze initially reported async-context/style warnings. Explicit mounted
checks replaced implicit helper-only recognition; no lint rule was disabled.
Flutter full r1 had 2200 passes, six environment skips and two failures in the
missing-tag tombstone path. After the production fix, full r2 passed 2202 tests
with the same six conditional skips; full analyze is clean. Web's pre-consumer
snapshot passed 455 tests and typecheck. Backend full r1 had 765 passes and 74
failures in eight existing suites after REST pet creation began writing its
required sync log. Compatibility repairs retain exact domain-side effects and
explicitly validate the initial pet event or baseline cursor; the four main
suites passed 38 tests on rerun. These intermediate runs are not final acceptance.
Backend full r2 then passed 839 tests. Canonical r1 still failed when the first
minimal real pet creation sent `species: null`; HTTP 200 contained a rejected
sync result and the old loss injector hid it. The new Dart regression first
failed all three create/update/snapshot cases (`minimal-species-red.log`). After
the API-boundary fix, focused tests passed 202 cases with one environment skip.
The independent backend sidecar added six canonical empty-species cases; its
50-test lifecycle suite passed. No schema was loosened and the minimal real
draft was not changed to supply a breed merely to make the test pass.

### Frozen Final Run

Evidence root: `output/playwright/catalog-durable-20261105-r2/` (ignored).
No source/orchestrator edits occurred during this integrated acceptance.

| Check | Result |
| --- | --- |
| `bash scripts/run-flutter-test.sh` | 2211 passed, six environment-conditional tests skipped |
| `flutter analyze` | No issues |
| `.venv/bin/python -m pytest tests -q` from `server/` | 845 passed |
| `npm --prefix frontend run test:run` | 469 passed in 35 files |
| `npm --prefix frontend run build` | TypeScript check and production build passed |
| `python3 -m unittest discover -s scripts/tests -v` | 22 passed |
| `node --check`, `bash -n`, `git diff --check` | Passed |
| Canonical real-account runner | Exit 0; MCP, 331 backend contracts, 391 sync tests, 1400 pending/account tests and fresh Flutter release build passed |
| Conditional real-account tests | All six actually executed: configuration, tags, records, photos, settings and catalogs |
| Browser journey | Exit 0; 96 Vue states (90 renders, six permission redirects), 30 Flutter Web states, no recorded automation errors |

The four native real-account tests plus six loss-injector checks passed as ten
cases in the authenticated stage. Full-suite skips are not counted as passed.
Backend dependency deprecation warnings, the existing Web chunk-size warning
and Flutter's PWA-option deprecation remain nonblocking; no warning threshold
was changed.

Canonical invocation from the repository root:

```bash
env HAYPET_RUN_WEB_SMOKE=1 HAYPET_RUN_AUTH_JOURNEY=1 \
  HAYPET_WEB_PORT_A=15190 HAYPET_WEB_PORT_B=15191 \
  HAYPET_API_PORT=18880 HAYPET_MCP_API_PORT=18885 \
  HAYPET_PET_CONFIG_API_PORT=18882 HAYPET_USER_TAG_API_PORT=18883 \
  HAYPET_VUE_PORT=15177 \
  HAYPET_UI_AUDIT_DIR=output/playwright/catalog-durable-20261105-r2 \
  bash scripts/smoke-sync-e2e.sh
```

### Real Account Evidence

- Catalog account: `67be5f9d-e231-4cf7-8f53-a42598a44d2b`, two authenticated
  logins against `http://127.0.0.1:18880/api/v1`; independent source/target file
  databases. `native-catalog-sync.json` records three accepted responses lost
  per entity type, exact retry after remote edit/delete, offline coalescing,
  history-only tombstones and control-account isolation.
- Browser account: `8f13844e-227f-424b-998a-3f8c3a8eeacd`, same backend for
  Vue and Flutter Web. `profile-media-journey.json` records an independent API
  login renaming/restoring pet `e1ab25fd-4241-4978-b7f3-40347ac4ba8e`; the Vue
  heading changed in place and retained its document marker. This is realtime
  consumer evidence, not a pet-name form edit.
- `form-journey.json` records bidirectional record forms, actual Flutter media
  pickers, Vue decode/playback, attached tag persistence and Flutter's realtime
  playback-event readback. `member-password-journey.json` records A/B/A account
  switches, exact-user password reset, revoked tokens and same-account relogin.
- `journey-summary.json` has `ok: true`, recorded at
  `2026-11-05T00:50:39.498Z`. The final runner cleaned up its temporary database,
  servers and browsers. All seven dedicated ports were confirmed unbound.
  Test accounts were disposable; personal account data and user previews were
  not modified/restarted. All batch subagents were closed.

### Viewed Screenshots

Actually inspected in this run: `profile-catalog-realtime.png`,
`profile-flutter-uploaded-avatar.png`, `album-flutter-persisted-tags.png`,
`album-web-persisted-tags.png`, `flutter-dark-375-4.png` and
`dark-375-profile.png`. These show the renamed/restored pet, rendered uploaded
avatar and persisted tag chips in the captured light/dark viewports. The 126
state automation sweep does not mean all 126 screenshots were manually reviewed.

The Web video in `album-web-persisted-tags.png` remains at the low-resolution
fixture's intrinsic small size inside its desktop preview. Decode/tag checks
passed, but preview scaling and full internal-scroll usability remain P2 work;
this is not signed off as complete media-viewer UX.

## Remaining Gates

- This batch does not prove complete pet-profile fields, tag-management UI
  parity, settings UI synchronization or all internal scrolling states.
- Parent/child pending-deletion reconciliation, offline binary storage,
  native-device UI, OS termination and background behavior remain separate.
- P1-P7 stay open as listed in `docs/PLAN.md`. Prior screenshot/test results
  cannot substitute for this run; no historical personal database was repaired.
