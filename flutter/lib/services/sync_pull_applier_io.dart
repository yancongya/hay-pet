import '../database/app_database.dart';
import '../models/event_record.dart';
import '../models/expense_record.dart';
import '../models/pet.dart';
import '../models/sync_apply_result.dart';
import '../models/weight_record.dart';
import '../repositories/drift_event_repository.dart';
import '../repositories/drift_expense_repository.dart';
import '../repositories/drift_pet_repository.dart';
import '../repositories/drift_weight_repository.dart';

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
        case 'settings':
          return false;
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
    }
    return false;
  }
}
