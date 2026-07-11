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

Names are unique per `(user_id, scope, normalized_name)` for active tags.
Deleting a tag creates a tombstone. Historical record references remain
readable until an explicit merge or cleanup operation is requested.

## Sync Contract

- `entity_type` is `user_tag`.
- REST CRUD and sync push use the same backend service.
- A successful write updates the `user_tags` business table and appends a sync
  change in one transaction.
- Pull apply is idempotent and persists tombstones locally.
- Flutter enqueues offline changes and resolves them with the existing sync
  conflict result UI.
- A client must never accept a payload for another account.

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
4. Web disables the tag; Flutter applies the tombstone without resurrecting it.
5. A second account cannot list, edit, reference, or sync the first account's
   tags.

Mock/demo state may exercise layout only and cannot prove completion.
