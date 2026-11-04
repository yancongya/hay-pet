# Native Timestamp Migration Acceptance

Date: 2026-11-05. Owner: P1 native persistence, coordinated in the existing
full-regression Goal. Baseline: `e8839bf`. This batch does not deploy, push,
restart user previews, inspect personal databases or recover historical rows.

## Scope And Contract

Implementation: [AppDatabase](../../flutter/lib/database/app_database.dart),
generated Drift accessors and
[data contract](../flutter/DATA_CONTRACT.md#native-timestamp-precision-schema-v10).
The pinned Drift 2.34.0 default encoding stores integer seconds. v10 uses its
standard type-converter API for integer microseconds, preserving local-time
decode and numeric ordering. No dependency or wire-format changes.

| Consumer | Fields / source | Acceptance |
| --- | --- | --- |
| Native pets | `created_at`, `updated_at`, DriftPetRepository | Typed insert/read/reopen, legacy field preservation |
| Native weight / expense / event | `created_at`, `updated_at`, repositories + sync builder | Microseconds through local database, wire payload and target database |
| Native tags | `created_at`, `updated_at`, nullable `deleted_at` | Precision and both null/non-null tombstones |
| Native photos | `created_at`, DriftPhotoRepository | Local month boundary preserved; SQL order separates one microsecond |
| Outbox / business date strings | Snapshot JSON, `date`, `taken_at`, birthday/check-in strings | Migration does not reinterpret them |
| Web / backend | Existing ISO timestamps and sync envelopes | No product changes; canonical regression remains separate from migration automation |

## Migration Evidence

Tests: [migration suite](../../flutter/test/database_timestamp_migration_test.dart),
[frozen fixtures](../../flutter/test/support/legacy_database_fixture.dart),
[outbox migration](../../flutter/test/drift_sync_change_store_test.dart),
[record roundtrip](../../flutter/test/native_record_sync_test.dart).

- Independently defined v2-v9 SQL fixtures use historical integer seconds,
  not a current database relabeled with an older `user_version`.
- DDL, timestamp conversion and version update commit atomically. Failures
  after the first table conversion, after version assignment, before commit
  and after commit are followed by actual file close/reopen and retry.
- Eight writer-isolate termination cases cover v2/v9 at the same four
  boundaries without exception cleanup or `database.close()` in the writer.
- Delayed migration callbacks recheck the file version inside the immediate
  transaction, preventing a second connection from converting it again.
- Malformed/fractional/out-of-range legacy timestamps leave the previous
  version and rows intact. Known old-table add-column duplication is fixed.
- Local/UTC instants, negative epoch, null tag tombstones and business payloads
  survive upgrade and reopen. Already lost fractional seconds are not guessed.
- Eight additional red tests reproduced pet removal by a stale empty/404 read
  after a child's version changed by just one microsecond. Child snapshots now
  use the existing Drift ISO timestamp serializer; both list/get paths and all
  four child types retain the parent. Migration plus parent-guard suites: 149 passed.

Final execution:

| Check | Result |
| --- | --- |
| Red test before implementation | Failed as expected: subsecond loss and missing v10/migration protection |
| Focused migration / outbox / record / tag suites | 126 passed before final additional boundary cases |
| Final migration suite | 41 passed |
| `flutter analyze` | No issues |
| Flutter full suite | Final 1843 passed / 3 gated skips |
| Canonical sync regression | Backend 157, Flutter sync/AI 391, account/pending/migration 525 passed |
| Canonical real-account / browser journey | New build r2 exit 0; all three gated account tests executed |
| Browser state scan | 96 Web and 30 Flutter Web states, zero automated errors |
| `git diff --check` | Passed |

Logs: `/tmp/haypet-timestamp-red-20261105.log`,
`/tmp/haypet-timestamp-focused-r2-20261105.log`,
`/tmp/haypet-timestamp-focused-r4-20261105.log`,
`/tmp/haypet-timestamp-focused-final-20261105.log`,
`/tmp/haypet-timestamp-analyze-final-20261105.log`,
`/tmp/haypet-timestamp-full-final-20261105.log`,
`/tmp/haypet-timestamp-canonical-r2-20261105.log`.

Canonical invocation uses `scripts/smoke-sync-e2e.sh` with both
`HAYPET_RUN_WEB_SMOKE=1` and `HAYPET_RUN_AUTH_JOURNEY=1`, isolated API 18580,
Vue 18577, Flutter Web 19590/19591, config 18582, tags 18583 and MCP 18585.
All seven test ports were released after exit. User previews 5177/5190 were
not restarted. No backend/Web product source changed in this batch; this is
the canonical contract regression, not a new full backend/Web unit-suite run.

Evidence directory: `output/playwright/timestamps-20261105-r2/`.

- `native-record-sync.json`: backend `http://127.0.0.1:18580`, disposable real
  user `6a2f77dc-3e3a-45d6-b65d-d2d9f781a836`. Production native queue/engine/
  repository paths and a second file database verify exact microsecond values;
  all 15 committed-response-loss recovery cases passed again.
- `journey-summary.json` / `form-journey.json`: separate disposable real user
  `b03011b6-5e8d-497c-85dc-0eef9d6de451`, matched on Web and Flutter Web.
  UI login, bidirectional create/edit/attachments, refresh and API readback,
  media/avatar and account journeys passed. Credentials are not retained.
- `results.json` / `flutter-results.json`: state-scan counts above. Manually
  viewed `web-created-flutter-observed.png` and
  `profile-flutter-uploaded-avatar.png` for the visible card, numeric-unit and
  uploaded-avatar result. This is not a new full visual/scroll/animation review.

The first failure-injection attempt did not intercept Drift's separate
`beforeOpen` executor. Those twelve tests failed, not passed. The harness now
wraps that executor and requires the fault checkpoint to have been reached.
This change is test instrumentation, not a production recovery bypass.

The initial canonical run was explicitly stopped (exit 143) before changing
the parent snapshot guard. It is not acceptance evidence. The final run must
use the updated source and execute the three environment-gated account tests.
An independent read-only review found no further high-confidence issue in the
final migration/accessors/fixtures and parent guard. The reviewer was closed;
it did not run competing SDK jobs or modify the worktree.

## Historical Log-Only Audit

Independent read-only code/Git audit completed on baseline `e8839bf`; no actual
account database was inspected and no affected-row count is claimed.

- Before `e366f7e`, record push could append `SyncChange` without projecting
  weight/expense/event business rows. The contemporaneous REST delete paths
  could delete rows without a tombstone. An absent row plus a surviving create/
  update log therefore does not prove that the user wants it restored.
- NULL request fingerprints are not proof of old origin: current REST logs
  also use NULL. Do not backfill receipts, infer duplicate identity from content,
  or increase a timestamp to bypass normal LWW/receipt checks.
- Next implementation is a bounded read-only audit on explicitly scoped
  database copies, without importing app startup/schema/bootstrap code. Group
  complete history by account/type/ID and globally check business-ID ownership.
- Existing rows and latest deletes are not restored. Earlier tombstones,
  ambiguous equal versions, invalid/partial latest payloads, foreign/missing
  pets, missing media and fingerprint/projection anomalies are quarantined.
- Even a technically complete historical snapshot needs independent provenance
  or explicit per-ID recovery confirmation because legacy REST deletion intent
  may be unknowable. A later repair must revalidate a reviewed plan under a
  transaction and preserve original IDs, versions, logs and receipts.

This audit informs the next batch; it is not an implemented repair tool or
permission to scan/mutate a developer or production database.

## Evidence Limits

Native SQLite unit/repository/isolate tests are not Android/iOS runtime,
physical-device power-loss, background lifecycle or native UI acceptance.
The Web client does not use this native Drift store; browser success cannot
substitute for the migration tests. No automatic downgrade is supported;
restore a pre-upgrade database backup before using an older seconds-decoding
binary. Other P1-P7 and device gaps remain in [PLAN](../PLAN.md).
