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
| Cloud services | Offline package, remote snapshot targets, Hay!Pet account login and session management | [sync_backup_screen.dart](../../../flutter/lib/screens/settings/sync_backup_screen.dart) |
| Sync detail | Queue, current device, connection, push/pull results and manual sync; distinct from service setup | [sync_detail_screen.dart](../../../flutter/lib/screens/settings/sync_detail_screen.dart) |
| Data management | Export/import, config migration, storage and confirmed cleanup actions | [data_management_screen.dart](../../../flutter/lib/screens/settings/data_management_screen.dart), [detail screens](../../../flutter/lib/screens/settings/data_management_detail_screens.dart) |
| Devices and members | Account-scoped device management; administrator-only member operations | [account_management_screens.dart](../../../flutter/lib/screens/settings/account_management_screens.dart) |
| AI | Providers, models, capability settings and connection feedback | [ai_settings_screen.dart](../../../flutter/lib/screens/settings/ai_settings_screen.dart) |
| Developer and logs | PAT creation/revocation, scoped API/MCP logs and system/sync history | [developer settings](../../../flutter/lib/screens/settings/developer_settings_screen.dart), [log center](../../../flutter/lib/screens/settings/log_center_screen.dart) |
| App lock | Configurable biometric/resume lock behavior | [app_lock_settings_screen.dart](../../../flutter/lib/screens/settings/app_lock_settings_screen.dart), [native contract](native-runtime.md) |
| About and help | Actual version, data mode and backend context | [about_help_screens.dart](../../../flutter/lib/screens/settings/about_help_screens.dart) |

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
- [CloudBackupService](../../../flutter/lib/services/cloud_backup_service.dart)
  owns WebDAV/S3/Supabase snapshot operations. Package backup is not realtime
  account synchronization. External-provider tests are a separate evidence level.

## Data Safety

- Native settings and their pending sync snapshot must use the same account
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
  and persistence. Native settings retain a whole-snapshot version after queue
  acknowledgement, so older delayed pulls are consumed without overwriting
  newer state. Missing versions and equal-version changes to known values fail;
  matching pulled versions can fill absent defaults. Local queue versions derive from
  the committed document. Old-session writes cannot publish to another session.
- Settings push receipts include the server's `effective_updated_at`. The native
  outbox adopts it and acknowledges the unchanged submitted document in the same
  transaction, including correction of a fast device clock. A newer local edit
  cannot be changed by an old receipt. Missing versions retain pending work and
  request a server upgrade instead of reporting synchronization success.
  The backend reuses its exact request fingerprint for settings retries, so a
  lost response replay does not overwrite an intervening remote edit. Equal
  timestamps with conflicting payloads are rejected, not acknowledged.
- These requirements do not by themselves connect Vue's currently local-only
  settings store to the backend. End-to-end settings synchronization and
  full field-level UI acceptance remain separate open work in PLAN.
- Real-account imports/exports use the account-transfer contract, with
  preflight, explicit conflict handling and actual media bytes. Refresh both
  clients and read the backend after a write; a parsed package alone is not import success.
- Pet/account/admin storage totals must distinguish real server record/media
  bytes from client cache. Use shared storage APIs; never label estimates as exact.
- Cleanup separates record deletion, orphan media and cache. State the target
  account/pet, confirm destructive actions, and retain data on cancellation or failure.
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
