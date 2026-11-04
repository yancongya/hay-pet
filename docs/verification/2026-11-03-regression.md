# 2026-11-03 Regression and Governance

Status: in progress. This is not a full-app or native-device acceptance claim.
Latest execution: 2026-11-05.
The November 3-4 tables retain their historical scope. Current batch results
are in [Durable Native Outbox](#2026-11-05-durable-native-outbox).
The subsequent creation-recovery batch has its own
[November 5 acceptance record](2026-11-05-creation-recovery.md).

## Environment and Evidence

- Repository: `hay-pet`, branch `flutter-rebuild`; existing dirty work preserved.
- Data: disposable SQLite with actual FastAPI registration/JWT/user ownership.
  Vue and Flutter use the same backend and authenticated user ID. No personal
  account is reset or seeded; test credentials are not retained in evidence.
- Browser: installed Chrome via Playwright; Vue plus two release Flutter Web
  origins. Client B logs in through the UI; client A injects a token explicitly
  for protocol testing. Token injection is not login-UI evidence.
- Reproduction: `HAYPET_RUN_WEB_SMOKE=1 HAYPET_RUN_AUTH_JOURNEY=1
  HAYPET_UI_AUDIT_DIR=output/playwright/<run-id>
  bash scripts/smoke-sync-e2e.sh` (one shell command).
- Baseline artifacts: `output/playwright/2026-11-03-regression/`.
- Prior passed weight journey: `output/playwright/2026-11-03-account-ui-final/`.
  Log: `/tmp/haypet-account-ui-final-20261103.log`. Account class: ephemeral-real,
  user ID `022a5887-6769-4db0-bdda-b11bd7921845`; isolated services cleaned up.
- Prior passed password/display journey:
  `output/playwright/2026-11-03-member-password-final/`, log
  `/tmp/haypet-member-password-final-20261103.log`; ephemeral-real user ID
  `21fe544a-89c1-45e3-aefd-de6bc801f1f8`. `member-password-journey.json`
  records exact target, unaffected operator/member and both relogins. Run-owned
  services/accounts used only the disposable database; servers are stopped.
- Prior suite logs: `/tmp/haypet-backend-auth-final-20261103.log` (78),
  `/tmp/haypet-flutter-display-full-20261103.log` (133 plus two skips),
  `/tmp/haypet-web-auth-final-build-20261103.log` (build). Vue 104 tests and
  11 script tests also passed; full Flutter analyze is clean.
- Session/security follow-up full-suite logs:
  `/tmp/haypet-release-security-backend-verified-20261103.log` (155),
  `/tmp/haypet-release-security-web-final-20261103.log` (151 / 21 files),
  `/tmp/haypet-release-security-flutter-20261103.log` (163 plus two skips).
  `/tmp/haypet-release-security-analyze-20261103.log` is clean and
  `/tmp/haypet-release-security-web-build-20261103.log` passed.
  Script governance/runner was 11 passed at that checkpoint.
- Video/MCP follow-up full suites: backend 175 passed in
  `/tmp/haypet-video-backend-final.log`; Flutter 176 passed plus two credential
  skips in `/tmp/haypet-video-full-verified.log`; Vue 151 passed in
  `/tmp/haypet-video-web-tests.log`. Full analyze is clean in
  `/tmp/haypet-video-analyze-final.log`; Web build passed in
  `/tmp/haypet-video-web-build.log`. Script tests now total 12 passed.
- Earlier complete real-account journey:
  `output/playwright/2026-11-03-release-session-verified/`, log
  `/tmp/haypet-release-session-verified-20261103.log`, user ID
  `9123f514-5b1d-4c2e-b7ee-859f13725413`. Both existing JWTs were rejected,
  an already-connected protocol socket closed with 4001, and the same existing
  browser contexts completed Web/Flutter form reauthentication without injecting
  tokens or clearing storage. Original credential-gated config/tag smokes also
  passed in this invocation. Owned services stopped; ports 5177/5190/5191/18080
  have no remaining listeners.
- Deeper form failures: `output/playwright/2026-11-03-form-regression/` and
  `output/playwright/2026-11-03-form-regression-fixed/`.
- Prior complete video/MCP changed-source journey:
  `output/playwright/2026-11-03-video-mcp-verified/`, log
  `/tmp/haypet-video-mcp-verified.log`; ephemeral-real user ID
  `88dea505-1564-4950-8124-89a9e8281b8d` at `http://127.0.0.1:18080`.
  This includes required local MCP SDK/SSE, config/tag smokes, video playback
  and the full existing form/password/page baseline. Exit status is 0. Owned
  ports 5177/5190/5191/18080/18082/18083/18085 have no remaining listeners.
- Prior complete album changed-source journey:
  `output/playwright/2026-11-03-album-verified/`, log
  `/tmp/haypet-album-verified.log`; ephemeral-real user ID
  `583585e5-c391-491b-8ca7-3289ba74852e` at `http://127.0.0.1:18180`.
  Exit status is 0. Album UI persistence and reconciliation, required MCP
  SDK/SSE, config/tag smokes and the existing form/password/page baseline pass.
  Independent listener checks found no remaining listeners on run-owned ports
  15177/15190/15191/18180/18182/18183/18185 after cleanup.
- Prior complete changed-source journey:
  `output/playwright/2026-11-03-realtime-final/`, log
  `/tmp/haypet-realtime-final-smoke.log`; ephemeral-real user ID
  `149c5d88-190b-4c57-8ff3-120bb3dd057c` at `http://127.0.0.1:18180`.
  Canonical runner exit status is 0. Photo realtime without reload, restored
  auto-sync startup on home and remote-preview deletion pass alongside the
  existing full journey. All seven run-owned listeners are absent after cleanup.
- Prior full suites: backend 205 in `/tmp/haypet-realtime-backend-final.log`,
  Vue 345 / 28 files in `/tmp/haypet-realtime-web-tests-final.log`, Flutter 228
  plus two credential-gated skips in `/tmp/haypet-realtime-flutter-full-final.log`.
  Vue typecheck and build pass in `/tmp/haypet-realtime-web-typecheck-final.log`
  and `/tmp/haypet-realtime-web-build.log`; Flutter full analyze is clean in
  `/tmp/haypet-realtime-flutter-analyze.log`. Script tests remain 12 passed.
- Current account/config follow-up full suites: backend 255 in
  `/tmp/haypet-presets-backend-full.log`, Vue 390 / 30 files in
  `/tmp/haypet-presets-web-full.log`, Flutter 288 plus two credential-gated
  skips in `/tmp/haypet-presets-flutter-full.log`. Full Flutter analyze,
  both Vue typecheck entries and the production build pass in the matching
  `/tmp/haypet-presets-*-analyze.log`, `*-types.log`, `*-app-types.log` and
  `*-build.log` files. Script governance remains 12 passed.
- Preset/layout follow-up: `npm --prefix frontend run test:run` passed 393
  tests in 31 files after the three new CSS contracts first failed. Typecheck
  and build passed in `/tmp/haypet-presets-layout-types.log` and
  `/tmp/haypet-presets-layout-build.log`; backend/Flutter sources did not change.
- Prior complete journey: `output/playwright/2026-11-03-account-presets-roundtrip/`,
  log `/tmp/haypet-presets-roundtrip-smoke.log`, exit 0. Main real account A is
  `cb837cf4-4d9a-4b51-bace-0a18bf00538d`; isolated account B is
  `ad745e6b-b0b9-4c3e-8b1d-94b6eaa4dba0`. Actual account switching, preset pixels,
  expired-startup socket suppression and the full prior journey pass. All seven
  run-owned listeners were independently confirmed absent after cleanup.
- Latest complete journey: `output/playwright/2026-11-03-record-projection-verified/`,
  log `/tmp/haypet-record-projection-smoke-verified.log`, exit 0. Browser account A
  is `7984a578-6d84-4249-9c0f-7f9c78c19ee9`; account B is
  `81fd0eb2-c2ce-4788-8859-346fd1eb9634`. The separate two-Drift record smoke uses
  `d22567df-1465-47aa-a54c-f029d991a472` on the same isolated backend. Every case
  uses matching user IDs within its own client pair, not one shared account
  across all tests. All seven run-owned listeners were absent after cleanup.
- The runner emits `journey-summary.json`, independent `form-journey.json`,
  `results.json`, Flutter results and
  screenshots. A failure emits `failure.json` and per-page screenshots.

## Verified Results

| Check | Result / boundary |
| --- | --- |
| Full backend pytest | Latest: 308 passed, including canonical REST timestamps/legacy null compatibility, push business projection, REST check-in fields, transactional record/photo changes, rollback, session security and media; not all UI paths |
| Vue typecheck / import and API checks | Passed |
| Vue tests after real mutation/media/password/layout/session fixes | Latest: 399 passed across 32 files; includes non-resetting event edits, config/preset layout, session-isolated effective config, application sync and stale-session guards |
| Vue production build | Final changed-source build passed; existing large-chunk warning remains |
| Flutter full suite | Latest: 576 passed, 3 environment-gated skips on 2026-11-04. All three gated real-account smokes pass separately in the canonical runner. SVG completion and queue-clear regressions are included |
| Flutter full analyze | No issues; focused settings semantics tests also passed after test-only API cleanup |
| Flutter isolated config/tag smoke | Each real-account test passed, including admin config version and account tag read/update |
| Dart/Drift real-account record smoke | Latest run includes production syncing wrappers under controlled transport outage, pending-safe reconnect refresh, create/update/delete, queue compaction, metadata/check-ins, null/empty clears, 17,405-byte JPEG upload, exact REST/envelope timestamp agreement, second-Drift readback and stale-queue retention. Not native UI, account file isolation or crash-atomic outbox acceptance |
| Flutter record + settings tests | 6 passed after keypad, local timestamp and login-semantics fixes |
| Script governance and runner tests | 12 passed, including archive indexing, original requirement IDs and generated Web plugin entrypoint invalidation |
| Actual MCP SDK/SSE | Isolated account/PAT ownership and password/reset/disable/revoke denial passed through the pinned SDK and HTTP/SSE transport; public ingress remains unverified |
| Authenticated browser journey | Passed protocol/media/lesson/storage/AI/report assertions; 90 Vue first-viewport render states, 6 non-admin redirects and 30 Flutter tab states |
| Actual weight form journey | Both UI logins and bidirectional create/edit passed; both clients upload an 86-byte PNG, Flutter also uploads a 78,475-byte WebM through the picker; both clients decode video, Flutter play/pause/seek/mute and album touch-page disposal pass; Web delete/cancel and reload/API readback also pass |
| Album persistence journey | Flutter favorite -> Web read/unfavorite -> Flutter read; Web private-tag save -> Flutter label; manual deletion cancel/confirm -> API/Web readback; canonical attachment uniqueness/deleted-record absence and lesson-audio preservation all pass. Reload/readback is not automatic realtime or native evidence |
| Album realtime follow-up | Separate latest journey keeps both views open: bidirectional favorite, Web tag -> Flutter preview, insertion and remote deletion update without reload; saved auto-sync starts on Flutter home and deleted Web preview closes. Native runtime remains unverified |
| Member reset and relogin journey | Administrator UI creates a separate member and resets the run-created target; old password fails, operator/other password remains unchanged, new Web/Flutter UI logins match target user ID and preserve its pet |
| Existing-session revocation and recovery | Both old JWTs denied, protocol WS close 4001, existing Web redirects to login; Flutter cloud page shows expired state and retains its token until form reauth. Same user ID and pet survive both flows. Native pending data is provider-test evidence, not a native run |
| Account and preset roundtrip | Same Web/Flutter documents complete A -> B -> A via real account forms, with matching user IDs, no prior-account pets/presets, painted uploaded-image pixels and zero runtime errors. Expired Flutter startup opens zero app sockets and displays `需登录` |
| Android/iOS native execution | Not performed; toolchain/device blockers below |

The baseline's May-July fixtures did not populate the current November weight
view. The final run uses the execution year/month and tests Web at 375/390/1280px
and Flutter at 375/390/626px in light/dark mode. These are first-viewport checks;
`fullPage` does not reveal content inside independently scrolling containers.
Representative populated screenshots were reviewed, with open findings below.
Flutter browser builds target JavaScript; Wasm compilation/runtime is unverified.

## Field and Action Matrix

`API` means seeded/read through endpoints, not edited through the UI. `Widget`
means isolated Flutter tests, not a real-account or native-device journey.

| Surface / fields | Backend | Web source | Flutter source | Current evidence / remaining actions |
| --- | --- | --- | --- | --- |
| Login / user ID / token | `auth/login`, `auth/me` | `views/LoginView.vue`, `stores/auth.ts` | `screens/settings/sync_backup_screen.dart`, session/cloud account providers | Both login UIs, reset/relogin, old JWT denial, zero expired-startup sockets and actual A -> B -> A form switching without reload pass; native local/pending isolation remains separate |
| Member password / target / permissions | `auth/members/{id}/password`, `auth/change-password` | `MemberManagementView.vue`, shared `PasswordChangeDialog.vue` | Existing login/session consumer | Exact target UI reset, unaffected operator/member, required old password, both-client new-password relogin; disabled-member/short-password cases are backend tests, pending-request cases are component tests |
| Pet name/type/species/color/gender | `models/pet.py`, pets API | `views/HomeView.vue`, `views/PetProfileView.vue` | `models/pet.dart`, `screens/home/home_screen.dart`, `screens/pet_profile/pet_profile_screen.dart` | API seed and localized display checked; all-field bidirectional create/edit not complete |
| Avatar and cover | `avatar_url`, `cover_url`, media upload API | shared `PetAvatar.vue`, `AvatarUpload.vue`, `PetProfileView.vue` | shared `PetAvatar`, media resolver | November 5 r4: Web crop/upload/re-crop/clear, API readback, refresh and fresh Web/Flutter login pass; actual Flutter avatar pixels verified. Account preset A -> B -> A still passes. Flutter profile editing and report-avatar export remain separate |
| Birthday / companionship | `birth_date`, `contract_date` | shared `utils/calendarDuration.ts` | `utils/pet_utils.dart` | Web age mismatch reproduced and corrected; calendar boundary unit tests; cross-client date editing remains |
| Personality / habit tags | `personality_tags`, `habit_tags` | profile/home pet store | `petPersonalityTags`, pet repository | Seed/display and widget tag removal; full real-account tag edit/relogin remains |
| Weight / unit / date / notes | weight API | `components/record/RecordForm.vue`, weight store | record composer, weight provider/repository | Both form create/edit, reload/readback and Web delete/cancel passed with g; decimal calculator/local timestamp widget tests pass; other units and date-control UI actions remain |
| Expense / event / recurrence | expense/event APIs, sync projection | record form and stores | record composer, Drift, queue builder/applier | Full-field push/REST persistence and event editor preservation have regression tests; actual two-Drift/API roundtrip passes for the same authenticated account. Remaining real form create/edit/delete/recurrence actions still need coverage |
| Record attachment bytes / URL | pet media upload, record `images` array | `ImageUpload.vue`, shared media resolver | `ImageUploadWidget`, photo repository and shared video player | Actual picker bytes/URLs, image/video decoding, Flutter seek/mute and album touch-page cleanup passed. Canonical attachment uniqueness and deleted-record absence pass in the album journey; native codecs/camera and untouched historical indexes remain |
| Album favorite / tags / deletion | photos API, transactional `photo_index` | application account sync, photos store, stable-ID preview and shared tag resolver | app-owned sync provider, account-bound photo repository/provider and reactive preview | Same-account bidirectional favorite, Web private-tag save/Flutter name and manual delete cancel/confirm pass without reloading the open views. Shared attachment survives deletion. Full tag CRUD/relogin and native pending media remain |
| System configuration / private tags | pet-config vs account `user_tag` sync | config management / user tag store | config provider vs syncing user tag repository | Isolated real-account API/repository smoke and actual account-config/preset switch isolation passed; not all admin/tag UI CRUD |
| Lessons / playback statistics | audio media and event API | online-lessons view | online-lessons screen/provider | Vue WAV playback completion and API storage/event assertions passed; Flutter/native playback and alarms remain separate |
| Storage / import / backups | storage APIs, transfer and snapshots | settings subpages | settings subpages / transfer services | Backend contract and pet/account/admin API statistics; render smoke is not destructive import/restore UI acceptance |
| Reports / animation / export | real record/config endpoints | report routes and print component | report screens | Vue route/data baseline passed; Flutter animation intermediate frames, gestures, full export dimensions remain |

## Reproduced Issues

1. A disabled trailing switch merged settings-row semantics, making Flutter
   login appear disabled to assistive/browser automation. Shared settings rows
   now own semantic containers; widget tests assert no disabled ancestor.
2. Flutter keypad `+` and `-` had empty callbacks. They now accumulate at the
   existing two-decimal precision, show a result before save and reject
   nonpositive saved values. Tests tap the keys at actual view metrics.
3. Record editing truncated timezone-bearing timestamps. It now parses and
   converts to local time before formatting the date/time controls.
4. Web age/companionship math differed from Flutter at calendar boundaries.
   Home, profile and settings now share one completed-month formatter.
5. Record image previews treated every URL as a local file and rendered inside
   the compact form. They now use the existing resolver/image component in a
   fullscreen, zoomable preview. Browser blob decoding has focused tests.
6. Flutter and Web record attachments retained picker-local paths. Both now
   reuse existing media upload APIs before emitting durable URLs. Failed or
   stale-account/pet batches preserve prior selection; save waits for upload.
7. Weight/expense response schemas declared `images` as a string although the
   APIs return arrays. Regression tests reproduced two response-validation
   failures; corrected schemas pass all three record types' create/read/edit/
   clear/delete cases. Partial note edits retain attachments.
8. Web record updates changed only local cache and did not send PUT. All three
   stores now use API update/delete, retain cache on failure and scope cache
   mutations to the captured pet/record. 34 focused mutation tests pass.
9. The Web record thumbnail used `/uploads/` against the frontend origin even
   when the backend ran elsewhere. A real uploaded image failed to decode in
   `2026-11-03-keyboard-journey/failure-2.png`. Record thumbnails/previews,
   upload previews and shared pet avatars now use the existing media resolver.
10. Weight sorting used only minute-precision dates. API, Web and Flutter now
    break ties by creation time and stable ID; reload/edit regressions cover it.
    Native Drift still stores timestamps at second precision, so sub-second
    creation order can collapse to ID order offline; this is not native parity.
11. Web summary change badges had identical text/background colors. They now
    use the existing semantic background tokens; the browser audit checks this.
12. Browser login `.fill()` could update Flutter's semantics mirror without
    changing its actual editor. The failure screenshot shows empty validated
    inputs. Tests now focus and type through keyboard input. Response waits
    attach rejection handlers immediately so failure artifacts are retained.
13. The Web test setup spread and replaced `window`, losing native Event
    constructors. It now retains jsdom's window and stubs only missing APIs.
14. Flutter note editing could append instead of replace when select-all ran
    before editor focus/selection settled. The browser helper waits for actual
    focus, selection, deletion and inserted value; exact persisted note assertions remain.
15. The page auditor incorrectly expected a regular account to render the
    admin member page. It now verifies the account role and expected redirect,
    rejects an exposed member list, and counts that separately from page renders.
16. Member password actions called the operator's own endpoint. They now call
    `POST /auth/members/{member_id}/password`; the operator's own row reuses
    `PasswordChangeDialog`. Backend checks require an enabled administrator,
    prohibit self-reset and verify the old password for self-change. Resetting
    a disabled member does not enable it. Tests cover affected and unaffected
    accounts, missing targets, short passwords and old JWT HTTP denial.
17. Read-only review found pending-password races: a response could close a
    newer target dialog, and Enter could submit self-change twice. Target
    switching and self-dialog close/edit/re-entry are now locked while pending;
    delayed-promise component tests cover both cases. The reviewer rechecked
    the fixes without finding another defect in this narrow patch.
18. Flutter insights rounded gram values to an integer. It now reuses
    `formatWeight`, covered for g/kg/lb, increases/decreases, zero, missing data
    and unit switching. Real-account screenshots and semantic text show
    `46.1 g\n最新` at 375/390/626px in both themes.
19. Web settings now lets the gender badge wrap as a whole instead of shrinking
    a three-character pet name. It retains full long names, existing spacing
    tokens and coarse-pointer target size. Six component/CSS contract tests
    are separate from the reviewed real-account 375px settings screenshot.
20. Password reset/change did not invalidate old credentials. A persisted
    session version now revokes JWTs, while active PATs are revoked in the same
    transaction. HTTP/AI authentication shares enabled-account/version checks.
    Live sockets validate inbound/outbound and idle state, and close after
    committed account revocation. MCP revalidates the immutable PAT identity
    and current scopes for each tool request, rather than trusting a cached user.
21. Clients could treat an old token as connected or let an old response mutate
    a new login. Web now binds invalidation/refresh/retry to request-token ownership;
    Flutter verifies `/auth/me` and retains the session/local data on auth failure
    until the user reauthenticates. Socket auth failures stop retrying; new tokens
    restore connection attempts. These have API/provider/component tests.
22. Readiness failure returned a tuple, which FastAPI serialized with HTTP 200.
    The added failing test reproduced this. `/ready` now returns actual HTTP 503
    with a non-sensitive body. Existing whole-app probe tests are retained.
23. The full Web suite caught an outdated tag-test module mock after session
    notifications were added. It now uses a partial mock and disposes Pinia;
    all 151 tests pass without removing tag assertions.

The `44.5g` browser assertion failure was a test selector error: the screenshot
and semantics contained `44.5 g`. The assertion now tolerates whitespace; no
product data check was removed.

## Open Review Findings

- Web's seeded legacy `checkin` category still appears as an English identifier.
  Check alias/localization behavior separately from administrator-defined labels.
- Local MCP SDK/SSE ownership and session denial now pass through
  `scripts/smoke-mcp-session.py`, required by the canonical runner. The browser
  backend also enables MCP. These local transport results do not prove public
  Tunnel, streaming-proxy or ingress authorization behavior.
- `/uploads` uses a static mount; private-media ingress authorization and
  credential-safe access logging require review before public Tunnel exposure.
- Shared Web tag/record/pet request guards and automatic photo realtime are
  covered by the latest follow-up below. Native media queue/account isolation
  remains open; already-started native writes cannot be rolled back by the
  notifier's stale-session guard.
- The earlier realtime follow-up showed an expired account still connecting.
  The account/config follow-up now verifies the account before connecting,
  latches HTTP 401/403 as well as socket 4001/4003, cancels pending retries and
  labels the row `需登录`. Automated cases pass; browser attempts and final
  acceptance are recorded separately below.
- Long-name responsive handling has component/CSS checks, not a complete
  long-name real-account visual matrix.
- Weight/expense/event REST and push mutations now write business records,
  attachment indexes and canonical snapshots/tombstones atomically, notifying
  after commit. Native account-owned pending data, refresh ordering, offline UI,
  historical log-only repair and coverage of other write producers remain gates.
- Web effective config and Flutter config persistence now isolate authenticated
  sessions. Delayed-response tests and actual two-account preset UI acceptance
  pass in the follow-up below; all admin/tag UI CRUD is not implied by this.

The automated page checks passing does not close these visual and functional
findings. Report gestures, internal scroll content and native execution also
remain outside this run's evidence.

## Password and Display Follow-up Evidence

The first password/display run at
`output/playwright/2026-11-03-member-password-regression/` is a retained failure,
not a passed journey. The new exact-text locator expected a separate `46.1 g`
node, but Flutter exposes the metric as `46.1 g\n最新`. The final run matches
the value and label together and retains `latestWeightText` for all six
insight viewport/theme states; it does not remove the numeric assertion.
Failed tab captures are now kept as well as successful ones.

Reviewed final screenshots: Flutter light 390px/dark 375px insights, Web
light/dark 375px settings and reset-password Flutter relogin. Short settings
names have one text line in the six width/theme combinations. The member
self-password screenshot captures a transition frame, so it is functional
required-field evidence, not final overlay contrast/animation acceptance.
Long-name behavior is still limited to component/CSS evidence.

The existing Phase 22 roadmap now includes BeeCount-aligned distribution,
version/signing gates, managed NAS Tunnel staging, upgrade data preservation
and later optional patch-update evaluation. These are pending requirements;
no release, signing change, external deployment or new Tunnel was executed.

## Session and Release Follow-up Evidence

`2026-11-03-release-session-final/` retains a failed attempt, not a passing
journey. Flutter rendered after reload, but the helper attempted to enable
semantics before the placeholder existed. `enableFlutterSemantics` now waits
for the actual semantics/placeholder and a visible button. The complete fresh
run in `2026-11-03-release-session-verified/` passed; no account, response or
numeric assertions were removed.

The existing-context reauthentication uses actual UI forms. The explicitly
opened WebSocket proves backend runtime revocation, not all client socket UI
states. Auth-close retry suppression and stale-socket isolation are covered
by the Web/Flutter focused tests. Later local MCP SDK/SSE evidence is separate
from that original session journey and from public deployment.

Reviewed latest screenshots: `password-reset-flutter-expired.png`,
`password-reset-existing-flutter-reauth.png`, and `member-self-password-required.png`.
The cloud panel gives a Chinese reauthentication action, the recovered home shows
the same pet and `46.1 g`, and the password overlay is now captured with animations
disabled. These are the displayed viewports/states only, not full animation or
whole-page visual acceptance.

Release research is consolidated in `docs/deployment.md` and the existing
BeeCount alignment skill. It distinguishes signed packages, Web/API rollout,
account configuration/media synchronization and optional signed Dart patches.
No parallel release-plan directory or new deployment service was introduced.

## Video and MCP Follow-up

The real video fixture is a locally generated 12-second, 160x90 VP8 WebM under
`scripts/fixtures/`; it is not a user attachment. Tests use the actual Flutter
picker, persist exact uploaded byte counts and durable URLs, decode on both
clients, and inspect the video element's dimensions, advancing time, pause,
seek and mute. Controller tests additionally cover source changes, covered
routes, backgrounding, retry and stale initialization/replay completions.

Retained attempts under `output/playwright/2026-11-03-video-mcp-*` are not
all successful runs:

| Attempt | Finding / correction |
| --- | --- |
| `first` | The video indicator is an accessible label rather than a text node; corrected the record-preview locator |
| `second` | Fresh Dart builds reused a stale generated plugin registrant with no video plugin; canonical build now invalidates only `web_entrypoint.stamp` files |
| `third` | The 4-second fixture could finish before the pause action; use a 12-second local fixture and move off the play button to avoid tooltip interception |
| `fourth` | Seek UI moved to 8s but the decoded frame remained at 0s; old Starlette ignored byte ranges, reproduced by five failing endpoint tests |
| `fifth` | Record/Vue video playback passed; album locator incorrectly expected a button and the wrong attachment name |
| `sixth` | The correct album group existed, but accessibility normalizes label newlines to spaces; keep exact media/name constraints with whitespace-tolerant matching |
| `seventh` | The whole journey passed, including video touch-page cleanup, 90 Vue render states, 6 permission redirects, 30 Flutter tab states and existing-session reset/reauthentication; screenshot review found white-on-white album metadata controls |

`seventh` used ephemeral-real user ID `505c57e5-8806-4046-b3e1-09fdb3c6b493`
against `http://127.0.0.1:18080`; log `/tmp/haypet-video-mcp-seventh.log`.
Inspected screenshots: `record-video.png`, `album-video.png`,
`flutter-video-web-decoded.png`, `password-reset-flutter-expired.png` and
`password-reset-existing-flutter-reauth.png`. The two Flutter video previews
show a decoded 8.75s frame and 0:08/0:12 controls, not merely a moved slider.
The test's touch swipe checks that the previous playing HTML video is both
paused and disconnected. No native gesture inference is made.

The album preview now applies the existing dark theme locally. The new screen
test fails from a light-theme entry before the fix; both light/dark entries
pass afterward and closing restores the original page theme. Before/after
logs: `/tmp/haypet-photo-theme-before.log` and `/tmp/haypet-photo-theme-after.log`.
The final `video-mcp-verified` changed-source rerun passed with 90 Vue render
states, six permission redirects and 30 Flutter tab states. The actual video
was uploaded as 78,475 bytes; both Flutter previews decoded 160x90 at 8.766s,
and Vue decoded the same durable video URL. Actual play/pause, seek, mute,
close and touch-page disposal assertions remain enabled. Same-context password
reset/reauthentication also passed with the original pet preserved.

Inspected final screenshots: `album-video.png`, `flutter-dark-375-2.png`,
`light-375-settings.png` and `password-reset-existing-flutter-reauth.png`.
The album footer now has readable labels and a dark field; the raw `weight`
badge remains an explicitly open finding. The 375px insight value retains
`46.1 g`, the short Web settings name stays on one line, and the recovered
Flutter home retains its pet. These screenshots do not cover every internal
scroll surface, all themes/actions or native devices.

The Range fix pins FastAPI 0.135.1 and Starlette 0.52.1 and uses their official
static response. The same five tests now pass (bounded, open-ended, suffix,
out-of-bounds and HEAD). Before/after logs are
`/tmp/haypet-media-range-before.log` and `/tmp/haypet-media-range-after.log`.
The full backend suite also passes after the dependency change. This is not
a complete dependency-security audit or private-media authorization fix.

`mcp-session.json` independently records actual SDK `sse_client`/`ClientSession`
traffic, tool discovery and isolated account ownership. Password changes,
administrator reset, account disable and PAT revoke reject both existing and
new requests. A different valid POST PAT cannot replace the identity bound to
the existing SSE session: the tool explicitly rejects the revoked identity.
The SDK's swallowed POST errors are observed at the HTTP client boundary;
timeouts alone are never classified as authentication denial. Test-owned
backend and temporary directory cleanup are included in the evidence.

Pytest now isolates database/data/settings before importing the app, rather
than relying on fixtures that run after collection. Fifteen subprocess/sentinel
cases check environment, settings, bootstrap-output and cleanup boundaries;
the developer database and managed credentials are not test targets.

## Album Persistence Follow-up

The backend now indexes new/edited record attachments transactionally in the
existing Photo catalog. Reordering and repeated registration retain canonical
IDs and saved favorite/tags; removed references emit sync tombstones without
deleting shared bytes. Existing historical missing indexes are registered via
the existing POST endpoint, not by mutating GET. Generic `/photos` retains audio
for lessons; the album clients filter to images/videos. `?media_type=visual`
is an optional API projection, not a replacement for the lesson catalog.

Web album favorite, tags and manual deletion now persist via API and preserve
state on errors. Flutter binds its repository to the account, rejects old-pet
or old-session results, reconciles temporary/persisted media and uses private
tag names/colors. The open preview observes current state, protects fixed tags,
resets tag selection, and confirms deletion with retryable errors. The first
mutation of a historical projection registers its canonical ID, then edits it.

Automated evidence: `/tmp/haypet-album-full-backend.log` (205 passed),
`/tmp/haypet-album-full-web.log` (194 / 24 files),
`/tmp/haypet-album-full-flutter.log` (187 plus two credential skips),
`/tmp/haypet-album-ui-final.log` (18 passed), and
`/tmp/haypet-album-analyze.log` (clean). Web typecheck and diff-check passed.
The initial seven state tests reproduced four defects; the preview test was
also corrected to isolate user-tag storage instead of opening real Drift.

Final changed-source browser acceptance passed in
`output/playwright/2026-11-03-album-verified/` with dedicated ports
18180 (API), 15177 (Vue), and 15190/15191 (Flutter). The canonical runner exited
0; its final log ends with `[smoke-sync] Completed successfully.` Reproduction:

```bash
HAYPET_RUN_WEB_SMOKE=1 HAYPET_RUN_AUTH_JOURNEY=1 \
HAYPET_UI_AUDIT_DIR=output/playwright/2026-11-03-album-verified \
HAYPET_WEB_PORT_A=15190 HAYPET_WEB_PORT_B=15191 \
HAYPET_VUE_PORT=15177 HAYPET_API_PORT=18180 HAYPET_MCP_API_PORT=18185 \
HAYPET_PET_CONFIG_API_PORT=18182 HAYPET_USER_TAG_API_PORT=18183 \
bash scripts/smoke-sync-e2e.sh
```

The run-owned user is `583585e5-c391-491b-8ca7-3289ba74852e` on both clients.
`form-journey.json` records two distinct canonical record attachments,
bidirectional favorites, Web private-tag read in Flutter, manual-delete cancel
and persisted readback, and preservation of the lesson audio catalog. Record
attachment deletion remains protected; deleting a manual photo does not remove
shared attachment bytes. Config/tag smokes, MCP transport, password reset,
old-session rejection and existing-context reauthentication also pass in this
same invocation, alongside 90 Vue states, 6 redirects and 30 Flutter states.

Inspected final screenshots: `flutter-light-375-4.png`,
`flutter-dark-375-4.png`, `light-375-photos.png`,
`album-web-persisted-tags.png`, `album-video.png`, and
`album-flutter-persisted-tags.png`. Fully visible chip text is no longer clipped;
the next partially visible chip belongs to the intentional horizontal scroller.
Video markers, dark-preview fixed labels and private-tag names are readable.
The Flutter persisted-tag screenshot captures a dialog fade; it proves the tag
text at that instant, not a settled fullscreen visual. Other preview screenshots
are settled. These checks do not cover all internal scrolling or report gestures.

All run-owned listeners on 15177/15190/15191/18180/18182/18183/18185 were checked
after cleanup and are absent. Developer services were not reused or terminated.

Earlier album attempts remain in `2026-11-03-album-persistence`,
`2026-11-03-album-layout-fixed`, and `2026-11-03-album-cross-client`.
The first screenshot showed clipped source/tag
labels and a video thumbnail without a video marker. The horizontal chip row
now constrains each Material chip to the available width, and video thumbnails
retain an explicit play indicator/semantic label. The second run persisted the
favorite and visibly filled its heart, but its changed tooltip interfered with
the browser's visibility query; the journey now dismisses hover before checking
the new state. The third run saved and displayed the tag, but the locator
expected plain text instead of the actual checkbox accessible label; the manual
photo locator likewise needed the rendered group role. These locator failures
are not persistence failures. Fixed tags use static Chip rather than disabled InputChip.
Final widget subset and full analyze pass after these changes. Web production
build passes in `/tmp/haypet-album-web-build.log`; the large-chunk warning remains.

At the album checkpoint, still open: the shared Web user-tag loader's stale-account request guard,
automatic photo realtime consumption, native local-file upload/pending queue
identity and account isolation, and historical index population beyond records
touched by the current workflow. Flutter's album picker upload error/account
switch handling remains weaker than the shared record uploader. No native or
public ingress claim is made. The next section supersedes the tag-loader and
automatic-photo-realtime gaps only.

## Realtime and Session Isolation Follow-up

The canonical run in `output/playwright/2026-11-03-realtime-final/` passes with
the same ephemeral-real user ID on both clients. Reproduction uses the existing
`scripts/smoke-sync-e2e.sh` with both browser flags enabled, the artifact directory
above and ports Web 15177, Flutter 15190/15191, API 18180, MCP 18185, config 18182
and tags 18183. The runner exited 0; a separate `lsof` check found no listeners
on any of those seven ports. No developer server or personal data was reused.

`form-journey.json` and `journey-summary.json` record
`realtimeWithoutReload`, `autoSyncRestoredOnHome` and
`remoteDeleteClosesPreview` as true. The UI enables Flutter auto-sync, a home
reload opens the application WebSocket without visiting settings, and later
photo edits are observed in already-open views. Actual notification IDs must
match the canonical video and deleted photo. The run does not inject refreshed
photo state, toggle the preference in storage, or reload to satisfy realtime.
API insertion prepares the new manual-photo scenario; it is not upload-UI proof.

Source owners are `frontend/src/composables/useAccountSync.ts`, the existing
WebSocket composable/stores, `PhotosView.vue`, Flutter `app.dart`,
`sync_backup_provider.dart`, `sync_realtime_service.dart` and photo providers.
Web uses one connection across navigation, API-origin WebSocket URLs, debounce,
serialized/trailing refresh and session-bound callbacks. Preview selection uses
stable IDs, not indexes. Web tag/record/pet stores reject delayed previous-session
responses and obsolete mutation completions; router bootstrap is session-bound.
The legacy Web `SyncView.vue` is not routed and is not acceptance evidence.

Flutter starts saved auto-sync at app scope, catches up after reconnect, paginates
pulls from an explicit cursor and rejects stale session/pet/notifier completions.
Supported native-application failures retain the cursor, while unsupported
operations remain explicit skips. In-memory Drift applier tests are not native
execution. Same-pet refresh preserves search, source/view mode and loaded count;
pet changes reset pagination. Full suite counts and logs are listed above.

Reviewed current screenshots: Flutter light/dark 375px album, Web light 375px
album, both persisted-tag previews, expired Flutter cloud account and recovered
Flutter home. Fully visible filter text and private tags are readable, video
markers are present, and preview controls contrast with the dark background.
The Web preview fixture is only 160x90 and renders at intrinsic size; it does
not prove large-video layout. The expired-account retry label was open at this
checkpoint and is fixed/verified in the account follow-up below. Internal
scroll/report states are not covered by these captures.

Retained failed attempts: `2026-11-03-realtime`,
`2026-11-03-realtime-navigation` and `2026-11-03-realtime-verified`.
The first tried a button/text locator for the automatic-sync control. Subsequent
attempts exposed accessible-name whitespace normalization and the difference
between a disabled labelled switch and an enabled switch inside a group. The
helper now scopes navigation to the actual sync panel and selects its unique
switch in both states. The final complete run retains all product assertions.

At that checkpoint, ordinary record REST propagation and effective-config
switching remained open; later work adds REST transaction tests and the account
journey below. Native/offline media and legacy record push projection remain open.
Do not generalize the photo workflow to all entities or deployed environments.

## Account Configuration and Expiry Follow-up

Web effective configuration now belongs to Pinia rather than a process-global
account cache. Flutter reuses the verified account provider and partitions its
persistent config cache by a hash of backend origin and user ID. Neither cache
keys nor values store raw tokens. Delayed previous-session results cannot publish
into the next account; cache/bundled fallback is not reported as a fresh backend
result. HTTP denial clears the scoped configuration and invalidates the account.
Offline cold-start account verification still needs native acceptance.

Shared Flutter avatars handle uploaded API-origin URLs, bundled raster/SVG and
data images. Preset tiles reuse that component. SVG load/parse failures return
the normal avatar fallback without leaking asynchronous errors; compilation
uses the existing vector-graphics packages, with no vendor edits or global
exception suppression. Web create-pet presets resolve the API image origin but
continue saving canonical relative paths.

The first `2026-11-03-account-presets` run exited 1 because a new assertion
expected a separate `需登录` semantics node. The actual combined row and screenshot
showed the correct expired state. `2026-11-03-account-presets-verified` was
intentionally interrupted (exit 130) after source inspection found a nonexistent
Flutter `档案` tab in the new navigation helper. Neither is a passing run.

`2026-11-03-account-presets-final` then exited 1 at Web preset-dialog cancellation:
Ant renders the accessible name as `取 消`, not `取消`. The helper now uses the
existing whitespace-tolerant pattern, scoped to the dialog. Its inspected expired
account screenshot shows `需登录` without a retry/connecting label. Its B-account
Web screenshot confirms painted uploaded pixels but does not prove the complete
A -> B -> A journey. Independent checks found no listeners on any of its seven
owned ports after exit.

That screenshot review also found a dark create-pet title inheriting black text,
and a 375px configuration timestamp overflowing its summary item. The modal
title now uses the existing text token through its own slot; the configuration
uses its existing local-date convention and wrapping metadata. Shared settings
actions wrap whole buttons instead of splitting short labels. Three CSS tests
failed before these changes and pass afterward. Real-browser assertions now
measure title contrast, summary text bounds and action-label lines; they do not
treat CSS declarations alone as visual acceptance.

`2026-11-03-account-presets-rerun` exited 1 after Web B-account preset decoding,
title contrast and the page layout checks passed. Flutter had switched to B and
displayed the matching uploaded avatar, but its existing ActionChip exposes a
`checkbox` role; the new helper had assumed `button`. The failure snapshot records
the actual semantics. The helper now uses that role for the pet-switcher action
and finds preset names as text. Flutter pixel checks capture the canvas viewport,
not text-only semantics bounds; the modal dims the underlying profile. No pixel
threshold or data-isolation assertion was removed. All seven owned ports were
independently confirmed released.

`2026-11-03-account-presets-acceptance` exited 1 after both B-account preset
images passed pixel checks and the Flutter dialog was cancelled. The consecutive
back-navigation check assumed an exact accessible name; a visible tooltip
repeated `返回`. The captured role/text still identifies the actual enabled
button. Only this navigation locator now scopes the real button's semantics text,
without changing app behavior or bypassing clicks. The reviewed B-account sheet
shows uploaded and bundled presets; A restoration was not reached. All seven
owned ports were independently confirmed released.

The fresh canonical run `2026-11-03-account-presets-roundtrip` passed with exit 0
and log `/tmp/haypet-presets-roundtrip-smoke.log`. The main A account and separate
B account IDs are recorded above and in `member-password-journey.json`.
Both documents keep their original markers across A -> B -> A UI switching;
no reload/token injection masks cache behavior. Each account shows only its own
pet and uploaded preset. Web matched 2,204 marker pixels in both phases;
Flutter matched 2,202 for B and 2,200 after A restoration. Both Web dialog titles
have measured contrast 12.82. No runtime page errors occurred during switching.

Expired Flutter startup attempted zero application WebSockets, showed `需登录`,
retained its old token until real form reauthentication and preserved the pet.
The prior protocol/socket/media/form/photo/MCP checks, 90 Web render states,
6 permission redirects and 30 Flutter tab states also pass. All seven owned
ports were independently confirmed released; no personal account was modified.

Reviewed final A/B Web and Flutter preset screenshots, expired cloud account,
and 375px config metadata/actions. This accepts preset rendering and switching,
not full pet-form save/cover editing, native execution or public media security.

## Record Projection and Field Fidelity

The reproduced backend failure was an accepted push plus a committed change
notification whose business record did not exist. This is now fixed for weight,
expense and event: validation/ownership, complete update-as-create (native queue
compaction), partial merge, explicit clearing, immutable pet/creation identity,
LWW, attachment indexing, tombstones and failure rollback share one transaction.
The 47 new projection/check-in cases and existing backend suite total 302 passes.

Flutter now carries event metadata through builders and partial pulls. Local
create/update retains all draft check-in fields; omitted nullable fields survive
and explicit clears are honored. UTC-naive API timestamps no longer shift into
the local timezone. The event composer retains separate notes, metadata and
system/check-in-record categories. Web event edits no longer reset task counts
or next due dates. Task demotion clears recurrence; new tasks still initialize
their counters. Full Flutter: 349 passed, 3 environment-gated skips. Full Vue:
399 passed / 32 files. Both Vue typecheck entries, build and Flutter analyze pass.

Commands and logs (repository-root commands unless specified):

- Backend `.venv/bin/python -m pytest tests -q --tb=short` from `server/`:
  `/tmp/haypet-record-projection-backend-final.log`.
- `bash scripts/run-flutter-test.sh --no-pub --reporter expanded`:
  `/tmp/haypet-record-projection-flutter-final.log`.
- `npm --prefix frontend run test:run`, `typecheck`, `build`, and explicit
  `vue-tsc --noEmit -p tsconfig.app.json` from `frontend/`:
  `/tmp/haypet-record-projection-web-{full,types,app-types-final,build}.log`.
- `flutter analyze --no-pub` from `flutter/`:
  `/tmp/haypet-record-projection-flutter-analyze.log`.

The new real-account test is part of the existing canonical runner, not a second
workflow. It uses two independently logged-in API clients for one disposable
account, actual in-memory Drift databases, the production outbox/engine/builder/
applier, a project JPEG upload, REST readback and incremental pulls. It explicitly
does not certify native UI, native file/account ownership or subsecond timestamps.

The changed-source canonical rerun completed successfully on 2026-11-03:

```bash
HAYPET_RUN_WEB_SMOKE=1 HAYPET_RUN_AUTH_JOURNEY=1 \
HAYPET_UI_AUDIT_DIR=output/playwright/2026-11-03-record-projection-verified \
HAYPET_WEB_PORT_A=15190 HAYPET_WEB_PORT_B=15191 \
HAYPET_VUE_PORT=15177 HAYPET_API_PORT=18180 \
HAYPET_MCP_API_PORT=18185 HAYPET_PET_CONFIG_API_PORT=18182 \
HAYPET_USER_TAG_API_PORT=18183 bash scripts/smoke-sync-e2e.sh
```

Evidence in that directory:

- `native-record-sync.json`: account `d22567df-1465-47aa-a54c-f029d991a472`,
  pet `012ab1cd-3138-4fce-9474-533052d0f2d0`, cursor 15; actual 17,405-byte
  project JPEG upload plus all three record types roundtrip. The test calls
  production queue/engine/applier components, not `Syncing*Repository` wrappers.
- `journey-summary.json`: browser account `7984a578-6d84-4249-9c0f-7f9c78c19ee9`;
  pushed weight 43 -> partial update 44 -> deleted REST 404, with preserved date
  and owned pet. This explicitly remains a protocol case, not form/native evidence.
- `form-journey.json`, `member-password-journey.json`, `mcp-session.json` and
  the page results retain the earlier real form/media/realtime/account checks.
  90 Vue render states, 6 permission redirects and 30 Flutter Web tab states pass.
- Fresh screenshots inspected: `flutter-light-375-0.png`,
  `flutter-light-375-1.png`, `flutter-dark-375-2.png`, `light-375-settings.png`,
  `account-a-restored-flutter-presets.png`, `password-reset-flutter-expired.png`
  and `password-reset-existing-flutter-reauth.png`. Visible weight retains
  `46.1 g`; uploaded/bundled presets render; expired realtime says `需登录`;
  reauthentication recovers the original pet. This is representative inspection,
  not every internal scroll area or expense/event editor visual acceptance.
- Independent `lsof` checks after exit found no listeners on
  15177/15190/15191/18180/18182/18183/18185. Disposable DB/service cleanup did not
  touch developer accounts. Script governance was rerun: 12 passed.

Retained failures: the first projection test proved the missing business row;
the two clients' editor tests reproduced field/category loss. A preliminary
backend run had two misplaced test assertions, corrected before the full green
rerun. The first canonical attempt stopped at an invalid inline Base64 fixture,
before upload; it is not acceptance. The test now uploads the existing project
JPEG. Initial Vue app typechecking also caught missing nullable request types;
the corrected explicit app check passes. The Vite large-chunk warning remains.

## Native Record Cache and Queue Follow-up

At the 2026-11-03 checkpoint, source was newer than the last completed browser journey.
Intermediate logs are in `output/playwright/2026-11-03-native-cache-verified/`;
the directory name does not imply all gates passed. No new real-account or
browser screenshot acceptance is claimed for this change set.

Implemented and checked with actual in-memory Drift/repository tests:

- One record cache coordinator reused by weight/expense/event wrappers; pending
  creates, edits and deletes survive list/get and older in-flight REST responses.
- HTTP/auth/validation/server/decoding/storage failures propagate. Only transport
  loss permits offline fallback; pending create/edit keeps its original identity.
- Bound-session writes roll back inside transactions; pulls share the production
  database and cache gate and defer pending rows without advancing the cursor.
- Concurrent reads compare canonical remote timestamps and request order. Pull
  version metadata is published after commit, not before it; commit failure and
  session change during readback have regression cases for all three entities.
- Queue operations and pushes have separate isolate-local serialization. Results
  acknowledge only submitted snapshots, retaining concurrent enqueues. Nullable
  completion signals avoid retaining old Flutter FakeAsync zones. Failed writes
  restore raw queue/count values, including failed explicit clear.
- REST now exposes canonical update timestamps. Three legacy-null tests first
  reproduced Pydantic failures and now pass with deterministic creation-time
  fallback. Lifecycle assertions now verify timestamp advancement and preserved
  business fields, rather than requiring the old timestamp to remain unchanged.
- Localized `StateError`/`FormatException` messages do not leak Dart prefixes.

Verification recorded in this directory:

- `backend-final.log`: 308 passed; `web-tests.log`: 399 passed / 32 files;
  Web typecheck and build pass. Vite still reports a large-chunk warning.
- `flutter-full.log`: 572 passed, 3 environment-gated skips before the four
  queue-clear cases. The focused repository/error suite separately passed 187.
- `queue-clear-before.log`: all four new persistence-boundary cases failed
  before explicit clear reused the existing guarded preference writer.
- `flutter-final.log`: 575 passed, 3 skips, one network-SVG test failure. Its
  fixed 150ms sleep raced `compute` under load. The test now awaits the actual
  Future and retains success/failure/render/fallback assertions; it has not yet
  been rerun. A compiler import collision in the first focused attempt was also
  fixed; that unsuccessful attempt is not counted as passing evidence.
- `flutter-analyze.log`: clean before final queue-clear/avatar-test changes.
  `script-tests.log`: 12 passed before this documentation update.
- Final full Flutter rerun was not started: SDK cache writes are outside the
  sandbox, and the automatic escalation review timed out twice. No policy denial
  or product failure is inferred from that timeout; user approval was requested.

The existing canonical runner now includes the new repository/queue tests and
REST timestamp contracts. Its real-account record test now exercises production
syncing wrappers with a controlled transport outage, pending-safe reconnect
refresh, explicit clears/deletes and exact REST/envelope timestamp agreement.
Those are new test steps, not execution evidence. The last successful canonical
run remains `2026-11-03-record-projection-verified`, which did not use wrappers.

Remaining at that checkpoint: final full Flutter and changed-source real-account/browser rerun;
account-partitioned files/queues; crash-atomic outbox; uncertain-POST recovery;
native subsecond timestamp migration; native UI and device acceptance. Current
session checks and in-memory versions do not replace these requirements.

### 2026-11-04 Execution

The SDK permission restriction was removed after the user resumed the goal.
The first targeted rerun exposed that directly awaiting the SVG loader from
`runAsync` leaves its originating FakeAsync callbacks unpumped. The test now
observes completion while advancing real events and widget frames, with a
bounded deadline and the same successful-render/malformed-fallback assertions.
An intermediate callback return-type error was fixed before the green rerun.
No production avatar behavior or global error handling was relaxed.

Final evidence: `output/playwright/2026-11-04-native-cache/`.

- `flutter-focused-final.log`: 23 passed. `flutter-full.log`: 576 passed,
  3 environment-gated skips. `flutter-analyze-final.log`: no issues.
- `canonical.log`: exit 0. Includes 113 backend sync/REST contracts, 343 Flutter
  sync cases, required real MCP SDK/SSE, real config/tag smokes, a fresh release
  Web build, the upgraded wrapper smoke and the complete browser journey.
- `native-record-sync.json`: account `23a214fb-ddcf-422f-8867-fcaa5178e13d`,
  pet `dd594751-2726-4025-b1af-3340ea644ee8`, cursor 15. Production syncing
  wrappers preserve offline creates/edits/deletes across reconnect refresh;
  a second Drift database and REST verify fields after push. Upload: 17,405 bytes.
- `journey-summary.json` and `form-journey.json`: browser account
  `585bf0fd-c253-437f-97e4-703459b1817c`. Both UI logins, bidirectional weight
  forms and attachment/video operations, photo realtime, restored auto-sync and
  remote-preview deletion pass. This is not all-type form or native evidence.
- `member-password-journey.json`: old JWTs rejected, existing socket closed
  with 4001, same-context reauthentication preserved the pet. A -> B -> A used
  B account `8cd51b2c-8df3-4cc8-9bd7-d08bc1493e97`, no document reload, and
  isolated pets/presets. Uploaded avatar pixels: Web 2,204; Flutter 2,202/2,200.
- `results.json`: 90 Vue rendered states and 6 permission redirects, no captured
  runtime errors, invalid dates or broken images. `flutter-results.json`: 30
  tab states. These are still first-viewport checks, not internal-scroll coverage.
- Inspected fresh screenshots: `web-created-flutter-observed.png`,
  `bidirectional-form-edits.png`, `flutter-dark-375-2.png`,
  `flutter-light-375-4.png`, `password-reset-flutter-expired.png`,
  `light-375-settings.png`, `account-a-restored-flutter-presets.png`.
  Fractional g values, the weight chart, album tag/video markers, expired-login
  state and account presets render. Other report/editor states remain unverified.
- Independent listener check after exit found all seven test ports released:
  15177/15190/15191/18180/18182/18183/18185. No developer data was reused.
- `devices.json`: only macOS and Chrome; Xcode, Android emulator and AVD paths
  are absent. No iOS/Android target was run. Full backend 308 and Vue 399 results
  remain from the 2026-11-03 full runs; their sources were unchanged in this follow-up.

Reproduction uses the earlier canonical command with
`HAYPET_UI_AUDIT_DIR=output/playwright/2026-11-04-native-cache` and the same seven
isolated ports. No signing, commit, release, Tunnel or deployment was performed.
Native account-owned files/queues, crash-atomic outbox, uncertain-POST recovery,
timestamp migration and the remaining UI matrix are still open.

## Native and Remaining Gaps

Rechecked on 2026-11-04: the device list contains only macOS and Chrome.
The previously checked SDK is Flutter 3.41.5 / Dart 3.11.3. Android SDK 36 and JDK 17
exist, but there is no emulator executable/AVD/device and licenses are partly
unaccepted. Full Xcode, `simctl` and CocoaPods are unavailable. Only Chrome and
macOS are listed. No large SDK installation or license acceptance was performed.

- Historical Android APK packaging is not a current native run.
- Flutter video playback is implemented with a shared official-plugin player,
  lifecycle tests and real-browser touch-page acceptance. Native codecs,
  permissions and camera recording remain unverified.
- Offline real-account attachment queuing, native Drift, media interruption,
  audio focus, locks, Doze, process kill/reboot and exact alarm permission need
  dedicated native acceptance.
- Non-device native-path gates also remain: account-partitioned local records
  and queues, crash-atomic record/outbox writes and uncertain-POST recovery.
  Pending-refresh and concurrent-queue protections now have focused tests and
  their upgraded real-account wrapper journey and final Flutter suite pass.
  Audit historical log-only records before repair;
  second-precision Drift storage is not subsecond LWW parity.
- External backup contracts use fake HTTP; no live provider credentials or
  production deployment were validated.
- Continue the matrix's missing create/edit/delete/relogin/permission states;
  do not declare the app complete from route screenshots or green unit tests.
- Uploaded avatar/cover/report media consumers outside the shared avatar
  component, untouched historical attachment indexing, and kg/lb editing still
  need their own real-account journeys; current weight form evidence uses g.

## Repository Governance

- `AGENTS.md` and `CLAUDE.md` are entry points; engineering rules, feature
  contracts, GSD and focused Skills have distinct ownership.
- Old phase constraints and agent rules route to current docs instead of
  repeating contradictory platform/design policy. Historical plans stay in
  `.planning/archive/`; runtime screenshots stay ignored under `output/`.
- Eight legacy plans are under `2026-11-02-legacy-plans/`; eight original
  project/requirements/Phase 20/research/settings bodies are under
  `2026-11-03-planning-baseline/`. All 16 bodies were compared with HEAD originals:
  13 match exactly, and three older agent plans differ only by history notices.
  Current PROJECT/REQUIREMENTS are concise ownership/traceability entries;
  all 63 original requirement IDs remain linked. Empty old planning roots
  were removed, and the template Web README was replaced with actual commands.
- The current settings contract no longer repeats phased placeholders and a
  future sync implementation plan; it links current source owners. Insight
  contracts/component maps point to the actual shared metrics utility.
- `.mimocode/`, `.omo/` and browser run output stay ignored; external agent
  material is promoted into the single GSD structure only when still relevant.
- Root/Flutter/deployment guides reflect SQLite runtime schema, actual
  entrypoints and platform commands; unused Alembic instructions are removed.
- `scripts/README.md` catalogs canonical, helper and legacy scripts. Tests
  validate catalog coverage, links, Bash syntax and Docker source/entry paths.
- Smoke preflight rejects occupied ports; it must not reuse a stale developer
  build. Do not edit the running orchestrator during a test invocation.
- Native-asset hook errors cannot be accepted merely because Flutter exits 0.
- Docker configuration was checked; no current Docker image build/deployment
  claim is made. PostgreSQL overlay is retained as unverified legacy material.

No commit is created by this pass. Existing unrelated changes remain intact.

## 2026-11-05 Session Boundary Continuation

User authorized continuing the original regression work, deferred avatar
generation, and discussed (without starting) lesson-audio preparation tooling.
Current scope/order is in `docs/PLAN.md`; no new GSD plan was created.

Implemented in this bounded continuation:

- Pet/tag native providers capture their session/API client. Syncing repositories
  check stale sessions around asynchronous work and transactional cache writes;
  HTTP, decoding and persistence errors no longer become offline successes.
- Push captures the account client, checks its session after serialization/HTTP,
  and guards queue acknowledgement/rollback. Old completions cannot overwrite
  replacement-session status or trigger its pull. Push summaries reset on switch.
- Already-dispatched server requests are not reversible. A draft timing test
  scheduled invalidation in a nested microtask after return/dispatch and wrongly
  expected zero requests. It now invalidates deterministically when availability
  completes, before its awaiting continuation. Existing delayed-response and
  rollback assertions remain; no failing business assertion was skipped.

Final commands:

```bash
bash scripts/run-flutter-test.sh --no-pub \
  test/native_pet_user_tag_session_test.dart \
  test/syncing_pet_repository_test.dart test/pet_repository_test.dart \
  test/sync_push_session_test.dart test/sync_change_store_session_test.dart \
  test/sync_change_store_test.dart test/sync_queue_zone_test.dart \
  test/cloud_account_provider_test.dart test/sync_photo_refresh_test.dart
```

Result: **351 passed**, exit 0 with the canonical native-asset failure detector.
The preceding timing-test run failed and is not acceptance evidence. Modified
Dart files were formatted. `flutter analyze --no-pub` reported no issues and
`git diff --check` passed.

Evidence level: repository/provider/widget automation using in-memory Drift,
controlled HTTP and preference persistence. No fresh real-account, cross-client
UI, browser visual, simulator or physical-device acceptance was performed.
The prior 2026-11-04 real-account result does not certify these new changes.

Remaining P1 gates: account/backend ownership of database files, queues and
device IDs; safe handling of the ambiguous legacy global store; pet/tag pending
refresh safety; crash-atomic record/outbox persistence; uncertain POST recovery;
millisecond timestamp migration and historical log-only repair. No claim of
complete account isolation, no commit/push/deploy. The bounded subagent was closed.

## 2026-11-05 Integration and Commit Batches

The user resumed the same Goal and authorized multiple bounded chats and
incremental commits after acceptance. Push, release, NAS, Tunnel and DNS changes
remain outside this authorization. `docs/PLAN.md` remains the sole backlog.

The initial full integration runs finished, rather than being inferred from
focused checks:

- Backend: `server/.venv/bin/python -m pytest tests -q`, **347 passed, 5 failed**.
  Four fresh-process startup-isolation probes exceeded their unchanged 60-second
  limit; the fifth used a fixed January 2026 pet timestamp older than the REST
  record. Log: `/tmp/haypet-server-full-20261105.log`.
- Flutter: `bash scripts/run-flutter-test.sh --no-pub --concurrency=1 --reporter expanded`,
  **1547 passed, 3 environment-gated skips, 3 failed**. All three failures were
  the weight/expense/event production pull fixture using an unverified token
  after account-scoped queue enforcement. Log:
  `/tmp/haypet-flutter-full-20261105.log`.
- The fixtures now use a timestamp newer than the persisted REST row and assert
  the complete committed pull snapshot. The Flutter fixture first asserts that
  an unverified token cannot touch the cache, then binds the authenticated test
  identity and retains old-session rejection. No runtime account check, LWW
  policy, startup timeout, or failing test was disabled.
- The corrected record-repository focused suite passed **183 tests** via the
  canonical runner; the new Flutter full run and backend focused rerun remain
  pending. Neither original full run above is accepted as a pass; fresh
  browser/cross-client and native acceptance remain outstanding.

Repository governance recheck:

- `python3 -m unittest discover -s scripts/tests -v`: **14 passed**, covering
  current worktree doc links, archive indexes, 63 requirement IDs, script catalog,
  Bash syntax and runner/entrypoint checks. These are static/script assertions,
  not a Docker build or product acceptance.
- Retirement archive `config.json` equals the original HEAD bytes. STATE and
  ROADMAP preserve the November pre-migration working versions, which contain
  updates beyond HEAD and therefore must not be replaced with HEAD's July text.
  The snapshot bodies were not rewritten in this continuation.
- Added bounded write ownership, one Flutter runner, isolated browser resources,
  exact-path staging and tested-snapshot rules to the existing standards, without
  adding another planning system or Skill. The archive index now distinguishes
  its historical paused state from the current Goal.

Two user-visible P2/P3 review chats were created. Their first runs and the
governance subagent hit model-service HTTP 503, not a repository failure.
The failed governance agent was closed and its review taken over locally; the
same P2/P3 chats received one retry, without duplicate chats or model switching.
The same chats completed their source reviews on retry. Reported issues include
profile blob URLs, weight-unit and tag-array contract mismatches, stale report
snapshots and hard-coded annual values. These are repair candidates requiring
mainline reproduction, not completed implementation or UI acceptance.

### Baseline Rerun Results

Before opening the P2/P3 implementation write sets:

- `bash scripts/run-flutter-test.sh --no-pub --concurrency=1 --reporter expanded`:
  **1550 passed, 3 environment-gated skips**, exit 0. Log:
  `/tmp/haypet-flutter-full-final-20261105.log`.
- `flutter analyze --no-pub`: initially reported five style infos (two missing
  flow-control braces and three super parameters). After those behavior-neutral
  edits and scoped formatting, it reported **No issues found**, exit 0. Log:
  `/tmp/haypet-flutter-analyze-final-20261105.log`.
- Backend focused sync/pet-tag/startup-isolation rerun: **61 passed**. The four
  startup timeouts were rerun unchanged, not given longer limits or weaker checks.
- `.venv/bin/python -m pytest tests -q`: **352 passed**, exit 0. Log:
  `/tmp/haypet-server-full-final-20261105.log`. Existing dependency deprecation
  warnings remain (1985); they are not runtime test failures.
- The venv does not include pip; the existing `uv pip check --python .venv/bin/python`
  verified all 54 installed packages compatible without installing anything.

Governance commit `9d7fa7f` contains only documentation, focused Skills,
ignore rules and indexed historical plans. The exact staged snapshot was checked
for **296 relative links in 42 current/index documents**, with zero missing
targets; preserved historical bodies are deliberately excluded from link repair.
Two initial missing targets were identified as an untracked local image prompt
and pending cloud-account implementation, and documented with their actual status.
Product code was not included in that commit or described as a verified release.

P2 now owns only the Web avatar/cover component, profile wiring and their tests.
P3 owns the report data/entry files and their tests, with the exclusive Flutter
SDK test slot. Their later edits invalidate any inference that the baseline
full-suite result alone accepts their new behavior. The coordinator retains
backend, shared contracts, scripts, PLAN, staging and commits.

### Backend Batch Acceptance

After the 352-test full backend run, the unchanged backend passed a fresh
`server/.venv/bin/python scripts/smoke-mcp-session.py --port 18285 --output-dir output/playwright/account-scope-20261105/mcp`
run. The real SDK 1.6.0/SSE helper created five disposable authenticated accounts,
then verified password change, administrator password reset, account disable and
PAT revocation. All four cases returned actual HTTP denial for revoked traffic,
tool-time denial for the already-bound identity, and kept the control account
usable. The JSON evidence was inspected, not inferred from the exit code.

Evidence: `output/playwright/account-scope-20261105/mcp/mcp-session.json`.
Cleanup reported its owned backend, temporary files and port released; a separate
`lsof` check found no listener on 18285. No developer account or persistent
database was changed. This is local backend/real-account protocol acceptance,
not Web/Flutter UI, physical-device, external backup or public-ingress proof.

The backend commit batch contains record/photo transactional projections,
canonical timestamps/pull snapshots, pet/tag coalesced offline lifecycles,
session revocation across HTTP/WebSocket/MCP, isolated pytest startup and their
regression tests, plus the standalone MCP acceptance helper. Flutter and Web
working changes are intentionally not folded into this backend commit.

### Flutter Foundation Index Acceptance

Backend batch was committed as `e366f7e`. Before the next Flutter checkpoint,
independent review identified pending-photo edits hitting nonexistent remote IDs
and overlapping pet/tag/photo refreshes retaining an older response. The fixes
preserve pending/local mutation guards and share committed remote-read provenance;
HTTP reads are not serialized. Focused checks passed 520 photo/record tests and
100 pet/tag tests. Corrupt pending JSON now fails closed without overwriting its
original bytes; the queue/session/record suite passed 234 tests.

The Flutter foundation was staged separately from P3 report edits and exported
from Git index tree `1c8a3fb7e3e09bc6f59bbdd7bd81c52670f6e568` to a temporary
directory. Its Flutter subtree is `d39f7a91b1cb41656144b42fded306772e53da84`.
The existing dependency cache resolved offline; no new toolchain was installed.
In that independent snapshot:

- Canonical Flutter runner, `--no-pub --concurrency=1 --reporter expanded`:
  **1602 passed, 3 environment-gated skips**, exit 0, 2m10s.
  Log: `/tmp/haypet-flutter-index-tests-20261105.log`.
- `flutter analyze --no-pub`: **No issues found**, exit 0.
  Log: `/tmp/haypet-flutter-index-analyze-20261105.log`.
- Runner failure-detection tests: **4 passed**. Staged whitespace check passed.

This checkpoint covers automated account/session/cache/queue, record/media and
existing client UI regressions. It does not accept the uncommitted P3 changes,
new Web crop UI, a new cross-client browser run or native-device behavior.
Crash-atomic outbox writes, uncertain POST recovery, legacy data recovery and
timestamp migration remain P1 work; this is not a claim that P1 is complete.

### Integrated Browser Retry Findings

Flutter foundation was committed as `7866e52`. The first integrated canonical
run failed on an ambiguous Web profile `.pet-name` locator; it did not prove
profile upload success. The second run (`account-scope-20261105-integrated-r2`)
completed the real same-account record/media/album forms, but then exposed a
product defect: at 390px, hovering the profile revealed `.cover-settings` over
the avatar, blocking a normal re-crop click. Neither run is a full pass.

The narrow-screen controls now stay in document flow below the avatar rather
than forming a hover overlay. The same browser journey additionally checks
hit-testing, control/avatar non-overlap and horizontal bounds before a normal
click. No forced click or weakened timeout is used. Web full tests passed
**416**, and the production build passed after this change; browser reacceptance
remains pending. Large bundle warnings are unchanged.

Both failed canonical runs released their owned servers, confirmed separately
with `lsof` for 15190/15191/15177/18080/18082/18083/18085. Their logs and partial
evidence remain separate (`/tmp/haypet-canonical-integrated[-r2]-20261105.log`);
the failure is not overwritten by a later pass. The 14 script/governance tests
also passed against the current working tree, not an independently staged
Docker or script candidate.

The coordinator's initial expanded report-test command included three nonexistent
test filenames and failed. After locating the actual four report/insight files,
the canonical runner passed **20 tests**, exit 0. Log:
`/tmp/haypet-reports-integrated-r2-20261105.log`. This is component/utility evidence,
not downloaded PNG, scan, native share or physical-device acceptance.

The r3 run then passed normal Web profile upload, re-crop, clear, reload and
fresh Web-login checks; inspected `profile-media-controls.png` confirms the
390px controls no longer overlap the avatar. It failed later because the test
expected an exact standalone Flutter pet-name text node, while Flutter merges
that name in semantics. The helper now retains its existing pet-state and
authenticated API checks, then measures the actual `flutter-view` pixels with
the unchanged color threshold. r3 remains a failed aggregate run, not a pass.

### Web and Integrated Batch Acceptance

The final r4 canonical run completed with exit 0 on November 5 (Asia/Shanghai).
It used `HAYPET_RUN_WEB_SMOKE=1 HAYPET_RUN_AUTH_JOURNEY=1`, isolated Flutter ports
15190/15191, Vue 15177, and API/config/tag/MCP ports 18080/18082/18083/18085.
No personal database or developer preview service was reused or restarted.

- Backend contract selection: **157 passed**. Flutter sync/AI selection:
  **355 passed**; account/pending selection: **402 passed**. These are suite
  counts, not a sum of distinct cases. Config and private-tag real-account
  repository smokes and a separate two-Drift real-account roundtrip passed.
- Fresh real-mode Flutter release Web build, selected analyze, MCP SDK/SSE
  session revocation, the complete browser journey and whitespace check passed.
- Web candidate subtree `745e4bf4dea2231d0b24a10f3c547cadeedcb212` passed
  **416 tests** and the real project-reference typecheck/build. Logs:
  `/tmp/haypet-vue-integrated-r3-20261105.log` and
  `/tmp/haypet-vue-build-integrated-r3-20261105.log`. Large-chunk warnings remain.

Evidence directory: `output/playwright/account-scope-20261105-integrated-r4/`.
Full log: `/tmp/haypet-canonical-integrated-r4-20261105.log`.
The browser scenario authenticates both clients as user
`4e992744-4e0b-4def-bb05-f157b17fb451` on `http://127.0.0.1:18080`.

- `form-journey.json`: actual both-client g-weight forms, byte uploads and
  edits; 78,475-byte video decoding/play/seek/mute, favorite/tag realtime,
  deletion cancel/confirm and remote preview disposal.
- `profile-media-journey.json`: actual Web avatar/cover crop, upload, stable
  URL PATCH, durable-image re-crop, clear, refresh, fresh Web login and fresh
  Flutter UI login; same user/pet API readback, **4,389 matching avatar pixels**,
  zero runtime errors and no 390px control overlap or horizontal overflow.
- `member-password-journey.json`: exact-target administrator reset, unaffected
  accounts, revoked old JWTs/socket, existing-client reauthentication and real
  A -> B -> A UI switching with preset-image isolation.
- `results.json` / `flutter-results.json`: **90 Web render states + 6 permission
  redirects**, and **30 Flutter Web tab states**, all with zero captured errors.
  Representative profile light/dark mobile, actual uploaded-avatar and Flutter
  dark-insights screenshots were inspected. This is not an exhaustive visual
  review of every internal scrolling surface or action.

All owned test ports were independently checked with `lsof` after exit and had
no listeners. Native file-crash recovery, physical devices, external AI/backups,
kg/lb form correctness, all profile/tag fields and complete report/export/scan
interactions are still unverified or open. No push, release or deployment occurred.

### Report Data Batch Acceptance

Web batch was committed as `7b4e2be`. The separate Flutter report batch removes
fixed annual title/photo counts, waits for record/photo loading before the year
picker, filters pet and calendar period, and derives backdated check-ins and
observed streaks from occurrences. An unavailable period denominator yields
`completionRate: null`, never a fabricated 0% or a task lifetime percentage.
Image-only year, story and count tests cover image/video/audio cases.

After the final media-filter edits, the coordinator reran the four actual files
`annual_report_entry_test.dart`, `insights_weight_formatting_test.dart`,
`insights_metrics_baseline_test.dart` and `report_print_dialog_test.dart`:
**20 passed**, exit 0. Full `flutter analyze --no-pub` found no issues. Logs:
`/tmp/haypet-reports-final-20261105.log` and
`/tmp/haypet-reports-analyze-final-20261105.log`. The r4 real-mode build and
integrated journey used this unchanged source; staged files match that source.

This accepts report data/entry component behavior only. QR route/decoding,
real barcode generation, report avatar resolution, system share, safe export
filenames, PNG dimensions, animation intermediate frames and actual long-paper
gestures remain open. The foundation's earlier 1602-test result is not relabeled
as a full-suite test of this newer report code.

### Script and Repository Checkpoint

Report data batch was committed as `50851e9`. The final infrastructure batch
contains the canonical real-account/browser journey, narrow-screen profile
hit-testing and actual media bytes, fresh-plugin entrypoint invalidation,
strict isolated port ownership and direct child-process cleanup, shared Flutter
test-runner routing, static native configuration checks and the native test
entry. Its executable browser behavior is covered by the completed r4 run.

The Dockerfile no longer copies nonexistent Alembic paths or invokes an absent
migration command; it points to the existing `src.main:app`. The PostgreSQL
overlay is explicitly a legacy unverified proposal. Build-context exclusions
keep local credentials, Flutter caches, agent output and docs out of the image.
These changes are static/configuration acceptance only: no Docker image build,
Windows PowerShell runtime, simulator, NAS/Tunnel deployment or release was run.

The 16 previously tracked `.playwright-cli` screenshots/snapshots are removed
from current source tracking; their history remains in Git. New browser evidence
stays in ignored `output/playwright/`. The deferred bird-avatar prompt remains
on disk under ignored `output/imagegen/`; no image-generation work was resumed.
Current Plan and feature documentation remain the sources of truth, without
new GSD phases or duplicate execution documents.

Final infrastructure candidate: `python3 -m unittest discover -s scripts/tests -v`
passed **14 tests**, and the staged whitespace check passed. Log:
`/tmp/haypet-governance-infra-commit-20261105.log`. All tracked candidate files
match the accepted working tree; runtime screenshots and image drafts are excluded.

## 2026-11-05 Durable Native Outbox

This batch keeps the existing sync protocol and record coordinator. Native IO
now injects `DriftSyncChangeStore` with the same account-scoped `AppDatabase` as
the repositories; Web retains scoped preferences. Schema v9 adds the outbox
and its migration marker without changing business-row timestamp encoding.
See [the durable-outbox contract](../flutter/DATA_CONTRACT.md#native-durable-outbox).

| Field or boundary | Source and behavior | Evidence in this batch |
| --- | --- | --- |
| Account/backend identity | Verified `AccountStorageScope`, database provider and IO store factory | Separate file/queue tests for accounts, backends and visitor; same-database namespace mismatch rejected |
| Record and queue write | Existing weight/expense/event coordinator transaction plus nested Drift outbox transaction | 36 file-backed create/edit/delete failure/reopen cases, including the success boundary |
| Pending payload/version | `PendingSyncChange.toJson`, SQLite ordered rows and unique IDs | Exact payload, microseconds, device ID and retry metadata survive reopening |
| Legacy queue ownership | Only this namespace's preferences; original JSON/count retained | Marker/import rollback, retry, corrupt/duplicate rejection, no global-queue adoption or replay |
| Push acknowledgment | Compare the full submitted snapshot before applying its result | Concurrent v2 edit/delete is retained, including reused local IDs; stale sessions roll back |
| Abrupt termination | Terminate the database-owning Dart isolate without graceful close | 12 real-file weight create/edit/delete cases at record/outbox/pre-commit/post-commit boundaries |
| Real backend projection | Production syncing repositories, two account files, real JWTs and REST/push/pull | Source reopened before first push; same authenticated user, CRUD/null/empty/media readback verified |

### Initial Results and Failed Browser Run

Before the album test follow-up, unchanged production sources passed full
Flutter **1713 tests, 3 environment-gated skips**, full analyze, **448** focused
tests and **12** abrupt-isolate cases. Suite counts overlap; they must not be
added into a claimed unique total. Logs: `/tmp/haypet-outbox-full-r3-20261105.log`,
`/tmp/haypet-outbox-analyze-20261105.log`,
`/tmp/haypet-outbox-focused-r2-20261105.log` and
`/tmp/haypet-outbox-crash-20261105.log`.

Earlier full runs failed on old test harness assumptions: preference-failure
tests unintentionally selected native IO, A/B fixtures shared one database,
and a native token fixture lacked a temporary path-provider directory. Tests
now select the intended platform store and distinct account databases. No
product assertions or timeouts were removed to turn those runs green. Their
`full-r1` and `full-r2` logs remain failed attempts.

Canonical r1 passed MCP SDK/SSE, 157 backend contracts, 391 Flutter sync/AI
cases, 474 account/pending cases, config/tag real-account smokes, a fresh real
Web build and the new file-backed record smoke. Its native account was
`47fc975a-23d9-4e05-927c-343ce495140e` on `http://127.0.0.1:18080`; cursor 15,
17,405 uploaded bytes and all record readbacks passed. Evidence:
`output/playwright/outbox-20261105-r1/native-record-sync.json`.

The aggregate run nevertheless **failed** while reopening the album video:
the expected favorite button was absent and the preview displayed the image.
Log: `/tmp/haypet-canonical-outbox-r1-20261105.log`. Failure JSON/screenshots are
retained in `output/playwright/outbox-20261105-r1/`. All owned test ports were
independently confirmed released; the developer's 5177/5190 were not touched.

### Album Acceptance Follow-up

A one-off diagnostic against the existing build completed the browser journey,
but is not a new-build acceptance run. Its click-target capture found one
192px tappable video tile, not an ambiguous parent group. Immediately after
the close click, the screenshot still showed the outgoing preview while the
old `!document.querySelector('video')` condition had already passed: the swipe
to an image had removed that video earlier. This establishes an insufficient
exit-readiness assertion, not a confirmed production media-index defect.

The journey now waits for the close-preview control to disappear, rejects
multiple tappable video targets instead of using `.first()`, and verifies the
reopened decoded, paused video's exact canonical URL before checking favorite
state. No forced click, fixed sleep, timeout increase or weaker assertion was
introduced. Production album code is unchanged.

New light/dark widget tests drive the real PhotosScreen/PhotoNotifier through
same-name, same-timestamp attachments, favorite-induced reorder, video playback,
swipe, complete close and exact-media-tile reopen. They verify media ID/URL,
favorite isolation and controller disposal. All **4** photo-screen tests and
focused analyze passed. This is an in-memory repository/fake-player test, not
browser decoding or native-device evidence. The subagent was closed and its
Flutter SDK slot released before the coordinator's final run.

### Final Accepted Snapshot

The final unchanged production/test snapshot passed full Flutter **1715 tests,
3 environment-gated skips** and full `flutter analyze --no-pub`. Logs:
`/tmp/haypet-outbox-full-r4-20261105.log` and
`/tmp/haypet-outbox-analyze-r2-20261105.log`. Script/governance tests passed
**14**, with JavaScript/Bash syntax and whitespace checks clean. The three
gated real-account smokes also executed successfully in the canonical run.

Canonical r2 completed with **exit 0** on November 5 (Asia/Shanghai), using
`HAYPET_RUN_WEB_SMOKE=1 HAYPET_RUN_AUTH_JOURNEY=1` and isolated Flutter ports
15190/15191, Vue 15177, API/config/tag/MCP 18080/18082/18083/18085. It rebuilt
Flutter release Web in real mode and passed 157 backend contracts, 391 Flutter
sync/AI cases, 474 account/pending cases, config/tag smokes, MCP SDK/SSE and the
complete browser journey. These overlapping selections are not summed.

Log: `/tmp/haypet-canonical-outbox-r2-20261105.log`. Evidence directory:
`output/playwright/outbox-20261105-r2/`.

- `native-record-sync.json`: same authenticated account
  `9fcfa516-d65a-412f-980a-a1de14a7aafd`, two actual account database files,
  source reopen before push, cursor 15, 17,405 uploaded bytes, three-type
  CRUD/null/empty/check-in metadata and REST/second-Drift readback.
- `journey-summary.json` and `form-journey.json`: Web/Flutter Web authenticate
  as `106b7f0a-4b1a-4730-a5bc-7a27b36ce2bc` on `http://127.0.0.1:18080`.
  Actual g-weight forms, uploads and bidirectional edits, video decoding,
  playback/seek/mute, touch page change, paused same-source reopen, favorite/tag
  realtime and deletion cancel/confirm passed. The new reopen assertion passed.
- `profile-media-journey.json`: actual avatar/cover upload, crop/re-crop,
  replacement/clear, refresh and fresh login; 4,389 uploaded-avatar pixels
  detected in Flutter, no control overlap or horizontal overflow.
- `member-password-journey.json`: exact-target reset, old-session revocation,
  existing-client reauthentication and A -> B -> A pet/preset isolation without
  document reload, zero captured runtime errors.
- `results.json` / `flutter-results.json`: 90 Web render states plus 6
  permission redirects, and 30 Flutter Web tab states, with no captured errors.
  This is first-viewport coverage, not all scroll content or actions.

The coordinator inspected the reopened-video, uploaded Flutter avatar, narrow
dark Web profile, narrow dark Flutter insights and profile-media controls
screenshots. All owned ports were independently checked with `lsof` after exit
and had no listeners. Both subagents are closed; no SDK/test process remains.
The original failed r1 remains failed evidence. No personal preview restart,
push, release or deployment occurred.

### Remaining Boundaries

The isolate tests do not prove OS process-kill recovery, hardware power-loss
durability or a mobile UI run. Photo/settings business writes still cross
storage/transaction boundaries; pet/tag durable acceptance is separate. POST
uncertain-result recovery, business-row subsecond migration and historical
log-only repair remain P1 work. P2-P7 and physical-device acceptance remain open.

A bounded read-only audit of the next P1 batch found that
`RecordSyncCoordinator.create` sends POST without a persisted creation identity,
then generates a different local ID after transport failure. Current server
POSTs generate their own IDs; push deduplicates by entity ID/version, not request
content. This is a static duplicate-creation path, not a reproduced incident or
an audit of users' stored data. The next batch must preserve a stable creation
identity before HTTP, recover canonical results without clearing newer edits or
deletes, and test response loss after server commit. Merely sharing an ID or
treating every stale-version rejection as success is insufficient. No automatic
content-based deduplication or additional queue is authorized by this audit.
