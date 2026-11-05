import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/event_record.dart';
import 'package:haypet_mobile/models/expense_record.dart';
import 'package:haypet_mobile/models/sync_change.dart';
import 'package:haypet_mobile/models/weight_record.dart';
import 'package:haypet_mobile/repositories/drift_event_repository.dart';
import 'package:haypet_mobile/repositories/drift_expense_repository.dart';
import 'package:haypet_mobile/repositories/drift_weight_repository.dart';
import 'package:haypet_mobile/services/sync_change_builder.dart';
import 'package:haypet_mobile/services/sync_pull_applier_io.dart';

const _createdAt = '2026-11-01T01:02:03.123456Z';
const _updatedAt = '2026-11-02T04:05:06.123456Z';
const _nextUpdatedAt = '2026-11-02T04:05:06.123457Z';
const _petId = 'pet-native-sync';
const _media = ['/uploads/record-image.png', '/uploads/record-video.mp4'];
const _lessonMetadata = <String, dynamic>{
  'audio_id': 'audio-1',
  'audio_name': 'Lesson recording',
  'played_seconds': 125,
  'loop_count': 2,
  'completed': false,
  'stopped_reason': 'manual',
  'playback': {
    'speed': 1.25,
    'segments': [
      {'start': 0, 'end': 60, 'completed': true},
      {'start': 60, 'end': 125, 'completed': false},
    ],
    'next': null,
  },
};
const _fixtures = <String, Map<String, dynamic>>{
  'weight': {
    'id': 'weight-native-sync',
    'pet_id': _petId,
    'weight': 1.2345,
    'unit': 'kg',
    'date': '2026-11-02T12:30:15+08:00',
    'notes': 'Weight notes',
    'images': _media,
    'created_at': _createdAt,
    'updated_at': _updatedAt,
  },
  'expense': {
    'id': 'expense-native-sync',
    'pet_id': _petId,
    'amount': 123.45,
    'category': 'custom-category-id',
    'date': '2026-11-02T13:30:15+08:00',
    'notes': 'Expense notes',
    'images': _media,
    'created_at': _createdAt,
    'updated_at': _updatedAt,
  },
  'event': {
    'id': 'event-native-sync',
    'pet_id': _petId,
    'record_type': 'online_lesson',
    'description': 'Lesson check-in',
    'date': '2026-11-02T14:30:15+08:00',
    'notes': 'Event notes',
    'images': _media,
    'metadata': _lessonMetadata,
    'tag_ids': ['tag-lesson', 'tag-training'],
    'event_category': 'checkin_record',
    'recurrence_type': 'weekly',
    'recurrence_interval': 3,
    'reminder_time': '08:30',
    'total_checkins': 12,
    'missed_count': 4,
    'streak': 5,
    'last_checkin_date': '2026-11-01',
    'parent_task_id': 'event-parent-task',
    'checkin_date': '2026-11-02',
    'next_due_date': '2026-11-23',
    'created_at': _createdAt,
    'updated_at': _updatedAt,
  },
};

void main() {
  late AppDatabase database;
  late SyncPullApplier applier;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    database = AppDatabase.memory();
    applier = SyncPullApplier(database: database);
  });
  tearDown(() => database.close());

  for (final fixture in _fixtures.entries) {
    final type = fixture.key;
    final data = fixture.value;
    final id = data['id'] as String;

    group(type, () {
      for (final action in ['create', 'update']) {
        test('$action builder serializes every record field', () {
          final pending = _build(type, data, action);
          final wire = _wire(pending);

          expect(wire, {
            'entity_type': type,
            'entity_id': id,
            'action': action,
            'data': data,
            'device_id': 'device-native-sync',
            'updated_at': _updatedAt,
          });
        });
      }

      test('delete builder emits a tombstone without stale fields', () {
        final wire = _wire(_build(type, data, 'delete'));
        expect(wire['entity_id'], id);
        expect(wire['action'], 'delete');
        expect(wire['data'], {'pet_id': data['pet_id']});
      });

      test('Drift source to wire to Drift target preserves the full record',
          () async {
        await _seed(database, type, data);
        final storedSource = await _read(database, type, id);
        expect(storedSource, data);
        final wire = _wire(_build(type, storedSource!, 'create'));
        await database.close();
        database = AppDatabase.memory();
        applier = SyncPullApplier(database: database);

        final result = await applier.applyChanges([wire, wire]);

        expect((result.applied, result.skipped), (2, 0));
        expect(await _read(database, type, id), data);
        expect(await _count(database, type), 1);
      });

      test('partial pulls preserve omitted fields and accept envelope identity',
          () async {
        await _seed(database, type, data);
        final partial = <String, dynamic>{
          'id': id,
          'pet_id': _petId,
          'date': data['date'],
          'created_at': _createdAt,
          'updated_at': _updatedAt,
          if (type == 'weight') 'weight': 2.5,
          if (type == 'expense') 'amount': 456.78,
          if (type == 'event') 'record_type': 'custom-event-type',
        };

        final first = await applier.applyChanges([_pull(type, id, partial)]);
        expect((first.applied, first.skipped), (1, 0));
        expect(await _read(database, type, id), {...data, ...partial});

        final second = await applier.applyChanges([
          _pull(type, id, {'notes': 'Only this field changed'}),
        ]);
        expect((second.applied, second.skipped), (1, 0));
        expect(await _read(database, type, id), {
          ...data,
          ...partial,
          'notes': 'Only this field changed',
          'updated_at': _nextUpdatedAt,
        });
      });

      test('explicit nulls, empty lists, and zero values clear stored fields',
          () async {
        await _seed(database, type, data);
        final cleared = <String, dynamic>{
          'notes': null,
          'images': <String>[],
          if (type == 'event') ...{
            'description': '',
            'metadata': <String, dynamic>{},
            'tag_ids': <String>[],
            'event_category': 'normal',
            'recurrence_type': 'none',
            'recurrence_interval': 1,
            'reminder_time': null,
            'total_checkins': 0,
            'missed_count': 0,
            'streak': 0,
            'last_checkin_date': null,
            'parent_task_id': null,
            'checkin_date': null,
            'next_due_date': null,
          },
        };
        final wire = _pull(type, id, cleared);
        final result = await applier.applyChanges([wire, wire]);

        expect((result.applied, result.skipped), (2, 0));
        final expected = {...data, ...cleared, 'updated_at': _nextUpdatedAt};
        expect(await _read(database, type, id), expected);
        expect(_wire(_build(type, expected, 'update'))['data'], expected);

        final emptyNotes = await applier.applyChanges([
          _pull(type, id, {'notes': ''}),
        ]);
        expect((emptyNotes.applied, emptyNotes.skipped), (1, 0));
        expect(await _read(database, type, id), {...expected, 'notes': ''});
      });

      test('null collections normalize to empty without restoring old data',
          () async {
        await _seed(database, type, data);
        final result = await applier.applyChanges([
          _pull(type, id, {
            'images': null,
            if (type == 'event') 'metadata': null,
            if (type == 'event') 'tag_ids': null,
          }),
        ]);

        expect((result.applied, result.skipped), (1, 0));
        expect(await _read(database, type, id), {
          ...data,
          'images': <String>[],
          if (type == 'event') 'metadata': <String, dynamic>{},
          if (type == 'event') 'tag_ids': <String>[],
          'updated_at': _nextUpdatedAt,
        });
      });

      test(
          'sparse update without a local base is skipped without creating data',
          () async {
        final result = await applier.applyChanges([
          _pull(type, id, {'notes': 'No base record'}),
        ]);

        expect((result.applied, result.skipped), (0, 1));
        expect(await _read(database, type, id), isNull);
      });

      test('mismatched payload identity cannot overwrite another record',
          () async {
        await _seed(database, type, data);
        final result = await applier.applyChanges([
          _pull(
              type, 'different-record-id', {...data, 'notes': 'Wrong record'}),
        ]);

        expect((result.applied, result.skipped), (0, 1));
        expect(await _read(database, type, id), data);
        expect(await _count(database, type), 1);
      });

      test('repeated delete removes a populated Drift record', () async {
        await _seed(database, type, data);
        final tombstone = _wire(_build(type, data, 'delete'));
        final result = await applier.applyChanges([tombstone, tombstone]);

        expect((result.applied, result.skipped), (2, 0));
        expect(await _read(database, type, id), isNull);
      });
    });
  }

  test('event pull accepts JSON-text metadata and preserves nested values',
      () async {
    final data = _fixtures['event']!;
    final result = await applier.applyChanges([
      _pull('event', data['id'] as String, {
        ...data,
        'metadata': jsonEncode(_lessonMetadata),
      }),
    ]);

    expect((result.applied, result.skipped), (1, 0));
    final record = await DriftEventRepository(database)
        .getEvent(_petId, data['id'] as String);
    expect(record!.metadata, _lessonMetadata);
    expect(eventSyncChange(record: record, action: 'update').data, data);
  });

  test('event metadata updates replace the object instead of deep merging',
      () async {
    final data = _fixtures['event']!;
    await _seed(database, 'event', data);
    const replacement = {
      'played_seconds': 0,
      'completed': true,
      'playback': {'segments': [], 'next': null},
    };
    final result = await applier.applyChanges([
      _pull('event', data['id'] as String, {'metadata': replacement}),
    ]);

    expect((result.applied, result.skipped), (1, 0));
    expect(await _read(database, 'event', data['id'] as String), {
      ...data,
      'metadata': replacement,
      'updated_at': _nextUpdatedAt,
    });
  });
}

PendingSyncChange _build(
  String type,
  Map<String, dynamic> data,
  String action,
) =>
    switch (type) {
      'weight' => weightSyncChange(
          record: WeightRecord.fromJson(data),
          action: action,
          deviceId: 'device-native-sync',
        ),
      'expense' => expenseSyncChange(
          record: ExpenseRecord.fromJson(data),
          action: action,
          deviceId: 'device-native-sync',
        ),
      'event' => eventSyncChange(
          record: EventRecord.fromJson(data),
          action: action,
          deviceId: 'device-native-sync',
        ),
      _ => throw ArgumentError.value(type),
    };

Map<String, dynamic> _wire(PendingSyncChange change) =>
    jsonDecode(jsonEncode(change.toPushJson())) as Map<String, dynamic>;

Map<String, dynamic> _pull(
  String type,
  String id,
  Map<String, dynamic> data,
) =>
    {
      'entity_type': type,
      'entity_id': id,
      'action': 'update',
      'data': data,
      'updated_at': _nextUpdatedAt,
    };

Future<void> _seed(
  AppDatabase database,
  String type,
  Map<String, dynamic> data,
) async {
  switch (type) {
    case 'weight':
      await DriftWeightRepository(database)
          .upsertWeight(WeightRecord.fromJson(data));
    case 'expense':
      await DriftExpenseRepository(database)
          .upsertExpense(ExpenseRecord.fromJson(data));
    case 'event':
      await DriftEventRepository(database)
          .upsertEvent(EventRecord.fromJson(data));
    default:
      throw ArgumentError.value(type);
  }
}

Future<Map<String, dynamic>?> _read(
  AppDatabase database,
  String type,
  String id,
) async {
  switch (type) {
    case 'weight':
      final record =
          await DriftWeightRepository(database).getWeight(_petId, id);
      return record == null
          ? null
          : weightSyncChange(record: record, action: 'update').data;
    case 'expense':
      final record =
          await DriftExpenseRepository(database).getExpense(_petId, id);
      return record == null
          ? null
          : expenseSyncChange(record: record, action: 'update').data;
    case 'event':
      final record = await DriftEventRepository(database).getEvent(_petId, id);
      return record == null
          ? null
          : eventSyncChange(record: record, action: 'update').data;
    default:
      throw ArgumentError.value(type);
  }
}

Future<int> _count(AppDatabase database, String type) async => switch (type) {
      'weight' =>
        (await DriftWeightRepository(database).listWeights(_petId)).length,
      'expense' =>
        (await DriftExpenseRepository(database).listExpenses(_petId)).length,
      'event' =>
        (await DriftEventRepository(database).listEvents(_petId)).length,
      _ => throw ArgumentError.value(type),
    };
