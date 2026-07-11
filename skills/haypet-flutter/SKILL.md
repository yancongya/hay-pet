---
name: haypet-flutter
description: Hay!Pet Flutter implementation skill. Use only for Flutter screens, Riverpod providers, repositories, Drift schema/cache, MD3 mobile UI, Flutter Web preview, or BeeCount Flutter alignment. Pair with haypet-development and read docs/flutter/DATA_CONTRACT.md before changing data modes or mock/demo behavior.
---

# Hay!Pet Flutter Mobile Development Skill

## Routing Note

This is a focused Flutter implementation skill. For global development rules, real-account verification, and cross-client workflow, use `docs/development-standards.md` and `docs/flutter/DATA_CONTRACT.md` as the source of truth.

A real Flutter session may use a personal local, shared scenario, or ephemeral
automation account. For Web/Flutter sync acceptance, both clients must target
the same backend and authenticated user ID; otherwise they are independent
real sessions, not a cross-client proof.

## Overview

Hay!Pet Flutter 移动端开发规范。完全对齐 BeeCount Flutter 架构 (`reference/BeeCount/`)。

## Tech Stack

- **Framework**: Flutter 3.6+ / Dart
- **State Management**: Riverpod (flutter_riverpod)
- **Local DB**: Drift ORM (SQLite) — 对齐 BeeCount 的 v29 schema 模式
- **Charts**: fl_chart
- **HTTP**: dio
- **Navigation**: go_router
- **Platform**: Android + iOS

## Project Structure

```
haypet_mobile/
├── lib/
│   ├── main.dart                    # Entry point
│   ├── app.dart                     # MaterialApp + theme + router
│   ├── database/
│   │   ├── app_database.dart        # Drift database definition
│   │   ├── app_database.g.dart      # Generated
│   │   └── tables/                  # Table definitions
│   ├── models/                      # Data models (aligned with BeeCount entities)
│   │   ├── pet.dart
│   │   ├── weight_record.dart
│   │   ├── expense_record.dart
│   │   ├── event_record.dart
│   │   └── photo.dart
│   ├── providers/                   # Riverpod providers (by feature)
│   │   ├── pet_providers.dart
│   │   ├── weight_providers.dart
│   │   ├── expense_providers.dart
│   │   ├── event_providers.dart
│   │   ├── photo_providers.dart
│   │   └── settings_providers.dart
│   ├── repositories/                # Abstract interfaces
│   │   ├── pet_repository.dart
│   │   ├── weight_repository.dart
│   │   ├── expense_repository.dart
│   │   ├── event_repository.dart
│   │   └── photo_repository.dart
│   ├── services/                    # Business logic
│   │   ├── sync_service.dart
│   │   ├── api_service.dart
│   │   └── image_service.dart
│   ├── screens/                     # Page widgets
│   │   ├── home/
│   │   ├── pet_profile/
│   │   ├── details/
│   │   ├── insights/
│   │   ├── photos/
│   │   ├── settings/
│   │   └── auth/
│   ├── widgets/                     # Reusable components
│   ├── theme/                       # Theme + design tokens
│   ├── l10n/                        # Localization (ARB files)
│   └── utils/
├── pubspec.yaml
├── android/
├── ios/
└── test/
```

## Alignment with BeeCount

### Mandatory References

Before implementing any feature, MUST read the corresponding BeeCount file:

| Hay!Pet Feature | BeeCount Reference Path |
|----------------|------------------------|
| Pet CRUD | `reference/BeeCount/lib/screens/accounts/` |
| Weight tracking | `reference/BeeCount/lib/screens/transactions/` |
| Expense tracking | `reference/BeeCount/lib/screens/transactions/` |
| Event/check-in | `reference/BeeCount/lib/screens/transactions/recurring/` |
| Photos | `reference/BeeCount/lib/screens/media/` |
| Settings | `reference/BeeCount/lib/screens/settings/` |
| Sync | `reference/BeeCount/lib/services/sync/` |
| AI | `reference/BeeCount/lib/screens/ai/` |
| Auth | `reference/BeeCount/lib/screens/auth/` |
| Data models | `reference/BeeCount/lib/models/` |
| DB schema | `reference/BeeCount/lib/database/` |
| Providers | `reference/BeeCount/lib/providers/` |
| Repositories | `reference/BeeCount/lib/repositories/` |

### Scaffold Before Coding

For every non-trivial Flutter feature, create or update a feature contract before implementation:

```powershell
scripts/scaffold-flutter-feature.ps1 -Name feature-name -Title "Feature Name"
```

Then fill:

- `docs/flutter/features/feature-name.md`
- `docs/flutter/COMPONENT_MAP.md`

Do not start by manually recreating Web UI in Flutter. First map Web behavior, BeeCount Flutter hierarchy, data providers, localization requirements, and validation commands.

### Architecture Patterns to Copy

1. **Repository Pattern**: Abstract interface + Drift local implementation
2. **Riverpod Providers**: Feature-scoped, using `StateNotifier` or `AsyncNotifier`
3. **Drift ORM**: Type-safe SQLite with code generation
4. **Sync Layer**: Local change tracking + cursor-based pull + conflict resolution
5. **Edge-to-edge**: `SystemUiOverlayStyle` for immersive status bar

### What NOT to Copy

- Supabase auth (Hay!Pet uses JWT)
- WeChat/Alipay parsers
- Cloud sync backends (use Hay!Pet's existing WebSocket sync)
- Budget features (not applicable)

## API Integration

Flutter app communicates with the same FastAPI backend:

```
Base URL: http://{host}:8080/api/v1/
Auth: JWT Bearer token
```

Shared API endpoints with Vue web frontend. Reference: `server/src/routers/`

## Preview Contract

- Do not validate Flutter web UI against stale `build/web` output.
- Daily preview entrypoint: `scripts/flutter-dev.ps1` or `scripts/flutter-launch.ps1`.
- Default daily preview mode is `web-server` on `http://localhost:5190/`.
- Default daily preview passes `--dart-define=HAYPET_DEMO_PREVIEW=true` so visual checks have demo data.
- Use `scripts/flutter-dev.ps1 -RealData` when verifying real account, visitor, API, or empty-local behavior.
- Use `scripts/flutter-dev.ps1 -Mode chrome` only when Chrome debug/hot reload is specifically needed.
- Static acceptance flow:
  1. `flutter build web --debug --pwa-strategy=none`
  2. serve the freshly built `flutter/build/web`
  3. hard refresh or open an incognito window
- If the browser shows old UI, assume cache or stale artifacts first.
- Do not use `flutter run -d chrome` as the final proof of a UI change unless you are explicitly debugging hot reload.
- When a new preview is started, confirm the served `main.dart.js` timestamp matches the latest build.

## Data Source Contract

- Read `docs/flutter/DATA_CONTRACT.md` before changing repositories, tab data, empty states, or mock/demo behavior.
- Data source mode must be explicit:
  - `visitor -> local` (Drift on IO, empty browser-safe local path on Web)
  - `demo -> mock` (`InMemory*Repository(seedMock: true)`)
  - `real -> remote/API` (API on Web, API + Drift cache on IO)
- Flutter web visual previews default to demo mode through `HAYPET_DEMO_PREVIEW=true`; this is for visual checking, not final integration proof.
- Web-aligned guest demo login uses `access_token = demo-token` plus `demo_username`; Flutter must preserve that contract when offering a visitor-to-demo entry.
- Mock repositories must only be used for deliberate demo scaffolding, offline placeholder work, or the explicit demo preview flag.
- For feature work that is meant to survive integration, align repositories with the real backend contract first.
- Web and mobile may use different storage layers, but they must share the same API shapes and record semantics.
- If a screen has both mock and real paths, document which one the preview is exercising before changing the UI.
- Do not let stale mock data hide missing integrations.
- API repositories must receive the active `sessionProvider.token`; do not instantiate account-mode API clients without a session token provider.
- Cross-tab timelines, recent records, attached-media previews, and insights summaries must use `unifiedRecordsProvider`.

## MD3 / Component Contract

- If the app is being moved toward Material 3, keep the theme centralized in `ThemeData` and `ColorScheme`.
- Use MD3 widgets intentionally, not piecemeal defaults.
- Preserve BeeCount-aligned density and content order while updating the visual language.
- Repeated taps on filter chips, tabs, or toggles should cancel the active filter when that matches the screen contract.
- Screen headers and content shells should be removed when the target BeeCount screen does not include them.
- If a page still shows stale shell content, inspect the actual widget tree and the active provider chain before assuming the UI failed to rebuild.

## Record Entry Contract

Flutter record creation/editing must follow the BeeCount Flutter transaction editor flow unless the user explicitly asks for a different interaction:

- Use a fullscreen editor surface for record entry, not a small centered dialog.
- Use MD3 page structure: `Dialog.fullscreen` or route-level `Scaffold`, `AppBar` with close/save actions, and scrollable content.
- Keep the BeeCount order: top type switch, category/icon selection first for categorized records, then value/details, then date, notes, and attachments.
- Category selection should be a grid of icon buttons, not a dropdown.
- Weight records are the exception to category-first flow: show the weight value input first because there is no category.
- Weight unit must come from settings/provider state. Do not put kg/g/lb switching inside the record entry panel.
- Date/time controls must be localized. Do not hardcode English strings such as `Select Date`, `Cancel`, `Next`, `OK`, or `Select date & time`.
- Attachment controls should follow BeeCount's pattern: an empty add row first, then thumbnail list after files exist. Support photo, gallery image, gallery video, and video recording when platform support is available.
- Avoid mixing legacy hand-built tab chips and MD3 controls in the same editor. Prefer `SegmentedButton`, `AppBar`, `TextField`, `FilledButton`/`TextButton`, and Material surfaces.
- After changing record entry UI, run at least `dart format`, `git diff --check`, and `flutter analyze lib/widgets/record` or explain why a check could not run.

## Details Timeline Contract

Flutter details/timeline screens must preserve Hay!Pet Web record semantics while matching BeeCount list behavior:

- Use `unifiedRecordsProvider` for mixed weight, expense, event, check-in, and system records.
- List mode is a continuous full timeline. Do not hard-filter the list by month, quarter, or year.
- The current month/quarter/year label comes from the visible date group while scrolling.
- Period controls jump to the matching date group in list mode; they only become date scope filters in calendar mode.
- Type, search, and system-log filters are allowed, but they must not break cross-period scrolling.
- Calendar mode is the scoped month view and shows selected-day records.
- Reference BeeCount before changing this UI: `widgets/biz/transaction_list.dart`, `widgets/biz/day_section_header.dart`, `pages/main/home_page.dart`, and `pages/calendar/calendar_page.dart`.
- After changing details UI, run at least `dart format`, `git diff --check`, and `flutter analyze lib/screens/details_screen.dart`.

## Insights Contract

Flutter insights screens must preserve Hay!Pet Web analytics semantics while matching BeeCount analytics hierarchy:

- Read `docs/flutter/features/insights.md` before changing the insights tab.
- Use BeeCount `AnalyticsPage` as the layout source: compact top controls, summary, primary trend, then ranking/breakdown.
- Keep Hay!Pet's business tabs: `体重 / 花费 / 事件`. Do not copy BeeCount income/expense/balance semantics.
- Keep Hay!Pet's period scopes: `月 / 季 / 年 / 全部`; scope changes must filter all visible metrics consistently.
- Use `unifiedRecordsProvider` for cross-type summaries and recent activity, plus type providers for detailed metrics.
- Put derived insight metrics in a provider or pure utility; do not bury statistics calculations inside the screen build method.
- First-pass mobile UI should prioritize one primary trend and one primary breakdown per tab. Web heatmaps, cross-type monthly charts, anomaly cards, and annual report flows can be secondary or deferred.
- Do not reproduce the Web mobile issue where type tabs, report entry, time controls, and share controls wrap into many rows.
- After changing insights UI, run at least `dart format`, `git diff --check`, and `flutter analyze lib/screens/insights lib/widgets/insights`.

## Settings Contract

Flutter settings screens must preserve Hay!Pet Web settings semantics while matching BeeCount mobile settings hierarchy:

- Read `docs/flutter/features/settings.md` before changing settings providers, settings screens, app theme/locale, media limits, or system-log visibility.
- Use BeeCount settings pages as the UI source: grouped mobile list sections, compact rows, switches, and bottom-sheet choices.
- Do not copy the Web Settings card/form stack directly into Flutter.
- Preserve Web settings fields: weight unit, date format, theme, language, media limits, allow video, and show system logs.
- Settings changes must persist through `SharedPreferences` and write best-effort audit records with `recordType: settings_change` and `eventCategory: system`.
- The Details tab must read the persisted system-log visibility setting, not a local page boolean.
- Weight unit changes must update the shared weight provider; the record entry panel must not own a separate unit preference.
- Placeholder rows for data, AI, and developer settings are allowed only until their Web behavior is implemented in Flutter.
- After changing settings UI or providers, run at least `dart format`, `git diff --check`, and `flutter analyze lib/providers/settings_providers.dart lib/screens/settings lib/app.dart lib/screens/details_screen.dart`.

## Development Phases

### Phase 12.1: Project Scaffold + Navigation
- Create Flutter project
- Setup Riverpod + go_router
- Define theme + design tokens (aligned with Hay!Pet web CSS tokens)
- Bottom navigation (3 tabs: Home, Details, Settings)

### Phase 12.2: Pet Profiles
- Pet CRUD with Drift
- Pet list + avatar
- Profile view with cover image
- Pet type/breed/color pickers

### Phase 12.3: Weight Tracking
- Weight record CRUD
- Line chart (fl_chart)
- Weight trend cards
- Unit conversion (g/kg/lb)

### Phase 12.4: Expense Tracking
- Expense record CRUD
- Pie chart + category ranking
- Monthly trend
- Heatmap

### Phase 12.5: Event System + Check-ins
- Event record CRUD
- Check-in task creation
- Check-in flow with streak tracking
- Event type icons + colors

### Phase 12.6: Photos + Album
- Photo grid with tags
- Camera/gallery picker
- Photo preview lightbox
- Favorites

### Phase 12.7: Insights + Sharing
- Insight dashboard (weight/expense/event tabs)
- Time scope selector (month/quarter/year/all)
- Share poster generation
- Annual report

### Phase 12.8: Settings + Sync
- Settings pages (profile, appearance, data, backup)
- WebSocket sync with backend
- Data export/import
- Dark mode + language

### Phase 12.9: Auth + Polish
- Login/register flow
- JWT token management
- Biometric lock
- Platform configs (Android manifest, iOS Info.plist)
- App Store / Play Store preparation

## Design Tokens

Map Hay!Pet web CSS tokens to Flutter theme:

```dart
// Colors
static const primary = Color(0xFFFF8C42);
static const primaryHover = Color(0xFFFFA366);
static const success = Color(0xFF10B981);
static const error = Color(0xFFEF4444);
static const warning = Color(0xFFF59E0B);

// Spacing
static const double xs = 4;
static const double sm = 8;
static const double md = 12;
static const double lg = 16;
static const double xl = 24;
static const double xxl = 32;

// Radius
static const double radiusSm = 8;
static const double radiusMd = 12;
static const double radiusLg = 16;
static const double radiusFull = 999;

// Font
static const String fontFamily = 'ZCOOL KuaiLe';
```

## Anti-Patterns

- ❌ Don't use Provider (use Riverpod)
- ❌ Don't use sqflite directly (use Drift)
- ❌ Don't hardcode colors (use theme tokens)
- ❌ Don't skip repository abstraction
- ❌ Don't import from web frontend (separate codebase)
