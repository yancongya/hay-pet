# Media Upload Retry Verification

Run: 2026-11-05 to 2026-11-06 (UTC+8). Baseline: `24db1cf`.
Status: **accepted within the transport scope below**.
This is a P1 transfer prerequisite, not acceptance of an offline binary queue,
all pages, or Android/iOS. The full regression Goal remains active.

## Scope

- Backend: `server/src/api/photos.py` and
  `server/src/services/media_upload_sessions.py` implement account/pet-scoped
  task keys, immutable input binding, bounded atomic chunks, input SHA-256,
  process-safe completion and durable prepared/completed receipts.
- Flutter: `flutter/lib/repositories/api_photo_repository.dart` uses the keyed
  protocol for files over 8 MiB and validates each session/result. Pending
  default keys are in-memory; a caller can supply a key when it owns durable
  task persistence. Successful new uploads get new task keys.
- Existing Web `frontend/src/api/media.ts` and small-file multipart remain
  compatible. No Web component or Flutter UI was changed or visually accepted.
- Contract: [retryable binary transfer](../flutter/features/photos.md#retryable-binary-transfer).
  BeeCount's attachment-file persistence and upload-before-parent-update order
  informed the remaining local-file plan; its finance models were not copied.

## Contract Matrix

| Field / action | Backend check | Flutter check | Evidence |
| --- | --- | --- | --- |
| `upload_key`, input identity | Account/pet scope and immutable binding | Pending or caller-owned task key; new key after success | Retry tests and real response loss |
| `sha256`, `size_bytes` | Input bounds and pre-processing hash | Session echo matches selected bytes | Actual 9 MiB WAV and processed JPEG |
| Chunk indices/bytes | Fixed layout, conflict rejection, atomic publication | Send only missing bounded indices | ASGI negatives and real lost-chunk response |
| Completed `result` | Durable publication/replay; missing/changed file is an explicit 409 | Same task gets exact result | Process-exit tests and real lost-complete response |
| `input_sha256`, `stored_sha256` | Input/output hashes are distinct | Validate hashes, type, size and pet path | Downloaded bytes and transformed image |
| `url`, `storage_key` | Deterministic published identity | Reject foreign pet, traversal and ephemeral grants | Adapter negatives; second-login readback |
| Ownership/authentication | Checked before create/query/chunk/complete | Captured account API client | Owner-positive GET, other account denial, deleted-pet denial |
| Photo metadata after upload | Existing Photo API/outbox | Existing repository, no fabricated local URL | Two file-backed Drift clients and second-login REST |

These are API/repository actions, not picker/form actions. Client recreation
with an explicitly supplied task key is not a native app restart with persisted
files. Default in-memory retries are separately covered by adapter tests.

## Tests

Evidence root: `output/playwright/20261105-media-upload-retry-r1/`.

- Flutter final focused regression: **599 passed** (`flutter-final.log`),
  including upload adapter, photo outbox/session/atomicity, record picker,
  album, lessons, media access and native restoration executor.
- Focused `flutter analyze` on the adapter and its three test files: clean.
- Backend agent focused tests: **62 passed**, including the new session
  cases, existing pipeline and private SVG regressions. Process tests actually
  exit while holding a lock/after publication and run concurrent completions.
- Backend full suite: **1316 passed, 1 skipped**, exit 0 in 726.56 seconds
  (`server-full.log`). Existing dependency deprecation warnings remain; this is
  not a warning-free dependency upgrade.
- Script/governance tests: **26 passed**. A pre-fix run exposed unclosed SQLite
  fixture connections; `contextlib.closing` now closes them after transaction
  completion, including failures. Final log: `script-final.log`.
- Canonical smoke includes the new backend, adapter and real-account tests.
  The whole canonical browser/build orchestration was not run for this batch.

Independent review caught missing positive owner-GET control in the permission
test; this was fixed before real acceptance. Integration review also replaced
permanent content-derived task keys: otherwise cleaning old media could block
intentionally uploading the same file again. Both behaviors have regressions.

## Real Account Evidence

The owned backend ran on `http://127.0.0.1:18096/api/v1`, without a developer
database or `.env`. Two conditional Flutter tests actually executed and passed,
not skipped (`real-account.log`, exit 0).

- `media-upload-retry.json`: user `dbf57e56-00dd-427c-9c53-b30c24e68e9a`, two
  independent logins. Three 9,437,184-byte WAV transfers deliberately lost
  create/chunk/complete responses after successful real HTTP responses. Each
  task resumed via a fresh repository with the caller's same key, uploaded each
  chunk once, replayed completion, and downloaded byte-identical content.
- JPEG input/output hashes were independently checked against private downloads;
  stored size was 17,405 bytes. New successful upload intents got different
  storage identities. Anonymous access, another account and deleted-pet session
  replay were denied, with positive owner lookup checked first.
- `native-photo-sync.json`: separate disposable scenario user
  `c33ef168-bc2f-4d9c-b3a9-6f39d4b85db7`; existing JPEG/WebM/WAV, metadata/outbox
  file reopen, second-Drift pull and exact creation retry after remote edit/delete
  remained valid. This does not prove binary offline storage or native UI.

## Build, Cleanup and Limits

No app build, dependency install, preview restart, push or deployment occurred.
`flutter/build/web/main.dart.js` was preserved unchanged with SHA-256
`62b29f9a0e906ddbc3b3aa0b9cc942d89451aa2563eb191d6b48ee721b6b97d6`;
it predates this adapter patch and is not evidence of the new behavior.
`real-account-cleanup.json` confirms the owned backend stopped, its temporary
database/media/raw log were removed and port 18096 was released.
After Flutter jobs ended, the approved `.dart_tool/flutter_build` and
`build/test_cache` directories were removed (50,028 KiB allocated before
cleanup, about 49 MiB), together with one superseded successful test log.
Final logs/JSON, maintained tests, dependencies and the reusable Web build were
preserved; its hash was verified again. See `cleanup.json`. The server full
suite uses pytest's no-retention temporary-directory policy.

Read-only native inventory still has no attached Android device, Android
emulator/system image/AVD, complete Xcode/simctl, or CocoaPods. Static native
configuration passes; no simulator download/launch or device test was performed.
Windows filesystem/process behavior is also unverified.

Remaining P1 work: account-scoped binary files/index, durable task keys, restart
recovery, automatic upload prerequisites in the existing outbox, exact local
reference remapping, pending-state UI, cleanup/storage accounting, native
recovery UI and device verification. No local URL fallback was introduced.
