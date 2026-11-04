# Historical Record Audit

Owner: backend record/sync maintenance. Platform: Python with the existing
server dependencies on macOS/Linux/Windows. Data mode: an explicitly authorized,
standalone SQLite backup, scoped by backend user IDs. This is an offline
classification tool, not a recovery command, public API, or sync participant.

Implementation: [reader](../server/src/services/record_history_audit.py),
[CLI](../scripts/audit-record-history.py). Acceptance evidence is in
[the dated report](verification/2026-11-05-record-history-audit.md).

## Why Recovery Is Not Automatic

Before `e366f7e`, record push could append a log without a business row. Legacy
REST deletion could also remove a row without a tombstone. Consequently, a
missing row and a full surviving snapshot do not establish restoration intent.
Current REST logs also have NULL request fingerprints; NULL is not an age marker.

Never automatically replay these logs, insert records, backfill fingerprints,
deduplicate by similar content, or raise a timestamp to override LWW. Even a
media-free `needs_confirmation` item requires independent provenance or explicit
per-ID user confirmation before a separately designed recovery operation.

## Input And Read-Only Boundaries

- Obtain a consistent backup using SQLite's backup API under the operator's
  existing authorized maintenance workflow. Do not copy just a live WAL main
  file. The auditor does not create backups or attach to an application server.
- Supply a closed regular SQLite file in rollback-journal format, with no
  `-wal`, `-shm`, or `-journal` siblings. Normalize only your owned backup to
  `journal_mode=DELETE` before auditing if needed, not the source database.
- The reader does not import application startup, ORM models, environment
  settings, bootstrap, migrations or recovery/projection services. It reuses
  the pure record input schemas only.
- SQLite uses `mode=ro&immutable=1`, query-only mode, trusted-schema off, a
  read-only authorizer and a query deadline. Source stat/hash checks reject a
  changed file before a report is returned. Keep the supplied copy unchanged
  throughout the run and pagination.
- `--user-id` is mandatory and repeatable, capped at 100 IDs. This is an output
  scope, not authentication or an authorization boundary for sharing a database.
- Old schemas without `request_fingerprint` are read without migration. Missing
  essential record/log/ownership columns fail closed. A missing media-index
  schema prevents a missing record from becoming a confirmation candidate.

## Classification

Groups are `(user_id, entity_type, entity_id)` for weight, expense and event
logs. Other entity kinds and business rows with no log are outside coverage.
Latest means greatest UTC instant with microsecond precision, not greatest
arrival/change ID. Naive legacy timestamps are interpreted as UTC; values are
never clamped to now. An ambiguous greatest timestamp is quarantined.

| Status | Meaning and limits |
| --- | --- |
| `existing` | A unique business row is present and its pet belongs to the scoped user. Presence only: it does not certify payload equality or override a tombstone. |
| `deleted` | No business row and the unique latest valid version is a delete. No restoration is proposed. |
| `needs_confirmation` | Missing business row, complete compatible media-free snapshot and matching owner, without a receipt or deletion in history. Legacy unlogged-delete intent remains unknown. |
| `quarantined` | Incomplete/invalid/ambiguous history, ownership conflict, receipt without row, delete-then-write, unresolved media or resource limits. No restoration is proposed. |

Missing-row candidates require explicit identity, creation/update timestamps
and every field of the current input schema, including nullable values. Earlier
payloads must be JSON objects without conflicting identities. No malformed
newer payload is silently replaced by an older valid one. Referenced images or
globally linked Photo rows require media review; file contents are not opened.

Reports contain IDs, fixed reason codes, selected log/version, counts, coverage
and SHA-256 digests, never payloads, notes, credentials or media URLs. Receipt
presence is hashed, not its raw content; the full source digest binds all bytes.
`automatic_recovery_allowed` is always false. IDs and report files still deserve
the same access controls as other account metadata.

## Bounds And Pagination

Defaults: 200 entities/page, 500 history rows/entity, 256 KiB/payload, 20,000
history rows/page, 16 MiB payload/page, 1 GiB source file and 15 seconds/run.
Each can be reduced, or increased only to the enforced ceilings in `AuditLimits`.
One metadata sentinel detects truncation. Metadata sizes are checked before
fetching payload contents; no partial history is used to select a candidate.
For incomplete history, `history_count` is the bounded number observed, possibly
including that sentinel, not the entity's total historical row count.

- `page_complete=false`: one or more groups hit a resource bound. Those groups
  remain quarantined; rerun that page with a reviewed larger budget. Do not
  skip them just because a `next_cursor` is present.
- `has_more=true`: continue with `next_cursor` and the same copy/account scope.
  Cursors bind the source digest and sorted account IDs, not permissions.
- `entire_scope=true`: this run started at the beginning and examined the whole
  selected log scope within limits. It does not mean the data is correct or
  that any record should be restored.
- Every continued page has `entire_scope=false`, including the last. Retain all
  page reports and verify `page_complete` on each; a single final-page result is
  not proof of a complete multi-page audit.

Canonical invocation from the repository root (paths/ID are examples only):

```bash
server/.venv/bin/python scripts/audit-record-history.py \
  --database-copy /path/to/authorized-standalone-copy.sqlite \
  --user-id BACKEND_USER_ID \
  --output /path/to/new-report.json
```

Omit `--output` for stdout JSON. Output files are exclusive-create; existing
files and database/sidecar destinations are refused. Exit codes: `0` for complete
scope, `2` for partial coverage/pagination, `1` for a fixed audit error. Argument
parser usage errors also exit `2` but have no report JSON. An exit `0` is not
a recovery approval or a claim that quarantined items were resolved.
On Windows, invoke the same script using the configured server Python
environment, typically `server\.venv\Scripts\python.exe`.

## Verification Boundary

[Fixture tests](../server/tests/test_record_history_audit.py) exercise corrupt
historical schemas, limits, versions and immutability. The
[account suite](../server/tests/test_record_history_audit_accounts.py) registers
and authenticates disposable API users, persists records, then audits SQLite
backups. Historical corruption is simulated only in those backups. The
[CLI suite](../scripts/tests/test_record_history_audit_cli.py) checks standalone
execution, output refusal and absence of bootstrap/database side effects.

These prove the offline tool and isolated API-account path. They do not inspect
personal historical records or prove Web/Flutter UI, native devices, media bytes,
production deployment or actual recovery. Those remain separate acceptance.
