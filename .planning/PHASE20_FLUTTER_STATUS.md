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
Current focus: continue visual QA after Flutter's full Annual Report story flow landed. Details, Insights, Photos, and Settings now use BeeCount-style mobile hierarchy while preserving Hay!Pet Web semantics. Web has established the Annual Report and report image visual baseline; Flutter now has native printer-output annual and insight report posters with real QR output, overflow-safe print animation, a reusable report summary layer, and a multi-page annual story flow from year selection to final poster output.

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
- Account cloud sync parity is now promoted from backlog to active planning:
  - login account mode must register the current Flutter device through `/api/v1/devices`
  - Flutter must heartbeat with the saved `device_id`
  - local writes must be tracked before `/api/v1/sync/push`
  - `/api/v1/sync/pull` results must be applied into repositories, not only counted
  - `/ws?token=...` must trigger debounced pulls for cross-device realtime refresh
  - Settings must show current device, realtime connection, pending changes, and last push/pull results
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
- Web Annual Report now starts the redesign baseline for Flutter parity:
  - explicit in-report year switching through the shared year picker
  - hand-drawn transparent SVG doodle assets under `frontend/public/report-doodles`
  - year picker copy and layout shifted from generic gradient modal to pet-almanac paper/card language
  - year options surface data quality labels: complete, light, or blank almanac
- Web report/poster baseline is now completed for the current slice:
  - Annual report final poster uses the shared printer-output shell.
  - Insights tab can generate three independent posters: weight health report, expense receipt, and event notebook.
  - All four poster outputs share printer entrance, paper crop, two-sided slow/mid-fast print curve, and delayed action buttons.
  - Weight poster includes avatar, latest/highest/lowest/average, SVG trend line, sample/change/range summary, health interpretation, and QR code.
  - Expense poster includes avatar, category amount rows, total, dense barcode with numeric code, and QR code.
  - Event poster includes avatar, high-frequency event summary, compact ranking with overflow grouping, check-in completion, and QR code.
  - Web verification passed with `npm run typecheck`, `git diff --check`, and Chrome/Playwright render checks for annual, weight, expense, and event posters.
- Flutter report/poster parity slice is now implemented and hardened:
  - Home shell annual-report action opens a native Flutter printer-output annual poster instead of a coming-soon snackbar.
  - Insights share action opens the current tab's native Flutter poster: weight health report, expense receipt, or event notebook.
  - All four Flutter poster outputs share one `ReportPrintDialog` with printer entrance, clipped paper reveal, eased intermittent print motion, delayed action buttons, and `RepaintBoundary` PNG export.
  - The print animation no longer constrains poster contents to the visible paper height. `ClipRect` handles visual paper reveal while `OverflowBox` keeps the poster laid out at full height, preventing Flutter debug overflow stripes during entrance and reverse exit.
  - Flutter posters are native widgets, not Web DOM/CSS copies, and include pet avatar, current metrics, real `qr_flutter` QR codes, and report-specific visual language.
  - Added `flutter/lib/utils/report_summaries.dart` so weight/expense/event poster conclusions, derived metrics, and analysis copy are generated outside the UI layer.
  - Weight poster now shows a health-report structure: conclusion, latest weight, delta, sample count, average, range, trend curve, health range gauge, analysis text, and QR deep link.
  - Expense poster now shows a receipt structure: receipt number, daily average, transaction average, top-category share, category rows, total, compact trend strip, barcode, real QR, and tightened paper length to avoid excess blank space.
  - Event poster now shows a notebook structure: top event, event/check-in/completion stats, ranking progress bars, analysis note, and QR deep link.
  - `flutter/test/report_print_dialog_test.dart` verifies annual, weight, expense, and event report dialog rendering across print entrance and reverse exit frames, and explicitly fails on `overflowed by` errors.
- Flutter annual story flow is now implemented for the current slice:
  - Home annual-report action still starts with explicit year selection.
  - Selecting a year opens native Flutter story pages instead of jumping directly to the poster.
  - Story pages cover: cover, overview, monthly rhythm, weight pulse, care ledger, event map, album contact sheet, and yearly title.
  - Story navigation supports vertical drag/fling, top-right next/share action, and bottom progress-dot jumps.
  - The final page opens the existing annual `ReportPrintDialog`, preserving the shared printer-output poster path.
  - `flutter/test/annual_report_entry_test.dart` verifies year picker gating, story entry, vertical page navigation to the finale, and final poster handoff.

Annual report/report image backlog:

- Completed current slice: Flutter Annual Report full multi-page story flow from Web: cover, overview, monthly rhythm, weight pulse, care ledger, event map, album contact sheet, yearly title, and finale poster handoff.
- Story flow starts after explicit year selection and ends by opening the existing `ReportPrintDialog` annual poster.
- Remaining design QA: page-level animation polish, hand-drawn doodle asset reuse, copy density, mobile layout balance, and visual parity with the Web annual report.
- Flutter report visual QA should continue on real mobile/Web preview: paper proportions, printer crop relationship, avatar image loading, QR deep links, expense receipt material, event doodle assets, and final PNG export quality.
- Export implementation boundary remains: Web can continue DOM-to-image; Flutter uses `RepaintBoundary` capture with native widgets/assets.

Confirmed future backlog after report parity:

- Configuration center:
  - backend-owned versioned config for pet types, breeds, baseline weight ranges/averages, and default avatar presets
  - Web admin UI to edit/import/export this config visually
  - Flutter/Web clients fetch config after login, cache locally, and refresh by version/etag during sync
- Storage statistics:
  - Flutter profile page should show Web-aligned per-pet storage/category summary
  - Web and Flutter settings storage pages should show per-pet data size, media size, local cache, record counts, and cleanup candidates for the current account
  - Admin users should be able to view cross-account storage size, pet counts, record counts, media size, and latest sync activity once backend admin stats APIs exist

Verification:

- `dart format lib/utils/report_summaries.dart lib/screens/reports/report_print_dialog.dart test/report_print_dialog_test.dart` passed.
- `flutter analyze lib/utils/report_summaries.dart lib/screens/reports/report_print_dialog.dart test/report_print_dialog_test.dart` passed.
- `flutter test test/report_print_dialog_test.dart test/annual_report_entry_test.dart` passed.
- `git diff --check` passed.
- `dart format lib/screens/reports/report_print_dialog.dart lib/screens/home/home_screen.dart lib/screens/insights/insights_placeholder.dart test/report_print_dialog_test.dart` passed.
- `flutter analyze lib/screens/reports/report_print_dialog.dart lib/screens/home/home_screen.dart lib/screens/insights/insights_placeholder.dart test/report_print_dialog_test.dart` passed.
- `flutter test test/report_print_dialog_test.dart` passed.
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
  - Replace AI Settings placeholder with a real Flutter page aligned with Web provider semantics and BeeCount mobile hierarchy.
  - Add current-device registration and heartbeat to real account mode.
  - Add BeeCount-style account sync status: current device, websocket state, pending changes, last push/pull, and conflict result summary.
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
  - AI Settings: provider management, text/vision model testing, capability binding, prompt/strategy settings, backend test proxy decision.
  - Data Management: file save/picker, record-writing import, actual media size index, orphan media deletion, clear-data execution.
  - Sync & Backup: current device registration/heartbeat, local change tracking, `/sync/push`, applying pulled changes, websocket realtime refresh, restore/download entry after import conflict policy.
  - Log Center: system logs, sync errors, AI/MCP call logs.

## Account Cloud Sync Implementation Plan

BeeCount behavior to reproduce:

- User signs in once, then cloud sync can reconcile the same account across devices.
- The cloud-service page separates snapshot backup targets from realtime account sync.
- Sync status is visible and refreshable; realtime changes trigger pull/reconcile.

Hay!Pet implementation target:

1. Device identity
   - Register Flutter real-account sessions with `/api/v1/devices`.
   - Persist returned `device_id`.
   - Heartbeat periodically and after foreground/resume.
2. Change tracking
   - Capture local mutations for pet, weight, expense, event, photo, settings/system audit.
   - Store pending changes until server accepts them.
3. Push/pull engine
   - Push pending changes to `/api/v1/sync/push`.
   - Pull changes from `/api/v1/sync/pull` using saved cursor.
   - Apply remote changes into the active repositories.
   - Surface accepted/rejected/skipped results in Settings.
4. Realtime
   - Connect `/ws?token=...` in real account mode.
   - Ping heartbeat.
   - On `sync_change`, debounce and run pull.
5. Settings UI
   - Keep BeeCount-style mobile grouping.
   - Show current device, websocket connection, pending local changes, last push, last pull, and conflict count.
   - Keep WebDAV/S3/Supabase as snapshot backup targets, separate from account cloud sync.

Subagent execution:

- Explorer phase is required before coding because sync spans Flutter repositories, backend routers, Web parity, and BeeCount reference behavior.
- BeeCount reference explorer finding:
  - WebDAV/S3/Supabase/iCloud are snapshot backup/restore paths, not realtime multi-device sync.
  - BeeCount Cloud is the realtime account sync path and uses a dedicated `SyncEngine`.
  - Hay!Pet must mirror this separation: WebDAV/S3/Supabase stay under Backup & Restore; Hay!Pet Cloud owns device identity, change tracking, push/pull, websocket refresh, and sync health.
  - Sync health wording must use pet-domain entities: pets, records, reminders, attachments, profile/settings, pending changes. Do not copy BeeCount ledger/transaction/budget vocabulary.
- Backend/Web contract explorer finding:
  - Backend device APIs already exist: `GET /api/v1/devices`, `POST /api/v1/devices`, `POST /api/v1/devices/{id}/heartbeat`, `POST /api/v1/devices/{id}/revoke`, `GET /api/v1/devices/online`.
  - Backend member APIs already exist under `/api/v1/auth/members`, but there is no admin reset-password endpoint for a target member.
  - Backend sync router is currently mounted at `/sync/push` and `/sync/pull`, while Web and Flutter expect `/api/v1/sync/push` and `/api/v1/sync/pull`; this contract mismatch must be fixed before realtime sync work is considered usable.
  - Web device revoke currently calls `DELETE /devices/{id}`, while backend exposes `POST /devices/{id}/revoke`; Web and Flutter should converge on the backend contract or the backend should add a compatible DELETE route.
  - Web sync page pulls changes and logs them but does not apply changes into stores.
  - AI settings are Web-local (`localStorage`) and are not used by backend `/api/v1/ai/analyze` or `/api/v1/ai-chat/chat`.
- Flutter explorer finding:
  - `visitor -> local`, `demo -> mock`, `real -> remote/API`.
  - IO real-mode repositories are already local-first wrappers for pet/weight/expense/event, but fallback local writes are not queued for later push.
  - Photo repository lacks Drift + syncing wrapper.
  - `SyncBackupProvider` can call pull and custom backup targets, but pull only counts changes and does not apply them.
  - Required Flutter additions: device registration service, pending-change repository, sync engine, sync entity mapper, sync change applier, realtime sync service, cloud sync provider.
- Worker tasks should use disjoint write scopes:
  - AI settings page/provider
  - device identity/heartbeat and device UI
  - sync engine/realtime client
  - backend AI/sync supplemental endpoints if required
  - integration verification

First implementation batch status:

- Flutter AI Settings: completed first real page/provider slice. The Settings AI row now opens a real AI settings page with provider presets, local provider persistence, text/vision model fields, capability binding, and connection test result states.
- Flutter Device Identity: completed first device registration/heartbeat slice. Real account mode can register the current Flutter/Web preview device, persist `device_id`, heartbeat, switch deduped/sessions list mode, and mark the current device.
- Backend/Web Sync Contract: completed first contract fix. Backend now exposes sync under `/api/v1/sync/*` while retaining old `/sync/*`; Web device revoke calls `POST /devices/{id}/revoke`.
- Verification so far:
  - Flutter focused analyze passed.
  - Flutter web debug build passed.
  - frontend `npm run check` passed.
  - `git diff --check` passed.
  - server sync contract pytest now runs with a test-only MCP stub so API/sync contracts are not blocked by optional MCP runtime imports.
  - Web MCP real-runtime smoke passed with the installed MCP stack: `test_mcp_sse.py` initializes `/api/v1/mcp/sse`, lists 15 tools and calls `list_pets`; `test_mcp_full.py` passes 18/18 read/write/error checks.
  - `scripts/smoke-sync-e2e.sh` passes when backend 8080 is not running; keep this isolation because the AI fallback test intentionally verifies local fallback behavior.

Second implementation batch:

- Developer Settings: completed first real page/provider slice. Flutter now lists PATs, creates PATs with scopes/expiry, revokes PATs, shows the one-time token, and displays recent MCP call logs/stats in real account mode.
- Log Center: completed first real page/provider slice. Flutter now shows system audit records, sync status entries, AI/MCP call logs, filters by category, and explains cleanup policy.
- Sync Engine Foundation: first non-destructive sync-health and queue slice is implemented.
  - Sync & Backup models manual sync as push + pull.
  - Added `PendingSyncChange`, `SyncChangeStore`, `SyncEngine`, and sync payload builders.
  - Pending queue persists in SharedPreferences and survives app restart.
  - `/api/v1/sync/push` now sends queued changes instead of an empty placeholder.
  - Accepted/skipped changes are removed from the queue; rejected changes remain with retry/error metadata.
  - Real-account remote-write fallback paths for pets, weight, expense, and event records enqueue local changes after successful local save.
  - Photo create/update/delete/favorite/tag changes now enqueue sync changes in real account mode; record attachments remain read-only projections.
  - Settings changes now enqueue a settings snapshot change in real account mode after local persistence.
  - Added conditional `SyncPullApplier`: IO builds apply pulled pet/weight/expense/event changes into Drift cache; Web preview safely skips apply while still reporting skipped count.
  - Added realtime sync state service and Settings UI status row.
  - Realtime service now uses `web_socket_channel` to connect the backend root `/ws?token=...`, sends periodic ping, listens for `sync_change`, and triggers debounced pull.
  - Backend sync websocket broadcast now includes source `device_id`.
  - Flutter realtime service filters same-device `sync_change` events and reconnects with capped exponential backoff.
  - Added Sync Detail screen for pending queue, push/pull results, realtime status, and manual retry.
  - Sync & Backup displays pending local changes, last push accepted/rejected/skipped, and last pull count/cursor.

## Next Active Slice: Full Sync Engine

Goal: turn the current sync-health shell into a working multi-device account sync engine without confusing it with WebDAV/S3/Supabase snapshot backup.

## Flutter AI Chat Slice

Status: first functional Flutter AI chat page is implemented.

Completed:

- The top shell AI action now opens a real Flutter `AIChatScreen` instead of a coming-soon snackbar.
- Added local chat message model and persisted message history in SharedPreferences.
- Added BeeCount/Web-style quick prompts for health summary, weight trend, expense analysis, check-in reminders, and album summary.
- Flutter now prefers the existing Web/backend AI contract: `POST /api/v1/ai-chat/chat` with message history and active pet context.
- Backend `tool_calls` are preserved on assistant messages and rendered as compact tool-call chips.
- If the backend is unavailable, Flutter falls back to configured OpenAI-compatible text provider settings; if no provider is usable, it generates a local Hay!Pet data summary from current pet, weight, expense, event, and photo state.
- Added `flutter/test/ai_chat_provider_test.dart` to verify the no-model fallback path still produces a data-based answer.

Full Web/BeeCount parity completed in this slice:

- Tool-call chips now open a detail sheet with arguments, result, status, and duration.
- Web and Flutter both consume real `/api/v1/ai-chat/chat/stream` SSE meta/delta/done events and update one assistant bubble incrementally.
- The no-key backend path resolves the authenticated user correctly and builds a deterministic answer from the real pet profile and records instead of mock data.
- Decide whether mobile real-mode AI secrets should stay server-side only; current backend uses environment variables for real mode, while Flutter provider direct call is only a fallback.
- `scripts/smoke-sync-e2e.sh` now has stable Flutter Semantics hooks and verifies Flutter Settings -> Sync -> Cloud Sync, Vue Device Management, cross-client pet refresh, real AI SSE/tool context, and all four Web report routes.

Web/Flutter communication verification boundary:

- Shared protocol is aligned: Web and Flutter both use `/auth/*`, `/auth/members`, `/devices`, `/sync/push`, `/sync/pull`, and `/ws?token=...`.
- Current automated coverage is enough for backend contract and client sync engine confidence: server sync/device contract tests, Flutter sync engine tests, two-browser authenticated API/WebSocket journey, and Flutter Web render smoke.
- Current automated coverage is not yet enough to claim full UI-level parity: Web account/device/sync pages are not clicked end-to-end, Flutter canvas-rendered settings/sync pages are not clicked end-to-end, and cross-client UI refresh is not visually asserted.
- Next verification slice should add stable Flutter Semantics/test hooks, then implement Web UI journey, Flutter UI journey, and Web ↔ Flutter UI refresh assertions.

## Flutter Data Management Slice

Status: Settings / Data Management now has executable import, storage, cleanup, and clear-data paths instead of placeholder-only entries.

Completed:

- JSON/ZIP import preflight now parses Hay!Pet export packages and can write eligible current-pet weight, expense, and event records after explicit confirmation.
- Import conflict safety is deliberately scoped to the current active pet; other pet IDs, missing IDs, and duplicate source IDs are skipped until repository-level multi-pet upsert exists.
- Storage management now includes real media-size indexing for data URI attachments and IO local files, with unknown counts for remote URLs or inaccessible paths.
- Data cleanup now scans empty attachment references, duplicate references, and IO app-document orphan media files.
- Empty attachment cleanup rewrites affected records without deleting the records.
- Orphan media deletion only deletes unreferenced image/video files under the app documents directory.
- Clear local data now executes for the current active pet by deleting weight, expense, and event records after a mode-aware confirmation dialog.
- Added focused tests for JSON/ZIP import parsing and data URI media-size calculation.

Remaining:

- Full-account multi-pet import that preserves source IDs needs repository-level batch upsert APIs.
- True media ZIP embedding still requires a normalized app media storage root instead of path/URL references only.
- UI-level Flutter click automation for Settings / Data Management still needs semantics hooks.

Must become true:

- Local writes for pets, weight records, expense records, event/check-in records, photos, settings, and system audit logs create durable pending changes.
- Pending changes survive app restart until `/api/v1/sync/push` accepts them.
- `/api/v1/sync/pull` results are applied into the correct Flutter repositories, not only counted.
- Pull apply is non-destructive by default and uses backend change metadata plus entity timestamps to avoid overwriting newer local data.
- `/ws?token=...` connects in real account mode, shows connection state, and triggers debounced pull on remote sync events.
- Settings Sync & Backup shows current device, websocket state, pending queue count, last push accepted/rejected/skipped, last pull count/cursor, conflict/skipped counts, per-change push results, backend reject/skip reason labels, and clear error messages.

Recommended execution order:

1. ✅ Add a Flutter pending-change store and change model.
2. 🔄 Wrap pet/weight/expense/event/photo/settings mutations so successful local writes enqueue sync changes. Current coverage: remote-write fallback for pet/weight/expense/event; photo manual changes; settings snapshots.
3. 🔄 Implement sync payload mappers for pet/weight/expense/event/photo/settings.
4. ✅ Replace the current empty `/sync/push` body with real queued changes and remove accepted/skipped changes from the queue.
5. 🔄 Implement pull appliers for pets, weight, expense, event, photos, settings/system audit. Current coverage: IO pet/weight/expense/event/photo Drift cache apply; settings snapshots write SharedPreferences; system audit is applied through event records; Web preview reports skipped because Drift IO storage is unavailable there. Conflict detail UI now shows per-change push result details and rejected queue reasons. Remaining: Flutter UI click-level fixture verification.
6. 🔄 Add websocket realtime client and auto-sync debounce. Current coverage: real `/ws?token=...` transport, ping, `sync_change` debounce pull, Settings status row, reconnect backoff, and self-device event filtering. Browser-origin authenticated WebSocket journey is now automated.
7. ✅ Add tests/smoke flows for sync engine. Current automation: `scripts/smoke-sync-e2e.sh` runs server sync contract pytest, Flutter sync/AI tests, targeted analyze, `git diff --check`; set `HAYPET_RUN_WEB_SMOKE=1` to also build Flutter Web and verify two preview endpoints render `flutter-view`; set `HAYPET_RUN_AUTH_JOURNEY=1` to start a temporary FastAPI backend and run two-browser authenticated sync/WebSocket/payload/conflict assertions.
8. 🔄 Add UI-level interoperability tests. Scope: Web account/device/sync click journey, Flutter settings/sync click journey after Semantics hooks, and cross-client UI refresh assertions for devices, members, settings, records, and media.
