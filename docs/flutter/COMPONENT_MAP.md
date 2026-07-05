# Flutter Component Map

This file maps Hay!Pet Web concepts to Flutter components and BeeCount references.

| Feature | Web Source | Flutter Target | BeeCount Flutter Reference | Notes |
|---|---|---|---|---|
| Record entry | `frontend/src/components/record/RecordForm.vue` | `flutter/lib/widgets/record/record_form_dialog.dart` | `reference/BeeCount/lib/pages/transaction/transaction_editor_page.dart`, `reference/BeeCount/lib/widgets/biz/amount_editor_sheet.dart` | Fullscreen editor, type switch, category first, details after. |
| Category grid | `frontend/src/components/record/*Category*` | `flutter/lib/widgets/record/category_icon_widget.dart`, `custom_category_dialog.dart` | `reference/BeeCount/lib/widgets/category/category_selector.dart` | Icon grid, not dropdown. |
| Date/time input | Web native datetime input | `flutter/lib/widgets/record/date_time_picker_widget.dart` | BeeCount wheel/date picker usage in `amount_editor_sheet.dart` | Must be localized. |
| Attachments | Web image/video upload | `flutter/lib/widgets/record/image_upload_widget.dart` | `reference/BeeCount/lib/widgets/biz/attachment_picker.dart` | Empty add row, then thumbnail list. |
| Details records | `frontend/src/views/DetailsView.vue` | `flutter/lib/screens/details_screen.dart` | `reference/BeeCount/lib/widgets/biz/transaction_list.dart`, `reference/BeeCount/lib/widgets/biz/day_section_header.dart`, `reference/BeeCount/lib/pages/main/home_page.dart`, `reference/BeeCount/lib/pages/calendar/calendar_page.dart` | Full mixed timeline, visible-date driven period indicator, fixed period jump controls, filter chips, list/calendar switch, tapping rows opens edit mode. |
| Weight state | Web settings + records stores | `flutter/lib/providers/weight_providers.dart` | BeeCount settings/provider patterns | Unit comes from settings/provider, not form-local switch. |
| Unified records | Web record projection/composables | `flutter/lib/providers/unified_records_provider.dart`, `utils/record_projection.dart` | BeeCount transaction projection/list patterns | One timeline across record types. |
| Photos album | Web photos store/view | `flutter/lib/screens/photos/`, `models/photo.dart` | BeeCount attachment/media pages | Record attachments should sync into album semantics. |
| Settings | `frontend/src/stores/settings.ts` | Flutter settings providers/screens | `reference/BeeCount/lib/pages/settings/` | Owns preferences such as weight unit and locale. |

## Adding a Mapping

When adding a feature:

1. Add one row here before implementation.
2. Link exact Web and BeeCount paths.
3. Name the Flutter target files.
4. Add any data source or localization caveat.
