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
import 'package:shared_preferences/shared_preferences.dart';

class SyncPullApplier {
  const SyncPullApplier({AppDatabase? database}) : _database = database;

  final AppDatabase? _database;

  Future<SyncApplySummary> applyChanges(List<dynamic> changes) async {
    final database = _database ?? AppDatabase.open();
    try {
      var applied = 0;
      var skipped = 0;
      for (final raw in changes.whereType<Map<String, dynamic>>()) {
        final didApply = await _applyChange(database, raw);
        if (didApply) {
          applied += 1;
        } else {
          skipped += 1;
        }
      }
      return SyncApplySummary(applied: applied, skipped: skipped);
    } finally {
      if (_database == null) {
        await database.close();
      }
    }
  }

  Future<bool> _applyChange(
    AppDatabase database,
    Map<String, dynamic> change,
  ) async {
    final entityType = change['entity_type']?.toString();
    final entityId = change['entity_id']?.toString();
    final action = change['action']?.toString();
    final data = change['data'];
    if (entityType == null || entityId == null || action == null) {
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
      switch (entityType) {
        case 'pet':
          await DriftPetRepository(database).upsertPet(Pet.fromJson(data));
          return true;
        case 'weight':
          await DriftWeightRepository(database)
              .upsertWeight(WeightRecord.fromJson(data));
          return true;
        case 'expense':
          await DriftExpenseRepository(database)
              .upsertExpense(ExpenseRecord.fromJson(data));
          return true;
        case 'event':
          await DriftEventRepository(database)
              .upsertEvent(EventRecord.fromJson(data));
          return true;
        case 'photo':
          await DriftPhotoRepository(database)
              .upsertPhoto(PetPhoto.fromJson(data));
          return true;
        case 'user_tag':
          await DriftUserTagRepository(database)
              .upsertTag(UserTag.fromJson(data));
          return true;
        case 'settings':
          await _applySettings(data);
          return true;
      }
    } catch (_) {
      return false;
    }
    return false;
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

  Future<void> _applySettings(Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    Future<void> applyMap(Map<String, dynamic> map) async {
      for (final entry in map.entries) {
        final value = entry.value;
        if (value is bool) {
          await prefs.setBool(entry.key, value);
        } else if (value is int) {
          await prefs.setInt(entry.key, value);
        } else if (value is double) {
          await prefs.setDouble(entry.key, value);
        } else if (value is String) {
          await prefs.setString(entry.key, value);
        }
      }
    }

    final nested = data['settings'];
    if (nested is Map<String, dynamic>) {
      await applyMap(nested);
      return;
    }
    await applyMap(data);
  }
}
