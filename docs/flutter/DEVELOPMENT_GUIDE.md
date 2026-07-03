# Flutter Development Guide

This guide exists to stop ad-hoc Flutter rewrites. Every non-trivial Flutter feature must start from a migration contract, not from direct UI coding.

## Required Flow

1. Identify the Web source of truth.
   - List the Vue component, store, composable, API client, and route.
   - Record the user-facing behavior that must be preserved.

2. Identify the BeeCount Flutter reference.
   - Read the matching files under `reference/BeeCount/lib/`.
   - Copy hierarchy, interaction order, and density, not business logic that does not apply to Hay!Pet.

3. Write a feature contract.
   - Use `docs/flutter/features/<feature>.md`.
   - Include data sources, provider contracts, UI order, localization requirements, and validation.

4. Scaffold before implementation.
   - Run `scripts/scaffold-flutter-feature.ps1 -Name <feature>`.
   - Fill the generated feature contract before writing production code.

5. Implement with MD3 primitives.
   - Prefer `Scaffold`, `AppBar`, `SegmentedButton`, `NavigationBar`, `Card`/Material surfaces, `TextField`, `FilledButton`, and `TextButton`.
   - Avoid custom pseudo-MD3 controls unless a reusable component already exists.

6. Verify.
   - Run `dart format` on touched Flutter files.
   - Run `git diff --check`.
   - Run a focused `flutter analyze` command for the changed area.
   - Restart the 5190 preview for visual changes.

## Migration Contract Minimum

Each feature contract must contain:

- Feature name and scope.
- Web reference paths.
- BeeCount Flutter reference paths.
- Hay!Pet Flutter files to touch.
- Data source mode behavior: visitor, demo, real.
- Provider/repository/API contracts.
- UI hierarchy and interaction order.
- Localization checklist.
- Validation checklist.
- Explicit non-goals.

## Record Entry Hard Rules

Record creation/editing has already caused repeated rework. Keep these constraints fixed:

- Use fullscreen editor UX, not a small centered dialog.
- Use MD3 page structure: `Dialog.fullscreen` or route-level `Scaffold`, `AppBar`, scrollable content, and Material surfaces.
- Follow BeeCount order: type switch, category/icon grid for categorized records, value/details, date/time, notes, attachments.
- Weight has no category and must read unit from provider/settings.
- Date/time picker text must be localized.
- Attachments use an empty add row, then thumbnail list after files exist.

## Preview

Daily Flutter web preview:

```powershell
scripts/flutter-dev.ps1 -Port 5190 -Mode web-server -Restart
```

Real data check:

```powershell
scripts/flutter-dev.ps1 -Port 5190 -Mode web-server -Restart -RealData
```

## Data Modes

Read `docs/flutter/DATA_CONTRACT.md` before changing repositories, tab data, empty states, or mock/demo behavior.

- Visual checks use demo mode by default.
- Real visitor/login checks use `-RealData`.
- Mixed timelines must flow through `unifiedRecordsProvider`.
- API repositories must receive the active `sessionProvider.token`.
