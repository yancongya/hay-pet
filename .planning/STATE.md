# Hay!Pet 2.0 Current State

Updated: 2026-07-16

## Current Focus

Phase 21 is complete. Phase 22 non-device Android implementation is complete;
the remaining work requires physical devices, full Xcode/CocoaPods, release
credentials, or external service credentials.

Media upload normalization, thumbnails, resumable transfer, ZIP binary restore,
historical tag migration, import hardening, and health-config guidance are
implemented and contract-tested. Account ZIP restore preserves media binaries
and thumbnails, and authenticated cross-client checks resolve account media.

Synchronization edge contracts now cover restart-persistent pending changes,
reconnect debounce, LWW reject/skip behavior, tombstones, account isolation,
and revoked-device push/heartbeat rejection. The authenticated Vue and dual
Flutter Web journey passed; native Drift remains a Phase 22 field check.

External snapshots now support encrypted full-instance archives, WebDAV, S3,
Supabase Storage, retry/backoff, schedules, retention, history, and restore.
Because the archive contains every account, all snapshot routes and the Web UI
are administrator-only. Provider contracts use fake HTTP; live credentials and
cancellable background execution are explicit Phase 22 operations work.

The Phase 20 Web/Flutter/FastAPI feature foundation is complete. Development
and acceptance use real backend accounts by default. Demo/mock data remains a
visual fallback and is not a completion signal.

The full-app Flutter audit is complete at automated, browser, and authenticated
cross-client levels. Pet avatar/profile/taxonomy/tag field mapping, record date
and check-in time controls, check-in task persistence, settings cloud-service
and sync navigation, account permission errors, visitor-to-demo transition,
dark-theme Web controls, and localized user-facing errors were corrected. The
authenticated journey now asserts the separate Cloud Service and Sync pages so
future information-architecture regressions fail the quality gate.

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

- Server: 63 tests passed.
- Web: strict TypeScript, 19 tests, and production build passed.
- Flutter: full analyze passed; 77 tests passed and 2 credential-dependent
  tests skipped in the generic suite, then passed in isolated real-account
  smoke scripts.
- Real-account journey: `ok=true`, `websocketEvents=1`,
  `payloadTypes=[settings, photo]`, `onlineLessonEvents=2`, `mediaBytes=23`,
  `accountBytes=3919`,
  `vueUiVerified=true`, `reportUiVerified=true`, `aiStreamMode=real_local`.
- External backup: WebDAV, S3 SigV4, Supabase fake-HTTP transfer, AES restore,
  retry, retention, and administrator isolation contracts passed.
- `git diff --check`: passed.

## Completed Goal

1. Normalize media storage and implement image compression, video thumbnails,
   large-file policy, and complete ZIP media restore.
2. Complete WebDAV, S3, and Supabase snapshot backup with encryption, retries,
   scheduling, history, and restore verification.
3. Cover offline edits, reconnect, conflicts, device revocation, and additional
   Web/Flutter UI synchronization assertions.
4. Migrate historical Chinese source tags to stable IDs, clarify health-config
   fields, and stress-test malformed/large JSON and ZIP imports.

## Explicitly Deferred

- Android AlarmManager/background audio, countdown, and biometric app lock are
  implemented and pass Dart tests plus an Android debug APK build. Their system
  behavior still requires physical-device acceptance.
- The iOS Runner and permission declarations are present, but this machine has
  only Xcode Command Line Tools and no CocoaPods, so simulator validation is
  deferred until the full toolchain is installed.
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
