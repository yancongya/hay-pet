# Hay!Pet Flutter Mobile Development Skill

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

- Data source mode must be explicit:
  - `visitor -> local` (Drift on IO, empty browser-safe local path on Web)
  - `demo -> mock` (`InMemory*Repository(seedMock: true)`)
  - `real -> remote/API` (API on Web, API + Drift cache on IO)
- Flutter web visual previews default to demo mode through `HAYPET_DEMO_PREVIEW=true`; this is for visual checking, not final integration proof.
- Mock repositories must only be used for deliberate demo scaffolding, offline placeholder work, or the explicit demo preview flag.
- For feature work that is meant to survive integration, align repositories with the real backend contract first.
- Web and mobile may use different storage layers, but they must share the same API shapes and record semantics.
- If a screen has both mock and real paths, document which one the preview is exercising before changing the UI.
- Do not let stale mock data hide missing integrations.

## MD3 / Component Contract

- If the app is being moved toward Material 3, keep the theme centralized in `ThemeData` and `ColorScheme`.
- Use MD3 widgets intentionally, not piecemeal defaults.
- Preserve BeeCount-aligned density and content order while updating the visual language.
- Repeated taps on filter chips, tabs, or toggles should cancel the active filter when that matches the screen contract.
- Screen headers and content shells should be removed when the target BeeCount screen does not include them.
- If a page still shows stale shell content, inspect the actual widget tree and the active provider chain before assuming the UI failed to rebuild.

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
