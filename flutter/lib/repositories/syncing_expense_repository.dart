import '../models/expense_record.dart';
import '../services/sync_change_builder.dart';
import '../services/sync_change_store.dart';
import '../services/media_access_service.dart';
import 'drift_expense_repository.dart';
import 'api_expense_repository.dart';
import 'expense_repository.dart';
import 'record_sync_coordinator.dart';

class SyncingExpenseRepository implements ExpenseRepository {
  SyncingExpenseRepository({
    required DriftExpenseRepository local,
    required ApiExpenseRepository remote,
    required Future<bool> Function() hasRemoteSession,
    bool Function()? isCurrentSession,
    SyncChangeStore changeStore = const SyncChangeStore(),
  }) : _sync = RecordSyncCoordinator<ExpenseRecord, ExpenseDraft>(
          database: local.database,
          entityType: 'expense',
          localList: local.listExpenses,
          remoteList: remote.listExpenses,
          localGet: local.getExpense,
          remoteGet: remote.getExpense,
          localCreate: local.createExpense,
          runCreate: (create) => remote.runCreation(changeStore, create,
              isCurrentSession: isCurrentSession),
          localUpdate: local.updateExpense,
          remoteUpdate: remote.updateExpense,
          localDelete: local.deleteExpense,
          remoteDelete: remote.deleteExpense,
          upsert: local.upsertExpense,
          replace: local.replaceAll,
          change: (record, action) =>
              expenseSyncChange(record: record, action: action),
          hasRemoteSession: hasRemoteSession,
          isCurrentSession: isCurrentSession,
          store: changeStore,
          requiresMediaUpload: (draft) => draft.images.any(isManagedLocalMedia),
        );

  final RecordSyncCoordinator<ExpenseRecord, ExpenseDraft> _sync;

  @override
  Future<List<ExpenseRecord>> listExpenses(String petId) => _sync.list(petId);

  @override
  Future<ExpenseRecord?> getExpense(String petId, String id) =>
      _sync.get(petId, id);

  @override
  Future<ExpenseRecord> createExpense(String petId, ExpenseDraft draft) =>
      _sync.create(petId, draft);

  @override
  Future<ExpenseRecord> updateExpense(
          String petId, String id, ExpenseDraft draft) =>
      _sync.update(petId, id, draft);

  @override
  Future<void> deleteExpense(String petId, String id) =>
      _sync.delete(petId, id);
}
