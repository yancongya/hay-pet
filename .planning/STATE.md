# Hay!Pet 2.0 Current State

Updated: 2026-07-13

## Current Focus

Phase 21: media, backup, synchronization edge cases, and data governance.

Media upload normalization, thumbnails, resumable transfer, ZIP binary restore,
historical tag migration, import hardening, and health-config guidance are
implemented and contract-tested. Their remaining acceptance gate is a shared
real-account Web/Flutter media restore check plus storage-stat deltas.

Synchronization edge contracts now cover restart-persistent pending changes,
reconnect debounce, LWW reject/skip behavior, tombstones, account isolation,
and revoked-device push/heartbeat rejection. Expanded UI assertions and a
physical-device Drift run remain outstanding.

External snapshots now support encrypted full-instance archives, WebDAV, S3,
Supabase Storage, retry/backoff, schedules, retention, history, and restore.
Because the archive contains every account, all snapshot routes and the Web UI
are administrator-only. Provider contracts use fake HTTP; live credentials and
cancellable background execution remain acceptance gaps.

The Phase 20 Web/Flutter/FastAPI feature foundation is complete. Development
and acceptance use real backend accounts by default. Demo/mock data remains a
visual fallback and is not a completion signal.

## Verified Baseline

- FastAPI authentication, pet/weight/expense/event/photo APIs, account sync,
  devices, members, storage statistics, logs, config history, and account data
  import/export are implemented.
- Vue and Flutter read the same authenticated backend contracts and pet config.
- Flutter has Drift-backed repositories, pending sync changes, push/pull,
  WebSocket refresh, conflict details, settings, online lessons, reports, and
  AI chat.
- Web and Flutter AI clients consume SSE `meta/delta/done` events and expose
  tool arguments, result, status, and duration.
- Annual, weight, expense, and event reports use real account records, effective
  pet-config baselines, real Hay!Pet links, and generated QR codes.
- Real-account browser automation verifies dual Flutter Web clients, Vue,
  FastAPI, WebSocket, cross-client refresh, media, lessons, storage, AI, and
  report routes.

## Last Quality Gate

- Server: 38 tests passed.
- Web: strict TypeScript, 19 tests, and production build passed.
- Flutter: full analyze passed; 49 tests passed and 2 environment-dependent
  smoke tests skipped when credentials were not supplied.
- Real-account journey: `vueUiVerified=true`, `reportUiVerified=true`,
  `aiStreamMode=real_local`.

## Active Goal

1. Normalize media storage and implement image compression, video thumbnails,
   large-file policy, and complete ZIP media restore.
2. Complete WebDAV, S3, and Supabase snapshot backup with encryption, retries,
   scheduling, history, and restore verification.
3. Cover offline edits, reconnect, conflicts, device revocation, and additional
   Web/Flutter UI synchronization assertions.
4. Migrate historical Chinese source tags to stable IDs, clarify health-config
   fields, and stress-test malformed/large JSON and ZIP imports.

## Explicitly Deferred

- Android AlarmManager/background audio and iOS background scheduling require
  physical-device work and are outside the active goal.
- Biometric lock, store signing, App Store/Play Store release, and production
  deployment remain release-phase work.
- Native media behavior such as interruption, audio focus, and long-running
  playback must be accepted on real Android/iOS devices.

## Sources of Truth

- Development rules: `docs/development-standards.md`
- Flutter data modes: `docs/flutter/DATA_CONTRACT.md`
- Flutter implementation: `docs/flutter/DEVELOPMENT_GUIDE.md`
- Detailed Phase 20 history: `.planning/PHASE20_FLUTTER_STATUS.md`
- Current execution order: `.planning/ROADMAP.md`
- Archived legacy state: `.planning/archive/2026-07-13-pre-governance/`
