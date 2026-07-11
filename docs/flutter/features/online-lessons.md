# Online Lessons

## Goal

Add a first-class `网课` tab for audio training. The tab lists pet-scoped audio assets, plays selected audio, supports loop/timer controls, and writes completed playback sessions into the event timeline as `record_type = online_lesson`.

## Data Contract

- Audio files are media assets, not pet-config data.
- Pet config only supplies taxonomy label/icon/color for `online_lesson`.
- Real account mode reads/writes through the shared FastAPI API:
  - `POST /api/v1/pets/{pet_id}/media/upload`
  - `GET/POST /api/v1/pets/{pet_id}/photos` with `type = audio`, `category = course_audio`
  - `POST /api/v1/pets/{pet_id}/events` with `record_type = online_lesson`
- Demo/visitor mode may use local in-memory fallback but must keep the same record semantics.
- Playback settings such as loop count and sleep timer are temporary client controls and are not synced as configuration.

## Flutter Mapping

- Main shell: `flutter/lib/screens/home/home_screen.dart`
- Bottom tab: `flutter/lib/widgets/hay_pet_bottom_bar.dart`
- Screen: `flutter/lib/screens/online_lessons/online_lessons_screen.dart`
- Media model/repository: `flutter/lib/models/photo.dart`, `flutter/lib/repositories/photo_repository.dart`
- Playback event model/repository: `flutter/lib/models/event_record.dart`, `flutter/lib/providers/event_providers.dart`

## BeeCount Reference

- `reference/BeeCount/lib/pages/main/mine_page.dart`
- `reference/BeeCount/lib/pages/attachment/attachment_preview_page.dart`
- `reference/BeeCount/lib/data/repositories/attachment_repository.dart`

## Verification

- `dart format` touched Flutter files.
- `flutter analyze` touched Flutter screen/provider/model/repository files.
- Manual smoke:
  - Open Flutter preview.
  - Switch to `网课`.
  - Upload/select audio.
  - Play or record a session.
  - Confirm the session appears in event/detail data as `online_lesson`.
