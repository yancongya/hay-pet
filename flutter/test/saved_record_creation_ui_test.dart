import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/l10n/app_localizations.dart';
import 'package:haypet_mobile/models/event_record.dart';
import 'package:haypet_mobile/models/expense_record.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/models/record_type.dart';
import 'package:haypet_mobile/models/saved_record_creation.dart';
import 'package:haypet_mobile/models/weight_record.dart';
import 'package:haypet_mobile/providers/event_providers.dart';
import 'package:haypet_mobile/providers/database_providers.dart';
import 'package:haypet_mobile/providers/expense_providers.dart';
import 'package:haypet_mobile/providers/media_access_provider.dart';
import 'package:haypet_mobile/providers/pet_providers.dart';
import 'package:haypet_mobile/providers/record_form_provider.dart';
import 'package:haypet_mobile/providers/user_tag_providers.dart';
import 'package:haypet_mobile/providers/weight_providers.dart';
import 'package:haypet_mobile/repositories/default_pet_config.dart';
import 'package:haypet_mobile/repositories/in_memory_event_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_expense_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_pet_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_user_tag_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_weight_repository.dart';
import 'package:haypet_mobile/services/media_access_service.dart';
import 'package:haypet_mobile/utils/taxonomy_resolver.dart';
import 'package:haypet_mobile/widgets/record/record_form_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final entry in _Entry.values) {
    test('$entry publishes the saved identity and warning without duplicates',
        () async {
      final h = await _Harness.open(entry);
      // A refresh may publish the committed row before create returns.
      h.control.afterPersist = h.reload;

      final result = await h.create();

      expect(h.control.calls, 1);
      expect(h.warning, SavedRecordCreation.warning);
      expect(h.records.where((record) => _id(record) == h.savedId).single,
          same(h.control.record));
      if (entry == _Entry.task) expect(result, same(h.control.record));
      if (entry == _Entry.checkin) {
        expect(result, isTrue);
        expect(h.events.updates, 1);
        final state = h.container.read(eventStateProvider);
        final task = state.checkinTasks.single;
        expect(task.id, h.task!.id);
        expect(task.totalCheckins, 1);
        expect(task.streak, 1);
        expect(
            task.nextDueDate,
            _date(DateTime.parse(h.task!.nextDueDate!)
                .add(const Duration(days: 1))));
        expect(state.checkinRecords.single.id, h.savedId);
        expect(state.checkinRecords.single.parentTaskId, task.id);
      }
    });

    for (final failure in [
      ApiException(statusCode: 401, message: 'unauthorized'),
      ApiException(statusCode: 422, message: 'invalid payload'),
      StateError('local transaction failed before commit'),
    ]) {
      test('$entry propagates ordinary $failure unchanged', () async {
        final h = await _Harness.open(entry);
        final before = List<Object>.of(h.records);
        h.control.failure = failure;

        await expectLater(h.create(), throwsA(same(failure)));

        expect(h.control.calls, 1);
        expect(h.control.record, isNull);
        expect(h.records, before);
        expect(h.warning, isNull);
        expect(h.events.updates, 0);
      });
    }

    test('$entry ordinary successful creation does not publish a warning',
        () async {
      final h = await _Harness.open(entry);
      h.control.warn = false;
      await h.create();
      expect(h.control.calls, 1);
      expect(h.warning, isNull);
      expect(h.records.where((record) => _id(record) == h.savedId).single,
          same(h.control.record));
    });
  }

  for (final entry in _Entry.values.where((entry) => entry != _Entry.checkin)) {
    testWidgets('$entry saved warning closes the form and cannot retry create',
        (tester) async {
      final h = await _Harness.open(entry);
      final persisted = Completer<void>();
      final release = Completer<void>();
      h.control.afterPersist = () async {
        persisted.complete();
        await release.future;
      };
      await _pumpForm(tester, h);
      final savePosition = tester.getCenter(find.text('完成'));

      await tester.tapAt(savePosition);
      await tester.pump();
      expect(persisted.isCompleted, isTrue);
      await tester.tapAt(savePosition);
      await tester.pump();
      expect(h.control.calls, 1);

      release.complete();
      await tester.pump();
      await tester.tapAt(savePosition);
      await tester.pumpAndSettle();

      expect(h.control.calls, 1);
      expect(h.records.where((record) => _id(record) == h.savedId).single,
          same(h.control.record));
      expect(h.warning, SavedRecordCreation.warning);
      expect(h.container.read(recordFormProvider).isOpen, isFalse);
      expect(find.byType(RecordFormDialog), findsNothing);
      expect(find.text('完成'), findsNothing);
      expect(find.text(SavedRecordCreation.warning), findsOneWidget);
      expect(find.textContaining('ack persistence failed'), findsNothing);
      expect(find.textContaining('保存失败'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('$entry definitive rejection retains the editable draft',
        (tester) async {
      final h = await _Harness.open(entry);
      h.control.failure = ApiException(statusCode: 422, message: 'invalid');
      await _pumpForm(tester, h);

      await tester.tap(find.text('完成'));
      await tester.pumpAndSettle();

      expect(h.control.calls, 1);
      expect(h.control.record, isNull);
      expect(h.warning, isNull);
      expect(h.container.read(recordFormProvider).isOpen, isTrue);
      expect(find.byType(RecordFormDialog), findsOneWidget);
      expect(find.text('Draft remains'), findsOneWidget);
      expect(find.text('完成'), findsOneWidget);
      expect(
          find.descendant(
              of: find.byType(RecordFormDialog),
              matching: find.text('提交的数据不完整或格式错误')),
          findsOneWidget);
      expect(find.text(SavedRecordCreation.warning), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('ordinary storage failure is localized and retains the draft',
      (tester) async {
    final h = await _Harness.open(_Entry.weight);
    h.control.failure = StateError('pre-commit storage failure');
    await _pumpForm(tester, h);
    await tester.tap(find.text('完成'));
    await tester.pumpAndSettle();
    expect(
        find.descendant(
            of: find.byType(RecordFormDialog),
            matching: find.text('保存失败，请稍后重试')),
        findsOneWidget);
    expect(find.textContaining('Bad state'), findsNothing);
    expect(find.textContaining('pre-commit'), findsNothing);
    expect(find.text('Draft remains'), findsOneWidget);
    expect(h.container.read(recordFormProvider).isOpen, isTrue);
    expect(h.control.record, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('invalid input keeps the form without attempting creation',
      (tester) async {
    final h = await _Harness.open(_Entry.weight);
    await _pumpForm(tester, h, enterNumber: false);
    await tester.tap(find.text('完成'));
    await tester.pumpAndSettle();
    expect(h.control.calls, 0);
    expect(
        find.descendant(
            of: find.byType(RecordFormDialog), matching: find.text('请输入有效体重')),
        findsOneWidget);
    expect(find.text('Draft remains'), findsOneWidget);
    expect(h.container.read(recordFormProvider).isOpen, isTrue);
    expect(tester.takeException(), isNull);
  });
}

enum _Entry { weight, expense, event, task, checkin }

String _date(DateTime value) => value.toIso8601String().substring(0, 10);

String _id(Object record) => switch (record) {
      WeightRecord() => record.id,
      ExpenseRecord() => record.id,
      EventRecord() => record.id,
      _ => throw ArgumentError.value(record),
    };

class _Harness {
  _Harness(this.entry);

  final _Entry entry;
  final weights = _SavedWeightRepository();
  final expenses = _SavedExpenseRepository();
  final events = _SavedEventRepository();
  late final ProviderContainer container;
  EventRecord? task;

  static Future<_Harness> open(_Entry entry) async {
    final h = _Harness(entry);
    final pets = InMemoryPetRepository();
    final pet =
        await pets.createPet(const PetDraft(name: 'Recovery', type: 'cat'));
    if (entry == _Entry.checkin) {
      h.task = await h.events.seedTask(pet.id);
    }
    final database = AppDatabase.memory();
    final media = MediaAccessService(
        client: ApiClient(baseUrl: 'https://saved-record.test/api/v1'),
        isCurrentSession: () => true);
    h.container = ProviderContainer(overrides: [
      databaseProvider.overrideWithValue(database),
      mediaAccessProvider.overrideWithValue(media),
      petRepositoryProvider.overrideWithValue(pets),
      weightRepositoryProvider.overrideWithValue(h.weights),
      expenseRepositoryProvider.overrideWithValue(h.expenses),
      eventRepositoryProvider.overrideWithValue(h.events),
      userTagRepositoryProvider.overrideWithValue(InMemoryUserTagRepository()),
    ]);
    addTearDown(() async {
      h.container.dispose();
      media.dispose();
      await database.close();
    });
    await h.container.read(petStateProvider.notifier).loadPets();
    await h.container.read(weightStateProvider.notifier).loadWeights();
    await h.container.read(expenseStateProvider.notifier).loadExpenses();
    await h.container.read(eventStateProvider.notifier).loadEvents();
    return h;
  }

  _CreationControl<Object> get control => switch (entry) {
        _Entry.weight => weights.control,
        _Entry.expense => expenses.control,
        _ => events.control,
      };

  List<Object> get records => switch (entry) {
        _Entry.weight => container.read(weightStateProvider).records,
        _Entry.expense => container.read(expenseStateProvider).records,
        _ => container.read(eventStateProvider).records,
      };

  String? get warning => switch (entry) {
        _Entry.weight => container.read(weightStateProvider).error,
        _Entry.expense => container.read(expenseStateProvider).error,
        _ => container.read(eventStateProvider).error,
      };

  String get savedId => _id(control.record!);

  Future<void> reload() => switch (entry) {
        _Entry.weight =>
          container.read(weightStateProvider.notifier).loadWeights(),
        _Entry.expense =>
          container.read(expenseStateProvider.notifier).loadExpenses(),
        _ => container.read(eventStateProvider.notifier).loadEvents(),
      };

  Future<Object?> create() async {
    switch (entry) {
      case _Entry.weight:
        await container.read(weightStateProvider.notifier).addWeight(
            const WeightDraft(weight: 42, date: '2026-11-05', unit: 'g'));
        return null;
      case _Entry.expense:
        await container.read(expenseStateProvider.notifier).addRecord(
            const ExpenseDraft(
                amount: 42, category: 'food', date: '2026-11-05'));
        return null;
      case _Entry.event:
        await container.read(eventStateProvider.notifier).addRecord(
            const EventDraft(
                recordType: 'checkin',
                description: 'Event',
                date: '2026-11-05'));
        return null;
      case _Entry.task:
        return container.read(eventStateProvider.notifier).createCheckinTask(
            const EventDraft(
                recordType: 'checkin',
                description: 'Task',
                date: '2026-11-05',
                recurrenceType: 'daily'));
      case _Entry.checkin:
        return container
            .read(eventStateProvider.notifier)
            .completeCheckin(task!.id);
    }
  }
}

class _CreationControl<T> {
  int calls = 0;
  bool warn = true;
  Object? failure;
  T? record;
  Future<void> Function()? afterPersist;

  Future<T> run(Future<T> Function() create) async {
    calls++;
    final error = failure;
    if (error != null) throw error;
    final saved = await create();
    record = saved;
    await afterPersist?.call();
    if (warn) {
      throw SavedRecordCreation<T>(saved, StateError('ack persistence failed'));
    }
    return saved;
  }
}

class _SavedWeightRepository extends InMemoryWeightRepository {
  final control = _CreationControl<WeightRecord>();

  @override
  Future<WeightRecord> createWeight(String petId, WeightDraft draft) =>
      control.run(() => super.createWeight(petId, draft));
}

class _SavedExpenseRepository extends InMemoryExpenseRepository {
  final control = _CreationControl<ExpenseRecord>();

  @override
  Future<ExpenseRecord> createExpense(String petId, ExpenseDraft draft) =>
      control.run(() => super.createExpense(petId, draft));
}

class _SavedEventRepository extends InMemoryEventRepository {
  final control = _CreationControl<EventRecord>();
  int updates = 0;

  @override
  Future<EventRecord> createEvent(String petId, EventDraft draft) =>
      control.run(() => super.createEvent(petId, draft));

  @override
  Future<EventRecord> updateEvent(String petId, String id, EventDraft draft) {
    updates++;
    return super.updateEvent(petId, id, draft);
  }

  Future<EventRecord> seedTask(String petId) => super.createEvent(
      petId,
      EventDraft(
        recordType: 'checkin',
        description: 'Task',
        date: _date(DateTime.now()),
        eventCategory: 'checkin_task',
        recurrenceType: 'daily',
        nextDueDate: _date(DateTime.now()),
      ));
}

Future<void> _pumpForm(WidgetTester tester, _Harness h,
    {bool enterNumber = true}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(412, 882);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final type = switch (h.entry) {
    _Entry.weight => RecordType.weight,
    _Entry.expense => RecordType.expense,
    _ => RecordType.event,
  };
  await tester.pumpWidget(UncontrolledProviderScope(
    container: h.container,
    child: MaterialApp(
      locale: const Locale('zh'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () {
              h.container.read(recordFormProvider.notifier).openForm(type);
              showDialog<void>(
                  context: context, builder: (_) => const RecordFormDialog());
            },
            child: const Text('Open form'),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('Open form'));
  await tester.pumpAndSettle();
  if (h.entry == _Entry.task) {
    await tester.tap(find.text('打卡任务'));
    await tester.pumpAndSettle();
  }
  if (type != RecordType.weight) {
    final group = type == RecordType.expense ? 'expense' : 'event';
    final category = TaxonomyResolver(defaultPetConfig)
        .items(group)
        .firstWhere((item) => !item.system);
    final categoryLabel = find.text(category.label).last;
    await tester.ensureVisible(categoryLabel);
    await tester.tap(categoryLabel);
    await tester.pumpAndSettle();
  }
  final hint = type == RecordType.event ? '记录事件说明' : '可填写备注';
  final notes = find.byWidgetPredicate(
      (widget) => widget is TextField && widget.decoration?.hintText == hint);
  await tester.enterText(notes, 'Draft remains');
  if (type != RecordType.event && enterNumber) {
    for (final key in ['4', '2']) {
      await tester.tap(find.text(key).last);
      await tester.pump();
    }
  }
  await tester.ensureVisible(find.text('完成'));
  await tester.pumpAndSettle();
}
