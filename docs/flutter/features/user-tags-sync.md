# User Tags Sync

## Goal

Allow a real authenticated account to manage the same private tags from Web
and Flutter. A tag created or edited on either client must be visible on the
other client after realtime notification or the next sync pull.

## Data Boundary

System taxonomy and user tags are different entities:

- `/api/v1/pet-config` owns system categories and fixed source tags. Web admin
  manages them; Flutter reads them.
- `/api/v1/tags` owns account-private tags. Web and Flutter both manage them.
- Records store stable tag IDs. Labels are display data and must not be used as
  database identity.

The first supported scopes are `photo`, `event`, and `online_lesson`.

## User Tag Contract

Each tag contains:

- `id`: client-safe UUID/stable sync ID
- `user_id`: assigned and enforced by the backend
- `scope`: `photo`, `event`, or `online_lesson`
- `name` and `normalized_name`
- optional `icon` and `color`
- `sort`, `enabled`, and `version`
- `created_at`, `updated_at`, and optional `deleted_at`

Names are unique per `(user_id, scope, normalized_name)` for non-deleted tags,
including disabled tags. Disabling does not release the name or change the ID.
Historical record references remain readable until an explicit merge or
cleanup operation is requested.

### Disable vs Delete

The existing [tag service](../../../server/src/services/user_tag_service.py)
and [REST routes](../../../server/src/api/tags.py) distinguish these operations:

| Operation | Persisted state | Sync change |
| --- | --- | --- |
| Disable with `PUT /api/v1/tags/{id}`, `enabled=false` | Same ID; `deleted_at` remains null; version and update time advance | `action=update` |
| Re-enable with the same PUT, `enabled=true` | Same non-deleted tag becomes selectable again | `action=update` |
| Delete with `DELETE /api/v1/tags/{id}` | `deleted_at` is set, `enabled=false`, version advances | `action=delete` with a tombstone |

Default REST listing includes disabled, non-deleted tags; enabled selectors
filter them out without treating them as deleted. See the
[Web tag store](../../../frontend/src/stores/userTags.ts) and
[Flutter tag providers](../../../flutter/lib/providers/user_tag_providers.dart).
Deleted tags are excluded from default listing and included when
`include_deleted=true`. A normal update cannot re-enable a tombstone, and
creating a new tag cannot reuse its deleted ID.

## Sync Contract

- `entity_type` is `user_tag`.
- REST CRUD and sync push use the same backend service.
- A successful write updates the `user_tags` business table and appends a sync
  change in one transaction.
- Pull apply is idempotent and persists tombstones locally.
- Apply `enabled=false` updates without inventing a tombstone; only deletion
  sets `deleted_at`. Re-enabling a non-deleted tag is an ordinary update.
- Flutter enqueues offline changes and resolves them with the existing sync
  conflict result UI.
- Native CRUD commits the local tag and its stable-ID outbox snapshot in one
  account-scoped Drift transaction before HTTP. Creation, editing and deletion
  use the existing push gate; no REST-first fallback creates a second ID after
  response loss. Pending creates remain creates when edited before acknowledgement.
- The backend fingerprints the original account/action/data/version request.
  Exact retries return the original receipt before LWW and cannot overwrite a
  later remote edit or resurrect a deletion. Same-version different requests
  remain conflicts. Business writes and their receipt share one transaction.
- Native deletion advances both the timestamp and tag version. Definitively
  rejected mutations restore only their unchanged row/outbox pair; uncertain
  transport results retain it for retry. A session change after local commit
  keeps data in the old account's database and prevents publishing it into the
  new account's UI.
- A client must never accept a payload for another account.
- Web shared tag requests and mutations belong to the account/token generation.
  Clear them on logout or same-user relogin, ignore superseded list responses,
  and never apply an update by an array index captured before an async request.
  A watcher-started failure is retained as a retryable store error, not an
  unhandled promise rejection or a fabricated empty success.
- Application-level Web realtime consumes `user_tag` notifications through this
  same store. Flutter applies its stream through the existing cursor/pull path.

## Compatibility

Existing photo/audio records may contain taxonomy IDs or historical label
strings. Resolution order is:

1. account user tag ID
2. historical user tag name
3. system taxonomy ID, label, or alias
4. local static fallback
5. original string

Migration is lazy: when a record is next updated, recognized user labels are
written back as stable IDs. Fixed source values such as weight, expense, event,
and online lesson origin are not imported as private user tags.

## Flutter Mapping

- Drift adds `UserTagRows` and upgrades the schema from v5 to v6.
- Repository layers follow the existing local/API/syncing pattern.
- Riverpod exposes tags grouped by scope and merges them with read-only system
  taxonomy for selectors.
- Photo state no longer owns an in-memory `customTags` catalog.
- Event records gain tag IDs without replacing `record_type`.
- Online lesson media continues to use the shared media entity; its user tags
  use the `online_lesson` scope.

## Real Account Acceptance

Use the same backend and authenticated user ID on Web and Flutter:

1. Web creates a photo tag; Flutter receives or pulls it.
2. Flutter renames and recolors it; Web reloads the updated definition.
3. Flutter creates an event tag while offline; reconnect pushes it once.
4. Web disables a tag. Flutter applies the update with the same ID,
   `enabled=false`, and null `deleted_at`; enabled selectors hide it, while
   management/history resolution retains it. Refresh and relogin preserve the
   disabled state.
5. Re-enable the non-deleted tag and confirm it becomes selectable on both
   clients with the same ID.
6. Delete the tag in Web. Flutter applies its `deleted_at` tombstone; repeated
   pull and offline reconnect must not resurrect it. Confirm default listing
   excludes it and `include_deleted=true` exposes the tombstone.
7. A second account cannot list, edit, reference, or sync the first account's
   tags.

Mock/demo state may exercise layout only and cannot prove completion.
