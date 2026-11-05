# Settings Field Sync Verification

Date: 2026-11-05. Baseline: `4b5aa68`. Status: **accepted within the scope below**.
This batch does not complete the full regression Goal or native device acceptance.
Acceptance combines the unchanged product's full suites, canonical r3's lower
layers and focused r5's complete browser journey. Canonical r3 itself exited 1;
it is not relabeled as a successful full orchestration run.

## Scope and Sources

The existing settings sync entity, append-only log, account stores and outbox
remain the write path. The protocol is defined in
[settings v2](../flutter/features/settings.md#field-level-protocol-v2).

| Surface | Source |
| --- | --- |
| Authenticated effective snapshot and leaf conflict handling | `server/src/api/account_settings.py`, `server/src/services/account_settings.py` |
| Web session-bound HTTP, durable requests and UI | `frontend/src/api/settings.ts`, `frontend/src/stores/settings.ts`, `frontend/src/views/SettingsView.vue` |
| Flutter field protocol and platform persistence | `flutter/lib/services/settings_field_protocol.dart`, `account_settings_store.dart`, `drift_account_settings_store.dart`, `drift_sync_change_store.dart` |
| Flutter controls and consumers | `flutter/lib/providers/settings_providers.dart`, `flutter/lib/screens/settings/settings_screen.dart` |
| Reproducible cross-client UI and theme evidence | `scripts/smoke-sync-e2e.sh`, `scripts/smoke-authenticated-sync-journey.mjs`, `scripts/audit-web-pages.mjs` |

## Field Matrix

All rows require Web form edit, Flutter setting-sheet edit, authenticated GET
readback, reload and relogin. Shared persisted values are not evidence that
every date/language label throughout the application is localized.

| Canonical leaf | Web control | Flutter control | Web edit | Flutter edit | Reload | Logout/login | API / both directions |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `weight_unit` | Unit select | Record preference / unit | Pass | Pass | Pass | Pass | Pass |
| `date_format` | Date select | Record preference / format | Pass | Pass | Pass | Pass | Pass |
| `theme` | Theme segmented control | Appearance options | Pass | Pass | Pass | Pass | Pass |
| `language` | Language segmented control | Language options | Pass | Pass | Pass | Pass | Pass |
| `show_system_logs` | Audit switch | System log switch | Pass | Pass | Pass | Pass | Pass |
| `media.max_avatar_size` | Avatar limit | Combined avatar/cover size | Pass | Pass | Pass | Pass | Pass |
| `media.max_cover_size` | Cover limit | Combined avatar/cover size | Pass | Pass | Pass | Pass | Pass |
| `media.max_record_photo_size` | Record image limit | Combined record/album size | Pass | Pass | Pass | Pass | Pass |
| `media.max_album_size` | Album image limit | Combined record/album size | Pass | Pass | Pass | Pass | Pass |
| `media.max_video_size` | Video limit | Video size options | Pass | Pass | Pass | Pass | Pass |
| `media.allow_video` | Video switch | Video attachment switch | Pass | Pass | Pass | Pass | Pass |

Creation is not a separate settings form: an account initially reads effective
defaults. The matrix covers subsequent field edits, not creating a pet or record.
All eleven persistence fixtures differ from defaults. Null/delete reset and
legacy migration are protocol/file-store tests, not a claimed reset-button UI.

Media policy consumers include Web AvatarUpload/ImageUpload/PhotosView and
Flutter profile picker, record ImageUploadWidget and album picker. Existing
media access and upload services are reused, not replaced.

## Automated Evidence

Logs: `output/playwright/20261105-settings-fields-r1/`.

- Backend focused receipts/projection: 86 passed after six review regressions
  first failed in `backend-review-red.log` and passed in `backend-review-green.log`.
- Final backend rerun: 1272 passed, one Windows-kernel-only case skipped in
  `backend-all-r2.log`. The earlier 1266-pass log predates the review fixes.
- Web: 621 tests, typecheck and production build passed. Existing large bundle
  warnings remain; this is not performance acceptance.
- Theme helper regression: 15 passed, including English navigation labels
  (`20261105-settings-fields-r2/theme-navigation-tests.log`). Its doubles do not prove browser PNG
  decoding or actual theme persistence; those require the joint journey.
- Final Node helper regression: 20 passed (`r3/helpers-final.log`).
- Final Python script/governance regression: 26 passed (`r5/script-governance.log`).
- Flutter final full suite: 3140 passed, six conditional skips in
  `flutter-all-final.log`; final analyze is clean in `flutter-analyze-final.log`.
  Final migration/legacy fixtures: 40 passed in `flutter-final-fixtures.log`.
  Earlier failed/interrupted runs are retained, not counted as passes.
- Canonical r3: MCP SDK/SSE, 737 backend tests, Flutter groups 394 / 2292 / 109,
  two real-account config/tag cases, analyze, release build and the native group
  passed. The native group has ten tests: four real-account file-DB journeys
  and six transport-injection guard cases, not ten native-device tests.
- Focused browser r5: exit 0, full `journey-summary.json` with `ok: true`.
  It reused r3's release build and existing Playwright installation; no app
  source, assets, dependencies, plugins, SDK or build flags changed.
  `r5/reuse-build.json` records source hashes, SDK revision, flags, origin and
  binary hash. The source/binary hashes were checked again after execution.

Unless prefixed otherwise, r3/r5 above mean
`output/playwright/20261105-settings-fields-r3/` and
`output/playwright/20261105-settings-fields-r5/`.

Canonical r2 (`output/playwright/20261105-settings-fields-r2/canonical.log`)
passed MCP SDK/SSE, 737 backend contract tests, focused Flutter checks, a fresh
release build and the ten-test native group. It exited 1 in
the browser settings journey: automation targeted the exiting Flutter settings
route before returning to the root. Navigation now waits for route transitions
and accepts English Home/Photos labels. Diagnostic r3 then failed before loading
Flutter because the isolated server was no longer listening. Neither run is
canonical acceptance; the final browser retry is recorded below.

Diagnostic r4 reached settings and much of the page audit, then was deliberately
stopped after an independent review found four false-positive risks: final API
values were not compared, six persistence values matched defaults, fresh-client
login was mislabeled relogin, and those fresh clients had no theme pixel check.
The journey now checks all eleven non-default values through reload and actual
same-document logout/login on both clients, authenticates the resulting user
IDs, compares final API values, and checks theme pixels on both same-context and
fresh-client logins. Seventeen Node helper tests pass. Diagnostic r5 stopped
before settings because reusing r4's database collided with the journey's fixed
protocol fixture IDs; r6 uses a new isolated database, like the canonical runner.
No product acceptance is inferred from the earlier r4 JSON.

Diagnostic r6 exposed a modal still open after an early Escape; the test now
clicks its actual dismiss control and waits for closure. R7 completed real
same-document logout/login, then exposed the async API predicate returning
before the offline write had synchronized. Database history confirmed the
write subsequently committed. The helper now explicitly awaits each HTTP
snapshot and compares values before continuing; delayed/mismatched/error
responses have regressions. Twenty Node checks and 24 script/governance tests
pass. R8 passed the strengthened settings journey, then stopped in the later
pet-deletion realtime case because real logout intentionally disables device
auto-sync. The test now records that toggle before logout and restores it
through the UI afterward. Diagnostic services/databases have been stopped and
removed. Canonical r3 subsequently passed settings, profile media, deletion and
the theme/page audits, but stopped in the final member-password check: a text
locator chose a hidden desktop-header pet name after the earlier narrow audit.
The check now targets the visible home heading. Focused r4 was deliberately
stopped when review found that the remaining account-switch scenario also
requires desktop navigation; that scenario's viewport is now explicitly set.
R5 completed the entire browser journey with a fresh database and r3's unchanged
build. No timeout threshold or product assertion was relaxed. Raw failure logs
and failure snapshots remain; redundant intermediate PNG sweeps were removed.

Review fixes cover backdated legacy writes expanding earlier deletion scopes,
historical deletes with ignored payloads, original-device/unclamped-time checks
for pre-fingerprint receipts, per-leaf pending protection, and media policies
rechecked at their consuming controls. Failed runs remain available as evidence.

## Final Runtime and Visual Evidence

- Backend: `http://127.0.0.1:18090`; Vue: port 15377; Flutter Web: 15390/15391.
  Final ephemeral real-account user ID: `722df63f-6c81-4473-ba28-9182ec93c3e1`.
  The disposable backend/database was removed after the run.
- `settings-journey.json`: eleven leaves, 25 observed leaf writes, Web-to-Flutter
  and Flutter-to-Web UI, all non-default reload/actual logout-login values,
  fresh-client login, video-disabled consumers and offline distinct-field merge.
  Final API values are compared individually; no token injection substitutes
  for the UI login actions.
- `journey-summary.json` also confirms record/media flows, profile uploads,
  pet deletion, member reset/revocation, both existing-client reauth flows and
  A/B/A account/preset isolation without document reload.
- Web audit: 128 states, comprising 120 rendered states and eight non-admin
  redirects. Flutter Web: 30 tab states. Theme options and actual chrome pixels
  are checked at each visited state; this remains first-viewport coverage.
- Inspected final screenshots: same-context Web/Flutter relogin, Flutter-to-Web
  dark mode, fresh Flutter login; Flutter reloads at light 375/626 and dark 390;
  Web settings at dark 375/626/1280 and light 390. Controls/text fit those sampled
  viewports and switch themes. Other captured states are automated evidence,
  not individually reviewed visual acceptance.
- English selection still leaves parts of Flutter page content in Chinese.
  Internal scrolling, all language/date consumers, native UI, report export and
  animation coverage remain in PLAN; this batch does not declare them complete.

## Build and Cleanup

The post-r3 changes are scripts/docs only. Focused r5 invoked the existing
`smoke-authenticated-sync-journey.mjs` against isolated services and the verified
r3 build, without another Flutter build or full-suite rerun. The temporary
launcher was removed after execution; origin, flags and hashes remain in
`reuse-build.json` and the runtime inputs above.

The config helper previously killed its wrapper shell but left the backend
alive. `cleanup-red.log` reproduces this; it now uses `exec env` and keeps its
raw log inside its temporary directory. Canonical runtime logs are likewise
run-scoped. The 26 script tests include config API-failure cleanup and canonical
static-server success/failure cleanup while preserving a build marker.

After every owning job stopped, cleanup removed about 101 MiB of approved
Flutter build/test caches, 753 duplicate intermediate PNGs (about 52 MiB), and
nine legacy raw service logs. Five contained JWT-shaped values and were deleted
without displaying them; the remaining 155 text/JSON/log files scanned clean.
Final evidence, failure snapshots,
maintained tests, dependencies, source, user data and `flutter/build/web` remain;
the reusable binary hash is unchanged. See `r5/cleanup.json`. Test ports were
released; no user preview, push or deployment was performed.

## Acceptance Boundaries

- Only isolated FastAPI test accounts/databases may be mutated. The two UI
  clients must share the verified user ID and backend origin.
- The browser journey uses settings controls, not localStorage writes, to
  change theme. Both selected options and actual screenshot pixels are checked.
- Native Drift file tests prove transactions/reopen, not Android/iOS UI,
  background behavior or physical devices.
- No preview restart, project dependency/toolchain change, push or deployment is
  part of this batch. The existing canonical runner owns a temporary Playwright
  package; focused diagnostics reuse the already installed runtime. Approved regenerable Flutter caches may be cleaned only
  after the owning jobs stop; source, account data and final evidence remain.
