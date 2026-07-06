# Phase 20 Flutter Status

Updated: 2026-07-06

## Current Status

### Constraints

- BeeCount is a layout and interaction reference only.
- Flutter widgets must be native Flutter code and must bind to Hay!Pet backend APIs.
- Do not copy BeeCount Vue/Web components or Vue state logic directly into Flutter.
- Keep the current work focused on shell parity first, then feature depth.

Phase 20.3 Weight + home shell alignment is complete for the current Flutter slice.
Phase 20.3.1 Details tab restoration is complete for the current Flutter slice.
Current focus: deepen Flutter mobile parity after the shell-level tabs have been normalized. Details, Insights, Photos, and Settings now use BeeCount-style mobile hierarchy while preserving Hay!Pet Web semantics; the next active slice is real data write/import/sync depth.

Completed:

- Flutter pet repository now supports FastAPI `/api/v1/pets` GET/POST/PUT/DELETE through `ApiPetRepository`.
- Flutter pet model accepts the current backend response shape. If the backend omits `updated_at`, Flutter falls back to `created_at`.
- IO builds now use `SyncingPetRepository`: no JWT means local Drift only; a JWT session means remote FastAPI first, with remote results cached into Drift.
- Web builds use explicit data-source routing: demo uses seeded `InMemory*Repository`, real uses API repositories, visitor uses an empty browser-safe local path.
- Added API and sync tests:
  - `flutter/test/api_pet_repository_test.dart`
  - `flutter/test/syncing_pet_repository_test.dart`
- Added explicit Flutter session/data-source semantics:
  - `visitor -> local`
  - `demo -> mock`
  - `real -> remote/API`
- Added `HAYPET_DEMO_PREVIEW=true` for daily Flutter web visual preview.
- Switched default Flutter preview script mode to `web-server` on fixed port `5190`.
- Added `unifiedRecordsProvider` for Dashboard, Details, Insights, and Photos.
- Details tab now follows the BeeCount continuous timeline pattern:
  - list mode shows the full mixed timeline instead of hard-filtering by month
  - current period label tracks visible date groups
  - calendar mode remains scoped
  - system logs are hidden by default but can be toggled
- Insights tab now uses Hay!Pet metrics with a BeeCount-style compact analytics hierarchy.
- System log display now maps `profile_change`, `settings_change`, and `system` to Chinese labels instead of raw record types.
- Flutter profile edits now create `eventCategory: system` audit records after successful profile updates.
- Web profile/settings audit records now explicitly set `event_category: system`.
- Settings page now uses BeeCount-style grouped mobile settings and persists Hay!Pet Web settings fields.
- Data Management now has real third-level pages for data export, data import, config migration, storage management, and data cleanup. Attachment Preview is not a standalone Hay!Pet menu item; BeeCount only uses it inside attachment import/export preview flows.
- Data Management actions now have executable local behavior: export full JSON files, export ZIP packages when media references exist, preflight `.json`/`.zip` imports, copy/apply config JSON, copy media-reference index, copy cleanup report, and remove empty attachment references through record providers.
- Device Management and Member Management are Settings second-level pages, matching Hay!Pet Web routes. Device Management reads `/devices` and can revoke devices; Member Management reads `/auth/members` and supports create, role toggle, enable toggle, and delete.
- Sync & Backup now presents three aligned paths: local JSON/ZIP file package, BeeCount-style backup sync targets, and account cloud sync. Backup Sync exposes WebDAV, S3, and Supabase configuration cards instead of treating backend backup runs as the main backup tab. The three backup targets support executable connection tests and current JSON/ZIP snapshot upload. Account cloud sync calls `/sync/pull` and reports pulled change count; it no longer nests device/member account administration.
- Demo preview mode now simulates sync and backup actions, matching Web demo behavior; visitor mode remains explicitly local-only.
- Pet Profile now supports Web-aligned avatar and cover editing from the Flutter profile hero: gallery selection, URL entry, clear actions, and media-field preservation across profile edits.
- Photos tab now has a first mobile parity implementation:
  - `PetPhoto` model, repository contract, API repository, demo/visitor in-memory repository
  - `photoStateProvider` with Web-aligned source/tag/search/time filters, pagination, favorites, delete, and tag management
  - record attachments projected from `unifiedRecordsProvider`
  - fixed record tags for 体重记录 / 花费记录 / 事件记录
  - MD3 mobile UI with stats hero, grid/timeline/waterfall views, and full-screen lightbox
- Main tab shell is normalized:
  - all four primary tabs share the same `ShellHeader + IndexedStack + HayPetBottomBar`
  - `HayPetTabLayout` centralizes tab padding and bottom safe area
  - `SectionCard` provides a consistent card border/surface for tab control panels
  - Details, Insights, and Photos control rows use horizontal scrolling to avoid narrow-screen overflow
- Dark-mode text consistency was tightened globally through `ChipThemeData` label/delete colors and local full-screen lightbox overrides.

Verification:

- `flutter analyze` passed.
- `flutter test` passed.
- `frontend npm run check` passed.
- `server python -m pytest` passed: 14 tests.

## Phase 20.3 Progress

Completed in the current slice:

- Added `WeightRows` to Drift schema and regenerated `app_database.g.dart`.
- Added `WeightRecord` and `WeightDraft`.
- Added weight repository layers:
  - `WeightRepository`
  - `DriftWeightRepository`
  - `ApiWeightRepository`
  - `SyncingWeightRepository`
  - web-safe `InMemoryWeightRepository`
- Added `weightStateProvider` with active-pet scoped records, latest/change/average metrics, and CRUD actions.
- Added `WeightScreen` with summary cards, fl_chart trend chart, record list, and add/edit/delete bottom sheet.
- Connected the Flutter Details tab to `WeightScreen`.
- Reworked the Flutter home shell toward the web mobile layout:
  - top avatar/pet picker
  - header actions
  - floating bottom navigation
  - dashboard hero + stats grid + recent records
- Continued the shell realignment to match the web mobile layout more closely:
  - top `ShellHeader`
  - central `IndexedStack`
  - floating bottom bar with 5-entry structure
  - removed the bottom-bar profile entry and kept profile access in the home card
- Added a one-click launch flow for Flutter web on fixed port `5190` via `scripts/flutter-launch.ps1`
- Updated the widget test to match the new shell labels and avoid settling on an infinite loading spinner.

Verification:

- `flutter analyze` passed.
- `flutter test` passed: 10 tests.
- `frontend npm run check` passed.
- `server python -m pytest` passed: 14 tests.
- Flutter web preview is launched from `scripts/flutter-launch.ps1` at `http://localhost:5190/`.
- Default preview uses demo data. Use `scripts/flutter-dev.ps1 -RealData` for real account or visitor checks.

Next:

- Upgrade Settings subpages:
  - Implement record-writing import with conflict policy after JSON/ZIP preflight.
  - Add real media file indexing so storage management can show actual photo/video sizes instead of attachment-reference counts.
  - Add orphan media deletion and clear-data execution after backup/restore is complete.
  - Complete Sync & Backup reconciliation: current device registration/heartbeat, local change tracking, `/sync/push`, applying pulled changes into repositories, conflict handling, and WebSocket refresh.
- Upgrade Photos data depth:
  - Replace Web preview data-URL storage with a real media upload/storage path for real accounts.
  - Apply record attachment writes into the photo API/storage model when backend media upload is available.
  - Add video preview support in the Flutter lightbox when record/gallery video paths are present.

## Open Alignment Backlog

- Insights/report-like summaries should exclude `eventCategory: system` from business event analytics unless explicitly showing audit activity.
- Web and Flutter should share the system-log contract:
  - `record_type: profile_change` => 档案更新
  - `record_type: settings_change` => 设置更新
  - `event_category: system` controls system-log filtering
- Settings subpage backlog:
  - Data Management: file save/picker, record-writing import, actual media size index, orphan media deletion, clear-data execution.
  - Sync & Backup: local change tracking, `/sync/push`, applying pulled changes, restore/download entry after import conflict policy, current device registration/heartbeat.
  - Log Center: system logs, sync errors, AI/MCP call logs.
