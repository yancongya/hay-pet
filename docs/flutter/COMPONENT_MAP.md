# Flutter Component Map

This file maps Hay!Pet Web concepts to Flutter components and BeeCount references.

| Feature | Web Source | Flutter Target | BeeCount Flutter Reference | Notes |
|---|---|---|---|---|
| Record entry | `frontend/src/components/record/RecordForm.vue` | `flutter/lib/widgets/record/record_form_dialog.dart` | `reference/BeeCount/lib/pages/transaction/transaction_editor_page.dart`, `reference/BeeCount/lib/widgets/biz/amount_editor_sheet.dart` | Fullscreen editor, type switch, category first, details after. |
| Category grid | `frontend/src/components/record/*Category*` | `flutter/lib/widgets/record/category_icon_widget.dart`, `custom_category_dialog.dart` | `reference/BeeCount/lib/widgets/category/category_selector.dart` | Icon grid, not dropdown. |
| Date/time input | Web native datetime input | `flutter/lib/widgets/record/date_time_picker_widget.dart` | BeeCount wheel/date picker usage in `amount_editor_sheet.dart` | Must be localized. |
| Attachments | Web image/video upload | `flutter/lib/widgets/record/image_upload_widget.dart` | `reference/BeeCount/lib/widgets/biz/attachment_picker.dart` | Empty add row, then thumbnail list. |
| Details records | `frontend/src/views/DetailsView.vue` | `flutter/lib/screens/details_screen.dart` | `reference/BeeCount/lib/widgets/biz/transaction_list.dart`, `reference/BeeCount/lib/widgets/biz/day_section_header.dart`, `reference/BeeCount/lib/pages/main/home_page.dart`, `reference/BeeCount/lib/pages/calendar/calendar_page.dart` | Full mixed timeline, visible-date driven period indicator, fixed period jump controls, filter chips, list/calendar switch, tapping rows opens edit mode. |
| Insights analytics | `frontend/src/views/InsightsView.vue`, `frontend/src/components/insights/*`, `frontend/src/components/common/TimeScopeSelector.vue` | `flutter/lib/screens/insights/insights_placeholder.dart`, `flutter/lib/providers/insights_provider.dart`, `flutter/lib/widgets/insights/*` | `reference/BeeCount/lib/pages/main/analytics_page.dart`, `reference/BeeCount/lib/widgets/analytics/analytics_summary.dart`, `reference/BeeCount/lib/widgets/analytics/category_rank_row.dart`, `reference/BeeCount/lib/widgets/charts/line_chart.dart`, `reference/BeeCount/lib/providers/statistics_providers.dart` | BeeCount hierarchy: compact controls, summary, primary trend, ranking/breakdown. Preserve Web weight/expense/event/check-in/share semantics without copying the Web card stack. |
| Weight state | Web settings + records stores | `flutter/lib/providers/weight_providers.dart` | BeeCount settings/provider patterns | Unit comes from settings/provider, not form-local switch. |
| Unified records | Web record projection/composables | `flutter/lib/providers/unified_records_provider.dart`, `utils/record_projection.dart` | BeeCount transaction projection/list patterns | One timeline across record types. |
| Photos album | `frontend/src/views/PhotosView.vue`, `frontend/src/stores/photos.ts`, `frontend/src/components/photo/*`, `server/src/api/photos.py` | `flutter/lib/screens/photos/photos_screen.dart`, `flutter/lib/providers/photo_providers.dart`, `flutter/lib/models/photo.dart`, `flutter/lib/repositories/photo_repository.dart` | `reference/BeeCount/lib/pages/attachment/attachment_preview_page.dart`, `reference/BeeCount/lib/services/attachment_service.dart`, `reference/BeeCount/lib/data/repositories/attachment_repository.dart` | Web semantics: source/tag/search/time filters, grid/timeline/waterfall, upload, favorite, delete, tags, lightbox, load more. Flutter uses MD3 mobile controls and merges record attachments from `unifiedRecordsProvider`. |
| Online lessons | `frontend/src/views/OnlineLessonsView.vue`, `frontend/src/stores/onlineLessons.ts`, `frontend/src/components/library/MediaUpload.vue`, `server/src/api/photos.py`, `server/src/api/events.py` | `flutter/lib/screens/online_lessons/online_lessons_screen.dart`, `flutter/lib/widgets/hay_pet_bottom_bar.dart`, `flutter/lib/models/photo.dart`, `flutter/lib/models/event_record.dart` | `reference/BeeCount/lib/pages/attachment/attachment_preview_page.dart`, `reference/BeeCount/lib/data/repositories/attachment_repository.dart`, `reference/BeeCount/lib/pages/main/mine_page.dart` | Audio is a media asset with `type=audio/category=course_audio`; playback sessions are normal events with `record_type=online_lesson`. Reuse media/event repositories; do not create a separate event table. |
| Settings | `frontend/src/stores/settings.ts`, `frontend/src/views/SettingsView.vue` | `flutter/lib/providers/settings_providers.dart`, `flutter/lib/screens/settings/settings_screen.dart` | `reference/BeeCount/lib/pages/settings/appearance_settings_page.dart`, `language_settings_page.dart`, `data_management_page.dart` | Use BeeCount grouped mobile list hierarchy, preserve Web settings fields, persist system-log visibility, and audit setting changes as `settings_change` system records. |

## Adding a Mapping

When adding a feature:

1. Add one row here before implementation.
2. Link exact Web and BeeCount paths.
3. Name the Flutter target files.
4. Add any data source or localization caveat.
