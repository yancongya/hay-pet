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
- Manual sync must call `/api/v1/sync/pull` in real account mode and show pulled change count/cursor status. Do not show a "sync" button that only displays a placeholder.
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
  - local change tracking and `/sync/push`
  - applying pulled changes into local repositories
  - WebSocket-triggered refresh and conflict UI

## Verification

After settings changes:

- `dart format <touched files>`
- `flutter analyze lib/providers/settings_providers.dart lib/providers/sync_backup_provider.dart lib/screens/settings lib/app.dart lib/screens/details_screen.dart`
- `git diff --check`
- Flutter web build/preview at `http://localhost:5190/`
