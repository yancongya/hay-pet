# Flutter Data Contract

This document is the source of truth for Flutter data modes and tab-level data flow.

## Development Principle

The default development and acceptance path is **real account data through the
backend API**. Mock/demo data is no longer a feature-completion signal.

Use real account data for:

- Web and Flutter feature development.
- Cross-device behavior.
- Config center behavior.
- Media, import/export, backup, sync, devices, members, AI, and reports.
- Any test that claims a feature is implemented.

For feature work, Codex may create the needed records in a real backend account before UI verification. This is preferred over relying on mockup data because it exercises API validation, account ownership, metadata persistence, audit behavior, and sync side effects.

Use mock/demo only for:

- Visual layout checks.
- Empty-state screenshots.
- Offline/no-backend fallback checks.
- Fast UI experiments that do not assert production data correctness.
- Explicitly labeled demo sandbox interaction and isolation checks; these do
  not certify real-account, persisted or cross-device behavior.

## Modes

| Session mode | Repository source | Web storage | IO storage | Intended use |
| --- | --- | --- | --- | --- |
| `visitor` | `local` | in-memory empty local path | Drift SQLite | Real empty/local behavior without login |
| `guest` | `remote` | FastAPI API | Drift cache + FastAPI sync | Fixed backend guest account with resettable sample data |
| `demo` | `mock` | seeded session-local in-memory repositories | seeded session-local in-memory repositories | Temporary interactive sample sandbox; never persists records to account storage |
| `real` | `remote` | FastAPI API | Drift cache + FastAPI sync | Logged-in account behavior |

Rules:

- `HAYPET_DEMO_PREVIEW=true` forces `demo`.
- `demo-token` and `dev-mock-*` force `demo`.
- `demo-token` activates an explicitly labeled temporary sample sandbox. New production feature work must not use demo mode as a real-account implementation acceptance path.
- Guest experience should move to a fixed backend account, not mock repositories. The guest account must be seeded, resettable, and permission-scoped.
- Empty or missing token is `visitor`.
- Any other token is `real`.
- Seeded mock repositories are only valid in `demo`. Create, edit and delete operate on these session-owned in-memory repository instances; refresh preserves changes during the same session. Exit, re-entry or process restart constructs fresh seed repositories; existing visitor/account records are not copied, altered or uploaded. Samples seed once per initial sample pet; deleting all must not resurrect them, and new demo pets are empty.
- Web `visitor` is intentionally empty and non-persistent until a browser local database is added.
- IO `visitor` is persistent through Drift.
- API repositories capture `accountApiClientProvider` for the session that
  created them. Do not let an old request read a replacement account's token
  dynamically, or instantiate account-mode clients without authentication.

## Real Account Test Accounts

"Real" describes the backend path, not one globally shared username. A real
account is authenticated and persisted by the active FastAPI backend and uses
the real authorization, ownership, API, database, and sync paths.

Choose accounts by environment:

- `dev+<developer>@haypet.local`: preferred personal account on a local backend.
- `dev@haypet.local`: optional single-machine default or manual acceptance account.
- `sync@dev.haypet.local`: resettable shared Web/Flutter synchronization scenario.
- `guest@haypet.local`: resettable guest/sample account that replaces legacy `demo-token` guest behavior over time.
- Unique run-scoped accounts: CI and disposable automated tests.
- bootstrap admin: admin-only checks for config, members, devices, backup, and maintenance.

Create or seed these accounts through the backend API or seed scripts. Do not commit credentials or environment-specific secrets.

Web and Flutter may use different personal accounts during unrelated daily
work. They must use the same backend and authenticated user ID when a test
claims cross-client visibility or synchronization. Each client keeps its own
token storage; shared credentials or tokens must not be committed.

## Unified Records

All record tabs and dashboards should consume the same record state:

- `weightStateProvider`
- `expenseStateProvider`
- `eventStateProvider`
- `unifiedRecordsProvider`

`unifiedRecordsProvider` is the only supported cross-tab projection for mixed timelines, recent records, photos attached to records, and insights previews.

Do not build a separate mock timeline inside a screen. If a screen needs visual data, run demo mode explicitly. If a screen needs feature validation, seed the real or guest backend account.

### Record Sync Contract

- Weight, expense and event `/sync/push` writes must project into the same
  business tables as REST before acknowledging success. Record, attachment
  index and change-log writes share one transaction; broadcasts follow commit.
- The native queue coalesces by entity. A complete `update` can therefore create
  an absent record, but a partial update cannot create a record with missing
  required fields. Existing records merge omitted fields and keep their pet ID
  and original creation time. Explicit null/empty values clear nullable fields.
- Event snapshots include metadata, stable tag IDs, recurrence, reminder and
  check-in state. REST accepts explicit check-in counts and parent/date fields;
  null counters from legacy drafts mean unchanged on update, while zero resets.
- LWW uses the accepted server timestamp and also protects legacy business rows
  without a change log. Equal retries skip, stale writes reject, and delete
  tombstones prevent stale resurrection. Foreign record/pet IDs are rejected.
- The canonical runner includes `record_sync_real_account_smoke_test.dart`
  when the authenticated journey is enabled. It uses two API logins for one
  disposable account, actual Drift databases, the production queue/builder/
  engine/applier, syncing repositories and a real upload. A controlled transport
  outage verifies pending-safe reconnect refresh before push. This is
  protocol/repository evidence, not
  native UI, device, or account-switch acceptance.
- Record REST responses expose the same canonical `updated_at` as the sync
  envelope. Legacy null values resolve to creation time on read without changing
  persisted rows. This does not repair historical missing projections.
- Account partitioning has a separate implementation and test scope below.
  Historical log-only record recovery remains a separate gate. Native subsecond
  preservation is defined by the v10 migration contract below; it does not
  recover precision already lost by older clients.

Native record repository hardening (automated and controlled-transport
real-account wrapper checks passed on 2026-11-04; native UI remains unverified):

- Refresh/get must preserve pending creates/edits/deletes and local writes that
  finish while an older remote read is in flight. An acknowledged queue item
  must not let that older response erase the local version.
- Updates/deletes only use offline fallback for transport failures. Creation
  uses the durable local-first contract below; a post-commit failure must not
  create a second record or silently report a confirmed remote save.
- Repositories bind API credentials to the session that created them and reject
  stale-session responses before updating the cache or pending queue.
- Queue acknowledgement removes only submitted versions. Concurrent enqueues,
  including newer edits to the same entity, must survive.
- REST reads and incremental pulls share the provided Drift database/cache gate.
  Pulls defer pending records and only remember remote versions after commit;
  failed/stale writes cannot advance that in-memory reference.
- Web enqueue and clear check preference persistence results and restore the
  prior queue/count on failure. Native outbox persistence now uses the same
  Drift instance as the repositories; see the durable-outbox contract below.
- These earlier checks do not replace the dedicated creation-recovery evidence
  below, legacy-data recovery or native-device acceptance.

Session-boundary continuation (focused automation on 2026-11-05):

- Native pet/tag providers also capture their creating session/API client and
  reject late success/failure before publishing to a replacement session. Their
  mutations now commit locally before HTTP: a later session change preserves
  that durable work only in the old account, while pre-commit changes roll back.
  Definitive rejection restores the unchanged attempted row/outbox; uncertain
  transport or malformed receipts keep it pending. Their pending-safe refresh
  remains separate from the durable mutation path below.
- Push uses the session-bound API client, rechecks after waiting/HTTP, and
  passes its session guard into queue reconciliation and persistence rollback.
  Switching accounts resets push status; old completions cannot publish their
  results or start a pull under the replacement session.
- These guards cannot recall an already dispatched server operation. The
  initial session-boundary tests alone did not prove persistent isolation.

### Account Storage Scope

Implementation as of 2026-11-05; final evidence and remaining gates are recorded
in `docs/PLAN.md` and the dated verification report.

- `account_storage_scope.dart` derives a filesystem-safe SHA-256 namespace from
  normalized backend origin/path, mode and server-verified user ID. Drift files,
  pending queue/count, device registration and the settings JSON use this scope.
- Login's authenticated `user.id` or `/auth/me` supplies identity; local code
  does not trust a decoded JWT claim. The identity store binds token fingerprints
  to verified IDs. Same-account token renewal reuses storage; A/B, visitor and
  different backends do not share it. Unverified sessions cannot read/write
  account databases or queues.
- The legacy global database, queue, device ID and settings remain untouched.
  They are not assigned to the next login. Owner-confirmed recovery/import UX
  is still pending; an empty new scope is not evidence that legacy data was lost.
- Account settings persist as one allowlisted JSON document. Canonical
  snake_case fields accept known Web/legacy aliases, merge partial media
  settings and reject invalid known values. New sync requests are strict
  single-leaf v2 envelopes; historical unknown fields are not exposed.
  Pull reloads the shared provider and protects pending leaves, not unrelated
  settings. The effective GET snapshot recovers fields behind an existing
  cursor. See [settings protocol](features/settings.md#field-level-protocol-v2).
- Native pet/tag/photo REST refresh protects pending changes, row fingerprints and
  writes completed while reads were in flight. Editing an unpushed creation
  retains its ID; pet/tag retain `create`, while photo edits may coalesce to a
  complete `update` snapshot that the backend can create if no history exists.
  Native pull also defers pending
  pet/tag/photo changes and parent-pet deletion while a pending child identifies
  that pet. Known envelope/payload ID mismatches reject before cache writes.
- Push validates all receipt identities/statuses before reconciliation. Missing
  receipts remain pending; duplicate, foreign, unknown or malformed receipts
  cannot acknowledge another queued change.
- Backend pet/tag push merges a newer `create` snapshot into an existing owned
  entity, supporting edits made before its first acknowledgement. A coalesced
  create/delete retains a deletion marker even when the row never arrived.
  Mismatched IDs/owners and stale REST timestamps reject; pet pull snapshots
  contain the committed full row, not just a partial submitted patch.
- Flutter Web settings and queue use SharedPreferences; native settings and queue use
  account-scoped Drift (outbox introduced in v9) as described below. External backup
  preferences/credentials and some runtime preferences are still global;
  Vue uses its backend/account-scoped settings cache and exact request retry.
  This is not complete application-wide account isolation. Legacy recovery
  and native-device acceptance remain separate work.

### Native Media Index (Schema v16)

The [native media foundation](features/photos.md#native-media-foundation)
defines account-owned files, stable upload-task receipts and shared reads.
It uses the existing account database, not a second queue. The
[media outbox integration](features/photos.md#native-media-outbox-integration)
now stages native producer files, confirms pet/audio dependencies, maps exact
business/outbox media fields atomically and exposes deferred upload state.
Only indexed readable input may survive a retryable upload failure as a local
reference. Pet avatar/cover uploads remain server-first.

`NativeMediaStore.measureStorage` measures serialized rows from the same account
database and actual input-file lengths from `haypet_media/<namespace>` only.
It includes all pets and unindexed/partial files, rejects a mismatched index or
stale session, never follows links or recursively reads unknown subdirectories,
and reports missing/size-mismatched/skipped entries as incomplete measurement.
It does not verify media contents by hashing, measure SQLite/WAL allocation or
include SharedPreferences and device-wide caches. Account cloud bytes remain a
separate server measurement; do not sum cloud and local copies as one quota.

The legacy global-document orphan cleaner is disabled at scan and execution.
Current-page references and the absence of a business row do not prove that a
file is disposable: it may be a draft, in-flight upload or retained recovery
input. There is no automatic age-based deletion. The schema-v17 lifecycle below
supplies the additional proof for new managed inputs; legacy or unknown inputs
remain protected. Read-only accounting and device acceptance are separate.

`readNativeMediaReferences` inspects the persisted account-wide reference graph
in one read transaction, including unselected pets, record attachments, photo
metadata, settings, the current outbox and active deletion/recovery snapshots.
It resolves exact managed references and owned canonical media aliases to index
IDs, never searches arbitrary note text for URLs or treats index/upload receipts
as business references. Thumbnail storage keys and raw-row nested JSON use the
same resolver. Ordinary metadata named `receipt` or `uploads` is still scanned;
only the explicit restoration-job receipt map is restricted to original sources.
Missing account settings/outbox migration markers, duplicate JSON keys, corrupt
or ambiguous inputs and traversal limits make the snapshot incomplete. The
reader does not migrate preferences to manufacture a successful check.
The reader itself never modifies files or repairs source rows. A complete
persisted reference snapshot alone does not authorize deletion. Its original
read-only acceptance is in the [reference-check report](../verification/2026-11-06-media-references.md).

### Native Media Lifetime and Collection (Schema v17)

- `MediaUse` scopes work through the shared media service. Draft protection spans
  file selection, upload and business save/cancel; record attachment controls borrow
  the parent editor's handle. Video, lessons and Android alarm playback hold a use
  until their native consumer has actually stopped/disposed. Byte reads and upload
  transfers have short-lived uses. Closing waits for admitted asynchronous work.
- Uses and their input references persist in the same account database. Each new
  draft-produced input records its producer ID. Only a closed, valid draft producer
  with no active readers and no persisted references is a collection candidate.
  A failed release or crashed use remains protected for its own inputs, not for
  every file in the account. No TTL guesses that a native consumer has ended.
- Existing v16 inputs retain `producerUseId = null`; unindexed/partial files,
  changed bytes, ambiguous paths and symlinks are never promoted to candidates.
  Unreadable account/reference state fails closed. A UI path/size alone is not
  deletion authority: execution rechecks namespace, index fingerprint, file hash,
  business references and consumers. Each selection is bounded to 500 inputs.
- A committed `prepared` journal precedes rename into a private quarantine name.
  A second writer transaction rechecks protection, renames and marks `committed`.
  Recovery restores `prepared` files; `committed` inputs are rechecked before unlink.
  The index remains until unlink; a minimal permanent `done` tombstone then rejects
  stale local references entering the outbox. File steps hold the existing SQLite
  writer lock, including other connections, without network I/O under that lock.
  Enqueue/replacement captures nested JSON before awaiting, so mutable caller data
  cannot change a validated reference before persistence. This guard covers the
  managed outbox paths, not arbitrary SQL writes or external filesystem tools.
  The media directory is private and store-owned; the database lock does not
  coordinate external processes replacing paths during verification/rename/unlink.
  Do not use it as a concurrently writable shared or externally cleaned folder.
- Opening a media use or scanning may replay previously authorized retirement
  journals. These entrypoints are not strictly read-only. Recovery never starts a
  new cleanup decision; conflicts or mismatched snapshots retain files/journals.
  An interrupted collection reports only confirmed completions and requests a
  rescan, not an unverified promise that all remaining files still exist.
- Local collection does not delete cloud files or business rows. Canonical cloud
  URLs can still be downloaded. This is not arbitrary system-cache cleaning,
  automatic abandoned-draft recovery, or proof of Android/iOS device behavior.

### Native Timestamp Precision (Schema v10)

- All twelve business `created_at`, `updated_at` and nullable tag `deleted_at`
  columns use the shared Drift `TypeConverter<DateTime, int>` to store signed
  Unix microseconds. SQL ordering remains numeric; generated row/companion
  values remain `DateTime`. Decoding stays local-time, matching previous Drift
  behavior used by photo month grouping. Wire timestamps remain UTC ISO-8601.
- Business `date`, `taken_at`, birth/check-in/reminder strings and outbox JSON
  are not re-encoded. The queue and business rows now preserve the same
  microsecond instant through file close/reopen and sync-builder round trips.
- Pet refresh's child-change fingerprints use Drift's ISO timestamp serializer,
  not its default millisecond JSON encoding. A one-microsecond child version
  change during an in-flight empty/404 pet read prevents removal of that parent.
- v2-v9 upgrades run DDL, seconds-to-microseconds conversion and `user_version`
  in one transaction. After acquiring NativeDatabase's immediate transaction,
  recheck the stored version to avoid repeating a completed concurrent upgrade.
  Newly created tables already contain current columns and are not altered twice.
- Legacy cells must be integer seconds within Dart's supported DateTime range;
  malformed/fractional/out-of-range cells abort the upgrade without coercion,
  partial conversion or deleting the database. Nullable tombstones remain null.
  Previously truncated subseconds cannot be reconstructed and are not guessed.
- Supported historical fixtures are frozen independently of today's generated
  schema. Tests cover v2-v9, same-millisecond ordering, local/UTC instants,
  negative epochs, nulls, failure/commit/reopen and abrupt writer-isolate exit.
  These are native SQLite automation, not OS power-loss or physical-device proof.
- Roll back an application upgrade only with a pre-upgrade database backup;
  do not open v10 data with an old seconds-decoding binary. No automatic
  downgrade or historical business-record resurrection is implemented.

### Native Durable Outbox

- `syncChangeStoreProvider` selects `DriftSyncChangeStore` on IO and retains
  scoped SharedPreferences on Web. The IO factory injects `databaseProvider`,
  the same account/backend connection used by repositories and pull. Token
  renewal reuses it; changing identity changes both the file and queue.
- Schema v9 adds `sync_outbox_rows` and `sync_outbox_states` without changing
  business-row timestamp encoding. Each queued snapshot retains the local ID,
  full payload, UTC microsecond version, device ID and retry metadata as JSON.
  Entity/local-ID uniqueness and ordered reads preserve coalescing semantics.
- Queue operations use Drift transactions, including nested calls from the
  weight/expense/event coordinator. Business rows and offline create/update/
  delete snapshots commit or roll back together. An outside reader cannot see
  an uncommitted queue entry. No preference-store serial gate is taken while
  holding the database transaction.
- First use imports only this scope's old `pending_changes` preference. Queue,
  migration marker and an exact copy of the old JSON/count commit together;
  original preferences are never removed. A committed marker prevents replay
  after acknowledgement, clear or restart. Corrupt/duplicate legacy queues
  fail closed without writing a marker or deleting the originals. The global
  unknown-owner queue is not read or assigned to the next account.
- Push acknowledgement compares complete submitted snapshots, including retry
  metadata; an in-flight v1 response cannot remove or modify a newer v2 edit
  or deletion, even when its local ID is reused.
- This batch tests transaction failures across all three record types and
  abrupt writer-isolate termination with weight records. Real-account smoke
  uses separate file-backed client databases and reopens the source before
  pushing. Results and remaining gaps belong in the dated verification report.
- Photo metadata and native settings now use the same account transaction as
  their queue, as described below. Binary media is not part of the metadata
  transaction. Pet/tag durable mutations are described below; their current
  acceptance status is recorded in PLAN. OS process kill, hardware power loss and device
  UI acceptance are not inferred from isolate termination tests.

### Durable Pet And Tag Mutations

- Pet REST drafts and sync snapshots encode an unselected/cleared `species`
  as `""`, matching `PetCreate` and `PetResponse`; local nullable selection state
  must not send `species: null`. Other nullable fields keep explicit null and
  the two tag arrays remain separate. This does not change partial-update
  semantics: omitted fields are preserved by the backend.
- `CatalogSyncMutations` shares only the existing mutation/cache/push gates and
  transactional write lifecycle. Pet and tag wrappers retain their distinct
  read/merge logic. The local entity and outbox must use the same verified
  account database connection; preference or foreign queues fail before writes.
- Create uses a UUID; update and delete advance beyond both the row and pending
  version. Each row/snapshot or tombstone is committed before submitting that
  exact item through `/sync/push`. Edits coalesce unacknowledged creates without
  assigning a different identity. Backend-naive timestamps mean UTC.
- Definitive rejection restores the prior entity and pending item only while
  both still match the attempted mutation. Offline/5xx/unreadable responses
  retain the durable item. Post-commit internal creation errors carry the saved
  entity through `SavedRecordCreation`; providers and dialogs retain its ID and
  show the existing saved-but-unconfirmed warning instead of resubmitting.
- Backend pet/tag requests use account-scoped exact receipts before LWW,
  including after later remote edit/delete. Ownership is checked first, even
  for historical tombstones. REST pet CRUD writes a full snapshot/tombstone in
  its business transaction; REST pet/tag clocks advance past row/history so
  edits after fast-clock pushes remain visible. Deleted IDs cannot be reused.
- File-backed, real-account and UI-widget verification remain separate from
  Android/iOS device acceptance and from all profile fields. Parent/child
  pending-deletion workflows and offline media bytes require separate evidence.

### Server Pet Deletion

- REST and sync pet deletion use one lifecycle service within their existing
  transaction. Weight, expense, event (including check-in children), and photo
  catalog rows (including inactive record projections and course media) are
  removed before the pet. Uploaded binary files are retained for the existing
  orphan-media maintenance workflow, not unlinked by a pet mutation.
- Emit exactly one account-owned tombstone per removed child, with `pet_id`;
  each child version advances beyond its row and highest log clock. Append the
  parent tombstone last. Row removal and all tombstones commit or roll back
  together; broadcast only after that commit.
- A previously accepted exact child request can be acknowledged after parent
  deletion only when its receipt and ownership evidence remain valid. A missing
  parent requires an explicit same-account parent tombstone and no foreign
  row/history. Never infer ownership or restore business rows from old receipts.
  Fresh requests, mismatched identities, foreign history and legacy missing
  parents without deletion proof remain rejected.
- New native weight/expense/event tombstones retain only `pet_id`, never old
  editable fields. New server record-delete snapshots retain their verified
  parent ID too. Historical deletion logs with no recoverable parent evidence
  cannot be repaired by supplying a guessed parent in a later retry. This
  provenance gate also applies to photo tombstones; an unknown offline delete
  must identify an owned parent, and existing rows cannot bypass foreign
  parent-history checks merely because their legacy child history is empty.
- Flutter refreshes its existing pet notifier before child-source refresh and
  cursor advancement after pet changes or active-pet child tombstones. This
  includes cascade pages that precede the parent marker; failed refresh keeps
  the cursor, deleted selection falls back to a survivor, and no pets clears
  previously loaded media. Account changes still cancel old pull publication.
- This server contract alone does not prove native tree deletion or queue
  ordering; their separate client evidence appears below. Unsent-child
  conflict recovery/discard UI remains unfinished and must not be inferred
  from a successful server deletion or file-backed tombstone replay.

### Remote Pet Deletion Evidence

- `GET /sync/pet-deletions?pet_id=<id>&pet_id=<id>` is an authenticated,
  read-only lookup for 1-100 explicitly requested pet IDs (1-200 characters,
  nonblank, no surrounding whitespace). Duplicate IDs return one result in
  first-requested order. This is deletion evidence, not another sync stream.
- Return `{"deletions": [...]}` containing minimal sync envelopes with
  `entity_type: "pet"`, `entity_id`, `action: "delete"`, `data: null`,
  positive `change_id` and `updated_at`. A proof requires an absent current
  pet row, the latest same-account pet log being a deletion, and no foreign
  pet history for that ID. Live, unknown, foreign or ambiguous IDs are omitted
  indistinguishably. Missing rows, 404 responses and list omissions are never
  proofs. Use the same predicate as exact child receipts after parent deletion.
- The lookup does not change rows, queues, files, logs or any sync cursor. It
  may return a parent tombstone beyond the caller's current pull page so that
  a native client can preserve a pending child before consuming cascade pages.
  A proof's `change_id` must never be assigned to the normal pull cursor.
- Client preservation discovers relevant parent IDs from
  owned local rows/outbox, persists the proof and preserved work atomically,
  then consumes normal pages. Preservation and recovery/discard have separate
  acceptance records below; this endpoint alone does not unblock
  the Flutter UI or authorize deletion of local pending work.
- Recovery implementation must create new record/photo IDs and reupload owned
  media through the existing media upload/session adapters; local-media plans
  supply their persisted restoration key. Do not rewrite the old
  key or transfer an existing entity to a new `pet_id`. Use returned file
  metadata, then find canonical record attachments by target pet, record type,
  new record ID and new URL. Remap `parent_task_id`, attachment `record_id` and
  known lesson `metadata.audio_id` references, not arbitrary metadata strings.
- Source-media reads use the private access contract below, not an anonymous
  static `/uploads` mount. Recovery byte reads verify current
  ownership or explicit deletion evidence, constrain source keys/real paths,
  and reject foreign origins. Display URL resolution alone is not authorization.
  Missing originals retain the recovery item with an actionable error;
  permission/transport failures are not missing-file evidence. Never silently
  drop attachments, unlink sources or treat `local://` metadata as saved bytes.

### Pending Pet Dependencies

- Native record/photo requests identify their pet by `data.pet_id`. A pending
  pet create or update is a prerequisite, including when a subsequent edit
  re-enqueued the pet behind its children. A selected child push
  includes its own prerequisite, not unrelated queued work.
- Confirm and reconcile the exact parent request before a separate child
  batch. Parent rejection, missing/malformed receipts or persistence failure
  must not submit, acknowledge, retry-count or synthesize a rejection for the
  unsubmitted children. A pending parent delete blocks those children; deletion
  coordination remains owned by the native deletion store.
- Between batches, recheck session, exact queued child snapshots and pending
  parent replacements. Never send a stale child after a concurrent edit or
  mistake removal of a parent queue row for an accepted server receipt. Unknown
  legacy child ownership is not inferred from unrelated records.
- Repeat dependency checks after asynchronous token lookup at dispatch. Track
  which local IDs were actually submitted, so a parent HTTP/auth/decoding
  failure cannot authorize child rollback or increment an unsent child's retry
  metadata. Already-dispatched requests cannot be recalled by later edits.
- This ordering uses the existing push gate, outbox and receipt validation.
  Vue's server-first pet/record APIs remain unchanged. BeeCount's queue and
  idempotent receipt principles apply, not its ledger-specific graph.
- Implementation, failure/reopen and real-account acceptance passed in the
  [dependency batch](../verification/2026-11-05-pet-push-dependencies.md).
  This does not resolve remote deletion after a previously accepted pet
  request; unsent-child recovery/discard still needs its own user decision
  and evidence. It is not native UI or OS lifecycle acceptance.

### Native Pet Deletion Recovery

- Native pet deletion commits the parent, all four child tables, proven
  child outbox entries and a persistent compensation snapshot in one database
  transaction. Unattributed legacy queue entries are not guessed or removed.
- Drift v12 adds account-bound deletion markers. Pending markers defer pull
  application for the parent and its children; confirmed markers consume old
  changes without restoring rows. Late reads and writes check the marker inside
  the cache transaction. The existing push lock serializes preparation with
  already-submitted creations; no second sync engine is introduced.
- Exact accepted receipts atomically clear the parent outbox and compensation
  data while retaining a minimal deletion marker. A definitive rejection
  restores the saved tree and original outbox (including retry metadata) only
  if the attempted deletion still owns that state. Never overwrite new rows or
  pending versions. A failed commit leaves both compensation and queue intact.
- `older_than_existing` and `version_conflict` are terminal for this exact pet
  deletion, so they restore rather than indefinitely suppress the tree. The
  user can refresh and explicitly submit a new deletion; no automatic version
  bump overrides a concurrent remote edit. Other entity policies are unchanged.
- Background retry after a file reopen must use the same receipt path. Plain
  HTTP failures or incomplete responses do not authorize compensating rollback
  after a restart. User-visible unsent-child recovery/discard remains separate.
- Pending compensation blocks queue clearing/replacement and orphan-media
  cleanup. Record clear/import/logout retain markers; business JSON export is
  not a replacement for a full local recovery image.
- Focused, file-reopen, rejection, late write/pull, unchanged-selection provider
  refresh and same-account backend checks passed in the
  [native deletion batch](../verification/2026-11-05-native-pet-deletion.md).
  These results do not prove native screen/OS lifecycle behavior or resolve
  another device's deletion while this device holds never-uploaded children.

### Native Remote Deletion Preservation

The preservation primitive and read-only sync summary are implemented. Scoped
automation and real-account evidence are recorded in
[the preservation verification](../verification/2026-11-05-remote-pet-preservation.md);
recovery/discard interaction and native-device acceptance remain open in PLAN.

- Before native push, and after each pull page arrives, resolve parent IDs from
  pending requests and incoming deletions using explicit or cached row ownership,
  then query explicit deletion evidence in bounded batches. Child-first pages
  are checked even with no pending work. Unknown legacy ownership stays untouched.
  A 404 or missing
  proof never authorizes local deletion. Web's server-first repositories do
  not use this native recovery store.
- Persist a separate remote-deletion marker, full cached tree and matching
  original outbox snapshots in the same Drift transaction before removing the
  live tree/queue entries. Preserve cached dependency context for check-ins,
  record attachments and lesson audio; do not call local intentional-deletion
  compensation to pretend this was the user's own deletion.
- Reserve the existing push lock, then cache gate/transaction for this change.
  Recheck the account session and capture current rows after the proof request.
  A late response cannot overwrite or remove preserved work. Normal pull pages
  may consume suppressed parent/child changes only after the preservation
  commits; their own cursor is unchanged by the proof lookup.
- Inside each pull deletion's cache transaction, recheck pending work for the
  whole owning pet, including cached ownership for legacy requests. New sibling
  work that arrived during HTTP or projection refresh defers deletion without
  losing dependency rows. The next preflight can preserve the complete tree.
- The proof lookup has a 15-second overall timeout. It releases the push lock
  on failure, and late responses cannot write data or request another batch.
- Keep a minimal suppression marker after explicit recovery/discard, so old
  pulls, refreshes and writes cannot recreate the deleted tree. Pending recovery
  snapshots block orphan-media cleanup and unsafe global queue replacement.
  Clearing ordinary records or signing out does not erase this recovery area.
- Recovery/discard UI and media-safe remapping remain required parts of the
  full workflow, not implied by committing the preservation primitive.

### Remote Restoration And Private Media

The following integration has automated, real-account/file-store and scoped
browser acceptance in the [2026-11-05 report](../verification/2026-11-05-private-media-restoration.md).
Recovery/discard UI has widget coverage, not native-device acceptance. This does
not establish full offline binary support or complete page/theme verification.

- Restoration copies pending creates/updates and their required dependencies
  using new identities; it does not replay deletion intentions on another pet or
  clone the whole historical cache. A pending profile edit can be restored as
  a new pet, never silently overwrite an existing destination's profile.
- Persist the chosen destination, allocated identities, exact prepared sync
  requests, acknowledged steps and canonical upload results with the recovery
  marker. Reopen/retry resumes that operation; do not allocate again after a
  lost response. Clear the original snapshot only after all required records
  and canonical attachments have been verified, or explicit confirmed discard.
- Parent check-in tasks, lesson audio references and record-attachment identities
  are dependencies, not arbitrary string replacements. Missing originals or
  dependencies retain the snapshot with an actionable failure. Recovery must
  not turn a stored local URL into proof of persisted bytes.
- Local-media jobs use version 2 with explicit account/backend namespace and
  owner ID. The source pet is proven by the media index, input size/hash is
  rechecked through the shared reader, and upload keys derive from the persisted
  recovery plan. Lost responses resume without allocating new uploads; receipt
  changes or target edits preserve the source. Canonical-only v1 jobs stay valid.
  See [local media integration](features/photos.md#native-media-outbox-integration)
  for current evidence and device/cache/cleanup limits.
- Schema v14 adds nullable `restoration_json` to the existing preservation row.
  The immutable source snapshot remains separate. Job reload rebuilds the plan
  from that source and checks destination/IDs, payload, upload ownership and
  deterministic local IDs before execution. Local row, outbox and prepared
  request checkpoint share the existing Drift transaction and cache gate.
- Follow-up pet media and canonical record-photo updates carry an
  `expected_updated_at` precondition. The exact request envelope advances the
  verified server version by one microsecond, independent of client clock.
  Record-photo restoration also requires
  `require_unmodified_record_attachment: true`: the server must still prove
  the initial record projection, not infer it from default name/tags. Exact
  accepted retries are checked before preconditions. Missing server versions,
  changed destination data or conflicting local queued edits retain the source.
- Cancellation and total/IO deadlines apply while waiting for the shared push
  gate as well as during downloads/pushes. Cancelling a waiter does not release
  an earlier operation's lock. Late continuations cannot save a checkpoint or
  clear the source. The UI permits return during bounded projection refresh.
- Explicit target restart preserves previous attempts and warns that copied
  target records/outbox entries are not removed. Discard removes only source
  snapshot/job, retaining deletion suppression and previous target copies.
- Restoration must retain an account- and destination-bound local copy of the
  verified target media before resolving the source snapshot. Download the
  actual stored target bytes, not the pre-processing source image, and check
  size/hash when supplied by the server. A failed download or local commit
  retains the recovery job; retry reuses existing target identities and uploads.
  Use the native media index, reader, usage protection and reference collector;
  downloaded cache provenance is not an upload receipt or pending upload.
  Schema v18 adds a nullable canonical cache source without changing existing
  input, receipt, retirement or use records. Business models keep canonical
  URLs. Scope, changed bytes, stale sessions, and target edits remain guarded.
  Cache server thumbnail URLs as separate files as well as the primary media;
  a missing thumbnail download keeps the job retryable. Native staging and
  reference inspection accept SVG, matching the existing server media contract;
  server-side passive-SVG validation remains authoritative for uploads.
  Recovery compares journal fields rather than raw JSON formatting, accepting
  only the missing nullable `cachedSource` field in v17 snapshots. Changed or
  unexpected fields still stop collection and preserve the files.
- Private media replaces the original anonymous `/uploads` route. Authenticated
  `POST /media/read-urls` accepts canonical upload paths and returns per-file
  read URLs with expiry; clients store neither grants nor resolved read URLs in
  business records/outbox. Public presets remain public. Every private read
  checks active account/session, exact file and current ownership or explicit
  same-account deletion proof. Native and Web media adapters are shared by
  display, playback, download and export paths; grant renewal is not a new
  lesson playback event.

### Durable Creation Recovery

- Native weight/expense/event creation persists the record and its existing
  outbox snapshot before HTTP, then submit that same identity through the
  existing sync engine. It must not issue an anonymous-ID REST create followed
  by a second, differently identified offline create. Web REST behavior is
  unchanged by this native safety batch.
- Preparation and first-result reconciliation reserve the existing push gate.
  A background push cannot submit the new identity before its foreground
  authorization/validation result is known. No second sync queue is introduced.
- Exact accepted record requests have a durable fingerprint in the
  existing server change log. A retry confirms that request even after a later
  edit/delete or server timestamp clamping; it never replays old fields onto a
  newer record. Different requests are not considered successful merely because
  their timestamps match. Existing no-fingerprint logs retain their legacy
  boundary and are not guessed into new receipts.
- Definitive authorization/validation failure must be shown to the caller and
  roll back only that unchanged new local record/queue item. Transport failure,
  5xx or an unreadable receipt leave the already persisted identity recoverable;
  retries must not generate another record. Session changes preserve the old
  account's durable work without publishing it to the new account.
- If post-commit receipt persistence or bookkeeping fails, the typed
  `SavedRecordCreation` outcome carries the already durable record. Providers
  retain that ID and present a saved-but-unconfirmed warning; the form must not
  invite another create. Pre-commit failures and stale sessions still fail.
- Newer local edits/deletes remain separate submitted snapshots. An old receipt
  cannot acknowledge them or resurrect a deleted record. Queue mutation and
  record rollback retain the shared transaction and account guards.
- The accepted batch has passed 15 real-backend committed-response-loss cases
  across three record types, with
  file reopen, local/remote edit/delete, REST/second-Drift readback and unchanged
  side effects on exact retry. Backend concurrency and migration tests passed;
  35 Provider/widget tests cover saved-warning outcomes. Final full-suite and
  new-build browser results are in the
  [dated acceptance record](../verification/2026-11-05-creation-recovery.md).
  These do not substitute for physical-device acceptance.

### Durable Photo Metadata

- The native photo factory supplies one account-scoped Drift connection for
  business rows and `DriftSyncChangeStore`. Mutations reject a preference queue,
  different database connection or different account namespace. PhotoNotifier
  does not enqueue again after a repository operation.
- Manual/course creation commits a stable ID and full snapshot before calling
  the existing creation push gate. Offline updates and tombstones are atomic;
  confirmed REST updates/deletes do not create another queued operation. A
  full update may create an owned absent ID only without contradictory history.
- Exact server receipts never replay a photo after a later edit/delete. Missing
  legacy log-only projections return `photo_projection_missing`, stay pending,
  and are not silently restored or acknowledged. Per-item savepoints and the
  outer transaction cover the business row and receipt before broadcasting.
- Lost HTTP replies, failed acknowledgement persistence and a driver failure
  after actual COMMIT preserve the durable ID through `SavedRecordCreation`.
  The latter is confirmed by exact row/outbox readback. Definitive rejection
  rolls back only the unchanged attempted creation, not other pending work.
- Record attachments use the canonical backend identity. Unregistered local
  projections cannot be edited/created offline or deleted through the album.
  Canonical registration must not overwrite already-pending tags/favorites.
- API photo timestamps without offsets are UTC and are converted to local time
  only for display. REST edits/deletes advance beyond both the row and highest
  history version, including clock-clamped future pushes.
- Authenticated upload failure cannot return `local://` without saving bytes.
  Album and lesson UI display an error or the saved-but-unconfirmed warning and
  guard the captured pet/session after asynchronous picking, upload and save.
  Native indexed storage and outbox mapping are described above; cleanup,
  native picker/permission and physical-device acceptance remain P1/P5 work.
- Evidence: [photo synchronization acceptance](../verification/2026-11-05-photo-sync.md).
- Binary transfer retries use the [photo upload-session contract](features/photos.md#retryable-binary-transfer).
  A durable server completion receipt is not a local offline attachment queue.

### Durable Native Settings

- `accountSettingsStoreProvider` selects the platform implementation and is
  shared by `SettingsNotifier` and the pull factory. Native uses
  `DriftAccountSettingsStore` and the same `databaseProvider`/
  `DriftSyncChangeStore`; Web keeps `AccountSettingsStore` preferences.
- Schema v11 adds one account-bound settings document without changing v10
  timestamps. First access imports only the account/visitor namespaced legacy
  document. The raw preference text is retained in the new row and untouched in
  preferences; a committed marker prevents later reimport. Global legacy keys
  are never attributed to a newly logged-in account.
- Schema v15 adds nullable field-version metadata to the existing v11 row.
  Normalized settings and individual pending leaf requests commit or roll
  back together. Old raw documents, queue fingerprints and whole-document
  versions remain preserved for legacy compatibility. Remote merge and exact
  acknowledgement check pending leaves within the same transaction, using
  server change revisions per field. Provably older field revisions are
  consumed without mutation; equal revisions cannot change known values.
  Missing field metadata cannot acknowledge a v2 request. Session
  changes and database/namespace mismatches reject before
  publishing state. Invalid stored settings are preserved and reject writes;
  startup may display defaults but must not overwrite the damaged document.
- Legacy whole-document timestamps are retained per existing snapshot leaf
  in `legacy_timestamps`, without fabricated change revisions. New leaves do
  not inherit that old clock. Remote merges and local write timestamps use the
  fallback until a genuine field version replaces it. Matching legacy
  timestamp-only acknowledgements update unchanged affected leaves atomically
  with dequeueing; later pending edits remain protected.
- `legacy_deletes` persists the original leaf set for each observed opaque
  legacy deletion revision, including empty scopes. Cursor replay cannot
  expand that deletion to fields learned afterward. This client-side guard
  does not reconstruct unknown server history.
- Native settings acknowledgement requires the receipt's server
  `effective_updated_at`, `settings_revision` and `settings_fields`, persisted
  with dequeueing only when the submitted request still matches. An old
  receipt cannot overwrite a later local edit. Server clock clamping cannot strand the local version
  in the future. Exact backend request fingerprints retain the original receipt
  after later edits; conflicting same-version requests are not acknowledged.
  Older servers without v2 receipt metadata leave v2 settings pending for upgrade.
- Migration preserves existing settings and queues, not proof that every
  historical cross-storage write had completed. It does not guess repairs for
  older mismatched snapshots. Vue, Flutter Web and native code consume the
  same authenticated `/settings` projection, while retaining their own storage adapters.
- Feature contract and current evidence: [settings](features/settings.md),
  [current plan](../PLAN.md). Native file tests do not imply device UI acceptance.

## Empty States

Empty states must explain the active mode:

- Demo mode should not show as empty unless mock seed data is intentionally missing, but demo emptiness is never a real-data bug.
- Web visitor mode may be empty after refresh because storage is in-memory.
- Real mode may be empty because the backend account has no data.
- Guest mode should show seeded sample data and should be resettable.

For real account development and acceptance on Windows, use:

```powershell
scripts/flutter-dev.ps1 -Port 5190 -Mode web-server -Restart -RealData
```

On macOS/Linux, use the SDK command in `flutter/README.md`. Do not run the
Windows launcher there. The backend URL and preview mode must be explicit.

Run Web and Flutter against the same backend when verifying cross-client behavior. Log into the same real account on both clients, create or modify data on one side, and confirm the other side sees the same backend state after refresh/sync/realtime update.

For visual-only mock checks, use:

```powershell
scripts/flutter-dev.ps1 -Port 5190 -Mode web-server -Restart -Demo
```

## Feature Checklist

Before adding or changing a Flutter tab:

1. Identify whether the screen is reading `visitor`, `guest`, `demo`, or `real` data.
2. Use repository providers instead of constructing repositories in widgets.
3. Use `unifiedRecordsProvider` for mixed record lists.
4. Keep empty states mode-aware.
5. Offer the Web-aligned guest account entry from empty visitor states when the user needs sample data.
6. For implementation acceptance, create or seed real backend data and verify Web/Flutter against the same account.
7. Run `flutter analyze` for the touched feature area.

## 首次安装与自建服务端登录（2026-12-28）

默认未登录即进入真正的本地 visitor/Drift 数据空间：添加宠物、记录、附件及重开保留无需账号。初始首页将添加宠物置于首要操作；可选配置自建服务端卡片，不要求注册。未配置有效显式服务器地址时，不展示账号密码/注册入口；配置后提交前使用无令牌、禁止重定向的 API v1 能力探测，只向通过验证的当前服务器提交凭据。切换地址或会话取消过期请求。旧版不公开能力接口的服务端需升级，不因无法验证而阻塞本地使用。显式开发环境地址仍可用于测试。

演示体验为独立内存沙盒，与持久化 visitor 相区分。首页/设置可退出演示并恢复原 visitor 数据空间。使用相同的体重、花费、事件/打卡记录编辑器，允许临时新增、修改、删除；数据仅存当前演示会话，退出后丢弃，重启时恢复样例。演示的媒体 draft 使用会话绑定的内存保护，不创建原生账户媒体 claim 或访问账号媒体，附件选择为临时引用、不上传至服务端。保存前后仍检查当前会话与宠物，过期 draft 不得写入新会话。演示中的实际云服务、完整备份、旧版数据或配置导入导出均禁用，不能读取或写入真实备份凭据、同步队列、服务配置或永久备份文件。首页最新体重和变化量从当前宠物完整记录读取，不受历史筛选周期限制；当前宠物无记录时才显示空值。


## Pet acquisition and profile arrangement (schema v19)

`acquisition_price` is nullable actual paid money in the existing app currency, 0–999999999 with at most two decimal places. Null is unknown; zero is a known free acquisition. `contract_date` keeps its original meaning (start of ownership/care); no inferred timestamp. Lifetime monetary totals include the price exactly once; bounded periods include it only when a valid date is inside the requested period, using start-inclusive/end-exclusive calendar days. Undated price is never spread across periods. Expense records, counts, transaction averages, CRUD and sync streams remain actual record-only (no synthesized expense row). A separate acquisition category and dated chart contribution represent the amount.

`profile_field_order` and `hidden_profile_fields` are ordered unique lists of keys (existing Flutter field keys or `custom:<id>`); `custom_profile_fields` consists of stable `id`, `title`, `content` text. Titles up to 80 and content up to 2000 characters. Empty lists are valid and reset arrangement; older requests omitting these fields preserve persisted values. Explicit `acquisition_price: null` clears it. Native Drift schema 19 adds nullable REAL plus three JSON text columns defaulting `[]`; server SQLite migration adds corresponding fields. Portable backup and pending deletion restore accept older snapshots with these fields omitted, and new data is validated at write/restore boundaries. All fields travel with the existing pet REST and sync entity and account export; no additional expense entity or service.
