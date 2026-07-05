# Phase 20 Flutter Constraints

This document is the working contract for the Hay!Pet Flutter client.

## Goal

Rebuild the mobile client in Flutter while keeping Hay!Pet backend APIs as the source of truth.

## Reuse Policy

- Use BeeCount as a layout, interaction, and density reference.
- Do not copy BeeCount Vue/Web component code into Flutter.
- Reuse the ideas, not the framework-specific implementation.
- Acceptable reuse:
  - page structure
  - bottom navigation behavior
  - card hierarchy
  - dialog flow
  - icon mapping
  - spacing and density rules
- Not reusable directly:
  - Vue components
  - Ant Design Vue widgets
  - CSS/Tailwind layout code
  - Pinia/Vue Router logic
  - BeeCount backend bindings

## Flutter Implementation Rules

- Flutter UI must call Hay!Pet FastAPI `/api/v1/*` endpoints.
- Web builds must stay browser-safe.
- Local-only data is allowed only as a fallback layer for unauthenticated or offline flow.
- Prefer native Flutter widgets and small composable widgets over large monolithic screens.
- Keep the shell aligned with BeeCount mobile patterns first, then expand feature depth.
- For record creation/editing, follow BeeCount Flutter's transaction editor hierarchy: fullscreen editor, top type switch, category/icon selection first, then numeric/details input, date, notes, and attachments.
- Record entry should use Material 3 page primitives (`Scaffold`, `AppBar`, `SegmentedButton`, Material surfaces) instead of a custom centered dialog.
- Weight records do not use a category grid; the weight unit must come from settings/provider state, not an in-form unit selector.
- Date/time pickers and display text must be localized to the app language. Do not hardcode English picker labels.
- Attachment entry should use BeeCount's empty add-row pattern, then a thumbnail list after files are selected.
- Details/timeline list mode must follow BeeCount's transaction list pattern: render a continuous mixed timeline, derive the current month/quarter/year from visible date groups, and use period controls as jump targets rather than hard date filters.
- Details calendar mode is the scoped month view: show month record markers and the selected day's records.

## Preview Contract

- Do not validate Flutter web UI against a stale `build/web` output.
- Daily Flutter web preview uses `scripts/flutter-dev.ps1` or `scripts/flutter-launch.ps1` on fixed port `5190`.
- Default preview mode is `web-server`, not Chrome debug, so visual checks are not blocked by stale DWDS websocket failures.
- Daily visual preview defaults to demo data through `--dart-define=HAYPET_DEMO_PREVIEW=true`.
- Real account, API, or empty visitor behavior must be checked explicitly with `scripts/flutter-dev.ps1 -RealData`.
- For any visual or layout change, restart the preview or use the matching hot-reload flow before review.
- If the browser shows old UI, assume cache or stale artifacts first.
- Do not use `flutter run -d chrome` as the final proof of a UI change unless you are explicitly debugging hot reload.
- When checking a preview, confirm the served `main.dart.js` timestamp matches the latest build.
- Static acceptance flow remains:
  1. `flutter build web --debug --pwa-strategy=none`
  2. serve the freshly built `flutter/build/web`
  3. hard refresh or open an incognito window

## Required Validation

- `flutter analyze`
- `flutter test`
- `npm run check`
- `python -m pytest`

For focused Flutter record-entry changes, the minimum validation is:

- `dart format` on touched Flutter files
- `git diff --check`
- `flutter analyze lib/widgets/record`

For focused Flutter details/timeline changes, the minimum validation is:

- `dart format` on touched Flutter files
- `git diff --check`
- `flutter analyze lib/screens/details_screen.dart`

## Current Direction

1. Match the web mobile shell in Flutter.
2. Keep bottom navigation and record entry flow consistent.
3. Add feature parity incrementally.
4. Prefer stable patterns over experimental UI churn.
5. Keep data source semantics explicit: `visitor -> local`, `demo -> mock`, `real -> remote/API`.
