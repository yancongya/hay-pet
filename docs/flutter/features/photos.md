# Flutter Photos Feature Contract

## Goal

Upgrade Flutter Photos from placeholder to a Web-compatible album surface with
mobile-first MD3 interaction and BeeCount-style media browsing.

## Web Behavior To Preserve

Reference:

- `frontend/src/views/PhotosView.vue`
- `frontend/src/stores/photos.ts`
- `frontend/src/components/photo/*`
- `server/src/api/photos.py`
- `server/src/schemas/photo.py`

Flutter must preserve these semantics:

- Photo fields: `id`, `pet_id`, `name`, `url`, `type`, `source`, `record_id`,
  `record_type`, `category`, `tags`, `is_favorite`, `taken_at`, `created_at`.
- Sources: manual uploads and record attachments.
- Filters: source, tags, search text, and month/quarter/year/all time scope.
- Views: grid, timeline, waterfall-style dense grid.
- Actions: upload, favorite/unfavorite, delete manual photos, add/remove tags,
  custom tag management, lightbox preview, and load more pagination.
- API contract: `GET/POST/PUT/DELETE /api/v1/pets/{pet_id}/photos`.

## BeeCount Mobile Alignment

Reference:

- `reference/BeeCount/lib/pages/attachment/attachment_preview_page.dart`
- `reference/BeeCount/lib/services/attachment_service.dart`
- `reference/BeeCount/lib/data/repositories/attachment_repository.dart`

Flutter should copy the mobile hierarchy, not the Web layout:

- Use a compact toolbar and chips instead of a large desktop control stack.
- Use full-screen dark media preview with swipe and zoom behavior.
- Treat record attachments as first-class album media.
- Use local picker/data-url behavior for Web preview until native attachment
  storage and upload services are wired.

## Flutter Implementation

- Model: `flutter/lib/models/photo.dart`
- Repository contract: `flutter/lib/repositories/photo_repository.dart`
- API repository: `flutter/lib/repositories/api_photo_repository.dart`
- Demo/visitor repository: `flutter/lib/repositories/in_memory_photo_repository.dart`
- Provider: `flutter/lib/providers/photo_providers.dart`
- Screen: `flutter/lib/screens/photos/photos_screen.dart`

The provider merges manual/API photos with `unifiedRecordsProvider` attachment
projections so record images appear in the album without a duplicate data model.

## Verification

After changing Photos, run:

- `dart format` on touched Flutter files
- `git diff --check`
- `flutter analyze lib/models/photo.dart lib/providers/photo_providers.dart lib/repositories/photo_repository.dart lib/repositories/api_photo_repository.dart lib/repositories/in_memory_photo_repository.dart lib/repositories/photo_repository_provider.dart lib/screens/photos lib/screens/home/home_screen.dart`
- `flutter build web --debug --pwa-strategy=none --dart-define=HAYPET_DEMO_PREVIEW=true`
