# Flutter Settings Contract

Updated: 2026-07-06

## Goal

Flutter Settings must use BeeCount's mobile settings hierarchy while preserving Hay!Pet Web settings behavior.

- UI source: `reference/BeeCount/lib/pages/main/mine_page.dart`, `reference/BeeCount/lib/pages/settings/appearance_settings_page.dart`, `language_settings_page.dart`, `data_management_page.dart`
- Functional source: `frontend/src/stores/settings.ts`, `frontend/src/views/SettingsView.vue`
- Flutter targets:
  - `flutter/lib/providers/settings_providers.dart`
  - `flutter/lib/providers/sync_backup_provider.dart`
  - `flutter/lib/providers/account_management_provider.dart`
  - `flutter/lib/screens/settings/settings_screen.dart`
  - `flutter/lib/screens/settings/data_management_screen.dart`
  - `flutter/lib/screens/settings/data_management_detail_screens.dart`
  - `flutter/lib/screens/settings/account_management_screens.dart`
  - `flutter/lib/screens/settings/sync_backup_screen.dart`
  - `flutter/lib/app.dart`
  - `flutter/lib/screens/details_screen.dart`

## Layout Rules

- Settings opens from the shell header gear button as a pushed page, but its content should behave like BeeCount's `我的` tab rather than a flat settings form.
- The page uses a compact mobile hierarchy:
  - top header with back action and `我的` title
  - profile/data-mode summary card
  - grouped list sections
  - row-based options and switches
  - modal bottom sheets for option choices
- Do not copy the Web card/form layout directly into Flutter.
- Keep settings dense and scannable; avoid dashboard-style hero cards.
- First-level groups should follow BeeCount's Mine order:
  - cloud service / sync
  - feature management: data management, pet profile, AI
  - personalization: appearance, record preferences, media, system logs
  - account/collaboration: developer settings, device management, member management
  - help/about
- First-level rows should navigate or open a focused bottom sheet. Do not expose every Web settings field as separate first-level rows.

## Required Web-Aligned Settings

| Setting | Web Source | Flutter Behavior |
|---|---|---|
| Weight unit | `settingsStore.weightUnit` | Persist `g/kg/lb`, update `weightStateProvider.unit` |
| Date format | `settingsStore.dateFormat` | Persist selected format for shared date display |
| Theme | `settingsStore.theme` | Drive `MaterialApp.themeMode` |
| Language | `settingsStore.language` | Drive `MaterialApp.locale` |
| Media limits | `settingsStore.mediaSettings` | Persist avatar, cover, record, album, and video limits |
| Video attachments | `settingsStore.mediaSettings.allowVideo` | Persist allow/deny video attachment intent |
| System logs | `settingsStore.showSystemLogs` | Details tab reads the persisted flag |

## Settings Completion Architecture

The Settings tab must be treated as a functional control center, not a list of future entrances.

### Mobile Information Architecture

Use BeeCount's mobile `MinePage` and settings subpages as the interaction model:

- `SettingsScreen`: first-level grouped list only, with short state subtitles.
- `Cloud / Sync`: service selection and sync health, not device/member administration.
- `Data Management`: local JSON/ZIP package import/export, migration, storage, cleanup.
- `AI Settings`: enable switch, provider management, capability binding, prompt/strategy settings.
- `Account & Collaboration`: developer settings, device management, member management.
- `Personalization`: theme, language, unit/date preference, media limits, system-log visibility.

Do not merge unrelated second-level pages into sync backup. Device Management and Member Management remain account/collaboration pages.

Every second-level or third-level settings panel must have real behavior, explicit permission/data-mode state, or a documented backend blocker. Do not leave a settings row that only opens a blank page, a snackbar, or a generic placeholder.

### Settings Panel Completion Checklist

| Panel | Required Mobile Behavior | Functional Source |
|---|---|---|
| AI Settings | Enable switch, provider management, text/vision model fields, connection tests, capability binding, advanced prompt/strategy entry | Web `aiSettings` store + BeeCount `AISettingsPage` |
| Cloud Service / Sync | Three lanes: offline package, backup targets, Hay!Pet Cloud account sync | BeeCount `CloudServicePage` + Hay!Pet `/sync/*` |
| Backup Targets | WebDAV/S3/Supabase configuration, connection test, current JSON/ZIP snapshot upload | BeeCount backup tab + Flutter `CloudBackupService` |
| Hay!Pet Cloud Sync | Login/account state, current device, websocket state, pending changes, last push/pull, accepted/rejected/skipped result summary | Hay!Pet `/devices`, `/sync/push`, `/sync/pull`, `/ws` |
| Data Management | JSON/ZIP export, import preflight, config migration, storage summary, cleanup report/actions | Hay!Pet Web data semantics + Flutter providers |
| Device Management | deduped/sessions list, online status, current-device state, revoke, heartbeat state | Web `DeviceManagementView.vue` + `/devices` |
| Member Management | Admin-only create, role toggle, enabled toggle, delete, self-action protection | Web `MemberManagementView.vue` + `/auth/members` |
| Developer Settings | PAT creation/list/revoke, scopes, expiry, MCP/API call log entry | Hay!Pet Web Phase 13 |
| Log Center | System audit logs, sync logs, AI/MCP call logs, filters and cleanup policy | Hay!Pet audit/system log contract |
| Personalization | Theme, language, unit, date format, media limits, system-log visibility with audit event | Web `settingsStore` |
| About / Help | Version, data mode, backend endpoint, help/about content | App metadata |

### BeeCount Cloud Sync Translation

BeeCount separates cloud behavior into two different concepts:

- Backup sync: WebDAV/S3/Supabase/iCloud snapshot upload/download. This is backup and restore.
- BeeCount Cloud: account login, incremental sync engine, health checks, realtime refresh. This is multi-device sync.

Hay!Pet must keep the same separation:

- WebDAV/S3/Supabase remain under "备份与恢复" and operate on JSON/ZIP snapshots.
- Hay!Pet Cloud owns realtime account sync:
  - device registration and heartbeat
  - local change tracking
  - `/api/v1/sync/push`
  - `/api/v1/sync/pull`
  - `/ws?token=...`
  - sync health and conflict result display

Do not label WebDAV/S3/Supabase as realtime multi-device sync. They are backup targets.

### Frontend / Flutter / Backend Contracts

| Area | Web Source | Existing Backend | Flutter Target | Gap |
|---|---|---|---|---|
| AI providers | `frontend/src/stores/aiSettings.ts`, `AISettingsView.vue` | only `/api/v1/ai/analyze/{pet_id}` fallback | `AiSettingsProvider`, `AiSettingsScreen`, `AiProviderManageScreen` | Need persisted provider CRUD and test endpoint, or explicit local-only mobile provider store. |
| AI test | Web directly calls provider `/chat/completions` | none | Test text and vision models from Flutter with result state | Prefer backend proxy for CORS/secret safety; local direct call is acceptable only for demo parity. |
| Devices | `DeviceManagementView.vue`, `frontend/src/api/devices.ts` | `/api/v1/devices`, `/heartbeat`, `/revoke`, `/online` | Existing `DeviceManagementScreen` and provider | Add current-device registration/heartbeat from Flutter, sessions/deduped toggle, revoke consistency with Web method. |
| Members | `MemberManagementView.vue`, `authApi.*` | `/api/v1/auth/members` CRUD | Existing `MemberManagementScreen` and provider | Add admin guard UI, password reset/change if backend supports it, clearer self-action disabling. |
| Sync pull/push | `SyncView.vue`, `frontend/src/api/sync.ts`, `useSyncSocket.ts` | `/api/v1/sync/pull`, `/push`, `/ws` | `SyncBackupProvider` plus future `SyncEngine` | Current Flutter pull does not apply changes, push does not track local writes, realtime refresh not wired. |
| Cloud backup targets | BeeCount `CloudServicePage` backup tab | backend admin backup is separate | `SyncBackupScreen` WebDAV/S3/Supabase cards | Keep custom backup target config separate from account cloud sync. |
| Backend backup admin | `BackupView.vue` if exposed | `/api/v1/admin/backup/*` | Optional maintenance page | Must not replace BeeCount-style backup target flow. |

### AI Settings Design

BeeCount reference:

- `reference/BeeCount/lib/pages/ai/ai_settings_page.dart`
- `reference/BeeCount/lib/pages/ai/ai_provider_manage_page.dart`

Flutter should implement:

- Main AI page:
  - AI enable switch.
  - Provider management row.
  - Capability binding rows: text, vision, and future speech if needed.
  - Advanced panel: strategy, prompt editing, parsing preferences.
- Provider management:
  - Preset add: OpenAI, Claude, DeepSeek, Qwen, Custom.
  - Fields: name, base URL, API key, text model, vision model.
  - Test buttons: text and vision.
  - Delete provider with confirmation.
- Storage:
  - Short term: local SharedPreferences encrypted/masked where possible, matching Web local behavior.
  - Long term: backend user-scoped AI provider table with secrets stored server-side and masked in reads.
- Test endpoint recommendation:
  - `POST /api/v1/ai/settings/test`
  - body: provider fields plus capability `text|vision`
  - response: `{ success, message, latency_ms }`
  - never return raw API keys.

### Device Management Design

Flutter should align Web behavior and complete mobile-only gaps:

- Register current Flutter device after real login through `POST /api/v1/devices`.
- Persist returned `device_id` locally.
- Send heartbeat through `POST /api/v1/devices/{device_id}/heartbeat`.
- List devices with a segmented mode:
  - recent devices (`view=deduped`)
  - sessions (`view=sessions`)
- Show online/offline, platform, app version, OS, model, last seen, last IP when available.
- Revoke through the same backend route used by Flutter provider: `POST /api/v1/devices/{id}/revoke`.
- After revoke, refresh list and disconnect realtime sync if the current device was revoked.

### Member Management Design

Flutter should align Web admin functionality:

- Non-admin real users see read-only explanation and cannot mutate.
- Admins can:
  - create member with username, email, initial password, admin flag
  - toggle admin role
  - toggle enabled state
  - delete non-self members
  - reset member password only after backend exposes an admin reset endpoint
- Self-protection rules must mirror backend: cannot demote/disable/delete current user.

### Realtime Sync Design

BeeCount reference:

- `reference/BeeCount/lib/cloud/sync/change_tracker.dart`
- `reference/BeeCount/lib/cloud/sync/sync_engine.dart`
- `reference/BeeCount/lib/cloud/sync/sync_engine_pull.dart`
- `reference/BeeCount/lib/cloud/sync/sync_engine_realtime.dart`
- `reference/BeeCount/lib/cloud/sync/sync_conflict_resolver.dart`

Hay!Pet target layers:

1. `SyncIdentityService`
   - owns current `device_id`
   - registers and heartbeats devices
2. `SyncChangeTracker`
   - records local writes for pet, weight, expense, event, photo, settings/system audit
   - stores pending changes in local persistence for visitor/mobile and memory for web preview
3. `SyncEngine`
   - pushes pending local changes to `/api/v1/sync/push`
   - pulls from `/api/v1/sync/pull`
   - applies accepted remote changes into the existing repositories
   - records cursor and last sync status
4. `SyncRealtimeClient`
   - connects `/ws?token=...`
   - sends ping heartbeat
   - on `sync_change`, triggers a debounced pull
5. `SyncConflictPolicy`
   - initial policy: backend LWW already exists
   - UI must still show rejected/skipped push results and keep unsynced local changes visible

The Settings UI should expose sync health like BeeCount:

- current service mode
- websocket connected/disconnected
- current device
- pending local changes
- last pull cursor and pulled count
- last push accepted/rejected/skipped count
- manual `sync now`

Cloud backup targets and realtime account sync are separate:

- WebDAV/S3/Supabase: package backup targets for JSON/ZIP snapshots.
- Account cloud sync: multi-device realtime data sync through Hay!Pet backend `/sync/*` and `/ws`.

## System Audit Contract

Every persisted setting change must write an event audit record when an active pet exists:

```dart
EventDraft(
  recordType: 'settings_change',
  eventCategory: 'system',
)
```

Audit logging must be best-effort. A failure to write the log must not block the setting change.

## Deferred Subpages

The first Flutter settings slice may show placeholders for Web-only subpages:

- AI settings
- developer settings

Do not mark these as complete until their Web behavior has a Flutter implementation or an explicit mobile replacement.

## Data And Sync Subpages

Data Management first slice:

- Shows local pet, record, and attachment summary from existing Riverpod providers.
- Provides import/export, sync & backup, config migration, storage management, data cleanup, and clear-data entries.
- Do not expose Attachment Preview as a standalone Hay!Pet menu item. In BeeCount it is a preview step inside attachment import/export, and Hay!Pet Web does not have a separate attachment-preview settings page.
- Import/export, config migration, storage management, and data cleanup must be real third-level pages, not snackbar-only placeholders.
- Third-level pages should display current local state from providers:
  - pet, weight, expense, event, attachment, and system-log counts
  - settings values such as unit, date format, theme, language, media limits
  - auto-sync intent from `syncBackupProvider`
  - duplicate/empty attachment scan summaries where available
- Data export must generate a Hay!Pet JSON file from current providers. If media references exist, it must offer a ZIP package containing the JSON plus media manifest; embedding binary media waits for platform file access.
- Data import first executable slice must pick a `.json` or `.zip` file, parse it, and show preflight counts. Record-writing import remains gated until conflict and overwrite policy is implemented.
- Config migration must be executable:
  - export current settings JSON
  - import pasted config JSON
  - apply weight unit, date format, theme, language, system-log visibility, media limits, video setting, and auto-sync intent
- Storage management may expose a real media-reference index from current records. Until native/web file-system indexing is wired, actual media byte size may remain unavailable.
- Data cleanup must execute safe cleanup for empty attachment references through existing record providers. Destructive record deletion and orphan media deletion require an explicit later confirmation flow.
- Sync & Backup is reachable from Data Management to match BeeCount's data-management hierarchy. Do not duplicate it as a separate top-level Settings row unless the navigation model changes.
- Media upload limits remain in the main Settings media section; do not duplicate attachment policy rows inside Data Management.
- Destructive actions and file I/O must remain confirmation-gated or placeholder-only until backup/restore, file picker, and file-save flows are complete.

Sync & Backup first slice:

- Shows current data mode from `dataModeProvider`.
- Must present three aligned paths rather than merging unrelated account pages:
  - offline/local package: JSON/ZIP import-export via Data Management
  - backup sync: BeeCount-style custom backup targets, with WebDAV, S3, and Supabase configuration cards
  - cloud sync: manual `/sync/pull`, last pull status, auto-sync intent
- These three paths must be selectable like BeeCount's cloud-service tabs; do not render them as static explanatory rows only.
- Backup Sync must not default directly into Hay!Pet cloud sync or backend backup. It should first show the three custom target options:
  - WebDAV: server URL, username, password, remote path
  - S3: endpoint, region, bucket, access key, secret key
  - Supabase: project URL, anon key, bucket
- Remote target config is persisted locally and must support executable connection tests and current snapshot upload:
  - WebDAV: `OPTIONS` connection test and `PUT` upload with Basic Auth
  - S3: AWS Signature V4 `ListObjectsV2` connection test and `PutObject` upload
  - Supabase: Storage list connection test and object upload with `x-upsert`
- Persists `auto_sync` intent in SharedPreferences.
- Manual sync must run push + pull in real account mode and show both:
  - push accepted/rejected/skipped result summary from `/api/v1/sync/push`
  - pull change count/cursor status from `/api/v1/sync/pull`
  Do not show a "sync" button that only displays a placeholder.
- Demo mode must simulate manual sync and allow backup target configuration like Web demo mode, so the preview flow remains clickable.
- Visitor mode must clearly remain local-only and direct users to local JSON/ZIP export.
- Hay!Pet backend backup run history (`/api/v1/admin/backup/runs`, `/api/v1/admin/backup/run`) is not a substitute for BeeCount Backup Sync. If exposed later, place it as a clearly labeled backend-maintenance action rather than the primary Backup tab.
- Download/restore from these remote targets depends on Data Import's record-writing conflict policy and should be implemented after import preflight can safely apply records.
- Device Management is a Settings second-level page, not a Sync & Backup child, and aligns Web `/settings/devices`:
  - list deduped recent devices from `/api/v1/devices`
  - show online/offline state and last active metadata
  - revoke devices through `/api/v1/devices/{id}/revoke`
- Member Management is a Settings second-level page, not a Sync & Backup child, and aligns Web `/settings/members`:
  - list members in real account mode
  - create members with username, email, initial password, and admin flag
  - toggle admin role and enabled state
  - delete members with confirmation
- Visitor/demo modes must explain that backend sync/backup is unavailable.
- Full BeeCount-style sync parity remains a later sync-engine task:
  - current device registration/heartbeat
  - durable local change tracking and non-empty `/sync/push`
  - applying pulled changes into local repositories
  - WebSocket-triggered refresh and conflict UI

Current sync-health slice:

- `SyncBackupProvider` distinguishes `pushing` and `syncing`.
- Manual cloud sync calls `/api/v1/sync/push` before `/api/v1/sync/pull`.
- Sync & Backup displays pending local changes, last push accepted/rejected/skipped, and last pull count/cursor.
- Pending changes persist through `SyncChangeStore`.
- `/api/v1/sync/push` sends queued changes and removes accepted/skipped items from the queue.
- Rejected changes remain pending with retry/error metadata.
- Pull apply now uses conditional `SyncPullApplier`:
  - IO/mobile builds apply pulled pet, weight, expense, and event changes into Drift cache.
  - Web preview builds safely skip local apply and report skipped count because the Web repository path is remote/API or in-memory.
- Current enqueue coverage is limited to real-account remote-write fallback for pet, weight, expense, and event repositories. Direct successful remote writes still rely on server-side persistence and do not enqueue local duplicates.
- Full parity is not complete until photo/settings mutations, pull appliers, and websocket realtime are wired.

Next sync-engine implementation requirements:

- Add a pending-change model with entity type, entity id, operation, payload, local timestamp, retry metadata, and error state.
- Persist pending changes locally; web preview may use SharedPreferences/local storage compatible persistence, IO should prefer Drift once the queue schema is added.
- Enqueue changes from pet, weight, expense, event/check-in, photo, settings, and audit mutations after local write success.
- Push queued changes to `/api/v1/sync/push`; remove accepted changes, keep rejected changes with visible error, and retain skipped/conflict items for user review.
- Pull remote changes from `/api/v1/sync/pull` and route them to repository appliers.
- Connect `/ws?token=...` in real account mode and debounce pull after remote change notifications.
- Keep WebDAV/S3/Supabase snapshot backup code separate from account sync engine code.

## Verification

After settings changes:

- `dart format <touched files>`
- `flutter analyze lib/providers/settings_providers.dart lib/providers/sync_backup_provider.dart lib/screens/settings lib/app.dart lib/screens/details_screen.dart`
- `git diff --check`
- Flutter web build/preview at `http://localhost:5190/`
