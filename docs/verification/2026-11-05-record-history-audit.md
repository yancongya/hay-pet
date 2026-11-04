# Historical Record Audit Acceptance

Date: 2026-11-05. Baseline: `abe0058`. Owner: P1 backend maintenance in the
existing full-regression Goal. Scope: a bounded, read-only auditor for explicitly
scoped SQLite copies. No recovery, personal-database inspection, deployment,
push, preview restart, dependency change or client product change.

Contract and commands: [historical record audit](../record-history-audit.md).
Implementation reuses the pure input schemas, not runtime startup or the
record projection service. The existing v10 migration and sync behavior are
unchanged by this batch.

## Acceptance Matrix

| Surface | Fields / source | Executed checks |
| --- | --- | --- |
| Offline CLI | Explicit copy path and backend user IDs | Missing file, standalone/WAL rejection, exclusive output, escaped URI filename, no bootstrap side effects |
| Log reader | Account/type/ID, full history, action, microsecond version | LWW order independent of arrival ID, equal latest versions, malformed earlier/latest payloads, old schema without fingerprints |
| Ownership | Global business ID, pet owner, foreign history | Cross-account collisions, absent parents, matching control account excluded |
| Snapshots | Existing weight/expense/event input schemas | Required nullable fields, strict types, invalid/non-finite JSON, conflicting identity, timestamp equality |
| Media | Images and global Photo record links | Missing index or any referenced attachment blocks candidate classification; file bytes are not read |
| Resource handling | Source/history/payload/page/deadline bounds | Size-first payload reads, no partial-history candidates, budget exhaustion latches remaining page, connection/transaction cleanup |
| Integrity | File stat, SHA-256, schema and sidecars | No source bytes/mtime/schema changes; cursor invalidation for changed source/account; fixed diagnostic codes |
| API-account acceptance | Auth registration, JWT identity, pets, REST/push records | 15 cases across all three record types using disposable authenticated accounts and SQLite backup API |
| Web / Flutter / native UI | Not changed by this offline tool | Not rerun or claimed in this batch |

API account cases are: current business row, REST tombstone, simulated legacy
missing projection, current push receipt without projection, and linked media.
Each includes an authenticated control account, owner-scoped GET denial, direct
API readback, repeated immutable audit and unchanged live database backup.
Only disposable backup files receive direct SQL fault injection. A complete
REST snapshot with a NULL fingerprint still returns `needs_confirmation` after
its copied business row is removed, not an automatic-recovery recommendation.

## Execution

The first focused API-account run passed all 15 cases. Independent fixture
review passed 233 cases. The final integrated run used the complete implementation,
including size-first reads, the budget-exhaustion latch and immutable connection.

| Check | Final result |
| --- | --- |
| Backend full suite | 671 passed, no skips or failures, exit 0; 301.38 seconds |
| Included standalone fixture contracts | 233 passed |
| Included authenticated API-account scenarios | 15 passed; 15 sanitized evidence files |
| Script/governance suite | 22 passed, exit 0; includes the 8 standalone CLI cases |
| `git diff --check` | Passed |

The backend emitted 2,420 dependency deprecation warnings (Starlette/JOSE).
They are recorded, not suppressed or counted as failures; dependency upgrades
are outside this offline maintenance change.

Commands from repository root:

```bash
# Integrated backend run, plus opt-in sanitized account evidence
cd server
HAYPET_HISTORY_AUDIT_EVIDENCE_DIR="$PWD/../output/playwright/history-audit-20261105/accounts" \
  .venv/bin/python -m pytest tests -q \
  --junitxml=../output/playwright/history-audit-20261105/backend.xml
```

```bash
server/.venv/bin/python -m unittest discover -s scripts/tests -v
git diff --check
```

Evidence directory: `output/playwright/history-audit-20261105/`. The account
JSON files contain user/entity IDs, source digest and classification, never
passwords, JWTs, notes, response bodies or media URLs. Backend origin is
`http://testserver`, the in-process FastAPI ASGI transport, not a listening
development or production service. Accounts are unique and persisted in the
test fixture's isolated SQLite file; no mock/demo auth is used.

Logs: `/tmp/haypet-history-audit-backend-20261105.log`,
`/tmp/haypet-history-audit-scripts-20261105.log` and the initial
`/tmp/haypet-history-audit-cli-20261105.log`. The final script run supersedes
the initial eight-case CLI run taken before the resource-boundary refinements.

## Limits And Remaining Work

- No actual historical personal/account database has been read. No count of
  affected real records, successful recovery or absence of data loss is claimed.
- A complete-scope exit is coverage only. `existing` certifies ownership and
  presence, not snapshot equality. Quarantined/confirmation items are unresolved.
- Deadline and source-change detection include controlled injection; an
  operating-system crash or hostile concurrent replacement is not equivalent.
- Attachment metadata tests do not certify that referenced files exist or decode.
- No Web/Flutter browser, emulator or physical-device test was rerun. Earlier
  timestamp-batch acceptance cannot stand in for the remaining P1-P7 workflows.
- Next P1 work remains photo/settings transaction boundaries, pet/tag durable
  lifecycle and native UI acceptance. The overall Goal remains active.
