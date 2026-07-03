# Flutter Feature Contract: Record Entry

## Scope

Create and edit Hay!Pet records in Flutter:

- Weight
- Expense
- Event
- Check-in task
- Attachments: photo, gallery image, gallery video, recorded video

## Web References

- `frontend/src/components/record/RecordForm.vue`
- `frontend/src/composables/useRecordForm.ts`
- `frontend/src/stores/weight.ts`
- `frontend/src/stores/expenses.ts`
- `frontend/src/stores/events.ts`
- `frontend/src/stores/photos.ts`
- `frontend/src/stores/settings.ts`

## BeeCount Flutter References

- `reference/BeeCount/lib/pages/transaction/transaction_editor_page.dart`
- `reference/BeeCount/lib/widgets/category/category_selector.dart`
- `reference/BeeCount/lib/widgets/biz/amount_editor_sheet.dart`
- `reference/BeeCount/lib/widgets/biz/attachment_picker.dart`
- `reference/BeeCount/lib/pages/transaction/recurring_transaction_edit_page.dart`

## Flutter Targets

- `flutter/lib/widgets/record/record_form_dialog.dart`
- `flutter/lib/widgets/record/date_time_picker_widget.dart`
- `flutter/lib/widgets/record/image_upload_widget.dart`
- `flutter/lib/widgets/record/custom_category_dialog.dart`
- `flutter/lib/providers/record_form_provider.dart`
- `flutter/lib/providers/weight_providers.dart`
- `flutter/lib/providers/expense_providers.dart`
- `flutter/lib/providers/event_providers.dart`

## UI Contract

Record entry must use a fullscreen MD3 editor:

1. AppBar
   - Close on the left.
   - Save/update on the right.

2. Type switch
   - Use `SegmentedButton`.
   - Editing locks the type.

3. Category section
   - Expense and event use icon grid first.
   - Weight skips category.

4. Value/details section
   - Weight: large value input with provider/settings unit suffix.
   - Expense: large amount input.
   - Event: task mode and recurrence controls.

5. Shared metadata
   - Date/time picker.
   - Notes.
   - Attachments.

6. Attachments
   - Empty state is one add row.
   - Existing media is a thumbnail list.
   - Include photo, gallery image, gallery video, and video recording entries.

## Data Contract

- Visitor mode uses local storage path.
- Demo mode uses mock repositories only when explicitly enabled.
- Real mode uses backend API contracts.
- Weight stores canonical grams, even when the display unit is kg/lb.
- Form unit selection is forbidden; use provider/settings.
- Event recurrence uses `recurrenceType`, `recurrenceInterval`, `reminderTime`, and `nextDueDate` semantics.

## Localization Contract

- No user-facing English in the Chinese UI.
- Date/time picker labels must be localized.
- Common forbidden strings:
  - `Select Date`
  - `Select Time`
  - `Select date & time`
  - `Cancel`
  - `Next`
  - `OK`
  - `Save`
  - `Update`

## Validation

Minimum checks for this feature:

```powershell
F:\dev\flutter-sdk\flutter\bin\cache\dart-sdk\bin\dart.exe format flutter/lib/widgets/record
git diff --check
F:\dev\flutter-sdk\flutter\bin\flutter.bat analyze lib/widgets/record
```

Preview:

```powershell
scripts/flutter-dev.ps1 -Port 5190 -Mode web-server -Restart
```

## Non-Goals

- Do not add a new backend media model in this UI-only contract.
- Do not change record API paths without a separate backend contract.
- Do not copy BeeCount business logic for accounting-specific ledgers/accounts.
