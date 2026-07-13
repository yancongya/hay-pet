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

Status: in progress.

- [x] Archive the legacy mixed-state `STATE.md` and `ROADMAP.md`
- [x] Create concise current-state and roadmap sources
- [x] Audit remaining feature docs for stale completion claims
- [x] Commit the consolidated GSD baseline

## Phase 21.2: Media Pipeline

Status: implementation complete; real-account integration pending.

- [x] Define canonical account/pet media storage keys and manifest schema
- [x] Compress oversized images before durable storage
- [x] Generate and persist image thumbnails and optional ffmpeg video thumbnails
- [x] Enforce image/video/audio size and MIME policies
- [x] Support resumable large-file uploads in Web and Flutter
- [x] Export actual media binaries and thumbnails in account ZIP packages
- [x] Restore binaries, metadata, references, and collision-safe storage keys
- [ ] Verify Web and Flutter resolve restored media from the same account

## Phase 21.3: External Snapshot Backup

Status: implementation and fake-remote contracts complete; live credentials pending.

- [x] Implement tested WebDAV target configuration and snapshot transfer
- [x] Implement tested S3-compatible target configuration and snapshot transfer
- [x] Implement tested Supabase Storage configuration and snapshot transfer
- [x] Encrypt credentials and snapshots with authenticated, versioned metadata
- [x] Add retry/backoff, staged progress, and actionable errors
- [x] Add schedules, run history, retention, and manual restore
- [x] Restrict full-instance snapshots and restore to administrators
- [x] Keep external snapshots separate from Hay!Pet realtime account sync
- [ ] Verify each provider against real external credentials
- [ ] Move synchronous snapshot execution to cancellable background jobs

## Phase 21.4: Synchronization Edge Cases

Status: contract coverage complete; native and expanded UI acceptance pending.

- [x] Verify offline pending mutations survive service restart
- [x] Verify reconnect bursts are debounced before pull
- [x] Verify LWW conflicts and rejected/skipped queue behavior
- [x] Reject heartbeat and push from a revoked current device
- [ ] Expand UI assertions for members, settings, records, media, and tags
- [x] Add reconnect, duplicate-event, delete-tombstone, and account-isolation tests
- [ ] Run native Drift synchronization acceptance on a physical device

## Phase 21.5: Data Governance

Status: implementation complete; storage-delta integration pending.

- [x] Provide idempotent migration from historical Chinese source tags to IDs
- [x] Preserve aliases and prevent deleted tags from being resurrected
- [x] Document health-config units, ranges, and client impact in the admin UI
- [x] Reject malformed, traversal, oversized, and decompression-bomb ZIP input
- [x] Add large multi-pet JSON/ZIP import performance and rollback tests
- [ ] Verify storage statistics before and after migration/import/cleanup

## Phase 22: Native Release

Status: deferred.

- [ ] Android AlarmManager and background audio
- [ ] iOS notification/background scheduling strategy
- [ ] Biometric lock
- [ ] Android/iOS signing, permissions, packaging, and store preparation
- [ ] Physical-device interruption, audio-focus, and long-duration testing

## Completion Rule

A phase is complete only when focused tests, full affected-surface checks,
`git diff --check`, real-account verification where applicable, GSD updates,
and a scoped commit have all passed.
