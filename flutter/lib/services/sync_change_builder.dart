import '../models/event_record.dart';
import '../models/expense_record.dart';
import '../models/pet.dart';
import '../models/photo.dart';
import '../models/sync_change.dart';
import '../models/user_tag.dart';
import '../models/weight_record.dart';

PendingSyncChange petSyncChange({
  required Pet pet,
  required String action,
  String? deviceId,
}) {
  return _change(
    entityType: 'pet',
    entityId: pet.id,
    action: action,
    data: action == 'delete'
        ? null
        : {
            ...pet.toJson(),
            'created_at': pet.createdAt.toUtc().toIso8601String(),
            'updated_at': pet.updatedAt.toUtc().toIso8601String(),
          },
    updatedAt: pet.updatedAt,
    deviceId: deviceId,
  );
}

PendingSyncChange weightSyncChange({
  required WeightRecord record,
  required String action,
  String? deviceId,
}) {
  return _change(
    entityType: 'weight',
    entityId: record.id,
    action: action,
    data: action == 'delete'
        ? {'pet_id': record.petId}
        : {
            'id': record.id,
            'pet_id': record.petId,
            'weight': record.weight,
            'unit': record.unit,
            'date': record.date,
            'notes': record.notes,
            'images': record.images,
            'created_at': record.createdAt.toUtc().toIso8601String(),
            'updated_at': record.updatedAt.toUtc().toIso8601String(),
          },
    updatedAt: record.updatedAt,
    deviceId: deviceId,
  );
}

PendingSyncChange expenseSyncChange({
  required ExpenseRecord record,
  required String action,
  String? deviceId,
}) {
  return _change(
    entityType: 'expense',
    entityId: record.id,
    action: action,
    data: action == 'delete'
        ? {'pet_id': record.petId}
        : {
            'id': record.id,
            'pet_id': record.petId,
            'amount': record.amount,
            'category': record.category,
            'date': record.date,
            'notes': record.notes,
            'images': record.images,
            'created_at': record.createdAt.toUtc().toIso8601String(),
            'updated_at': record.updatedAt.toUtc().toIso8601String(),
          },
    updatedAt: record.updatedAt,
    deviceId: deviceId,
  );
}

PendingSyncChange eventSyncChange({
  required EventRecord record,
  required String action,
  String? deviceId,
}) {
  return _change(
    entityType: 'event',
    entityId: record.id,
    action: action,
    data: action == 'delete'
        ? {'pet_id': record.petId}
        : {
            'id': record.id,
            'pet_id': record.petId,
            'record_type': record.recordType,
            'description': record.description,
            'date': record.date,
            'notes': record.notes,
            'images': record.images,
            'metadata': record.metadata,
            'tag_ids': record.tagIds,
            'event_category': record.eventCategory,
            'recurrence_type': record.recurrenceType,
            'recurrence_interval': record.recurrenceInterval,
            'reminder_time': record.reminderTime,
            'total_checkins': record.totalCheckins,
            'missed_count': record.missedCount,
            'streak': record.streak,
            'last_checkin_date': record.lastCheckinDate,
            'parent_task_id': record.parentTaskId,
            'checkin_date': record.checkinDate,
            'next_due_date': record.nextDueDate,
            'created_at': record.createdAt.toUtc().toIso8601String(),
            'updated_at': record.updatedAt.toUtc().toIso8601String(),
          },
    updatedAt: record.updatedAt,
    deviceId: deviceId,
  );
}

PendingSyncChange userTagSyncChange(
        {required UserTag tag, required String action, String? deviceId}) =>
    _change(
        entityType: 'user_tag',
        entityId: tag.id,
        action: action,
        data: action == 'delete' ? null : tag.toJson(),
        updatedAt: tag.updatedAt,
        deviceId: deviceId);

PendingSyncChange tombstoneSyncChange({
  required String entityType,
  required String entityId,
  String? petId,
  String? deviceId,
}) {
  return _change(
    entityType: entityType,
    entityId: entityId,
    action: 'delete',
    data: petId == null ? null : {'pet_id': petId},
    updatedAt: DateTime.now(),
    deviceId: deviceId,
  );
}

PendingSyncChange photoSyncChange({
  required PetPhoto photo,
  required String action,
  String? deviceId,
}) {
  return _change(
    entityType: 'photo',
    entityId: photo.id,
    action: action,
    data: action == 'delete'
        ? null
        : {
            'id': photo.id,
            'pet_id': photo.petId,
            ...photo.toApiJson(),
            'created_at': photo.createdAt.toUtc().toIso8601String(),
          },
    updatedAt: action == 'create' ? photo.createdAt : DateTime.now().toUtc(),
    deviceId: deviceId,
  );
}

PendingSyncChange settingsSyncChange({
  required String key,
  required Map<String, dynamic> data,
  String? deviceId,
}) {
  return _change(
    entityType: 'settings',
    entityId: key,
    action: 'update',
    data: data,
    updatedAt: DateTime.now(),
    deviceId: deviceId,
  );
}

PendingSyncChange _change({
  required String entityType,
  required String entityId,
  required String action,
  required DateTime updatedAt,
  Map<String, dynamic>? data,
  String? deviceId,
}) {
  final timestamp = updatedAt.toUtc();
  return PendingSyncChange(
    localId:
        '$entityType:$entityId:$action:${timestamp.microsecondsSinceEpoch}',
    entityType: entityType,
    entityId: entityId,
    action: action,
    data: data,
    deviceId: deviceId,
    updatedAt: timestamp,
  );
}
