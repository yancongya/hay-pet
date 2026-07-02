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

## Preview Contract

- Do not validate Flutter web UI against a stale `build/web` output.
- For any visual or layout change, rebuild before review.
- Required preview flow:
  1. `flutter build web --debug --pwa-strategy=none`
  2. serve the freshly built `flutter/build/web`
  3. hard refresh or open an incognito window
- If the browser shows old UI, assume cache or stale artifacts first.
- Do not use `flutter run -d chrome` as the final proof of a UI change unless you are explicitly debugging hot reload.
- When checking a preview, confirm the served `main.dart.js` timestamp matches the latest build.
- Prefer fixed-port static preview for acceptance; keep hot reload only for local debugging.

## Required Validation

- `flutter analyze`
- `flutter test`
- `npm run check`
- `python -m pytest`

## Current Direction

1. Match the web mobile shell in Flutter.
2. Keep bottom navigation and record entry flow consistent.
3. Add feature parity incrementally.
4. Prefer stable patterns over experimental UI churn.
