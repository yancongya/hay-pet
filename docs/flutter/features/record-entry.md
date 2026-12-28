# Flutter Feature Contract: Record Entry

## Scope

Create and edit HeyPet records in Flutter:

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

Record entry uses a BeeCount-style fullscreen composer with a bottom detail
panel:

1. Header
   - Top row contains `Weight / Expense / Event` tabs and cancel.
   - Editing locks the type.
   - Header remains clickable when expense/event detail panels are open.

2. Flow depth
   - Keep record creation to two layers: type tab -> type-specific composer ->
     final detail panel.
   - Do not add secondary list pages for weight.
   - Do not add a separate check-in task card that creates a third navigation
     level.

3. Weight
   - Selecting the Weight tab directly shows the bottom detail panel.
   - Weight has no secondary entry tile.
   - The panel includes value display, note, date/time, attachments, number pad,
     and completion action.

4. Expense
   - Expense uses an icon category grid first.
   - Selecting a category opens the bottom detail panel with amount, note,
     date/time, attachments, number pad, and completion action.

5. Event
   - Event tab shows task mode and category in the same layer.
   - `Normal Event / Check-in Task` is a first-level mode switch within the
     Event tab.
   - Check-in task recurrence controls expand in the same Event tab layer.
   - Selecting an event category opens the final detail panel.
   - The final event detail panel focuses on note, date/time, attachments, and
     completion; it must not repeat task mode or recurrence controls.

6. Shared metadata
   - Date/time picker.
   - Notes.
   - Attachments.

7. Attachments
   - Empty state is one add row.
   - Existing media is a thumbnail list.
   - Include photo, gallery image, gallery video, and video recording entries.
   - Real-account selections upload bytes before saving record URLs. Image zoom
     uses the shared media resolver; video preview reuses the album's
     `MediaVideoPlayer`, with paused entry, seek, mute, localized retry and
     close/background/route-change cleanup. See `photos.md` for playback scope.
   - The editor owns one draft media use until save/cancel and admitted work end;
     attachment panels borrow it rather than ending protection when hidden.
     Account/pet changes reject old drafts. Native persistence/collection rules:
     [media lifetime](../DATA_CONTRACT.md#native-media-lifetime-and-collection-schema-v17).

8. Localization and layout
   - Date/time controls must use Chinese labels and compact mobile-friendly
     layout.
   - The composer must avoid overflow on a 412px wide mobile web viewport.
   - Blank areas in category pages must not navigate to detail pages.

## Data Contract

- Visitor mode uses local storage path.
- Demo mode explicitly selects seeded session-local in-memory repositories.
  The same editor supports create/update/delete for weights, expenses and
  events/check-ins; demo changes are volatile, are discarded upon exit or
  process restart, and never write the visitor/real account stores or sync
  queues. Native media draft protection is not instantiated in demo, which
  uses the session-checked ephemeral MediaUse fallback. No fake success for
  unavailable actual account actions. The dashboard's latest weight consumes
  all records for its active pet, not the chart's selected range.
- Real mode uses backend API contracts.
- New and explicitly changed weights are written as grams with `unit: g`.
  Convert historical `weight` and `unit` pairs once for calculations, using
  1000 g/kg and 453.59237 g/lb. Keep the original pair for metadata-only
  edits, even if the display precision is lower. Never infer a unit from
  magnitude or rewrite old records during reads. The input unit is fixed
  for the lifetime of the open form.
- Form unit selection is forbidden; use provider/settings.
- Event recurrence uses `recurrenceType`, `recurrenceInterval`, `reminderTime`, and `nextDueDate` semantics.
- The event content editor edits `description`; it must not substitute a
  separate `notes` value or erase hidden playback `metadata`. Existing system
  and check-in record categories survive an ordinary content edit. Check-in
  statistics and parent/date identity are omitted unless explicitly changed.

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

```bash
dart format flutter/lib/widgets/record
git diff --check
(cd flutter && flutter analyze lib/widgets/record)
```

Preview: use the platform-specific real-account command in `flutter/README.md`.

## Non-Goals

- Do not add a new backend media model in this UI-only contract.
- Do not change record API paths without a separate backend contract.
- Do not copy BeeCount business logic for accounting-specific ledgers/accounts.

## Related Details Timeline Contract

Record entry must remain compatible with the Flutter details timeline:

- Details uses `unifiedRecordsProvider` as the mixed source for weight,
  expense, event, check-in, and system records.
- List mode is a full timeline. The active month/quarter/year label is a
  visible-position indicator and jump target, not a hard date filter.
- Date group visibility updates the active period, following BeeCount
  `TransactionList` + `DaySectionHeader` behavior.
- Filter chips narrow record type and search/system-log visibility, but should
  not break continuous cross-month scrolling in list mode.
- Calendar mode is the scoped mode: it shows the selected month and the selected
  day's records, following BeeCount `CalendarPage` behavior.
### Details timeline navigation

Explicit period buttons and month/quarter/year/all selection anchor a lazy timeline at the requested date range, including an explicit empty period marker when that range contains no records. Adjacent date groups remain scrollable in both directions, without eagerly building the whole history. A manual scroll updates the visible period only from actual viewport date groups; rebuilds must not overwrite explicit navigation. Filtering/search starts at the newest matching record; continuous browsing retains the matching history. The Quick gate includes `details_period_navigation_test.dart` covering offscreen previous month, rapid jumps and gaps, continuous bidirectional scrolling/lazy construction, and larger period scopes.
