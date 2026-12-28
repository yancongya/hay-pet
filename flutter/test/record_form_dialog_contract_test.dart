import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/l10n/app_localizations.dart';
import 'package:haypet_mobile/models/event_record.dart';
import 'package:haypet_mobile/models/record_type.dart';
import 'package:haypet_mobile/models/weight_record.dart';
import 'package:haypet_mobile/providers/record_form_provider.dart';
import 'package:haypet_mobile/providers/media_access_provider.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/providers/settings_providers.dart';
import 'package:haypet_mobile/providers/database_providers.dart';
import 'package:haypet_mobile/providers/event_providers.dart';
import 'package:haypet_mobile/repositories/in_memory_event_repository.dart';
import 'package:haypet_mobile/services/media_access_service.dart';
import 'package:haypet_mobile/services/media_use.dart';
import 'package:haypet_mobile/widgets/record/record_form_dialog.dart';
import 'package:haypet_mobile/widgets/record/image_upload_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> pumpComposer(
  WidgetTester tester, {
  Object? record,
  RecordType editType = RecordType.weight,
  void Function(EventDraft)? onEventSave,
  Future<void>? savePending,
  MediaAccessService? media,
  ThemeData? theme,
  bool reduceMotion = false,
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(412, 882);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final database = AppDatabase.memory();
  final mediaAccess =
      media ?? _draftMedia((kind, {sources = const []}) async => MediaUse());
  final container = ProviderContainer(overrides: [
    databaseProvider.overrideWithValue(database),
    mediaAccessProvider.overrideWithValue(mediaAccess),
    if (onEventSave != null)
      eventStateProvider.overrideWith(
          (ref) => _CapturingEventNotifier(ref, onEventSave, savePending)),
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
      debugShowCheckedModeBanner: false,
      theme: theme,
      builder: (context, child) => MediaQuery(
          data:
              MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
          child: child!),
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
                      onPressed: () => RecordFormDialog.show(context),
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
  _CapturingEventNotifier(Ref ref, this.onSave, this.pending)
      : super(InMemoryEventRepository(), ref);
  final void Function(EventDraft) onSave;
  final Future<void>? pending;

  @override
  Future<void> updateRecord(String id, EventDraft draft) async {
    await pending;
    onSave(draft);
  }
}

MediaAccessService _draftMedia(MediaUseFactory factory) {
  final media = MediaAccessService(
    client: ApiClient(baseUrl: 'https://example.test/api/v1'),
    isCurrentSession: () => true,
    localUseFactory: factory,
  );
  addTearDown(media.dispose);
  return media;
}

EventRecord _editableEvent() => EventRecord(
      id: 'media-edit',
      petId: 'pet-test',
      recordType: 'online_lesson',
      description: 'Keep this draft',
      images: const ['/uploads/existing.mp4'],
      date: '2026-11-06T10:00:00',
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    );

Future<void> tapKeys(WidgetTester tester, List<String> keys) async {
  for (final key in keys) {
    await tester.tap(find.text(key).last);
    await tester.pump();
  }
}

void main() {
  testWidgets('editor retains its draft when the attachment panel is removed',
      (tester) async {
    var releases = 0;
    final initialSources = <List<String>>[];
    final media = _draftMedia((kind, {sources = const []}) async {
      expect(kind, MediaUseKind.draft);
      initialSources.add(List.of(sources));
      return MediaUse(release: () async => releases++);
    });
    await pumpComposer(tester,
        record: _editableEvent(),
        editType: RecordType.event,
        onEventSave: (_) {},
        media: media);
    final pending = tester
        .widget<ImageUploadWidget>(find.byType(ImageUploadWidget))
        .mediaUse;
    expect(pending, isNotNull);
    expect(initialSources, [
      ['/uploads/existing.mp4']
    ]);
    await tester.tapAt(const Offset(200, 90));
    await tester.pumpAndSettle();
    expect(find.byType(ImageUploadWidget), findsNothing);
    expect(releases, 0);
    await tester.tap(find.text('继续编辑事件'));
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<ImageUploadWidget>(find.byType(ImageUploadWidget))
            .mediaUse,
        same(pending));
    expect(initialSources, hasLength(1));
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(releases, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('save waits for the editor draft and runs inside it',
      (tester) async {
    final pending = Completer<MediaUse>();
    var saves = 0;
    var releases = 0;
    await pumpComposer(tester,
        record: _editableEvent(), editType: RecordType.event, onEventSave: (_) {
      expect(Zone.current[#editorDraft], isTrue);
      expect(releases, 0);
      saves++;
    }, media: _draftMedia((kind, {sources = const []}) => pending.future));
    await tester.tap(find.text('更新'));
    await tester.pump();
    expect(saves, 0);
    pending.complete(MediaUse(
      zoneValues: const {#editorDraft: true},
      release: () async => releases++,
    ));
    await tester.pumpAndSettle();
    expect(saves, 1);
    expect(releases, 1);
    expect(find.byType(RecordFormDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('save failure retains input and the same draft for retry',
      (tester) async {
    var fail = true;
    var releases = 0;
    var acquisitions = 0;
    await pumpComposer(tester,
        record: _editableEvent(),
        editType: RecordType.event, onEventSave: (draft) {
      expect(draft.description, 'Unsaved input');
      if (fail) throw Exception('保存失败测试');
    }, media: _draftMedia((kind, {sources = const []}) async {
      acquisitions++;
      return MediaUse(release: () async => releases++);
    }));
    await tester.enterText(find.byType(TextField).first, 'Unsaved input');
    await tester.tap(find.text('更新'));
    await tester.pumpAndSettle();
    expect(find.byType(RecordFormDialog), findsOneWidget);
    expect(find.text('Unsaved input'), findsOneWidget);
    expect(releases, 0);
    fail = false;
    await tester.tap(find.text('更新'));
    await tester.pumpAndSettle();
    expect(acquisitions, 1);
    expect(releases, 1);
    expect(find.byType(RecordFormDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('draft acquisition failure cannot be reported as a saved record',
      (tester) async {
    var saves = 0;
    await pumpComposer(tester,
        record: _editableEvent(),
        editType: RecordType.event,
        onEventSave: (_) => saves++,
        media: _draftMedia((kind, {sources = const []}) async {
          throw Exception('媒体保护建立失败');
        }));
    await tester.enterText(find.byType(TextField).first, 'Retain on failure');
    await tester.tap(find.text('更新'));
    await tester.pumpAndSettle();
    expect(saves, 0);
    expect(find.byType(RecordFormDialog), findsOneWidget);
    expect(find.text('Retain on failure'), findsOneWidget);
    expect(
        find.descendant(
            of: find.byType(RecordFormDialog), matching: find.text('媒体保护建立失败')),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final fail in [false, true]) {
    testWidgets('disposed editor handles late draft acquisition (error: $fail)',
        (tester) async {
      final pending = Completer<MediaUse>();
      var releases = 0;
      await pumpComposer(tester,
          media: _draftMedia((kind, {sources = const []}) => pending.future));
      await tester.pumpWidget(const SizedBox.shrink());
      if (fail) {
        pending.completeError(StateError('acquisition failed'));
      } else {
        pending.complete(MediaUse(release: () async => releases++));
      }
      await tester.pump();
      expect(releases, fail ? 0 : 1);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('editor disposal waits for an in-flight record write',
      (tester) async {
    final pendingSave = Completer<void>();
    var entered = false;
    var releases = 0;
    await pumpComposer(tester,
        record: _editableEvent(),
        editType: RecordType.event,
        savePending: pendingSave.future,
        onEventSave: (_) {},
        media: _draftMedia((kind, {sources = const []}) async => MediaUse(
              beforeRun: () async => entered = true,
              release: () async => releases++,
            )));
    await tester.tap(find.text('更新'));
    await tester.pump();
    expect(entered, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(releases, 0);
    pendingSave.complete();
    await tester.pump();
    expect(releases, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('session replacement cannot save with the old pending draft',
      (tester) async {
    final pending = Completer<MediaUse>();
    var saves = 0;
    var releases = 0;
    await pumpComposer(tester,
        record: _editableEvent(),
        editType: RecordType.event,
        onEventSave: (_) => saves++,
        media: _draftMedia((kind, {sources = const []}) => pending.future));
    final container = ProviderScope.containerOf(
        tester.element(find.byType(RecordFormDialog)));
    await tester.tap(find.text('更新'));
    await tester.pump();
    await container.read(sessionProvider.notifier).setToken(null);
    pending.complete(MediaUse(release: () async => releases++));
    await tester.pumpAndSettle();
    expect(saves, 0);
    expect(find.byType(RecordFormDialog), findsOneWidget);
    expect(releases, 0);
    expect(
        tester
            .widget<ImageUploadWidget>(find.byType(ImageUploadWidget))
            .disabled,
        isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(releases, 1);
    expect(tester.takeException(), isNull);
  });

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
    expect(find.byKey(const ValueKey('media-source-album')), findsOneWidget);
    expect(find.text('录制视频'), findsNothing);
    await container.read(settingsProvider.notifier).updateMedia(
        const MediaSettings(maxRecordPhotoSize: 3, maxVideoSize: 15));
    await tester.pumpAndSettle();
    expect(find.text('选择视频'), findsNothing);
    expect(find.byKey(const ValueKey('media-source-album')), findsOneWidget);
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
  testWidgets(
      'task detail blocks background reminder input but keeps header and return',
      (tester) async {
    await pumpComposer(tester);
    await tester.tap(find.byKey(const ValueKey('record-tab-event')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('打卡任务'));
    await tester.pumpAndSettle();
    final category = find.text('疫苗').last;
    await tester.ensureVisible(category);
    await tester.pumpAndSettle();
    await tester.tap(category);
    await tester.pumpAndSettle();
    final reminder = find.byKey(const ValueKey('checkin-reminder-time'));
    expect(
        find.ancestor(
            of: reminder,
            matching: find.byWidgetPredicate(
                (w) => w is ExcludeSemantics && w.excluding)),
        findsOneWidget);
    expect(reminder.hitTestable(), findsNothing);
    final editor = find.byWidgetPredicate(
        (w) => w is TextField && w.decoration?.hintText == '记录事件说明');
    expect(editor.hitTestable(), findsOneWidget);
    await tester.enterText(editor, 'Checkin notes');
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(editor).controller?.text, 'Checkin notes');
    expect(find.text('选择提醒时间'), findsNothing);
    expect(find.byKey(const ValueKey('record-tab-weight')).hitTestable(),
        findsOneWidget);
    await tester.tap(find.byTooltip('返回分类'));
    await tester.pumpAndSettle();
    expect(editor, findsNothing);
    expect(
        find.ancestor(
            of: reminder,
            matching: find.byWidgetPredicate(
                (w) => w is ExcludeSemantics && w.excluding)),
        findsNothing);
    expect(tester.takeException(), isNull);
  });
}
