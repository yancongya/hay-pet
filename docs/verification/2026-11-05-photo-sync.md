# Photo Sync Acceptance

Date: 2026-11-05. Baseline: `8f93d24`. Owner: P1 in the existing active
full-regression Goal. Scope: native photo metadata/outbox durability and backend
photo projection, shared by the album and course-audio catalog. No database
schema or dependency change, personal-account mutation, preview restart,
push, deployment or release.

## Findings And Fixes

- Photo pushes previously appended a log but did not write the Photo business
  table. They now project the owned row and exact receipt in one transaction,
  with per-item savepoints and post-commit notifications.
- PhotoNotifier previously enqueued after repository writes. The native
  repository now commits its metadata and complete outbox snapshot atomically,
  before first HTTP. It reuses the existing record creation gate and warning.
- Authenticated upload failure previously returned a fictional `local://`
  result without persisting bytes. It now fails visibly. This does not implement
  full offline binary upload or migrate existing fictional URLs.
- Canonical record attachments cannot be fabricated offline; pending edits
  survive registration. Exact retries do not restore later deleted/edited data.
- REST versions now advance beyond future-clamped push versions. Photo API
  timestamps without offsets retain the UTC instant and local display grouping.
- Web's lesson catalog previously refreshed only on page mount. It now consumes
  the existing application-owned photo/event notifications, reconnect and manual
  refresh. Session resets, late-response guards, mutation/read ordering and
  ID-based deduplication prevent stale or repeated catalog/playback state.

## Field And Action Matrix

| Surface | Backend / Web source | Flutter source | Checks |
| --- | --- | --- | --- |
| Stable identity and owner | `photo_sync.py`, Photo catalog, `/sync/push`; `stores/photos.ts` | SyncingPhotoRepository, account Drift/outbox | UUID/supplied ID, cross-account denial, row/outbox rollback and file reopen |
| Name, tags, favorite, metadata | PhotoCreate/PhotoUpdate, REST catalog and change stream | PhotoNotifier, ApiPhotoRepository, DriftPhotoRepository | Full/partial edits, explicit empty values, pending protection, no duplicate UI enqueue |
| URL, type, MIME, bytes, storage key | Existing upload API and Photo catalog | Shared upload repository for PhotosScreen/OnlineLessonsScreen | Real JPEG/WebM/WAV, uploaded file existence/owner, download and catalog readback |
| Creation time | UTC API timestamp and microsecond sync envelope | Shared parser, existing v10 converter and sync builder | UTC/offset equivalence, reopen and read-edit-push fidelity |
| Attachment origin | Existing record photo index/canonical ID | Unified record projection plus persisted catalog | Canonical registration, pending favorite/tag retention, independent deletion forbidden |
| Failure and session state | Auth/validation receipts and LWW | SavedRecordCreation, captured repository/notifier/session | Lost response, post-COMMIT failure, A/B switch, unchanged rejection rollback |
| Real-account native path | Isolated FastAPI and two authenticated sessions | Two independent file-backed Drift clients | Dedicated opt-in smoke; final execution status below |
| Browser album/course pickers | Vue catalog/preview/playback | Flutter Web real file pickers | Fresh-build joint journey; final execution status below |

## Execution

| Check | Result |
| --- | --- |
| Backend full suite | 728 passed, exit 0; 344.35 seconds; includes 57 new photo projection tests |
| Flutter full suite | 1945 passed, 4 environment-conditional tests skipped, exit 0 |
| Flutter full analyze | No issues |
| Photo transaction suite | 75 passed, included in the full suite |
| Photo session suite | 311 passed, included in the full suite |
| Web tests / typecheck / build | 455 passed; typecheck and build exit 0; existing large-chunk warning remains |
| Script/governance tests | Final documentation rerun: 22 passed, exit 0; r5 `governance.log` |
| Fresh canonical real-account/browser run | Final r5 completed, exit 0; earlier r1-r4 failures/stops are retained below |

Full-suite conditional cases are pet config, user tags, native records and
native photos. Final canonical r5 actually executed all four against disposable
real accounts. Their skipped full-suite entries are not acceptance evidence.

Initial integration failures were test import ambiguity and comparing local
versus UTC DateTime representations. The held-response test also needed a
`finally` release so a failing assertion could not stall later cases. They were
fixed without dropping scenarios or increasing timeouts; the listed final
Flutter run supersedes those attempts. Backend dependency deprecations remain
visible: 2,835 warnings, not suppressed or treated as product failures.

Evidence roots (ignored): r1 retains `backend-full.log`, `flutter-full.log` and
`flutter-analyze.log`; `output/playwright/photo-sync-20261105-r3/` retains the
final `web-race-focused.log`, `web-full.log`, `web-typecheck.log` and
`web-build.log`. Final joint evidence is in
`output/playwright/photo-sync-20261105-r5/`. This document does not contain
passwords, JWTs, personal records or database files.

Canonical r1 reached the native real-account photo test, where a widget binding
had replaced real HTTP with a 400-response client. Removing that test-only
binding restored actual network requests; two isolated diagnostic executions
passed. Canonical r2 then passed both real-account file-backed Drift tests and
the album image picker, but stopped on an exact-text locator that did not match
Flutter's merged semantics. The screenshot and accessibility snapshot show the
new audio in Flutter. The locator now uses its exact named group instead of a
standalone text node. The same failure snapshot also showed Web still displaying
only its old audio; the missing lesson subscription is fixed, not bypassed with
a reload. Four new account-sync assertions failed before the fix; all 41 focused
store/coordinator checks subsequently passed. No timeout threshold was relaxed.

Read-only review found two additional same-account races before commit: an
acknowledged mutation could invalidate an unrelated playback refresh, and an
old tag-update receipt could reinsert audio already deleted by another client.
r3 was deliberately terminated (exit 143) before completing acceptance, not
counted as passing. The store now compares per-pet read/mutation revisions,
re-reads overlapping results instead of replaying old receipts, and makes a
superseded strict sync request await the replacement request and its error.
The reviewer added seven response-order/error cases and adjusted only final
server fixtures in the overlapping-read tests, retaining their assertions.
All 48 focused checks and the final 455-test Web suite passed, followed by
typecheck/build. The bounded re-review found no further concrete issue; the
review agent is closed. The fresh canonical result is recorded below.

r4 passed both real-account Drift tests and wrote `form-journey.json`, including
actual Flutter image/audio pickers, Web live readback/playback and the resulting
event observed in Flutter. Later failure reporting itself failed with ENOSPC,
so no complete journey result was produced and the original triggering error
was obscured. Disk checks first showed 172 MiB free, then 2.7 GiB without any
manual deletion. The runner now logs the original failure before artifact
capture and preserves it if `failure.json` cannot be written. r4 is not a full
acceptance pass; its preserved media evidence does not replace the rerun.

## Final Canonical r5

```bash
env HAYPET_RUN_WEB_SMOKE=1 HAYPET_RUN_AUTH_JOURNEY=1 \
 HAYPET_WEB_PORT_A=15190 HAYPET_WEB_PORT_B=15191 \
 HAYPET_API_PORT=18880 HAYPET_MCP_API_PORT=18885 \
 HAYPET_PET_CONFIG_API_PORT=18882 HAYPET_USER_TAG_API_PORT=18883 \
 HAYPET_VUE_PORT=15177 \
 HAYPET_UI_AUDIT_DIR=output/playwright/photo-sync-20261105-r5 \
 bash scripts/smoke-sync-e2e.sh \
 > output/playwright/photo-sync-20261105-r5/canonical.log 2>&1
```

The process exited 0 and ends with `[smoke-sync] Completed successfully.`
`journey-summary.json` records `ok: true` at `2026-11-04T23:10:34.936Z`
(2026-11-05 in Asia/Shanghai). It includes local MCP SDK/SSE, 214 focused backend
checks, Flutter focused groups of 391 and 911 checks, the four conditional real-
account cases, fresh release build and same-account UI journeys. These overlap
the full suites and must not be added together as unique test counts.

- Native photo account: `85f30517-37ba-4572-903d-86048be2098a`, two authenticated
  logins and two independent file databases at `http://127.0.0.1:18880/api/v1`.
  `native-photo-sync.json` records JPEG 17,405 bytes, WebM 78,475 bytes and WAV
  1,644 bytes, reopen/projection/second-client readback, lost-response retries
  after remote edit/delete, control-account denial and no fictional upload URL.
- Browser user: `39219101-dbe0-4e5c-a53f-d82f473bc77b`, the same confirmed user on
  Web and Flutter Web at backend `http://127.0.0.1:18880`.
  `form-journey.json` records actual Flutter picker image
  `06ea6f78-c43d-47d6-af2b-2823fb11d26b`, audio
  `b3b75a48-1efc-49d1-9a31-8f73afcea4e2`, and Web playback event
  `e067f1ea-9588-4e1e-958b-193504b9e85a`. All picker/live-readback/image-decode/
  playback/event/REST assertions passed without using reload as a substitute.
- Existing album/video/record, profile media and password/account-switch flows
  also passed. The 96 Web states are 90 renders plus 6 permission redirects;
  the 30 Flutter states are tab first-viewport smoke, not all field/action or
  internal-scroll coverage.
- Temporary ports 15177/15190/15191/18880/18882/18883/18885 were released.
  No test/build/browser job remains; the user's 5177/5190 previews were not
  restarted. Test data belonged to the disposable runner, not a personal DB.

## Screenshot Review

Actually reviewed r5 files: `album-picker-flutter.png`, `album-picker-web.png`,
`album-video-reopened.png`, `lesson-picker-flutter.png`, `lesson-picker-web.png`,
`lesson-playback-flutter.png`, `light-375-online-lessons.png` and
`dark-375-online-lessons.png`.

The uploaded Web image decoded, the new audio was visible, Flutter's playback
count changed from 2 to 3, and the reopened video had a frame and controls.
The 375px light/dark first viewports were readable. The Flutter album picker
screenshot captures dialog entrance, not a settled final preview. Lower scroll
content and every transition frame were not reviewed.

Concrete P2 follow-ups: Flutter rounds a small audio file to `0.0 MB`; Web's
duration label remains unread even though the audio control decoded the one-
second file; the Web album card's UTC/local calendar-day display needs checking.
These UI gaps are retained in PLAN rather than claiming full visual acceptance.

## Remaining Boundaries

- Settings still require durable transaction work; pet/tag durable lifecycle
  and remaining P1-P7 tasks are not completed by this batch.
- File-backed native Dart tests are not Android/iOS UI, physical-device crash,
  power-loss, codec/permission, background audio or alarm acceptance.
- No user historical photo rows were audited or restored. Missing legacy
  projections remain explicit pending conflicts requiring reconciliation.
- Private media authorization and public-entry security remain P4; successful
  same-account download does not imply that a public media URL is private.
- Browser real-account acceptance is limited to the documented flows and
  reviewed screenshots, not all UI states. Settings, P2/P3 visual/report work
  and the remaining P1-P7 gates stay open. The overall Goal remains active.
