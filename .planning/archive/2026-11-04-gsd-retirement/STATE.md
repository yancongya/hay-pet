# Hay!Pet 2.0 Current State

Updated: 2026-11-04

## Current Focus

Phase 22.1 remains in progress: actual Web/Flutter form regression and
repository governance. The current audit found non-device UI and media defects;
it is incorrect to say that only physical-device testing remains.

The fresh Vue / two Flutter Web real-account journey passed protocol,
WebSocket, media, Vue lesson playback, storage, AI and report-route checks.
Both UI logins, bidirectional weight create/edit, attachment byte uploads,
Web delete/cancel and cross-client reload/API readback also passed.
Administrator member creation/reset and Web/Flutter relogin using the reset
password passed against the same run-owned user ID, with pet data preserved.
The session-security rerun also rejected both existing JWTs, closed an already
connected protocol WebSocket with code 4001, and reauthenticated the existing
Web/Flutter browser contexts through their forms without token injection.
The earlier `2026-11-03-album-verified` run also passes actual video upload,
decoding, seek/mute and touch-page cleanup, plus bidirectional album favorites,
Web private-tag display in Flutter and manual deletion cancel/confirm/readback.
The earlier `2026-11-03-realtime-final` run retains those checks and verifies
photo favorites/tags/deletion across already-open Web/Flutter views without
reload, restored auto-sync on the Flutter home page, and closing a Web preview
after remote deletion. These are not all-field CRUD, full-scroll visual or
native acceptance. The prior `2026-11-03-account-presets-roundtrip` run passes
those checks plus actual A -> B -> A switching without document reload, uploaded
preset pixel checks, account/pet isolation and recovery. Expired startup opens
zero app sockets and the screenshot shows `需登录`, not connecting.
The prior `2026-11-03-record-projection-verified` run retains that full browser
journey and adds actual record push -> REST readback. A separate disposable
account passes weight/expense/event create/update/delete through the production
Dart outbox/engine/applier and two in-memory Drift databases, including a real
17,405-byte JPEG upload, explicit clears and stale-queue retention. This does not
exercise native UI, account-partitioned files or the syncing repository wrappers.
The latest `2026-11-04-native-cache` run passed the complete canonical journey
and the upgraded real-account syncing-wrapper test: controlled transport outage,
pending-safe reconnect refresh, push/second-Drift readback, clears and deletions.
The browser pair uses account `585bf0fd-c253-437f-97e4-703459b1817c`; the separate
two-Drift pair uses `23a214fb-ddcf-422f-8867-fcaa5178e13d`. These are disposable
accounts, not personal data. The prior SDK permission blockage is resolved.

Detailed commands, field matrix, failure evidence and gaps:
[2026-11-03 regression report](../docs/verification/2026-11-03-regression.md).

## Current Results

- Backend: 308 tests passed, including canonical REST timestamps, legacy null
  timestamp compatibility, record push business projection,
  transactional REST changes, check-in fields, rollback, session security and media.
- Vue: typecheck/build passed; 399 tests passed (32 files).
  The realtime changed-source real-account browser rerun passed.
- Flutter: 576 tests passed with 3 environment-gated skips. The canonical runner
  separately passed all three real-account config/tag/record smokes, including
  the new production syncing-wrapper reconnect case. SVG tests now wait for
  actual completion while advancing both real events and test frames.
- Flutter full analyze: no issues on final source.
- Browser: 90 Vue first-viewport render states, 6 non-admin permission
  redirects, and 30 Flutter tab states, including current-month data and 375px.
  Fractional insight weight and short settings pet names are now asserted.
  Latest run: `output/playwright/2026-11-04-native-cache/`; canonical
  runner exited 0 and all seven run-owned ports have no remaining listeners.
  Rendering is not full acceptance; remaining gaps are listed below.
- Script governance/runner: 12 tests passed, including generated plugin-cache
  invalidation without deleting source or unrelated build files.
- Docker configuration and source paths checked; no current Docker build/run.

## Reproduced and Fixed

- Native record repositories preserve pending records and newer local edits
  during REST refresh, distinguish transport loss from HTTP/decoding/storage
  failures, and reject obsolete-session writes. Pull and REST share the same
  Drift cache gate; accepted remote versions advance only after commit.
- Queue operations are serialized across instances. Push acknowledgement only
  reconciles submitted snapshots, preserving concurrent edits. Failed enqueue
  or clear restores prior persisted values; this is not a crash-atomic outbox.
- Record REST responses expose canonical `updated_at`; legacy null timestamps
  read as creation time without mutating old rows. Localized Dart errors no
  longer display `Bad state:` or `FormatException:` prefixes.
- Record push projects weight/expense/event rows and attachment indexes in the
  same transaction as canonical snapshots, rejects foreign ownership/invalid
  payloads, preserves partial fields and emits tombstones only after commit.
- Flutter draft/Drift/builder/pull paths preserve metadata, tags and check-in
  fields; explicit clearing differs from omission. UTC-naive backend timestamps
  are interpreted as UTC. Native timestamp storage still has second precision.
- Event REST writes preserve check-in state. Web edits no longer reset counters;
  both content editors preserve separate notes, metadata and non-task categories.
- Web has one application-owned sync connection using the API origin;
  Flutter starts saved auto-sync on home. Remote photo refresh preserves
  selected IDs, previews, filters and loaded pagination; deletion closes preview.
- Web tag, record and pet requests reject stale-session results and preserve
  newer mutations. Router account bootstrap is session-bound, not process-global.
- Flutter pulls are serialized/paginated and session-guarded; failed supported
  native applications retain their cursor for retry. This is automated native
  applier evidence, not native-device synchronization acceptance.
- Stable Vue icon fallbacks and a test wrapper that rejects native-asset
  false-success output.
- Disabled trailing switches no longer absorb sibling settings/login semantics.
- Flutter keypad plus/minus calculation, result confirmation and local-time
  editing; numeric/unit display remains on one line.
- Web home/profile/settings share completed-month age/companionship formatting.
- Attachment image previews resolve network/data/blob/local files in a
  fullscreen viewer instead of always calling Image.file.
- Both clients upload record bytes before saving durable URLs; backend
  weight/expense attachment array contracts and Web media-origin resolution
  were corrected. Final browser decoding/readback passed.
- Web record edits/deletes now persist through API instead of only updating
  local cache; failed requests retain local data. Weight ordering is stable
  for tied dates, with native sub-second precision still a documented gap.
- Own password changes verify the current password; administrator resets use
  a separate member-ID endpoint and leave other accounts unchanged. Pending
  submissions cannot switch target or repeat through Enter. Disabled-account
  HTTP access is rejected, including old JWTs.
- Flutter insights now uses the shared weight formatter, preserving `46.1 g`;
  narrow Web settings no longer squeezes a short pet name across two lines.
- Password changes/resets and member disable/delete revoke old JWT/PAT access;
  HTTP/AI, live WebSockets and MCP bound contexts revalidate account state.
  Web/Flutter session callbacks reject stale-token responses. Flutter checks
  `/auth/me`, offers reauthentication and preserves local/pending data on failure.
- `/ready` now returns actual HTTP 503 without driver details on database failure;
  original application probes and new isolated failure tests pass.
- Flutter album and record attachments share a real video player with seek,
  mute, localized retry and route/background cleanup. Real browser upload,
  playback, seek, mute and touch-page disposal passed; native codecs and device
  permissions remain separate. A screenshot exposed light controls on the dark
  preview; the existing dark theme now wraps only that route, with two tests.
- Browser tests reproduced stale plugin registration and ignored HTTP Range
  requests. The canonical runner refreshes only generated web-entrypoint stamps;
  the server uses the official range-capable Starlette response with contract tests.
- Backend pytest startup is isolated before application imports, preventing
  accidental developer-data access and bootstrap-secret output.
- Effective config caches are account/session-bound on both clients. Shared
  Flutter avatars handle uploaded/bundled/data raster and SVG, and Web presets
  resolve API-origin images. Real A -> B -> A switching and painted-pixel checks pass.
- Narrow Web config actions wrap as whole buttons, metadata stays inside its
  item, and the pet-dialog title uses the existing theme token. CSS and actual
  browser bounds/contrast checks pass; this is not full dialog-field acceptance.
- Album follow-up adds canonical backend attachment IDs, transactional photo
  sync changes, audio/visual presentation separation, account-bound mutations,
  private-tag resolution and persisted favorite/delete actions. Flutter preview
  reflects saved state and confirms deletion, with retryable errors. Automated
  and fresh cross-client checks pass. Inspected narrow-screen images confirm
  readable source/private tags, video markers and audio exclusion. Native
  offline media remains open; later photo realtime acceptance is recorded below.

## Active Verification

- [x] Real-account pet-config and user-tag API/Flutter repository smokes
- [x] Real Flutter login UI and Web-created weight observed after Flutter reload
- [x] Consolidate script catalog, legacy policy routers and archive ownership
- [x] Archive 16 legacy plan/project/research/settings documents with traceable indexes,
  preserve original requirement IDs, and remove obsolete empty plan roots
- [x] Complete bidirectional weight form create/edit, picker upload, Web delete/cancel and
  final cross-client readback journey
- [x] Run final changed-source suites and inspect representative populated
  375px/390px light/dark screenshots
- [x] Fix member password action targeting and verify reset/relogin isolation, Flutter insight
  decimal rounding and cramped 375px Web settings pet-name layout
- [ ] Complete remaining field-level editing, relogin, permissions, report
  gesture/export, non-weight CRUD and content below internal scroll containers
- [x] Implement shared Flutter album/attachment video playback with lifecycle tests
- [x] Pass real-account browser video upload/play/seek/mute and album touch-page
  lifecycle acceptance; keep native playback a separate gate
- [x] Finish the changed-source browser rerun after the preview theme correction;
  inspect the final video, insight, settings and recovered-home screenshots
- [ ] Accept native runtime behavior once toolchains/devices are available
- [x] Implement session-version/PAT revocation, disabled-owner enforcement and
  client reauthentication with focused and full affected-surface tests
- [x] Pass fresh real-account old-session rejection and same-context Web/Flutter
  reauthentication journey; inspect expired-account, recovered home and password UI
- [x] Accept local MCP SDK/SSE real-account ownership and revoked-session denial;
  canonical regression now requires actual SDK transport, not context tests alone
- [x] Finish the album changed-source real-account/browser rerun and inspect
  tags, clipping, duplicate attachments, favorite persistence and deletion.
- [x] Accept photo realtime without page reload, saved auto-sync startup on home
  and remote deletion of an open preview through the canonical browser journey
- [x] Add transactional REST change logs for weight/expense/event CRUD,
  monotonic timestamps, attachment changes, post-commit broadcasts and rollback tests
- [x] Accept effective account configuration/avatar cache isolation through
  actual A -> B -> A switching, no reload, rendered-pixel checks and automated tests
- [x] Project record `/sync/push` into business tables with full payload,
  ownership, attachment, LWW, tombstone and transaction regression coverage
- [x] Pass the canonical two-Drift real-account record roundtrip and changed-source
  browser push/REST, form, album and account-switch journey; inspect fresh screenshots
- [x] Add native repository pending-refresh, concurrent-read, delayed-write,
  session-rollback and pull-commit tests; focused repository/error suite: 187 passed
- [x] Finish final Flutter suite/analyze and upgraded real-account syncing-wrapper
  reconnect journey; canonical rerun passed and owned listeners are released
- [ ] Accept native offline/reconnect UI and account-owned local/pending data;
  verify refresh cannot overwrite pending edits and errors are not treated as offline
- [ ] Audit historical log-only record repair and native subsecond timestamp migration
- [x] Stop realtime retries on known HTTP account expiry/denial and align the
  expired-account connection label; fresh real-account startup opens zero sockets,
  displays `需登录` and recovers through form reauthentication
- [ ] Accept public-ingress security before release or Tunnel exposure; local
  MCP transport is not public HTTPS, proxy or private-media authorization evidence

## Implemented Foundation

Phase 20/21 delivered auth, pet/record/photo APIs, sync/device/member management,
storage statistics, configuration and private tags, account import/export,
media pipeline, lessons, AI streaming and reports. See
[Phase 20 history](archive/2026-11-03-planning-baseline/PHASE20_FLUTTER_STATUS.md)
and [ROADMAP.md](ROADMAP.md).

External snapshot WebDAV/S3/Supabase, encryption/retry/retention/restore and
admin isolation are implemented and tested against fake HTTP. They are not live
external-provider or production-deployment acceptance.

## Native / Release Boundaries

Rechecked 2026-11-04: Android SDK/JDK exist but no emulator/AVD/device is
available and some licenses are unaccepted. Full Xcode, simctl and CocoaPods
are missing. No iOS/Android native execution occurred this round. Historical
Android APK build evidence is not revalidated here.

Native Drift, background audio/AlarmManager, interruption/audio focus, Doze,
process restart, biometrics and long-duration playback remain separate checks.
Signing, stores, live external providers and production deployment are pending.

Release research now compares the checked-in BeeCount/BeeCount-Cloud snapshots
with current Hay!Pet sources. [Deployment](../docs/deployment.md) owns the phased
plan: signed full packages, existing NAS Tunnel staging, installed-version data
preservation, then optional Dart-only patch evaluation. Config/media account sync
is independent. Android example ID/debug signing, missing release CI, development
Compose settings and private-media ingress review remain release prerequisites.
No release tag, upload, NAS deployment or Tunnel/DNS modification was performed.

## Sources of Truth

- Rules: `docs/development-standards.md`
- Structure/scripts/archive: `docs/repository-governance.md`, `scripts/README.md`
- Flutter: `docs/flutter/DATA_CONTRACT.md`, `DEVELOPMENT_GUIDE.md`
- Acceptance: `skills/haypet-check/SKILL.md`
- Current order: `.planning/ROADMAP.md`
- Historical material: `.planning/archive/`

Working tree changes are preserved. This regression/governance pass has not
been committed.
