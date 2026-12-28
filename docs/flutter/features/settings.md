# Flutter Settings Contract

Updated: 2026-11-05. This document owns required behavior and source entry
points, not implementation progress. Current results and open defects belong
in the [current plan](../../PLAN.md) and its verification report.

The original phased plan is preserved in the
[planning archive](../../../.planning/archive/2026-11-03-planning-baseline/README.md).

## Navigation and Reuse

Settings opens from the shared shell. Keep first-level grouped rows and focused
subpages, following BeeCount's mobile hierarchy rather than copying Web forms.
Use existing option sheets, dialog patterns, theme tokens and
[settings subpage widgets](../../../flutter/lib/screens/settings/settings_subpage_widgets.dart).
Trailing disabled controls must not disable the whole row's semantics.

| Area | Required behavior | Flutter source |
| --- | --- | --- |
| Settings entry | Grouped navigation, unit/date/theme/language options, media preferences | [settings_screen.dart](../../../flutter/lib/screens/settings/settings_screen.dart) |
| Theme settings | Live preview, mode, local accent and bottom navigation configuration | [theme_settings_screen.dart](../../../flutter/lib/screens/settings/theme_settings_screen.dart) |
| Cloud services | Offline package, remote snapshot targets, HeyPet account login and session management | [sync_backup_screen.dart](../../../flutter/lib/screens/settings/sync_backup_screen.dart) |
| Sync detail | Queue, current device, connection, push/pull results and manual sync; distinct from service setup | [sync_detail_screen.dart](../../../flutter/lib/screens/settings/sync_detail_screen.dart) |
| Data management | Export/import, config migration, storage and confirmed cleanup actions | [data_management_screen.dart](../../../flutter/lib/screens/settings/data_management_screen.dart), [detail screens](../../../flutter/lib/screens/settings/data_management_detail_screens.dart) |
| Devices and members | Account-scoped device management; administrator-only member operations | [account_management_screens.dart](../../../flutter/lib/screens/settings/account_management_screens.dart) |
| AI | Providers, models, capability settings and connection feedback | [ai_settings_screen.dart](../../../flutter/lib/screens/settings/ai_settings_screen.dart) |
| Developer and logs | PAT creation/revocation, scoped API/MCP logs and system/sync history | [developer settings](../../../flutter/lib/screens/settings/developer_settings_screen.dart), [log center](../../../flutter/lib/screens/settings/log_center_screen.dart) |
| App lock | Configurable biometric/resume lock behavior | [app_lock_settings_screen.dart](../../../flutter/lib/screens/settings/app_lock_settings_screen.dart), [native contract](native-runtime.md) |
| About and help | Actual version, data mode and backend context | [about_help_screens.dart](../../../flutter/lib/screens/settings/about_help_screens.dart) |

## Theme and Bottom Navigation

Theme settings is a first-level entry under personalization. The existing
appearance-mode quick entry still uses the same account setting. Theme mode
(system/light/dark) remains the existing synchronized SettingsNotifier field;
a demo mode change is temporary. The client-only style preferences use
AppearanceNotifier and the existing account storage scope with a separate
local preference key. They never become server fields, outbox changes,
database rows or exported backup data, and demo choices are memory-only.
Re-entering demo starts from defaults; switching accounts selects the new
account's local preferences.

- The default is the Miuix-inspired docked bar with all labels and colored
  selection; choose a floating capsule, all/selected-only/icons-only labels,
  and the optional selected capsule. The center add action never becomes a
  selected destination, and always remains at the horizontal midpoint with
  four existing functional tabs. The bar is a Scaffold bottom navigation
  surface, not an overlay; safe insets are counted once.
- The shared ThemeData and ColorScheme retain brand orange as the unchanged
  default palette; Miuix blue, natural green, mist purple, berry rose, tidal teal and stone
  slate provide curated primary role sets for light and dark. Seven direct
  color dots show a selected ring/check and the current color name; the
  responsive palette retains full accessible labels, 48dp touch targets and
  applies the choice immediately without opening any selection sheet. Semantic weight/expense/event/status colors are not
  replaced by a global accent. Primary foreground/container contrast is
  verified for the alternative presets; text/icons use theme roles rather
  than hardcoded orange fallback constants.
- Theme choices apply to the real shell and theme widgets with no relaunch,
  navigation reset, selected pet reset or record mutation. The settings page
  contains a live navigation preview and non-interactive color samples.
  Reset local appearance restores docked/all-label/brand defaults without
  altering the synchronized light/dark/system mode.
- All navigation destinations retain semantic labels and tooltip access when
  visible labels are hidden; hit targets are at least 48 logical pixels.
  Layout reserves stable max label height across selected destinations and
  respects text scaling, reduced motion and viewport width. Narrow English
  large-text layouts use compact visible captions while retaining the full
  localized accessible names and tooltips.
- Reference fixed Miuix source at the existing 11f6898ce364ff38a8b5f4bfb0e0c3a66094aa06
  checkpoint (NavigationBar and FloatingNavigationBar). The local bar uses
  Flutter native Material and layout, not Compose rendering or an unverified
  glass/blur implementation.

Focused regressions: appearance_theme_test.dart and miuix_home_layout_test.dart.
Use opt-in HAYPET_THEME_QA_DIR and optional HAYPET_THEME_QA_FONT /
HAYPET_THEME_QA_ICON_FONT for isolated widget screenshot fixtures; these are
not authenticated native device screenshots.

## Shared Contracts

- Web behavior starts at [SettingsView.vue](../../../frontend/src/views/SettingsView.vue)
  and [settings.ts](../../../frontend/src/stores/settings.ts); match their data
  contracts, not incidental layout or unverified bugs.
- Read account and data mode from [session providers](../../../flutter/lib/providers/session_providers.dart)
  and [data mode provider](../../../flutter/lib/providers/data_mode_provider.dart).
  Follow [DATA_CONTRACT.md](../DATA_CONTRACT.md) for API versus native Drift.
- [Settings providers](../../../flutter/lib/providers/settings_providers.dart)
  own preferences. Units, dates, language and theme must update consumers and
  survive reload. Best-effort `settings_change` audit must not block saving.
- System pet configuration and account-private tags have different ownership;
  use [user-tags-sync.md](user-tags-sync.md) and the effective pet-config API.
  Flutter consumes system config; account tags remain editable and synchronized.
  Effective config and uploaded avatar presets are account-scoped. Switching
  accounts must invalidate in-flight loads and select only that account's cache.
  Preset pickers and profile avatars reuse the shared avatar/media renderer:
  bundled `/defaults/` raster/SVG assets stay local, while `/uploads/` resolves
  against the configured API origin. Image failures retain a bounded fallback.
- Reuse [account management provider](../../../flutter/lib/providers/account_management_provider.dart)
  and backend auth/device APIs. A member operation must target that member,
  not the current operator. Enforce permissions server-side and keep failed
  actions recoverable. Never infer admin authorization from visible UI alone.
- Password operations use separate contracts: `POST /auth/change-password`
  verifies the authenticated user's current password; administrator-only
  `POST /auth/members/{member_id}/password` resets the specified other member.
  Both require a new password of at least six characters. Web reuses its
  shared own-password dialog for the operator's row. Disabled users cannot
  authenticate HTTP API requests with previously issued JWTs. Password changes,
  administrator resets, disabling and deleting a member invalidate that account's
  JWT session version and active PATs transactionally. Re-enabling does not revive
  old credentials; other accounts are unaffected. Existing WebSockets revalidate
  and close on revocation; MCP tool contexts recheck the bound PAT and current owner.
- [Cloud account provider](../../../flutter/lib/providers/cloud_account_provider.dart)
  verifies `/auth/me` before showing a connected account. Token presence alone
  is insufficient. Show checking, expired, disabled and retryable network states;
  reuse `AccountAuthScreen` for reauthentication without switching through visitor
  or deleting Drift/pending work. Old responses must not overwrite a newer session.
  Web session invalidation and Web/Flutter socket callbacks are likewise scoped
  to the token that initiated them. Normal network failures remain retryable;
  authentication socket close codes stop retrying until credentials change.

## Synchronization and Backup

- [SyncBackupNotifier](../../../flutter/lib/providers/sync_backup_provider.dart)
  coordinates manual push before pull. Display accepted/rejected/skipped
  results, pending count and failures without clearing rejected work.
- Reuse [sync engine](../../../flutter/lib/services/sync_engine.dart),
  [change store](../../../flutter/lib/services/sync_change_store.dart),
  [device registration](../../../flutter/lib/services/device_registration_service.dart),
  [realtime service](../../../flutter/lib/services/sync_realtime_service.dart)
  and [platform pull applier](../../../flutter/lib/services/sync_pull_applier.dart).
  Keep stable IDs, account isolation, cursor persistence and idempotent apply.
- Service selection, account login/switch/logout, and sync-result inspection
  are separate user actions. Reload and account switching must not expose the
  preceding account's cached records, queue or connection state.
  A confirmed explicit cloud-account logout persists local mode, disables
  automatic synchronization, and publishes the offline view as soon as the
  session becomes a visitor. Reloading the newly scoped queue or device-only
  backup credentials runs asynchronously and must not restore the old cloud
  view or expose the former account's pending records.
- [CloudBackupService](../../../flutter/lib/services/cloud_backup_service.dart)
  owns WebDAV/S3 snapshot operations. Package backup is not realtime
  account synchronization. External-provider tests are a separate evidence level.

## Data Safety

### Field-Level Protocol v2

The protocol below is implemented; accepted scope and remaining UI/platform
gaps are recorded in [the verification report](../../verification/2026-11-05-settings-fields.md).

- The existing `settings` sync entity and outbox remain the only write path.
  A v2 request uses a canonical leaf as `entity_id` and
  `data: {"protocol_version": 2, "settings": {<one field>: <value>}}`.
  Media leaves use IDs such as `media.max_video_size` and a nested
  `settings.media` object. A multi-control edit queues separate leaf requests
  within the existing local transaction; unrelated fields are never filled
  from defaults or a full stale snapshot.
- Shared leaves: `weight_unit` (`g`, `kg`, `lb`), `date_format`
  (`YYYY-MM-DD`, `DD/MM/YYYY`, `MM/DD/YYYY`), `theme` (`light`, `dark`, `system`),
  `language` (`zh-CN`, `en`), `show_system_logs` (boolean), and media
  `max_avatar_size`, `max_cover_size`, `max_record_photo_size`, `max_album_size`
  (integers 1-10), `max_video_size` (integer 1-100), `allow_video` (boolean).
  Defaults are `g`, `YYYY-MM-DD`, `system`, `zh-CN`, true, and media
  5/5/5/10/50/true. Allowed upload formats remain the existing local constant,
  not a new editable cross-client setting.
- Omission means unchanged. Explicit null or delete on one canonical leaf
  resets that leaf to its documented default with a new revision; `{}` does
  not clear the account. A v2 request must identify exactly one leaf. Unknown
  fields, invalid types and conflicting aliases are rejected without mutation.
- `GET /api/v1/settings` returns `protocol_version: 2`, the complete effective
  `settings`, and `field_versions`, keyed by canonical leaf. Each known version
  is `{revision: <positive change_id>, updated_at: <UTC timestamp>}`; fields
  without accepted history are absent from `field_versions`. Reads are
  authenticated, account-scoped and no-store; they do not advance sync cursors.
- The server projects its existing settings log, not a parallel settings DB.
  New writes validate and resolve conflicts per affected leaf; exact original
  request receipts are checked before conflict handling. Accepted/skipped
  receipts include `effective_updated_at`, `settings_revision` (the original
  log's change_id), and `settings_fields` (the canonical affected leaves).
  A rejected request has no successful version/receipt. Existing writer locks,
  transaction/savepoint and WebSocket notification paths are reused.
- Legacy logs are preserved. Known leaf entity IDs select only that leaf from
  old full snapshots; `media` selects the media group. Other legacy IDs apply
  their present known fields. Unknown fields in historical logs are ignored,
  but malformed known fields fail the projection rather than silently becoming
  defaults. Legacy deletes reset a known leaf/group, or the fields previously
  established by that same legacy ID; an unscoped first deletion is only a
  historical marker. Historical delete payloads are ignored, not replayed as
  values. A new backdated write cannot retroactively expand an existing
  deletion's scope. Timestamp then change_id orders legacy conflicts.
  Legacy rows without request fingerprints only acknowledge complete matching
  action/data, stored device and an unclamped matching timestamp; an unknown
  original fast-clock request cannot be inferred from the clamped row.
- Clients retain per-leaf server revisions and ignore stale pulls/GET results.
  Pending local changes protect only their affected leaves; old full-snapshot
  requests use the same legacy scope rules. An acknowledgement updates only
  the exact unchanged queued field and cannot overwrite a later local edit.
  A v2 receipt without its field/revision metadata stays pending. Native state,
  revisions and acknowledgement remain one Drift transaction; Web uses its
  account-scoped persistence and captured-session HTTP client.
- Native migration stores the old whole-document timestamp as per-leaf
  `legacy_timestamps` only for leaves already present in that snapshot, before
  adding new fields. It does not invent server revisions. Older pulls cannot
  replace those values, and local writes advance beyond that leaf's fallback
  clock. A matching legacy timestamp-only receipt updates only unchanged
  affected leaves in the same transaction as dequeueing; genuine per-leaf
  versions retire the corresponding fallback.
- Client metadata records each observed opaque legacy deletion's original
  leaf set under its revision in `legacy_deletes`, including empty sets.
  Replaying that deletion cannot reset fields learned later. This is local
  replay protection, not a replacement for the server's historical projection
  or permission to infer an unknown old deletion scope.
- Login/reconnect/manual sync fetch the effective snapshot, including accounts
  whose current pull cursor is already past old settings logs. Account/backend
  changes clear visible old-account state and select their own cache. Unowned
  global legacy keys are not imported into the next real account. Preserve old
  local raw documents/queues when migrating; do not infer deletion from an
  absent server field version or discard unacknowledged settings.
- Theme/locale/unit consumers and every settings control must use the shared
  setters. API failures remain visible/retryable. Same-account field changes,
  resets, delayed responses, refresh/relogin and actual rendered themes require
  scope-matched evidence; browser controls and protocol-only tests stay distinct.

### Persistence and Other Data

- Native settings and their pending sync requests must use the same account
  Drift connection and transaction. The provider and pull applier resolve one
  shared platform store; Web retains its scoped preference adapter.
- The native v11 store lazily imports only the verified account's namespaced
  preference document, preserving the original bytes. Import markers and the
  normalized document commit together; global legacy settings are not assigned
  to whichever account logs in next. Corrupt documents and mismatched storage
  scopes fail without replacement. Queue migration retains its own existing
  preservation rules.
- Remote settings check pending work and merge inside the same native
  transaction, so a pending local save cannot be overwritten between the check
  and persistence. Schema v15 retains per-leaf versions in the existing row;
  v11-v14 raw documents, queues and legacy versions are preserved. Older
  delayed revisions cannot overwrite newer fields, and pending work protects
  only the affected fields. Local timestamps exceed that leaf's known UTC
  timestamp, including microseconds. Old-session writes cannot publish to another session.
- Settings push receipts include the server's `effective_updated_at`. The native
  outbox adopts it and acknowledges the unchanged submitted request in the same
  transaction, including correction of a fast device clock. A newer local edit
  cannot be changed by an old receipt. Missing versions retain pending work and
  request a server upgrade instead of reporting synchronization success.
  The backend reuses its exact request fingerprint for settings retries, so a
  lost response replay does not overwrite an intervening remote edit. Equal
  timestamps with conflicting payloads are rejected, not acknowledged.
- Vue persists account/backend-scoped pending requests and uses the same
  effective settings/receipt protocol. Uncertain HTTP outcomes retry exact
  requests; definitive rejections require an explicit retry or new edit.
  UI consumers use shared settings setters and show retryable failures.
  End-to-end evidence and remaining gaps are recorded in PLAN, separately
  from the protocol requirements.
- Real-account imports/exports use the account-transfer contract, with
  preflight, explicit conflict handling and actual media bytes. Refresh both
  clients and read the backend after a write; a parsed package alone is not import success.
- Pet/account/admin storage totals must distinguish real server record/media
  bytes from client cache. Use shared storage APIs; never label estimates as exact.
  Server totals combine UTF-8 serialized database rows with deduplicated actual
  owned file lengths, not allocated SQLite pages or filesystem blocks. Missing
  files must not fall back to stale `size_bytes`. Account-only and retained media
  must remain visible separately from current-pet totals; partial measurement
  must be explicit. Client refresh must refetch and reject a late old-session
  response, including a response whose authenticated owner does not match.
  Native local totals cover the current account database rows and its dedicated
  media input directory, not device-wide cache, preferences or other accounts.
  Unindexed/partial files are protected storage, never assumed reclaimable.
- Cleanup separates record deletion, orphan media and cache. State the target
  account/pet, confirm destructive actions, and retain data on cancellation or failure.
  The legacy path-only orphan scan/delete API is disabled: visible-page references
  cannot prove draft, outbox, preservation and other-account safety. Unsupported
  platforms reject deletion instead of reporting zero as success. Native v17
  cleanup uses the shared media lifetime and retirement journal, not a time cutoff.
  Native cleanup first uses the shared account-wide persisted reference reader;
  incomplete/corrupt snapshots retain every file and display an explicit reason.
  A successful read alone is insufficient: each candidate also needs a closed
  producer, no active readers and unchanged indexed bytes. Legacy/uncertain inputs
  remain protected. The confirmation includes audio, states the account and cloud
  boundary, blocks repeat actions/back while running, and refreshes local statistics
  and the scan after completion. Old-account results cannot claim success in the
  new session. A scan can replay a previously authorized interrupted retirement;
  failure messages must not promise all files remain when unlink may have completed.
  Current-page paths never become deletion authority. See the
  [lifecycle contract](../DATA_CONTRACT.md#native-media-lifetime-and-collection-schema-v17).
- Visitor/demo behavior must remain visibly separate from backend acceptance.
  Persistent secrets use managed `bwvault`; keep credentials out of docs and evidence.

## Verification

Use [the script catalog](../../../scripts/README.md) and
[haypet-check](../../../skills/haypet-check/SKILL.md). Check focused settings,
auth, account-management and sync tests, then actual same-account Web/Flutter
actions. Include refresh/relogin, denied permissions, failure recovery, theme,
keyboard/semantics, narrow screens and scroll content below the first viewport.

Browser rendering, API contracts, native Drift, biometrics, background behavior
and live external backup providers are separate checks. A working navigation
entry or historical checkbox does not satisfy these contracts.
