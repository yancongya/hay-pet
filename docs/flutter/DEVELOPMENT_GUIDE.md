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

4. Create or update the feature contract before implementation.
   - Reuse existing feature files. New features may use the PowerShell helper
     `scripts/scaffold-flutter-feature.ps1 -Name <feature>` when available.
   - Other platforms create the same contract directly; the helper is optional.

5. Implement with MD3 primitives.
   - Prefer `Scaffold`, `AppBar`, `SegmentedButton`, `NavigationBar`, `Card`/Material surfaces, `TextField`, `FilledButton`, and `TextButton`.
   - Avoid custom pseudo-MD3 controls unless a reusable component already exists.

6. Verify.
   - Run `dart format` on touched Flutter files.
   - Run `git diff --check`.
   - Run a focused `flutter analyze` command for the changed area.
   - For visual acceptance, rebuild/restart the relevant preview only when needed
     under the Build and Cleanup rules in `docs/development-standards.md`.
   - Verify feature behavior with a real backend account unless the change is purely visual.

## Migration Contract Minimum

Each feature contract must contain:

- Feature name and scope.
- Web reference paths.
- BeeCount Flutter reference paths.
- Hay!Pet Flutter files to touch.
- Data source mode behavior: visitor, demo, real.
- Real account acceptance flow and seed/reset requirements.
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

Windows real account Flutter web preview:

```powershell
scripts/flutter-dev.ps1 -Port 5190 -Mode web-server -Restart -RealData
```

macOS/Linux use the SDK command in `flutter/README.md`; no PowerShell
installation is required. Both paths default to real backend accounts.

Visual-only mock preview:

```powershell
scripts/flutter-dev.ps1 -Port 5190 -Mode web-server -Restart -Demo
```

## Data Modes

Read `docs/flutter/DATA_CONTRACT.md` before changing repositories, tab data, empty states, or mock/demo behavior.

- Visual checks use real account data by default; demo requires explicit `-Demo`.
- Feature implementation checks use real account mode by default.
- Real visitor/login checks use `-RealData`.
- Mixed timelines must flow through `unifiedRecordsProvider`.
- API repositories must receive the active `sessionProvider.token`.

## Real Account Development Rules

- Do not mark a feature complete from `demo-token`, mock stores, or generated screenshot data.
- A personal local, shared scenario, or run-scoped CI account is valid when it is authenticated and persisted by the target FastAPI backend.
- Do not require every developer or automated run to mutate one global `dev@haypet.local` account.
- Use one backend instance for Web and Flutter during feature acceptance.
- For cross-client claims, verify both clients report the same authenticated user ID; matching email conventions alone are insufficient.
- Seed or create the data needed for the scenario in the backend account first.
- Verify the same record appears through both Web and Flutter when the feature is cross-platform.
- For config, devices, members, sync, media, import/export, backup, AI, and reports, mock data is only allowed as fallback UI.
- If a page still imports mock data for real mode fallback, document it as technical debt before building on top of it.
