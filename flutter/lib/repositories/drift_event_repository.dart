import 'dart:convert';

import 'package:drift/drift.dart';

import '../database/app_database.dart';
import '../models/event_record.dart';
import 'event_repository.dart';

class DriftEventRepository implements EventRepository {
  DriftEventRepository(this._database);

  final AppDatabase _database;

  @override
  Future<List<EventRecord>> listEvents(String petId) async {
    final rows = await (_database.select(_database.eventRows)
          ..where((row) => row.petId.equals(petId))
          ..orderBy([(row) => OrderingTerm.desc(row.date)]))
        .get();
    if (rows.isEmpty) {
      await _seedEvents(petId);
      return listEvents(petId);
    }
    return rows.map(_fromRow).toList();
  }

  @override
  Future<EventRecord?> getEvent(String petId, String id) async {
    final row = await (_database.select(_database.eventRows)
          ..where((row) => row.petId.equals(petId) & row.id.equals(id)))
        .getSingleOrNull();
    return row == null ? null : _fromRow(row);
  }

  @override
  Future<EventRecord> createEvent(String petId, EventDraft draft) async {
    final now = DateTime.now();
    final record = EventRecord(
      id: 'event-${now.microsecondsSinceEpoch}',
      petId: petId,
      recordType: draft.recordType,
      description: draft.description,
      date: draft.date,
      notes: draft.notes,
      images: draft.images,
      eventCategory: draft.eventCategory,
      recurrenceType: draft.recurrenceType,
      recurrenceInterval: draft.recurrenceInterval,
      reminderTime: draft.reminderTime,
      nextDueDate: draft.nextDueDate,
      createdAt: now,
      updatedAt: now,
    );
    await _database.into(_database.eventRows).insert(_toCompanion(record));
    return record;
  }

  @override
  Future<EventRecord> updateEvent(
    String petId,
    String id,
    EventDraft draft,
  ) async {
    final existing = await getEvent(petId, id);
    if (existing == null) throw StateError('Event record not found: $id');
    final updated = existing.copyWith(
      recordType: draft.recordType,
      description: draft.description,
      date: draft.date,
      notes: draft.notes,
      images: draft.images,
      eventCategory: draft.eventCategory,
      recurrenceType: draft.recurrenceType,
      recurrenceInterval: draft.recurrenceInterval,
      reminderTime: draft.reminderTime,
      nextDueDate: draft.nextDueDate,
      updatedAt: DateTime.now(),
    );
    await (_database.update(_database.eventRows)
          ..where((row) => row.petId.equals(petId) & row.id.equals(id)))
        .write(_toCompanion(updated));
    return updated;
  }

  @override
  Future<void> deleteEvent(String petId, String id) async {
    await (_database.delete(_database.eventRows)
          ..where((row) => row.petId.equals(petId) & row.id.equals(id)))
        .go();
  }

  Future<void> upsertEvent(EventRecord record) async {
    await _database
        .into(_database.eventRows)
        .insertOnConflictUpdate(_toCompanion(record));
  }

  Future<void> replaceAll(String petId, List<EventRecord> records) async {
    await _database.transaction(() async {
      await (_database.delete(_database.eventRows)
            ..where((row) => row.petId.equals(petId)))
          .go();
      await _database.batch((batch) {
        batch.insertAll(_database.eventRows, records.map(_toCompanion));
      });
    });
  }

  Future<void> _seedEvents(String petId) async {
    final now = DateTime.now();
    final records = [
      EventRecord(
        id: '$petId-event-1',
        petId: petId,
        recordType: 'vaccination',
        description: '年度疫苗',
        date: '2026-06-28',
        notes: '状态正常',
        createdAt: now,
        updatedAt: now,
      ),
      EventRecord(
        id: '$petId-event-2',
        petId: petId,
        recordType: 'checkin',
        description: '早晨打卡',
        date: '2026-06-30',
        notes: '活力满满',
        eventCategory: 'checkin_record',
        parentTaskId: '$petId-task-1',
        checkinDate: '2026-06-30',
        createdAt: now,
        updatedAt: now,
      ),
      EventRecord(
        id: '$petId-event-3',
        petId: petId,
        recordType: 'checkup',
        description: '常规体检',
        date: '2026-06-15',
        notes: '注意体重变化',
        createdAt: now,
        updatedAt: now,
      ),
      EventRecord(
        id: '$petId-task-1',
        petId: petId,
        recordType: 'checkin',
        description: '晨间打卡',
        date: '2026-06-30',
        eventCategory: 'checkin_task',
        recurrenceType: 'monthly',
        recurrenceInterval: 1,
        nextDueDate: '2026-07-01',
        createdAt: now,
        updatedAt: now,
      ),
    ];
    await _database.batch((batch) {
      batch.insertAll(
        _database.eventRows,
        records.map(_toCompanion).toList(),
        mode: InsertMode.insertOrIgnore,
      );
    });
  }

  EventRecord _fromRow(EventRow row) {
    final images = row.imagesJson == null
        ? <String>[]
        : (jsonDecode(row.imagesJson!) as List<dynamic>)
            .map((image) => image.toString())
            .toList();
    return EventRecord(
      id: row.id,
      petId: row.petId,
      recordType: row.recordType,
      description: row.description,
      date: row.date,
      notes: row.notes,
      images: images,
      eventCategory: row.eventCategory,
      recurrenceType: row.recurrenceType,
      recurrenceInterval: row.recurrenceInterval,
      reminderTime: row.reminderTime,
      totalCheckins: row.totalCheckins,
      missedCount: row.missedCount,
      streak: row.streak,
      lastCheckinDate: row.lastCheckinDate,
      parentTaskId: row.parentTaskId,
      checkinDate: row.checkinDate,
      nextDueDate: row.nextDueDate,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
    );
  }

  EventRowsCompanion _toCompanion(EventRecord record) {
    return EventRowsCompanion(
      id: Value(record.id),
      petId: Value(record.petId),
      recordType: Value(record.recordType),
      description: Value(record.description),
      date: Value(record.date),
      notes: Value(record.notes),
      imagesJson:
          Value(record.images.isEmpty ? null : jsonEncode(record.images)),
      eventCategory: Value(record.eventCategory),
      recurrenceType: Value(record.recurrenceType),
      recurrenceInterval: Value(record.recurrenceInterval),
      reminderTime: Value(record.reminderTime),
      totalCheckins: Value(record.totalCheckins),
      missedCount: Value(record.missedCount),
      streak: Value(record.streak),
      lastCheckinDate: Value(record.lastCheckinDate),
      parentTaskId: Value(record.parentTaskId),
      checkinDate: Value(record.checkinDate),
      nextDueDate: Value(record.nextDueDate),
      createdAt: Value(record.createdAt),
      updatedAt: Value(record.updatedAt),
    );
  }
}
