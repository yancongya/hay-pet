import '../database/app_database.dart';
import '../models/event_record.dart';
import '../models/expense_record.dart';
import '../models/photo.dart';
import '../models/pet.dart';
import '../models/sync_apply_result.dart';
import '../models/weight_record.dart';
import '../models/user_tag.dart';
import '../repositories/drift_event_repository.dart';
import '../repositories/drift_expense_repository.dart';
import '../repositories/drift_pet_repository.dart';
import '../repositories/drift_photo_repository.dart';
import '../repositories/drift_weight_repository.dart';
import '../repositories/drift_user_tag_repository.dart';
import '../repositories/record_sync_coordinator.dart';
import '../utils/api_timestamp.dart';
import 'account_settings_store.dart';
import 'native_pet_deletion_store.dart';
import 'native_pet_tree_snapshot.dart';

import 'sync_change_builder.dart';
import 'sync_change_store.dart';

class SyncPullApplier {
  const SyncPullApplier({
    AppDatabase? database,
    SyncChangeStore changeStore = const SyncChangeStore(),
    AccountSettingsStore? settingsStore,
    bool Function()? isCurrentSession,
  })  : _database = database,
        _changeStore = changeStore,
        _settingsStore = settingsStore,
        _isCurrentSession = isCurrentSession;

  final AppDatabase? _database;
  final SyncChangeStore _changeStore;
  final AccountSettingsStore? _settingsStore;
  final bool Function()? _isCurrentSession;

  Future<SyncApplySummary> applyChanges(List<dynamic> changes) async {
    final database = _database;
    if (database == null) {
      throw StateError('Sync pull requires an account-scoped database');
    }
    var applied = 0;
    var skipped = 0;
    for (final raw in changes.whereType<Map<String, dynamic>>()) {
      if (raw['entity_type'] == 'settings') {
        // The platform settings store owns its transaction and pending check.
        if (await _applySettingsChange(raw)) {
          applied += 1;
        } else {
          skipped += 1;
        }
        continue;
      }
      final didApply = await guardRecordCache(database, () async {
        if (_isCurrentSession?.call() == false) return false;
        final type = raw['entity_type']?.toString();
        final id = raw['entity_id']?.toString();
        final isRecord = const {'weight', 'expense', 'event'}.contains(type);
        Map<String, dynamic>? stored;
        DateTime? version;
        var appliedRecord = false;
        final applied = await database.transaction(() async {
          final disposition =
              await NativePetDeletionStore(database).pullDisposition(raw);
          if (_isCurrentSession?.call() == false) return false;
          // Pending deletions defer the cursor; confirmed deletions consume
          // old changes without touching rows, queues or remote read trackers.
          if (disposition != null) return disposition;
          if (const {'pet', 'weight', 'expense', 'event', 'photo', 'user_tag'}
              .contains(type)) {
            final pending = await _changeStore.listPending();
            if (pending.any(
                (item) => item.entityType == type && item.entityId == id)) {
              return false;
            }
            // Recheck under the cache transaction: pending siblings may have
            // arrived during proof HTTP or the provider's projection refresh.
            if (raw['action'] == 'delete' && pending.isNotEmpty) {
              final data = raw['data'];
              final parent = await NativePetTreeSnapshot.parentId(database,
                  type!, id!, data is Map<String, dynamic> ? data : null);
              if (parent != null &&
                  (await NativePetTreeSnapshot.pendingParentIds(
                          database, pending))
                      .contains(parent)) {
                return false;
              }
            }
          }
          if (_isCurrentSession?.call() == false) return false;
          final applied = await _applyChange(database, raw);
          if (applied && isRecord) {
            stored = await _existingRecordData(database, type!, id!);
            final stamp = raw['updated_at'] ??
                (raw['data'] is Map ? raw['data']['updated_at'] : null);
            version = stamp is String ? parseApiTimestamp(stamp) : null;
            appliedRecord = true;
          }
          if (_isCurrentSession?.call() == false) {
            throw StateError('登录账号已变更，请重试');
          }
          return applied;
        });
        // Only committed rows may become the reference for later REST reads.
        if (appliedRecord) {
          rememberPulledRecord(database,
              entityType: type!,
              entityId: id!,
              stored: stored,
              version: version);
        }
        return applied;
      });
      if (didApply) {
        applied += 1;
      } else {
        skipped += 1;
      }
    }
    return SyncApplySummary(applied: applied, skipped: skipped);
  }

  Future<bool> _applyChange(
    AppDatabase database,
    Map<String, dynamic> change,
  ) async {
    final entityType = change['entity_type']?.toString();
    final entityId = change['entity_id']?.toString();
    final action = change['action']?.toString();
    final data = change['data'];
    if (entityType == null ||
        entityId == null ||
        entityId.isEmpty ||
        !const {'create', 'update', 'delete'}.contains(action)) {
      return false;
    }
    if (data is Map<String, dynamic> &&
        data.containsKey('id') &&
        data['id'] != entityId) {
      return false;
    }
    if (action == 'delete') {
      if (entityType == 'user_tag' && data is Map<String, dynamic>) {
        try {
          await DriftUserTagRepository(database)
              .upsertTag(UserTag.fromJson(data));
          return true;
        } catch (_) {
          return false;
        }
      }
      return _deleteEntity(database, entityType, entityId);
    }
    if (data is! Map<String, dynamic>) return false;
    try {
      var recordData = data;
      if (const {'weight', 'expense', 'event'}.contains(entityType)) {
        if (data.containsKey('id') && data['id'] != entityId) return false;
        final existing =
            await _existingRecordData(database, entityType, entityId);
        // Omitted fields survive partial pulls; explicit null/empty values replace
        // them. Metadata is a whole field, not a recursively merged document.
        recordData = {
          ...?existing,
          ...data,
          'id': entityId,
          if (!data.containsKey('updated_at') && change['updated_at'] != null)
            'updated_at': change['updated_at'],
        };
      }
      switch (entityType) {
        case 'pet':
          await DriftPetRepository(database).upsertPet(Pet.fromJson(data));
          return true;
        case 'weight':
          await DriftWeightRepository(database)
              .upsertWeight(WeightRecord.fromJson(recordData));
          return true;
        case 'expense':
          await DriftExpenseRepository(database)
              .upsertExpense(ExpenseRecord.fromJson(recordData));
          return true;
        case 'event':
          await DriftEventRepository(database)
              .upsertEvent(EventRecord.fromJson(recordData));
          return true;
        case 'photo':
          await DriftPhotoRepository(database)
              .upsertPhoto(PetPhoto.fromJson(data));
          return true;
        case 'user_tag':
          await DriftUserTagRepository(database)
              .upsertTag(UserTag.fromJson(data));
          return true;
      }
    } catch (_) {
      return false;
    }
    return false;
  }

  Future<Map<String, dynamic>?> _existingRecordData(
    AppDatabase database,
    String entityType,
    String entityId,
  ) async {
    switch (entityType) {
      case 'weight':
        final row = await (database.select(database.weightRows)
              ..where((row) => row.id.equals(entityId)))
            .getSingleOrNull();
        if (row == null) return null;
        final record = await DriftWeightRepository(database)
            .getWeight(row.petId, entityId);
        return record == null
            ? null
            : weightSyncChange(record: record, action: 'update').data;
      case 'expense':
        final row = await (database.select(database.expenseRows)
              ..where((row) => row.id.equals(entityId)))
            .getSingleOrNull();
        if (row == null) return null;
        final record = await DriftExpenseRepository(database)
            .getExpense(row.petId, entityId);
        return record == null
            ? null
            : expenseSyncChange(record: record, action: 'update').data;
      case 'event':
        final row = await (database.select(database.eventRows)
              ..where((row) => row.id.equals(entityId)))
            .getSingleOrNull();
        if (row == null) return null;
        final record =
            await DriftEventRepository(database).getEvent(row.petId, entityId);
        return record == null
            ? null
            : eventSyncChange(record: record, action: 'update').data;
    }
    return null;
  }

  Future<bool> _deleteEntity(
    AppDatabase database,
    String entityType,
    String entityId,
  ) async {
    switch (entityType) {
      case 'pet':
        await (database.delete(database.petRows)
              ..where((row) => row.id.equals(entityId)))
            .go();
        return true;
      case 'weight':
        await (database.delete(database.weightRows)
              ..where((row) => row.id.equals(entityId)))
            .go();
        return true;
      case 'expense':
        await (database.delete(database.expenseRows)
              ..where((row) => row.id.equals(entityId)))
            .go();
        return true;
      case 'event':
        await (database.delete(database.eventRows)
              ..where((row) => row.id.equals(entityId)))
            .go();
        return true;
      case 'photo':
        await (database.delete(database.photoRows)
              ..where((row) => row.id.equals(entityId)))
            .go();
        return true;
      case 'user_tag':
        await DriftUserTagRepository(database).deleteTag(entityId);
        return true;
    }
    return false;
  }

  Future<bool> _applySettingsChange(Map<String, dynamic> change) async {
    if (_isCurrentSession?.call() == false) return false;
    if (!const {'create', 'update'}.contains(change['action'])) return false;
    final id = change['entity_id'];
    if (id is! String || id.isEmpty) return false;
    final data = change['data'];
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Invalid pulled settings data');
    }
    final store = _settingsStore;
    if (store == null) {
      throw StateError(
          'Settings pull requires an account-scoped settings store');
    }
    final rawVersion = change['updated_at'];
    if (rawVersion != null && rawVersion is! String) {
      throw const FormatException('Invalid pulled settings version');
    }
    return store.applyRemote(data,
        changeStore: _changeStore,
        isCurrentSession: _isCurrentSession,
        updatedAt: rawVersion is String ? parseApiTimestamp(rawVersion) : null);
  }
}
