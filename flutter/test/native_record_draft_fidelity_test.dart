import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/event_record.dart';
import 'package:haypet_mobile/models/expense_record.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/models/sync_change.dart';
import 'package:haypet_mobile/models/weight_record.dart';
import 'package:haypet_mobile/providers/event_providers.dart';
import 'package:haypet_mobile/providers/pet_providers.dart';
import 'package:haypet_mobile/repositories/drift_event_repository.dart';
import 'package:haypet_mobile/repositories/drift_expense_repository.dart';
import 'package:haypet_mobile/repositories/drift_weight_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_pet_repository.dart';
import 'package:haypet_mobile/services/sync_change_builder.dart';
import 'package:haypet_mobile/services/sync_pull_applier_io.dart';

const _date = '2026-11-03T12:30:00+08:00';
const _petId = 'pet-draft-fidelity';
const _metadata = {
  'played_seconds': 125,
  'lesson': {
    'audio_id': 'audio-1',
    'completed': false,
    'segments': [1, 2],
  },
};
const _eventDraft = EventDraft(
  recordType: 'online_lesson',
  description: 'Original task',
  date: _date,
  notes: 'Original notes',
  images: ['/uploads/image.png', '/uploads/video.mp4'],
  metadata: _metadata,
  tagIds: ['tag-1', 'tag-2'],
  eventCategory: 'checkin_task',
  recurrenceType: 'weekly',
  recurrenceInterval: 2,
  reminderTime: '08:30',
  nextDueDate: '2026-11-10',
  totalCheckins: 12,
  missedCount: 3,
  streak: 5,
  lastCheckinDate: '2026-11-02',
  parentTaskId: 'original-parent',
  checkinDate: '2026-11-01',
);
const _nullableEventKeys = [
  'notes',
  'reminder_time',
  'next_due_date',
  'last_checkin_date',
  'parent_task_id',
  'checkin_date',
];
const _counterKeys = ['total_checkins', 'missed_count', 'streak'];

void main() {
  late AppDatabase database;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    database = AppDatabase.memory();
  });
  tearDown(() => database.close());

  Future<PendingSyncChange> snapshot(String type, String id,
      {String petId = _petId, String action = 'update'}) async {
    switch (type) {
      case 'weight':
        final record =
            await DriftWeightRepository(database).getWeight(petId, id);
        return weightSyncChange(record: record!, action: action);
      case 'expense':
        final record =
            await DriftExpenseRepository(database).getExpense(petId, id);
        return expenseSyncChange(record: record!, action: action);
      case 'event':
        final record = await DriftEventRepository(database).getEvent(petId, id);
        return eventSyncChange(record: record!, action: action);
      default:
        throw ArgumentError.value(type);
    }
  }

  Future<void> replay(List<PendingSyncChange> snapshots) async {
    await database.close();
    database = AppDatabase.memory();
    final applier = SyncPullApplier(database: database);
    for (final change in snapshots) {
      final wire = jsonDecode(jsonEncode(change.toPushJson()));
      final summary = await applier.applyChanges([wire]);
      expect((summary.applied, summary.skipped), (1, 0));
      final pulled = await snapshot(change.entityType, change.entityId,
          petId: change.data!['pet_id'] as String);
      expect(pulled.data, change.data);
    }
  }

  test('weight copyWith keeps omitted notes and supports explicit clearing',
      () {
    final now = DateTime.utc(2026, 11, 3);
    final record = WeightRecord(
      id: 'weight-copy',
      petId: _petId,
      weight: 42,
      date: _date,
      notes: 'Keep notes',
      createdAt: now,
      updatedAt: now,
    );
    expect(record.copyWith().notes, 'Keep notes');
    expect(record.copyWith(notes: null).notes, 'Keep notes');
    expect(record.copyWith(notes: '').notes, '');
    expect(record.copyWith(clearNotes: true).notes, isNull);
    expect(record.notes, 'Keep notes');
  });

  test('expense copyWith keeps omitted notes and supports explicit clearing',
      () {
    final now = DateTime.utc(2026, 11, 3);
    final record = ExpenseRecord(
      id: 'expense-copy',
      petId: _petId,
      amount: 123.45,
      category: 'food',
      date: _date,
      notes: 'Keep notes',
      createdAt: now,
      updatedAt: now,
    );
    expect(record.copyWith().notes, 'Keep notes');
    expect(record.copyWith(notes: null).notes, 'Keep notes');
    expect(record.copyWith(notes: '').notes, '');
    expect(record.copyWith(clearNotes: true).notes, isNull);
    expect(record.notes, 'Keep notes');
  });

  test('event copyWith clears each nullable field without clearing siblings',
      () {
    final record = EventRecord.fromJson({
      ..._eventDraft.toApiJson(),
      'id': 'event-copy',
      'pet_id': _petId,
      'created_at': '2026-11-03T04:05:06Z',
      'updated_at': '2026-11-03T04:05:06Z',
    });
    final original = eventSyncChange(record: record, action: 'update').data!;
    expect(eventSyncChange(record: record.copyWith(), action: 'update').data,
        original);
    final cleared = {
      'notes': record.copyWith(clearNotes: true),
      'reminder_time': record.copyWith(clearReminderTime: true),
      'next_due_date': record.copyWith(clearNextDueDate: true),
      'last_checkin_date': record.copyWith(clearLastCheckinDate: true),
      'parent_task_id': record.copyWith(clearParentTaskId: true),
      'checkin_date': record.copyWith(clearCheckinDate: true),
    };
    for (final entry in cleared.entries) {
      expect(eventSyncChange(record: entry.value, action: 'update').data,
          {...original, entry.key: null});
    }
  });

  test('weight draft distinguishes omitted notes from explicit null', () {
    expect(const WeightDraft(weight: 42, date: _date).toApiJson(),
        isNot(contains('notes')));
    expect(const WeightDraft(weight: 42, date: _date, notes: null).toApiJson(),
        containsPair('notes', null));
    expect(const WeightDraft(weight: 42, date: _date, notes: '').toApiJson(),
        containsPair('notes', ''));
  });

  test('expense draft distinguishes omitted notes from explicit null', () {
    expect(
        const ExpenseDraft(amount: 12, category: 'food', date: _date)
            .toApiJson(),
        isNot(contains('notes')));
    expect(
        const ExpenseDraft(
                amount: 12, category: 'food', date: _date, notes: null)
            .toApiJson(),
        containsPair('notes', null));
  });

  test('ordinary event draft omits nullable state and null counters', () {
    const draft = EventDraft(recordType: 'lesson', date: _date);
    final payload = draft.toApiJson();
    for (final key in [..._nullableEventKeys, ..._counterKeys]) {
      expect(payload, isNot(contains(key)), reason: key);
    }
    final legacyPayload = const EventDraft(
      recordType: 'lesson',
      date: _date,
      totalCheckins: null,
      missedCount: null,
      streak: null,
    ).toApiJson();
    for (final key in _counterKeys) {
      expect(legacyPayload, isNot(contains(key)), reason: key);
    }
  });

  test('event draft transmits explicit nullable clears and zero counters', () {
    const draft = EventDraft(
      recordType: 'lesson',
      date: _date,
      notes: null,
      reminderTime: null,
      nextDueDate: null,
      lastCheckinDate: null,
      parentTaskId: null,
      checkinDate: null,
      totalCheckins: 0,
      missedCount: 0,
      streak: 0,
    );
    final payload = draft.toApiJson();
    for (final key in _nullableEventKeys) {
      expect(payload, containsPair(key, null));
    }
    for (final key in _counterKeys) {
      expect(payload, containsPair(key, 0));
    }
  });

  test('Drift weight create/update/clear survives builder and pull', () async {
    final repository = DriftWeightRepository(database);
    final created = await repository.createWeight(
        _petId,
        const WeightDraft(
          weight: 1.234,
          unit: 'kg',
          date: _date,
          notes: 'Original notes',
          images: ['/uploads/weight.png'],
        ));
    final changes = [await snapshot('weight', created.id, action: 'create')];
    final edited = await repository.updateWeight(_petId, created.id,
        const WeightDraft(weight: 2.345, unit: 'kg', date: _date));
    expect(edited.notes, 'Original notes');
    changes.add(await snapshot('weight', created.id));
    final cleared = await repository.updateWeight(
        _petId,
        created.id,
        const WeightDraft(
            weight: 2.345, unit: 'kg', date: _date, notes: null, images: []));
    expect(cleared.notes, isNull);
    changes.add(await snapshot('weight', created.id));
    expect(changes.last.data, containsPair('notes', null));
    expect(changes.last.data, containsPair('images', []));
    await replay(changes);
  });

  test('Drift expense create/update/clear survives builder and pull', () async {
    final repository = DriftExpenseRepository(database);
    final created = await repository.createExpense(
        _petId,
        const ExpenseDraft(
          amount: 123.45,
          category: 'custom-food',
          date: _date,
          notes: 'Original notes',
          images: ['/uploads/expense.mp4'],
        ));
    final changes = [await snapshot('expense', created.id, action: 'create')];
    final edited = await repository.updateExpense(
        _petId,
        created.id,
        const ExpenseDraft(
            amount: 234.56, category: 'custom-food', date: _date));
    expect(edited.notes, 'Original notes');
    changes.add(await snapshot('expense', created.id));
    final cleared = await repository.updateExpense(
        _petId,
        created.id,
        const ExpenseDraft(
            amount: 234.56, category: 'custom-food', date: _date, notes: null));
    expect(cleared.notes, isNull);
    changes.add(await snapshot('expense', created.id));
    expect(changes.last.data, containsPair('notes', null));
    await replay(changes);
  });

  test('Drift event create persists every draft field through sync', () async {
    final created =
        await DriftEventRepository(database).createEvent(_petId, _eventDraft);
    final change = await snapshot('event', created.id, action: 'create');
    for (final field in _eventDraft.toApiJson().entries) {
      expect(change.data, containsPair(field.key, field.value));
    }
    await replay([change]);
  });

  test('Drift event initializes missing or null counters to zero', () async {
    final created = await DriftEventRepository(database).createEvent(
        _petId,
        const EventDraft(
            recordType: 'lesson', date: _date, totalCheckins: null));
    expect((created.totalCheckins, created.missedCount, created.streak),
        (0, 0, 0));
    await replay([await snapshot('event', created.id, action: 'create')]);
  });

  test('ordinary event form edits retain stored counters and omitted dates',
      () async {
    final repository = DriftEventRepository(database);
    final created = await repository.createEvent(_petId, _eventDraft);
    final changes = [await snapshot('event', created.id, action: 'create')];
    final edited = await repository.updateEvent(
        _petId,
        created.id,
        const EventDraft(
          recordType: 'online_lesson',
          description: 'Edited form text',
          date: _date,
          eventCategory: 'checkin_task',
          recurrenceType: 'weekly',
          recurrenceInterval: 2,
          reminderTime: '09:00',
          images: ['/uploads/edited.png'],
          tagIds: ['tag-2'],
        ));
    expect(
        (edited.totalCheckins, edited.missedCount, edited.streak), (12, 3, 5));
    expect(edited.notes, 'Original notes');
    expect(edited.lastCheckinDate, '2026-11-02');
    expect(edited.parentTaskId, 'original-parent');
    expect(edited.checkinDate, '2026-11-01');
    expect(edited.nextDueDate, '2026-11-10');
    changes.add(await snapshot('event', created.id));
    final legacy = await repository.updateEvent(
      _petId,
      created.id,
      const EventDraft(
        recordType: 'online_lesson',
        date: _date,
        totalCheckins: null,
        missedCount: null,
        streak: null,
      ),
    );
    expect(
        (legacy.totalCheckins, legacy.missedCount, legacy.streak), (12, 3, 5));
    changes.add(await snapshot('event', created.id));
    await replay(changes);
  });

  test(
      'Drift event updates check-in fields and explicitly clears nullable state',
      () async {
    final repository = DriftEventRepository(database);
    final created = await repository.createEvent(_petId, _eventDraft);
    final changes = [await snapshot('event', created.id, action: 'create')];
    final edited = await repository.updateEvent(
        _petId,
        created.id,
        const EventDraft(
          recordType: 'online_lesson',
          date: _date,
          totalCheckins: 13,
          missedCount: 2,
          streak: 6,
          lastCheckinDate: '2026-11-03',
          parentTaskId: 'updated-parent',
          checkinDate: '2026-11-03',
        ));
    expect(
        (edited.totalCheckins, edited.missedCount, edited.streak), (13, 2, 6));
    expect(edited.lastCheckinDate, '2026-11-03');
    expect(edited.parentTaskId, 'updated-parent');
    expect(edited.checkinDate, '2026-11-03');
    expect(edited.reminderTime, '08:30');
    changes.add(await snapshot('event', created.id));
    await repository.updateEvent(
        _petId,
        created.id,
        const EventDraft(
          recordType: 'online_lesson',
          date: _date,
          notes: null,
          reminderTime: null,
          nextDueDate: null,
          lastCheckinDate: null,
          parentTaskId: null,
          checkinDate: null,
          totalCheckins: 0,
          missedCount: 0,
          streak: 0,
          metadata: {},
          images: [],
          tagIds: [],
        ));
    changes.add(await snapshot('event', created.id));
    for (final key in _nullableEventKeys) {
      expect(changes.last.data, containsPair(key, null));
    }
    for (final key in _counterKeys) {
      expect(changes.last.data, containsPair(key, 0));
    }
    await replay(changes);
  });

  test('completeCheckin keeps task metadata and identity in Drift and sync',
      () async {
    final pets = InMemoryPetRepository();
    final pet = await pets.createPet(const PetDraft(name: 'Checkin fidelity'));
    final repository = DriftEventRepository(database);
    final created = await repository.createEvent(pet.id, _eventDraft);
    final changes = [
      await snapshot('event', created.id, petId: pet.id, action: 'create')
    ];
    final container = ProviderContainer(overrides: [
      petRepositoryProvider.overrideWithValue(pets),
      eventRepositoryProvider.overrideWithValue(repository),
    ]);
    addTearDown(container.dispose);
    await container.read(petStateProvider.notifier).loadPets();
    final notifier = container.read(eventStateProvider.notifier);
    await notifier.loadEvents();

    expect(await notifier.completeCheckin(created.id), isTrue);

    final updated = (await repository.getEvent(pet.id, created.id))!;
    expect(updated.metadata, _metadata);
    expect(updated.parentTaskId, 'original-parent');
    expect(updated.checkinDate, '2026-11-01');
    expect(updated.totalCheckins, 13);
    expect(updated.streak, 6);
    expect(updated.nextDueDate, '2026-11-24');
    final child = (await repository.listEvents(pet.id))
        .singleWhere((record) => record.id != created.id);
    expect(child.isCheckinRecord, isTrue);
    expect(child.parentTaskId, created.id);
    expect(child.checkinDate, updated.lastCheckinDate);
    changes.add(
        await snapshot('event', child.id, petId: pet.id, action: 'create'));
    changes.add(await snapshot('event', created.id, petId: pet.id));
    await replay(changes);
  });

  for (final type in ['weight', 'expense', 'event']) {
    test('$type backend timestamps retain UTC through native Drift apply',
        () async {
      final applier = SyncPullApplier(database: database);
      for (final timestamp in [
        '2026-11-03T04:05:06',
        '2026-11-03T04:05:06Z',
        '2026-11-03T12:05:06+08:00',
      ]) {
        final summary = await applier.applyChanges([
          {
            'entity_type': type,
            'entity_id': 'timestamp-$type',
            'action': 'update',
            'data': {
              'id': 'timestamp-$type',
              'pet_id': _petId,
              'weight': 42.5,
              'amount': 123.45,
              'record_type': 'lesson',
              'date': _date,
              'created_at': timestamp,
              'updated_at': timestamp,
            },
          },
        ]);
        expect((summary.applied, summary.skipped), (1, 0));
        final change = await snapshot(type, 'timestamp-$type');
        expect(change.data!['created_at'], '2026-11-03T04:05:06.000Z');
        expect(change.data!['updated_at'], '2026-11-03T04:05:06.000Z');
        expect(change.data!['date'], _date);
      }
    });
  }
}
