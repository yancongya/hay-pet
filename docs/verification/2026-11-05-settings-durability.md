# Native Settings Durability

Date: 2026-11-05. Baseline: `abd20e2`. Owner: P1 of the existing active
full-regression Goal. Scope: native account settings and outbox atomicity,
platform-provider integration, v11 additive migration and existing sync-push
receipt/version handling. No new settings
UI, backend endpoint, production account mutation, push or deployment.

## Implementation

- Native settings previously wrote SharedPreferences and then enqueued in
  Drift; compensating rollback could not survive a process interruption.
  `DriftAccountSettingsStore` now stores the normalized document and runs the
  provider's enqueue callback in the existing account database transaction.
- The provider and pull factory share `accountSettingsStoreProvider`. Native
  storage validates the queue connection and namespace; remote merge checks
  pending settings within that transaction. Web retains its scoped preference
  adapter; this is not an alternate synchronization engine.
- Schema v11 only adds `account_settings_rows`. Frozen v2-v9 seconds fixtures
  still exercise the earlier microsecond conversion; v10 microsecond rows and
  existing queues are unchanged by this upgrade and by reopening.
- First access imports only the scope's old settings document, stores its raw
  bytes, and leaves preferences untouched. The committed row prevents repeated
  import. Global/other-account keys are not assigned to the current account;
  corrupt JSON and namespace mismatches fail without destroying the source.
- Current settings/queue migration preserves the existing pair. It does not
  reconstruct historical writes interrupted before both old storage systems
  completed; no historical user database was examined or repaired.
- Review found that an older pull in flight could overwrite a local save after
  its outbox was acknowledged. The native store retains a whole-snapshot version:
  stale pages are consumed without mutation, conflicting equal versions fail,
  and absent defaults can be filled by a compatible equal-version response.
- A local wall-clock version alone would ignore legitimate updates after the
  server clamps a fast device clock. Settings push now returns the stored
  `effective_updated_at`; the unchanged local document adopts it in the same
  transaction as dequeueing. A newer pending edit is untouched; missing server
  versions keep settings pending and request a server upgrade.
- Settings reuse the existing account-scoped request fingerprint and sync log.
  Exact replay resolves its original receipt before LWW, including after remote
  edit/delete and a lost response. Equal-version conflicting requests reject;
  older fingerprint-free logs require a complete action/data match for replay.
  This does not introduce a settings projection, change partial-payload merge
  semantics, or modify pet/tag/record/photo behavior.

## Field And Action Matrix

| Fields / operation | Source and consumer | Evidence |
| --- | --- | --- |
| Weight unit, date format, theme, language | Shared normalizer, SettingsNotifier, settings store; weight provider consumes unit | Native provider A/B/reopen test plus real-account file-client round trip |
| System-log visibility, media size limits, video permission | Same normalized document and complete queued snapshot | Nested partial merge, persistence, alias/validation and real-account checks |
| Save and outbox | Same AppDatabase transaction; DriftSyncChangeStore | Separate-connection visibility, callback failure, real INSERT constraint failure, concurrent saves, file reopen |
| Pull with local pending | Native platform applier and settings store | Pull waits for local save, defers fields while queued, then merges after acknowledgement |
| Delayed pull / fast local clock | Retained version, server receipt and atomic outbox acknowledgement | Stale-after-ack, newer-edit protection, missing receipt, dequeue rollback, file reopen; real HTTP round trip with a clock 30 days ahead |
| Lost push response / replay | Existing SyncChange request fingerprint, scoped to authenticated user | Original receipt after later remote edit/delete, identical batch retries, same-version conflict, revoked device, transaction/response failure |
| Account/session boundary | Backend + verified user namespace, provider factories and session guard | A/B/reopen, late-session rollback, wrong queue/namespace and unverified scope checks |
| Migration | Versioned schema and namespaced preference import | v2-v10 preservation, invalid input, retained original bytes and no reimport |
| Vue settings UI | `frontend/src/stores/settings.ts` currently uses global localStorage | Open gap; current protocol/file-client evidence does not prove Vue settings synchronization |

## Verification

Evidence root: `output/playwright/settings-durable-20261105-r1/` (ignored).
Only commands executed against the tested snapshot count as acceptance.

| Check | Result |
| --- | --- |
| First focused run | 155 passed, 1 failed: old factory test expected the native write in preferences |
| Corrected focused run | 173 passed, 1 conditional real-account case skipped; `focused-r2.log` |
| Early Flutter analyze | No issues; `flutter-analyze.log` |
| First Flutter full suite | 1955 passed, 5 conditional skips, 9 failed; retained in `flutter-full.log` |
| Compatibility-focused rerun | 114 passed; `compatibility-focused.log` |
| Full suite r2 | 1964 passed, 5 conditional skips; before version-watermark additions |
| Focused r3 | 178 passed, 1 conditional skip; `focused-r3.log` |
| Full suite r3 | 1968 passed, 5 conditional skips, 1 failed: native settings fixture lacked its required version |
| Full suite r4 | 1971 passed, 5 conditional skips; before clock-receipt correction |
| Receipt-focused regression | 217 passed; `receipt-focused.log` |
| Final Flutter analyze | No issues; `flutter-analyze-r5.log` |
| Final Flutter full suite | 1983 passed, 5 conditional skips; `flutter-full-r5.log`, exit 0 |
| Backend full suite | 763 passed; `server-full.log`, exit 0; 2926 dependency deprecation warnings remain |
| Canonical fresh build / authenticated cases | `canonical.log`, exit 0; 249 backend, 391 sync/AI and 947 account/pending checks; all five conditional cases actually executed |
| Script governance | 22 passed; `scripts-tests.log` and final `scripts-tests-final.log` |
| Whitespace | `git diff --check` passed |

The failed test now reads the production native store and additionally proves
the legacy preferences remain unchanged. No assertion was removed and no
timeout was relaxed. Preference fault-injection tests explicitly select the
preference adapter; independent native tests exercise the actual SQLite store.
The first full suite additionally found three fixed-v10 assertions and six
API/UI harness cases that injected a preference queue into the now-native
settings factory. Those harnesses now explicitly pair both preference adapters;
cases supplying a native database still use the production native factories.
The production same-database validation remains mandatory, not relaxed for tests.
The r3 failure was repaired by supplying the actual version in the existing
native pull fixture, with separate missing-version rejection and stale-cursor
progress tests. Final analyze also removed one unnecessary test import; the
intermediate lint result remains in `flutter-analyze-r4.log`.

## Real Accounts And Visual Scope

- Native settings: backend `http://127.0.0.1:18880/api/v1`, authenticated user
  `ac8e7088-2a56-44e3-9d61-3efb80e87f85`, two separate authenticated logins and
  file-backed databases. `native-settings-sync.json` records preserved settings,
  kg/dark to lb/light round trip, reopen, pending/stale protection, server clock
  correction and control-account isolation. This is not a Vue settings form test.
- Existing browser journey: Vue `15177`, Flutter Web `15190` and `15191`, same
  backend user `21a39349-cd43-48ba-bbf9-2eb2b1924a52`. `journey-summary.json`
  reports `ok: true`: bidirectional weight forms, attachment/video/media paths,
  album tags/favorites, actual Flutter file pickers, Web lesson playback and
  Flutter realtime event readback, profile upload/crop/relogin, password
  invalidation, same-account reauthentication and A/B account switching.
- All five environment-gated tests ran: pet configuration, user tags, native
  records, native photos and native settings. Separate run-scoped accounts are
  used per scenario; each claimed round trip verifies its own matching user ID.
- The browser sweep covered 96 Vue states (90 rendered, 6 permission redirects)
  and 30 Flutter Web tab states. These are first-viewport checks, not all scroll
  content, action states or complete report/animation acceptance.
- Actually inspected: `bidirectional-form-edits.png`,
  `profile-flutter-uploaded-avatar.png`, `dark-375-settings.png` and
  `light-390-settings.png`. Visible settings controls remain readable within
  those viewports. The solid-color avatar is a real uploaded pixel-test fixture.
  These screenshots do not establish settings synchronization or native UI.
- Test servers used temporary databases and were shut down by the runner.
  The user's preview services were not restarted; no persistent personal account
  was changed, and no push, deployment or release was performed.

Reproduction from the repository root:

```bash
bash scripts/run-flutter-test.sh --reporter expanded
env HAYPET_RUN_WEB_SMOKE=1 HAYPET_RUN_AUTH_JOURNEY=1 \
  HAYPET_WEB_PORT_A=15190 HAYPET_WEB_PORT_B=15191 \
  HAYPET_API_PORT=18880 HAYPET_MCP_API_PORT=18885 \
  HAYPET_PET_CONFIG_API_PORT=18882 HAYPET_USER_TAG_API_PORT=18883 \
  HAYPET_VUE_PORT=15177 \
  HAYPET_UI_AUDIT_DIR=output/playwright/settings-durable-20261105-r1 \
  bash scripts/smoke-sync-e2e.sh
python3 -m unittest discover -s scripts/tests -v
git diff --check
```

Also ran `flutter analyze` in `flutter/` and `.venv/bin/python -m pytest tests -q`
in `server/`. Run outputs are ignored evidence, not committed account data.

## Remaining Work

- Vue settings remain local-only. Backend canonical settings storage/readback,
  settings UI push/pull and same-user Web/Flutter field acceptance are not
  completed by this native storage batch.
- Pet/tag audit found REST-create lost-response duplication risks, unguarded
  write/write ordering, missing exact historical request receipts, and tag
  version conflicts after an acknowledged-server/failed-client PUT. These are
  source-reviewed next-batch findings, not newly reproduced test results.
- File-backed tests do not prove Android/iOS UI, OS kill/power-loss, background
  operation or real device behavior. No native-device acceptance is claimed.
- The full Goal, P2/P3 visual/report flows, offline binaries, public security,
  release/deployment and external-service gates remain open in PLAN.
