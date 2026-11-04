# Hay!Pet 2.0 Current Roadmap

Updated: 2026-11-03

This file tracks only current and future work. Completed historical phases are
kept in `.planning/archive/2026-07-13-pre-governance/`.
Detailed Phase 20 history is archived in
`.planning/archive/2026-11-03-planning-baseline/PHASE20_FLUTTER_STATUS.md`.
Superseded phase plans are archived under
`.planning/archive/2026-11-02-legacy-plans/`.

## Phase 20: Cross-client Feature Foundation

Status: foundation delivered; new UI/acceptance gaps are tracked in Phase 22.1.

- [x] Web, Flutter, and FastAPI real-account contracts
- [x] Account sync, devices, members, logs, and storage statistics
- [x] Full-account JSON/ZIP transfer and pet-config history/overrides
- [x] Config taxonomy and account-private tags
- [x] Online lessons and account-synchronized audio media
- [x] Annual and insight reports with print animation and QR links
- [x] AI SSE streaming, tool details, and real-account context
- [x] Baseline cross-client real-account journey (not exhaustive UI CRUD)

## Phase 21.1: GSD Consolidation

Status: complete.

- [x] Archive the legacy mixed-state `STATE.md` and `ROADMAP.md`
- [x] Create concise current-state and roadmap sources
- [x] Audit remaining feature docs for stale completion claims
- [x] Commit the consolidated GSD baseline

## Phase 21.2: Media Pipeline

Status: complete.

- [x] Define canonical account/pet media storage keys and manifest schema
- [x] Compress oversized images before durable storage
- [x] Generate and persist image thumbnails and optional ffmpeg video thumbnails
- [x] Enforce image/video/audio size and MIME policies
- [x] Support resumable large-file uploads in Web and Flutter
- [x] Export actual media binaries and thumbnails in account ZIP packages
- [x] Restore binaries, metadata, references, and collision-safe storage keys
- [x] Verify Web and Flutter resolve account media with shared real-account contracts

## Phase 21.3: External Snapshot Backup

Status: complete at contract level; field acceptance is deferred.

- [x] Implement tested WebDAV target configuration and snapshot transfer
- [x] Implement tested S3-compatible target configuration and snapshot transfer
- [x] Implement tested Supabase Storage configuration and snapshot transfer
- [x] Encrypt credentials and snapshots with authenticated, versioned metadata
- [x] Add retry/backoff, staged progress, and actionable errors
- [x] Add schedules, run history, retention, and manual restore
- [x] Restrict full-instance snapshots and restore to administrators
- [x] Keep external snapshots separate from Hay!Pet realtime account sync

## Phase 21.4: Synchronization Edge Cases

Status: complete at automated Web/Flutter level; native acceptance is deferred.

- [x] Verify offline pending mutations survive service restart
- [x] Verify reconnect bursts are debounced before pull
- [x] Verify LWW conflicts and rejected/skipped queue behavior
- [x] Reject heartbeat and push from a revoked current device
- [x] Run authenticated Vue and dual Flutter Web account synchronization journey
- [x] Add reconnect, duplicate-event, delete-tombstone, and account-isolation tests

## Phase 21.5: Data Governance

Status: complete.

- [x] Provide idempotent migration from historical Chinese source tags to IDs
- [x] Preserve aliases and prevent deleted tags from being resurrected
- [x] Document health-config units, ranges, and client impact in the admin UI
- [x] Reject malformed, traversal, oversized, and decompression-bomb ZIP input
- [x] Add large multi-pet JSON/ZIP import performance and rollback tests
- [x] Verify account storage statistics after multi-pet media import

## Phase 22: Native Release

Status: native foundations implemented; release prerequisites and field acceptance pending.

- [x] Android AlarmManager, persisted lesson schedule, background audio, and countdown
- [x] Generate iOS Runner and document notification/background scheduling constraints
- [x] Biometric app lock with configurable resume timeout
- [x] Validate Android permissions, plugins, Gradle, and debug APK packaging
- [ ] Configure release signing and App Store/Play Store packaging
- [ ] Normalize package identifiers and version/build numbers; replace debug
  release signing and establish BeeCount-aligned tagged CI artifacts and update checks
- [ ] Validate an isolated NAS staging deployment through the existing managed
  Cloudflare Tunnel, with persistent data, managed secrets, health checks and rollback
- [ ] Verify same-account Web/Flutter sync and preserved local/server data when
  upgrading an installed release; keep config/media sync separate from app updates
- [ ] Gate public staging on private-media access, real readiness failures,
  authenticated streams, upload limits and environment-specific secret/CORS policy
- [ ] Evaluate optional Flutter Dart patches only after signed full-package
  releases and rollback work; native/plugin changes remain a full-release gate
- [x] Revoke existing sessions on password reset and apply disabled-account
  checks to WebSocket/PAT paths, with automated regression coverage
- [x] Accept enabled local MCP SDK/SSE ownership and session-revocation checks
  through the required isolated real-account transport smoke
- [ ] Accept public-ingress authorization, private media and authenticated
  streams through the real deployment; local transport does not prove this
- [ ] Install full Xcode/CocoaPods and validate the iOS simulator build
- [ ] Physical-device interruption, audio-focus, and long-duration testing
- [ ] Run native Drift synchronization acceptance on a physical device
- [ ] Verify WebDAV, S3, and Supabase against production-like credentials
- [ ] Move snapshot execution to cancellable background jobs

Release sequence: close 22.1 regression/security gaps; establish stable app IDs,
signing and reproducible candidate artifacts; accept isolated NAS staging through
the existing Tunnel; verify installed-version upgrade/data preservation; approve
public releases. Optional Dart patching comes last, not instead of store releases.
The BeeCount source comparison, channel rules, Tunnel ownership and migration
acceptance live in [deployment.md](../docs/deployment.md), not a parallel plan.

## Phase 22.1: Full Regression and Repository Governance

Status: in progress.

- [x] Audit repository instructions, planning sources, scripts, and run artifacts
- [x] Archive legacy project/requirement/research bodies and phase plans;
  keep current ownership indexes and original requirement traceability
- [x] Harden Vue dynamic icon resolution against unknown backend/config values
- [x] Add a canonical Flutter test wrapper that fails on native asset false success
- [x] Document real-account, visual, browser, and physical-device evidence levels
- [x] Pass baseline authenticated journey after the runtime icon fix
- [x] Pass real-account config/tag smoke without native asset hook blockage
- [x] Fix settings/login semantics, keypad calculation and local timestamp editing
- [x] Unify Web age/companionship calculation across home/profile/settings
- [x] Fix Web real-account update/delete, media-origin resolution and
  weight/expense attachment-array response schemas with regression tests
- [x] Record Android/iOS toolchain and device gaps without claiming native pass
- [x] Finish record attachment byte upload and cross-client URL persistence
- [x] Pass actual bidirectional weight form create/edit, attachment picker and Web delete/cancel journey
- [x] Inspect representative populated 375px/390px light/dark screenshots and final changed-source suites
- [x] Correct member password target; verify operator/target isolation and reset-password relogin in Web/Flutter
- [x] Fix Flutter insight decimal rounding and 375px Web pet-name layout with actual semantic/layout checks
- [x] Verify old JWT rejection, live protocol socket closure and existing-context
  Web/Flutter reauthentication after administrator password reset
- [ ] Complete remaining field/edit/relogin/permission/non-weight CRUD, internal scrolling and report gesture/export matrix
- [x] Implement shared Flutter album/attachment video playback and lifecycle tests
- [x] Isolate pytest application startup and fix generated plugin registration
  and server media Range handling with regression tests
- [x] Pass browser video picker/play/seek/mute and touch-page disposal journey
- [x] Correct the dark media preview's inherited light controls with widget tests
- [x] Finish changed-source browser/visual rerun after preview-theme correction
- [x] Implement album private-tag labels, audio exclusion, canonical attachment
  indexing, persisted mutations and Flutter reactive preview/delete confirmation
- [x] Accept album persistence and attachment reconciliation through the actual
  two-client UI and inspect narrow filter labels; track realtime and native gaps
- [x] Accept application-owned photo realtime across already-open Web/Flutter
  views, restored auto-sync on home, stable previews and remote deletion
- [x] Add direct record REST transactional change logs and defer `/sync/push`
  broadcasts until commit; verify cursors, deletion, idempotency and rollback
- [x] Project record `/sync/push` into business tables and attachment indexes;
  validate ownership, full/partial payloads, canonical snapshots and atomic rollback
- [x] Preserve event metadata/check-in fields through native draft, Drift, queue
  serialization and pull; prevent Web/Flutter ordinary edits resetting hidden state
- [x] Pass isolated real-account weight/expense/event outbox-to-REST-to-Drift
  roundtrip, actual JPEG upload and the changed-source canonical browser journey;
  keep native UI and syncing repository wrapper acceptance separate
- [x] Implement and regression-test pending-safe native record refresh, precise
  in-memory remote versions, session rollback and snapshot-only push acknowledgement
- [x] Complete final Flutter verification and upgraded real-account wrapper
  reconnect journey; 2026-11-04 canonical run and full Flutter suite passed
- [ ] Accept native offline/reconnect UI with account-partitioned local/pending
  data, pending-edit-safe refresh and correct authorization/validation failures
- [ ] Audit repair of historical log-only records and second-precision Drift
  timestamps before claiming installed-version/offline data retention
- [x] Isolate effective account configuration/avatar overrides across sessions
  and verify delayed responses plus an actual two-account UI switch
- [x] Stop realtime retries on known HTTP account expiry/denial; align the
  expired-account connection label and verify recovery without data loss
- [ ] Create a scoped governance/regression commit when requested and verified

Current evidence and exact boundaries:
`docs/verification/2026-11-03-regression.md`.

## Completion Rule

A phase is complete only when focused tests, full affected-surface checks,
`git diff --check`, real-account verification where applicable, GSD updates,
and a scoped commit have all passed.
