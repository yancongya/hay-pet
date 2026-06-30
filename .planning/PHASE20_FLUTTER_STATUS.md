# Phase 20 Flutter Status

Updated: 2026-06-29

## Current Status

Phase 20.3 Weight + home shell alignment is complete for the current Flutter slice.

Completed:

- Flutter pet repository now supports FastAPI `/api/v1/pets` GET/POST/PUT/DELETE through `ApiPetRepository`.
- Flutter pet model accepts the current backend response shape. If the backend omits `updated_at`, Flutter falls back to `created_at`.
- IO builds now use `SyncingPetRepository`: no JWT means local Drift only; a JWT session means remote FastAPI first, with remote results cached into Drift.
- Web builds still use `InMemoryPetRepository`, avoiding `dart:ffi` on Chrome.
- Added API and sync tests:
  - `flutter/test/api_pet_repository_test.dart`
  - `flutter/test/syncing_pet_repository_test.dart`

Verification:

- `flutter analyze` passed for `home_screen.dart`, `weight_screen.dart`, and `widget_test.dart`.
- `flutter test` still times out in this environment after the shell refactor, so I did not mark it as re-verified.
- `frontend npm run check` passed.
- `server python -m pytest` passed: 14 tests.

Next:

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
- Updated the widget test to match the new shell labels and avoid settling on an infinite loading spinner.

Verification:

- `flutter analyze` passed.
- `flutter test` passed: 10 tests.
- `frontend npm run check` passed.
- `server python -m pytest` passed: 14 tests.
- Flutter web preview remained available at `http://localhost:5190/` after UI connection.

Next:

- Start Phase 20.4 expenses on top of the new web-like Flutter shell.
