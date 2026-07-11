# Flutter Data Contract

This document is the source of truth for Flutter data modes and tab-level data flow.

## Development Principle

The default development and acceptance path is **real account data through the
backend API**. Mock/demo data is no longer a feature-completion signal.

Use real account data for:

- Web and Flutter feature development.
- Cross-device behavior.
- Config center behavior.
- Media, import/export, backup, sync, devices, members, AI, and reports.
- Any test that claims a feature is implemented.

For feature work, Codex may create the needed records in a real backend account before UI verification. This is preferred over relying on mockup data because it exercises API validation, account ownership, metadata persistence, audit behavior, and sync side effects.

Use mock/demo only for:

- Visual layout checks.
- Empty-state screenshots.
- Offline/no-backend fallback checks.
- Fast UI experiments that do not assert data correctness.

## Modes

| Session mode | Repository source | Web storage | IO storage | Intended use |
| --- | --- | --- | --- | --- |
| `visitor` | `local` | in-memory empty local path | Drift SQLite | Real empty/local behavior without login |
| `guest` | `remote` | FastAPI API | Drift cache + FastAPI sync | Fixed backend guest account with resettable sample data |
| `demo` | `mock` | seeded in-memory repositories | seeded in-memory repositories | Visual preview only |
| `real` | `remote` | FastAPI API | Drift cache + FastAPI sync | Logged-in account behavior |

Rules:

- `HAYPET_DEMO_PREVIEW=true` forces `demo`.
- `demo-token` and `dev-mock-*` force `demo`.
- `demo-token` is legacy visual mock mode. New feature work must not use it as an implementation acceptance path.
- Guest experience should move to a fixed backend account, not mock repositories. The guest account must be seeded, resettable, and permission-scoped.
- Empty or missing token is `visitor`.
- Any other token is `real`.
- Mock repositories are only valid in `demo`, and only for visual fallback.
- Web `visitor` is intentionally empty and non-persistent until a browser local database is added.
- IO `visitor` is persistent through Drift.
- API repositories must receive the active `sessionProvider.token`; do not instantiate account-mode API clients without a token provider.

## Real Account Test Accounts

"Real" describes the backend path, not one globally shared username. A real
account is authenticated and persisted by the active FastAPI backend and uses
the real authorization, ownership, API, database, and sync paths.

Choose accounts by environment:

- `dev+<developer>@haypet.local`: preferred personal account on a local backend.
- `dev@haypet.local`: optional single-machine default or manual acceptance account.
- `sync@dev.haypet.local`: resettable shared Web/Flutter synchronization scenario.
- `guest@haypet.local`: resettable guest/sample account that replaces legacy `demo-token` guest behavior over time.
- Unique run-scoped accounts: CI and disposable automated tests.
- bootstrap admin: admin-only checks for config, members, devices, backup, and maintenance.

Create or seed these accounts through the backend API or seed scripts. Do not commit credentials or environment-specific secrets.

Web and Flutter may use different personal accounts during unrelated daily
work. They must use the same backend and authenticated user ID when a test
claims cross-client visibility or synchronization. Each client keeps its own
token storage; shared credentials or tokens must not be committed.

## Unified Records

All record tabs and dashboards should consume the same record state:

- `weightStateProvider`
- `expenseStateProvider`
- `eventStateProvider`
- `unifiedRecordsProvider`

`unifiedRecordsProvider` is the only supported cross-tab projection for mixed timelines, recent records, photos attached to records, and insights previews.

Do not build a separate mock timeline inside a screen. If a screen needs visual data, run demo mode explicitly. If a screen needs feature validation, seed the real or guest backend account.

## Empty States

Empty states must explain the active mode:

- Demo mode should not show as empty unless mock seed data is intentionally missing, but demo emptiness is never a real-data bug.
- Web visitor mode may be empty after refresh because storage is in-memory.
- Real mode may be empty because the backend account has no data.
- Guest mode should show seeded sample data and should be resettable.

For real account development and acceptance, use:

```powershell
scripts/flutter-dev.ps1 -Port 5190 -Mode web-server -Restart -RealData
```

Run Web and Flutter against the same backend when verifying cross-client behavior. Log into the same real account on both clients, create or modify data on one side, and confirm the other side sees the same backend state after refresh/sync/realtime update.

For visual-only mock checks, use:

```powershell
scripts/flutter-dev.ps1 -Port 5190 -Mode web-server -Restart
```

## Feature Checklist

Before adding or changing a Flutter tab:

1. Identify whether the screen is reading `visitor`, `guest`, `demo`, or `real` data.
2. Use repository providers instead of constructing repositories in widgets.
3. Use `unifiedRecordsProvider` for mixed record lists.
4. Keep empty states mode-aware.
5. Offer the Web-aligned guest account entry from empty visitor states when the user needs sample data.
6. For implementation acceptance, create or seed real backend data and verify Web/Flutter against the same account.
7. Run `flutter analyze` for the touched feature area.
