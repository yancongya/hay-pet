import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/l10n/app_localizations.dart';
import 'package:haypet_mobile/models/event_record.dart';
import 'package:haypet_mobile/models/record_type.dart';
import 'package:haypet_mobile/models/weight_record.dart';
import 'package:haypet_mobile/providers/record_form_provider.dart';
import 'package:haypet_mobile/providers/settings_providers.dart';
import 'package:haypet_mobile/providers/database_providers.dart';
import 'package:haypet_mobile/providers/event_providers.dart';
import 'package:haypet_mobile/repositories/in_memory_event_repository.dart';
import 'package:haypet_mobile/widgets/record/record_form_dialog.dart';
import 'package:haypet_mobile/widgets/record/image_upload_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> pumpComposer(
  WidgetTester tester, {
  Object? record,
  RecordType editType = RecordType.weight,
  void Function(EventDraft)? onEventSave,
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(412, 882);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final database = AppDatabase.memory();
  final container = ProviderContainer(overrides: [
    databaseProvider.overrideWithValue(database),
    if (onEventSave != null)
      eventStateProvider
          .overrideWith((ref) => _CapturingEventNotifier(ref, onEventSave)),
  ]);
  addTearDown(() async {
    container.dispose();
    await database.close();
  });
  if (record != null) {
    container.read(recordFormProvider.notifier).openEdit(record, editType);
  }
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      locale: const Locale('zh'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: onEventSave == null
          ? const RecordFormDialog()
          : Builder(
              builder: (context) => Scaffold(
                  body: TextButton(
                      onPressed: () => showDialog<void>(
                          context: context,
                          builder: (_) => const RecordFormDialog()),
                      child: const Text('Open editor')))),
    ),
  ));
  await tester.pumpAndSettle();
  if (onEventSave != null) {
    await tester.tap(find.text('Open editor'));
    await tester.pumpAndSettle();
  }
}

class _CapturingEventNotifier extends EventNotifier {
  _CapturingEventNotifier(Ref ref, this.onSave)
      : super(InMemoryEventRepository(), ref);
  final void Function(EventDraft) onSave;

  @override
  Future<void> updateRecord(String id, EventDraft draft) async => onSave(draft);
}

Future<void> tapKeys(WidgetTester tester, List<String> keys) async {
  for (final key in keys) {
    await tester.tap(find.text(key).last);
    await tester.pump();
  }
}

void main() {
  for (final category in ['normal', 'checkin_record', 'system']) {
    testWidgets(
        'editing $category preserves metadata, category and separate notes',
        (tester) async {
      const metadata = <String, dynamic>{
        'audio_id': 'song-a',
        'played_seconds': 125,
        'loop_count': 3
      };
      final record = EventRecord(
          id: 'event-edit',
          petId: 'pet-test',
          recordType: 'online_lesson',
          description: 'Playback description',
          notes: 'Separate note',
          metadata: metadata,
          date: '2026-11-03T10:00:00',
          eventCategory: category,
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026));
      EventDraft? saved;
      await pumpComposer(tester,
          record: record,
          editType: RecordType.event,
          onEventSave: (draft) => saved = draft);
      final description = find.byWidgetPredicate((widget) =>
          widget is TextField && widget.controller?.text == record.description);
      expect(description, findsOneWidget);
      await tester.enterText(description, 'Updated description');
      await tester.tap(find.text('更新'));
      await tester.pumpAndSettle();
      expect(saved, isNotNull);
      expect(saved!.description, 'Updated description');
      expect(saved!.notes, record.notes);
      expect(saved!.metadata, metadata);
      expect(saved!.eventCategory, category);
      expect(saved!.totalCheckins, isNull);
      expect(saved!.hasParentTaskId, isFalse);
      expect(find.byType(RecordFormDialog), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('composer waits for attachment uploads before enabling submit',
      (tester) async {
    await pumpComposer(tester);
    final upload =
        tester.widget<ImageUploadWidget>(find.byType(ImageUploadWidget));
    upload.onBusyChanged!(true);
    await tester.pump();
    expect(find.text('完成'), findsNothing);
    expect(
        tester
            .widget<ImageUploadWidget>(find.byType(ImageUploadWidget))
            .disabled,
        isFalse);
    upload.onBusyChanged!(false);
    await tester.pump();
    expect(find.text('完成'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('composer attachments consume current account media settings',
      (tester) async {
    await pumpComposer(tester);
    final container = ProviderScope.containerOf(
        tester.element(find.byType(ImageUploadWidget)));
    await container.read(settingsProvider.notifier).updateMedia(
        const MediaSettings(
            maxRecordPhotoSize: 2, maxVideoSize: 15, allowVideo: false));
    await tester.pumpAndSettle();
    expect(find.text('最多 3 个附件，照片 2 MB 内'), findsOneWidget);
    await tester.ensureVisible(find.text('添加照片或视频'));
    await tester.tap(find.text('添加照片或视频'));
    await tester.pumpAndSettle();
    expect(find.text('选择视频'), findsNothing);
    await container.read(settingsProvider.notifier).updateMedia(
        const MediaSettings(maxRecordPhotoSize: 3, maxVideoSize: 15));
    await tester.pumpAndSettle();
    expect(find.text('选择视频'), findsOneWidget);
    expect(find.text('录制视频'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('keypad calculates decimals before saving and replaces operators',
      (tester) async {
    await pumpComposer(tester);
    await tapKeys(tester, ['0', '.', '1', '+', '0', '.', '2', '=']);
    expect(find.text('0.3g'), findsOneWidget);
    expect(find.text('完成'), findsOneWidget);
    await tapKeys(tester, ['+', '−', '0', '.', '1', '=']);
    expect(find.text('0.2g'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('keypad chains operations and rejects nonpositive totals',
      (tester) async {
    await pumpComposer(tester);
    await tapKeys(tester, ['1', '+', '2', '−', '4', '=']);
    expect(find.text('-1g'), findsOneWidget);
    await tapKeys(tester, ['完成']);
    expect(find.text('请输入有效体重'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('editing converts offset timestamps to local time',
      (tester) async {
    const source = '2026-07-13T23:45:00-11:00';
    final local = DateTime.parse(source).toLocal();
    await pumpComposer(tester,
        record: WeightRecord(
          id: 'edit-date',
          petId: 'pet-test',
          weight: 42,
          date: source,
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
        ));
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    expect(find.text('${local.month}/${local.day}\n$hour:$minute'),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('record composer exposes all tabs and MD3 time pickers',
      (tester) async {
    await pumpComposer(tester);

    expect(find.byKey(const ValueKey('record-tab-weight')), findsOneWidget);
    expect(find.byKey(const ValueKey('record-tab-expense')), findsOneWidget);
    expect(find.byKey(const ValueKey('record-tab-event')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('record-keypad-date-time-picker')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('record-tab-event')));
    await tester.pumpAndSettle();
    expect(find.text('普通事件'), findsOneWidget);
    expect(find.text('打卡任务'), findsOneWidget);

    await tester.tap(find.text('打卡任务'));
    await tester.pumpAndSettle();
    expect(find.text('循环设置'), findsOneWidget);
    expect(find.byKey(const ValueKey('checkin-reminder-time')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('checkin-reminder-time')));
    await tester.pumpAndSettle();
    expect(find.text('选择提醒时间'), findsOneWidget);
    expect(find.text('取消'), findsWidgets);
    expect(find.text('确定'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
