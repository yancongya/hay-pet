# Hay!Pet 2.0 Current Roadmap

Updated: 2026-07-13

This file tracks only current and future work. Completed historical phases are
kept in `.planning/archive/2026-07-13-pre-governance/` and detailed Flutter
history remains in `.planning/PHASE20_FLUTTER_STATUS.md`.

## Phase 20: Cross-client Feature Foundation

Status: complete.

- [x] Web, Flutter, and FastAPI real-account contracts
- [x] Account sync, devices, members, logs, and storage statistics
- [x] Full-account JSON/ZIP transfer and pet-config history/overrides
- [x] Config taxonomy and account-private tags
- [x] Online lessons and account-synchronized audio media
- [x] Annual and insight reports with print animation and QR links
- [x] AI SSE streaming, tool details, and real-account context
- [x] Click-level cross-client real-account journey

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

Status: non-device implementation complete; field and release acceptance pending.

- [x] Android AlarmManager, persisted lesson schedule, background audio, and countdown
- [x] Generate iOS Runner and document notification/background scheduling constraints
- [x] Biometric app lock with configurable resume timeout
- [x] Validate Android permissions, plugins, Gradle, and debug APK packaging
- [ ] Configure release signing and App Store/Play Store packaging
- [ ] Install full Xcode/CocoaPods and validate the iOS simulator build
- [ ] Physical-device interruption, audio-focus, and long-duration testing
- [ ] Run native Drift synchronization acceptance on a physical device
- [ ] Verify WebDAV, S3, and Supabase against production-like credentials
- [ ] Move snapshot execution to cancellable background jobs

## Completion Rule

A phase is complete only when focused tests, full affected-surface checks,
`git diff --check`, real-account verification where applicable, GSD updates,
and a scoped commit have all passed.
