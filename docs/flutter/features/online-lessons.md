# Online Lessons

## Goal

Provide a first-class `网课` destination for audio training. It lists pet-scoped audio assets, plays selected audio, supports loop/timer controls, and writes completed playback sessions into the event timeline as `record_type = online_lesson`. Flutter exposes it as a genuine Navigator subroute, never a bottom tab. The Home-scoped runtime owner remains mounted offstage (not a fifth tab or a second lesson view), preserving the single player, in-process timers, account-bound media use and pending schedule result across route exit/re-entry.

## Home shortcut preference

- Pet profile keeps the unconditional lesson entry. Dashboard, Profile and Settings each push OnlineLessonsPage from their own route; the page has its own AppBar and no main bottom bar. System Back, predictive Back and page Back return to the exact origin; Settings → Profile → lessons returns first to Profile, not Home. The visibility preference is inside the actual lesson page, in the Miuix preference row “首页网课快捷入口”.
- The preference displays or hides only the current pet's Dashboard shortcut. Default is on for parrots and off for other pet types until a user explicitly overrides it. Changing type uses the new type default only when no override exists.
- Visitor/verified account values are device-local SharedPreferences keys scoped by backend/account namespace and pet ID; no server sync fields. Loading/unverified sessions cannot write. A stale session cannot write the next session's namespace.
- Demo sessions use a separate in-memory map keyed by pet ID and bound to the current session auth revision; leaving demo/re-entering or a process restart clears overrides. No storage, account or backup preference is changed by demo shortcut toggles.
- Toggling does not close the lesson destination, replace its player, modify selected audio/tag/loop/timer, interfere with scheduled playback or create/delete lesson records.

## Data Contract

- Audio files are media assets, not pet-config data.
- Pet config only supplies taxonomy label/icon/color for `online_lesson`.
- Real account mode reads/writes through the shared FastAPI API:
  - `POST /api/v1/pets/{pet_id}/media/upload`
  - `GET/POST /api/v1/pets/{pet_id}/photos` with `type = audio`, `category = course_audio`
  - `POST /api/v1/pets/{pet_id}/events` with `record_type = online_lesson`
- Demo/visitor mode may use local in-memory fallback but must keep the same record semantics.
- Playback settings such as loop count and sleep timer are temporary client controls and are not synced as configuration.
- Scheduled start plans are device-local settings. Web persists them in
  `localStorage`; Flutter persists them in `SharedPreferences`. They are not
  written to the backend or synced between devices.
- Android uses `android_alarm_manager_plus` to register an exact, wake-up alarm.
  The alarm callback resolves the saved audio URL and performs device-local
  background playback with the selected loop count and stop timer.
- The schedule row displays a live `HH:mm:ss` countdown. Scheduled settings and
  the latest background result remain device-local and are not synced.
- Web and non-Android platforms retain the in-process timer fallback. Browser
  autoplay policy may still require a prior user gesture. iOS system wake-up
  playback remains a separate native capability.

## Flutter Mapping

- Main shell: `flutter/lib/screens/home/home_screen.dart`
- Main tab order: Home, Details, Insights, Photos (the central Add action is not a tab); lessons are excluded from this order.
- Screen: `flutter/lib/screens/online_lessons/online_lessons_screen.dart`
- Media model/repository: `flutter/lib/models/photo.dart`, `flutter/lib/repositories/photo_repository.dart`
- Playback event model/repository: `flutter/lib/models/event_record.dart`, `flutter/lib/providers/event_providers.dart`

## Account Sync And Durable Media

- The Web catalog consumes the single application-owned account sync connection
  in `useAccountSync.ts`. Photo changes refresh course audio; event changes
  refresh playback statistics. Reconnect and manual sync refresh both, without
  navigating away from the lesson page or creating another socket.
- `onlineLessons.ts` clears its catalog and statistics on identity/session
  changes. Old requests cannot populate the new session, earlier reads cannot
  overwrite confirmed edits/deletes, and a REST result already seen through
  realtime refresh is deduplicated by stable ID.
- Native audio metadata shares the album's `SyncingPhotoRepository` transaction:
  a stable ID, Photo row and complete pending snapshot commit before HTTP.
  Native binary persistence uses the [existing media outbox](photos.md#native-media-foundation),
  not a fictional local URL after an upload error.
- Upload keeps a draft use through picker, bytes and metadata persistence.
  Foreground playback and Android alarm consumers keep per-input protection until
  native stop/dispose succeeds. Player operations are serialized so an old stop
  cannot unload a new source. A failed disposal does not release its protection.
  See the shared [media lifetime contract](../DATA_CONTRACT.md#native-media-lifetime-and-collection-schema-v17).
- Current batch evidence and limitations:
  [Photo sync acceptance](../../verification/2026-11-05-photo-sync.md).
  Browser catalog/foreground playback is not device alarm/background acceptance.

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
  - Select an audio item, set a near-future start time, keep the page/app open,
    and confirm playback starts with the saved loop and stop-timer values.
  - On a physical Android device, grant exact-alarm permission, schedule a
    near-future lesson, background/terminate the UI, and confirm the alarm wakes
    playback and the countdown was visible before leaving the app.

## 2026-07-11 Integration Closure

- Backend media upload now returns `401` for missing auth instead of the FastAPI bearer default `403`.
- Backend CSV export is account-scoped by the user's pets, includes event metadata, and includes media rows with storage key, size, type, tags, and metadata.
- Contract coverage:
  - audio upload + media index + `online_lesson` event metadata
  - unauthenticated upload rejection
  - unsupported upload rejection
  - CSV export containing online lesson audio and playback metadata
- Web events now use the pet-scoped `/pets/{pet_id}/events` API and event labels/colors/icons resolve from pet config instead of mock `EVENT_TYPES`.
- Web online lesson uploads persist `metadata.origin = online_lessons`.
- Flutter online lesson upload uses the created media record returned by the repository, so playback events keep the real `audio_id`.
- Flutter playback cancels old player subscriptions before starting a new session, preventing duplicate event writes.
- Flutter local Drift cache schema version is `5`:
  - `EventRows.metadataJson`
  - `PhotoRows.mimeType`, `sizeBytes`, `durationSeconds`, `storageKey`, `metadataJson`
- Local/demo event repositories preserve `EventDraft.metadata`, so visitor/demo playback statistics do not collapse to zero.

### Verified Commands

- `server/.venv/bin/python -m pytest tests/test_online_lessons_contract.py -q`
- `server/.venv/bin/python -m pytest tests -q`
- `frontend npm run typecheck`
- `flutter dart format` on touched Flutter files
- `flutter analyze` on touched Flutter files

### Remaining Follow-Up

- Android SDK 36/JDK 17 native debug build has passed and produced
  `flutter/build/app/outputs/flutter-apk/app-debug.apk`. A physical-device
  smoke is still required for exact-alarm permission, audio focus, lock-screen,
  background, and terminated-UI behavior against a real backend account.
- Full sync-engine automatic conflict tests for audio media are still separate from this feature contract; this phase confirms REST + local cache + export semantics.

### Home shortcut verification (2026-12-28)

- Windows focused Flutter regression: 33/33 passed (home shell, profile,
  lesson media and schedule contracts). Targeted Flutter analysis: 8 files,
  no issues. Tests verified the actual lesson preference, profile entry,
  demo per-pet/session reset, local account isolation, and uninterrupted
  playback when the shortcut changes.
- Optional real-widget screenshot capture: `HAYPET_LESSON_QA_DIR` writes
  six PNGs showing the preference before/after, profile entry-only and
  Home before/after. Evidence: `output/qa-runtime/lesson-shortcut-20261228/`.
- This is a local widget/provider verification, not a physical Android or
  live backend account acceptance test.

### Subroute and retained runtime verification (2026-12-28)

- Home owns only one runtime; a lesson route mounts the one visible widget view.
  Back navigation does not dispose the player or cancel the schedule. Normal
  Home teardown still stops the player and releases its media use. The
  visible route uses its own context for dialogs, date/time picker and feedback.
- The host publishes a view stamped with the current session object and active
  pet ID. The route displays only a matching view, and audio/event items are
  additionally checked against the active pet. On a pet change, old playback
  and current local timers/selection are detached without deleting the saved
  native schedule for the other pet; a matching pet can restore that schedule.
- Actual Android predictive gesture cancel/commit through the Flutter
  platform back channel, the page Back button and system Back were tested.
  Returning to Dashboard, Profile, Settings, Settings/Profile and the
  previously selected Photos tab preserves the origin. Tag sheet Back closes
  the sheet first. Playback completes after route closure and creates exactly
  one event; hidden active-pet switching stops old playback without a new
  event. The first frame after visible pet switching contains no old audio.
- Final five-file widget/provider verification: 33/33 passed (no font env),
  33/33 in the preceding real-font run, six files analyzed with no issues.
  Evidence: output/qa-runtime/lesson-subroute-20261228/stamp-tests.log,
  final-tests.log and six actual widget PNGs. The screenshot
  demo-lesson-parrot-before.png shows the standalone page header without the
  Home bottom bar. No physical phone, live account, native exact-alarm or APK
  validation is claimed by these tests.