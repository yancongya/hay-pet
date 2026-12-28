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

Use these read-only references for mobile hierarchy and interaction; HeyPet's
API, ownership, and media contracts remain authoritative:

- Use a compact toolbar and chips instead of a large desktop control stack.
- Use full-screen dark media preview with swipe and zoom behavior.
- Treat record attachments as first-class album media.
- Use the real media upload path for authenticated validation, including file
  bytes and persisted metadata. A local picker/data-url preview alone cannot
  prove upload, reload persistence, or cross-client media availability.

## Flutter Implementation

- Model: `flutter/lib/models/photo.dart`
- Repository contract: `flutter/lib/repositories/photo_repository.dart`
- API repository: `flutter/lib/repositories/api_photo_repository.dart`
- Demo/visitor repository: `flutter/lib/repositories/in_memory_photo_repository.dart`
- Provider: `flutter/lib/providers/photo_providers.dart`
- Screen: `flutter/lib/screens/photos/photos_screen.dart`

The provider merges manual/API photos with `unifiedRecordsProvider` attachment
projections so record images appear in the album without a duplicate data model.

### Unified album media entry

- The upload sheet offers one album entry (相册) for photos and videos. It uses
  the installed image picker single mixed-media gallery; when the account
  disables video, it launches the image-only gallery instead.
- Camera photo and video recording remain distinct capture actions. The
  existing recording duration, image sizing, permission and byte limits apply.
- Record attachment forms use the same single album label and mixed multi-
  selection within the remaining count, switching to single-selection at
  one remaining slot. All picked files are checked before the first upload.
- File classification reads a bounded header and recognizes common image/video
  signatures before metadata/extension fallback. Mislabeled recognized content,
  empty files and identified audio are rejected. Full server content validation
  remains authoritative. Account/pet/session checks, draft lifetime, upload
  failure and cancellation semantics stay unchanged. Profile avatar and cover
  remain image-only uses.
  Demo manual album retains only the session-local picker URL for actual
  preview, never uploads bytes and clears the item when demo mode exits.

- Focused Windows widget/provider verification: 105/105 tests passed
  (record upload, album, media settings, record form, demo sandbox); seven
  targeted files analyzed with no issues. Four actual source-sheet screenshots
  and test log: output/qa-runtime/unified-album-20261228/.
  This does not claim physical Android picker or production-server acceptance.
### Compact Album Toolbar

- Align with the Details and Insights toolbars: a compact title/count and
  upload/tag-management row, a date range and action row, and a three-option
  source selector. Persistent targets are at least 48 logical pixels; source
  labels and the period fit without horizontal scrolling.
- The date menu selects month/quarter/year/all and explicitly jumps to the
  newest album month. Previous/next move one full selected period, not a month
  when in quarterly mode. The all-time range disables period navigation;
  changing the period resets pagination, and audio-only lesson rows cannot
  determine the latest album date.
- Search is opened on demand and closing it clears the active query. The tune
  menu contains grid/timeline/waterfall and tag filters, with a selected-tag
  count badge and a clear action. Tag selection remains multi-select and
  uses the same taxonomy/counts and provider filtering as the existing album.
  The tag sheet presents labels in a vertically scrollable checkbox list.
- The summary shows total, current month, videos and favorites at normal
  text sizes; larger text retains a concise total and the full statistics
  dialog remains accessible from the title at any size. Large-text media
  thumbnails show one badge to leave room for the favorite control, with
  complete tag access in the preview.
- An empty filtered result states that no photo matches the current filters,
  rather than claiming the album itself contains no photos.

The widget regression includes 320 logical-pixel light/dark layouts at 1x/2x
text scale and 390-pixel light/dark layouts at 1x, measuring toolbar height,
equal-height source segments, hit targets and visibility of the first media
tile. The interaction regression exercises search, source, tag, view and
date controls against the actual PhotoNotifier state.

Optional fixture screenshots and measured geometry can be retained by setting
HAYPET_ALBUM_QA_DIR when running the focused tests below. For readable fixture
captures, HAYPET_ALBUM_QA_FONT and HAYPET_ALBUM_QA_ICON_FONT optionally point to
a local CJK font and the Flutter SDK MaterialIcons font. These captures
use synthetic widget-test data, not authenticated Android device or
cross-client evidence.

```bash
(cd flutter && flutter test test/photos_screen_test.dart test/photo_state_test.dart)
```

### Album Consistency

- The existing media catalog also serves lessons. Keep audio in that catalog,
  but exclude it from album tiles, filters and photo/video summary counts.
- Resolve private tag IDs and legacy names before system IDs/aliases through
  the shared resolver. Disabled private tags remain readable on existing media;
  only enabled tags are offered for new selection. Count each resolved tag once
  per media item. Fixed source tags cannot be removed through the album.
- Persist favorite, tag and deletion actions through the existing repository;
  API failure must preserve displayed state and present a retryable error.
- Reconcile attachments after edits/deletion and prefer persisted media IDs over
  temporary projections for the same record and URL. Refreshes and older account
  requests must not append stale entries or overwrite the newly selected pet.
- Keep filter labels fully measurable on narrow screens. A dark fullscreen
  preview reflects completed mutations while open; deletion requires confirmation.

### Native Durable Writes

The native account repository owns photo outbox writes, not `PhotoNotifier`.
Pending metadata and its business row must share the account's existing Drift
transaction. Repository methods cover album and course-audio consumers alike;
confirmed REST updates/deletes do not generate a second UI-owned queued change.

Manual/course creation first commits a stable photo ID and complete snapshot,
then uses the existing sync engine's creation gate. A lost response or failed
acknowledgement retains that identity and presents the existing saved-but-not-
confirmed warning. Definitive create rejection may roll back only the unchanged
new local snapshot/queue item. Stale-account completions never publish to the
replacement session.

Backend photo pushes must project into the existing Photo catalog with owner,
LWW, tombstone and exact-request receipt checks before acknowledgement. A log-
only success is not synchronization. Record attachments retain their server
canonical identity; unregistered projections cannot be fabricated offline or
deleted through the album. Native binary writes now use the media-outbox
integration below; Web still requires a durable server URL. No mode may return
a fictional `local://` success after discarding bytes.

Photo timestamps use the shared UTC parser before local display. REST changes
advance beyond both the row and highest history version; exact receipts never
replay a prior request after a later edit or delete. A missing historical
log-only projection stays pending for explicit reconciliation, not auto-restore.

Evidence and the field-level matrix are in the
[photo synchronization acceptance](../../verification/2026-11-05-photo-sync.md).
Native file-database tests are not native UI or physical-device acceptance.

### Retryable Binary Transfer

P1 transfer prerequisite, separate from offline record persistence:

- `POST /pets/{pet_id}/media/upload-sessions` accepts an optional pair of
  `upload_key` and `sha256` (lowercase SHA-256 hex). The key is scoped to the
  authenticated account and pet, and binds filename, content type, input size
  and input hash. Exact retries return the same session; changed input is a
  conflict. Legacy unkeyed clients remain supported.
- Keyed sessions have a fixed chunk layout. Received indices are bounded by
  the declared input size; same-byte chunk retries succeed, different bytes
  conflict. A partial write cannot appear as a received chunk. Completion
  checks the input length and SHA-256 before running the existing media pipeline.
- Create/GET return `id`, `state` (`uploading` or `completed`), `chunk_size`,
  `received`, `upload_key`, `size_bytes`, `sha256` and the completed `result`
  when available. Repeat completion returns the identical durable result,
  including `input_sha256` and `stored_sha256`. These hashes may differ because
  the image pipeline can transform bytes. Publishing files and persisting the
  receipt must recover after restart without allocating another media identity.
- Session replay still requires current pet ownership. Deleting a pet cannot
  be bypassed by its old upload key. Completed receipts remain available while
  their session and published files exist; no implicit expiry is introduced.
  Missing published files must fail explicitly, not return a stale success.
- Flutter large-file uploads bind a pending task key to the pet, filename, size
  and input hash, validate the returned session/receipt, and resume only missing
  chunks. A caller-supplied key can resume across repository restarts; default
  keys are retained only in that repository until success or definitive refusal.
  A new upload after success gets a new key, so deleting/cleaning old media does
  not block intentionally uploading that file again. App-restart key persistence
  is provided by the native media foundation below, not this adapter. Small-file
  multipart and existing Web uploads remain compatible, but are not claimed as
  crash-durable binary queues.
- Native producers and the existing outbox use the integration below.
  Cleanup/reference accounting and native-device acceptance remain separate.

### Native Media Foundation

Foundation accepted within the [2026-11-06 verification scope](../../verification/2026-11-06-native-media-index.md).
These storage APIs alone do not prove complete offline synchronization or
native UI acceptance. Production wiring is described separately below.
The later schema-v17 [media lifetime contract](../DATA_CONTRACT.md#native-media-lifetime-and-collection-schema-v17)
adds draft/playback protection and recoverable local collection. Album selection,
upload and metadata save share one use; video holds its own until decoder disposal.

- Source anchors: Web `frontend/src/api/media.ts`, backend upload sessions,
  Flutter `NativeMediaStore` / `nativeMediaStoreProvider`, and the shared
  `MediaAccessService`. BeeCount `services/attachment_service.dart` supplies
  the structural local-file/index pattern, not HeyPet ownership or retry rules.
- Schema v16 adds an account-bound media index and namespace marker in the
  existing Drift database. Files live in the application's documents directory
  under `haypet_media/<account namespace>/`; filenames are generated locally.
  A reference is `local-media://<namespace>/<uuid without dashes>.<extension>`,
  never a filesystem path or a transferable server URL.
- Save bytes with flush and same-directory rename before committing the index.
  A failed or uncertain database commit must not delete possibly committed
  bytes. A confirmed rollback may remove only files owned by that attempt.
  This is crash-recovery design, not a claim of hardware power-loss durability.
- Persist original name, media type/MIME, input byte count/hash, a unique task
  key and the validated canonical upload receipt. Reopen/retry uses that key;
  a new save gets a new key even for identical content. Server-transformed
  bytes have separate size/hash metadata and do not replace the original file.
  Upload revalidates even a persisted receipt through the keyed session so
  remote deletion/cleanup cannot be hidden by a cached success. Scalar receipt
  fields compare independently of JSON object order; changed values are denied.
- Reads verify account, exact reference, regular-file path, length and SHA-256.
  Indexed canonical URLs can resolve to the original locally owned bytes;
  unindexed canonical URLs fall through to private remote reads. Missing or
  corrupt indexed files fail explicitly instead of switching accounts or URLs.
  Reads remain possible for a preserved deleted pet; staging/uploading requires
  a writable pet. Captured-session checks surround every asynchronous boundary.
- Web rejects managed-local references. Native images, video/audio and alarm
  reads use the shared resolver, not filesystem logic in widgets. Backend REST
  and sync reject newly supplied device-only references, preserving unchanged
  historical fields on unrelated edits/deletion.
- Visitor files use a separate local namespace; unverified/demo account scopes
  cannot use the store. No general remote download cache, automatic eviction,
  orphan cleanup, storage-stat UI or app export is introduced by this batch.
  Those operations must protect pending/outbox and preserved-pet references.
- Acceptance: real temporary files and file-backed Drift reopen, corruption,
  namespace/session changes, failed/uncertain commits, stable-key lost-response
  transfer with an isolated backend account, plus shared resolver tests. This
  is not Web/Flutter UI, background execution or physical-device acceptance.

### Native Media Outbox Integration

- `SyncingPhotoRepository.uploadMedia` and visitor `DriftPhotoRepository` stage
  actual input files/index entries first. Native account uploads use the same
  account database and namespace as photo/outbox storage. Retryable transport
  and 500/502/503/504 failures may return a readable indexed reference; auth,
  permission, malformed receipt and session failures still fail explicitly.
  Staging alone creates no business row or second queue.
- Existing photo/course producers and the shared record attachment picker
  accept only verified local references. Weight/expense/event updates with
  local media join the existing queue instead of sending device URLs by REST.
  Pet avatar/cover producers retain their separate server-first upload path.
- `SyncEngine` confirms the pending pet before uploads, then confirms a pending
  lesson photo before its `online_lesson.metadata.audio_id` event. A selected
  child includes only its dependencies. Failed media does not stop unrelated
  ready records or fabricate a server rejection for an unsent dependent.
- `NativeMediaSync` validates every source against the account/pet index,
  uploads outside database/cache gates, then rechecks the exact row, outbox,
  ownership and session. A single transaction maps known media slots and
  processed photo metadata in the business row and exact outbox snapshot.
  IDs, microsecond versions, user metadata and newer edits remain intact.
- Upload/commit response loss reuses persisted keys and receipts. A mapped
  business snapshot retries without another binary transfer. Failed preparation
  keeps the queue, files and localized `deferred` result. If a create cannot
  safely roll back after mapping, it returns `SavedRecordCreation` with the
  durable ID instead of inviting a duplicate create.
- Sync request success is not all-record success. The settings page reports
  remaining changes, deferred media and rejected rows after pull; unrelated
  incoming records may still be pulled. A later successful retry clears the
  pending result. Narrow-screen widget coverage is not device UI acceptance.
- Preserved deleted-pet recovery accepts plan v2 with bound namespace/owner,
  index-proven source pet and verified input hash. Restoration keys derive
  from the persisted plan/source/target; retries revalidate receipts and retain
  the original snapshot on failure. Canonical-only v1 jobs remain compatible;
  older clients cannot execute local-media v2 jobs. Restored target download
  caching, orphan cleanup and storage accounting still require later work.

Evidence: [media outbox verification](../../verification/2026-11-06-native-media-outbox.md).
This does not establish background scheduling, native pickers/permissions,
Web/Flutter UI interoperability, or full native-device offline behavior.

### Realtime Refresh

- Web owns one account connection in `App.vue` through
  `composables/useAccountSync.ts`; page navigation does not create additional
  connections or stop album updates. The current album refresh action consumes
  that same owner. Legacy `SyncView.vue` is not a routed acceptance surface.
  The WebSocket uses the
  configured API origin, with the same-origin Vite `/ws` proxy as a local fallback.
- Existing `photo` and `user_tag` notifications refresh their existing stores.
  Record notifications also refresh attachment photos. Bursts are coalesced,
  a change during a request schedules a trailing refresh, and reconnect loads
  current snapshots. No second photo catalog is maintained by the socket layer.
- Flutter's saved auto-sync preference must initialize at application startup,
  without requiring a visit to settings. Pulling a photo change must refresh the
  current photo notifier after applying the existing native cache contract;
  the Web no-op Drift applier alone is not a visible data update.
- Account changes cancel queued work and prevent older results, errors and
  cursors from changing the active session. Keep filters and selected media
  identity when updating an open preview; close it when that item is deleted.
- Realtime acceptance must leave both clients open. Manual reload/navigation
  readback remains a separate persistence check and cannot substitute for
  notification-driven updates. Existing backend change streams are prerequisites;
  record REST routes without change notifications need their own follow-up.

### Video Preview

- Album lightbox and record attachment preview share
  `flutter/lib/widgets/common/media_video_player.dart` and the official
  `video_player` platform plugin; thumbnails never initialize a player.
- Album type/MIME metadata is authoritative. URL fallback inspects only the URI
  path, not a query suffix; uploaded videos retain their durable backend URL.
- Previews open paused, with play/pause/replay, seek, elapsed/duration, mute,
  loading and retryable localized error states. Close, page change, source
  change and app backgrounding stop playback and release unused controllers.
- The album toolbar, bounded media area and scrollable metadata footer do not
  overlap playback controls. The fullscreen preview uses the existing dark
  theme for metadata controls even when opened from a light page; closing it
  must not change the page theme. Image zoom and gallery swipe remain available.
- Browser verification must upload a playable video through an actual picker,
  read it back on both clients and verify decoded dimensions/advancing playback.
  Mock platform tests prove controller lifecycle only, not native codecs,
  permissions, camera recording or background audio.

## Verification

Use `docs/development-standards.md`, `docs/flutter/DATA_CONTRACT.md`, and
`skills/haypet-check/SKILL.md`. Real backend account data is the default;
demo/mock is an explicitly marked visual fallback, not feature acceptance.

After changing Photos, format only the touched Dart files. Run these commands
from the repository root, with the Flutter SDK and dependencies available:

```bash
(cd flutter && flutter analyze lib/models/photo.dart lib/providers/photo_providers.dart lib/repositories/photo_repository.dart lib/repositories/api_photo_repository.dart lib/repositories/in_memory_photo_repository.dart lib/repositories/photo_repository_provider.dart lib/screens/photos lib/screens/home/home_screen.dart)
bash scripts/run-flutter-test.sh test/api_photo_repository_test.dart
(cd flutter && flutter build web --debug --dart-define=HAYPET_DEMO_PREVIEW=false)
git diff --check
```

For live preview, use the platform-specific real-data entry in `flutter/README.md`.
A real-mode build alone is not authentication or persistence evidence:

1. Confirm the backend origin and authenticated user ID on Web and Flutter.
2. Prepare an isolated real account with manual photos, record attachments, and
   private tags through the API; include an empty account/state case.
3. Exercise upload through the UI and check stored bytes/URLs and metadata.
   Verify favorite, tag edits, manual-photo deletion, filters, views, preview,
   and pagination against backend state after refresh and relogin.
4. Confirm the other client sees the same account's changes. Keep system source
   tags read-only and private tags account-scoped per
   `docs/flutter/features/user-tags-sync.md`; check another account cannot
   access the media or private tags.
5. Check loading, empty, failure, and permission states without silently
   substituting demo data. Keep record attachment projections free of duplicates.

Record automated, real-account, cross-client, and visual evidence separately.
Web picker/preview results do not prove Android/iOS permissions, native file
storage, or device media behavior; use `docs/flutter/TESTING_PLATFORMS.md` and
mark any untested native behavior as unverified.
