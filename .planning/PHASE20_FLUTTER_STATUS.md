# Phase 20 Flutter Status

Updated: 2026-07-03

## Current Status

### Constraints

- BeeCount is a layout and interaction reference only.
- Flutter widgets must be native Flutter code and must bind to Hay!Pet backend APIs.
- Do not copy BeeCount Vue/Web components or Vue state logic directly into Flutter.
- Keep the current work focused on shell parity first, then feature depth.

Phase 20.3 Weight + home shell alignment is complete for the current Flutter slice.
Phase 20.3.1 Details tab restoration is complete for the current Flutter slice.
Current focus: continue refining the Details tab shell/content so it no longer exposes overview cards, then move into Phase 20.4 expenses.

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

- Continue with Phase 20.4 expenses.
