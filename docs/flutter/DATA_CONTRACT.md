# Flutter Data Contract

This document is the source of truth for Flutter data modes and tab-level data flow.

## Modes

| Session mode | Repository source | Web storage | IO storage | Intended use |
| --- | --- | --- | --- | --- |
| `visitor` | `local` | in-memory empty local path | Drift SQLite | Real empty/local behavior without login |
| `demo` | `mock` | seeded in-memory repositories | seeded in-memory repositories | Visual preview and layout acceptance |
| `real` | `remote` | FastAPI API | Drift cache + FastAPI sync | Logged-in account behavior |

Rules:

- `HAYPET_DEMO_PREVIEW=true` forces `demo`.
- `demo-token` and `dev-mock-*` force `demo`.
- Demo guest login must match Web: save `access_token = demo-token` and `demo_username = <display name>`.
- Empty or missing token is `visitor`.
- Any other token is `real`.
- Mock repositories are only valid in `demo`.
- Web `visitor` is intentionally empty and non-persistent until a browser local database is added.
- IO `visitor` is persistent through Drift.
- API repositories must receive the active `sessionProvider.token`; do not instantiate account-mode API clients without a token provider.

## Unified Records

All record tabs and dashboards should consume the same record state:

- `weightStateProvider`
- `expenseStateProvider`
- `eventStateProvider`
- `unifiedRecordsProvider`

`unifiedRecordsProvider` is the only supported cross-tab projection for mixed timelines, recent records, photos attached to records, and insights previews.

Do not build a separate mock timeline inside a screen. If a screen needs visual data, run demo mode instead.

## Empty States

Empty states must explain the active mode:

- Demo mode should not show as empty unless mock seed data is intentionally missing.
- Web visitor mode may be empty after refresh because storage is in-memory.
- Real mode may be empty because the backend account has no data.

For visual acceptance, use:

```powershell
scripts/flutter-dev.ps1 -Port 5190 -Mode web-server -Restart
```

For real visitor/login acceptance, use:

```powershell
scripts/flutter-dev.ps1 -Port 5190 -Mode web-server -Restart -RealData
```

## Feature Checklist

Before adding or changing a Flutter tab:

1. Identify whether the screen is reading `visitor`, `demo`, or `real` data.
2. Use repository providers instead of constructing repositories in widgets.
3. Use `unifiedRecordsProvider` for mixed record lists.
4. Keep empty states mode-aware.
5. Offer the Web-aligned guest demo entry from empty visitor states when the user needs sample data.
6. Run `flutter analyze` for the touched feature area.
