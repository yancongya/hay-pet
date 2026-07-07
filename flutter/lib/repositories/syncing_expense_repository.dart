import '../models/expense_record.dart';
import '../services/sync_change_builder.dart';
import '../services/sync_change_store.dart';
import 'drift_expense_repository.dart';
import 'expense_repository.dart';

class SyncingExpenseRepository implements ExpenseRepository {
  SyncingExpenseRepository({
    required DriftExpenseRepository local,
    required ExpenseRepository remote,
    required Future<bool> Function() hasRemoteSession,
    SyncChangeStore changeStore = const SyncChangeStore(),
  })  : _local = local,
        _remote = remote,
        _hasRemoteSession = hasRemoteSession,
        _changeStore = changeStore;

  final DriftExpenseRepository _local;
  final ExpenseRepository _remote;
  final Future<bool> Function() _hasRemoteSession;
  final SyncChangeStore _changeStore;

  @override
  Future<List<ExpenseRecord>> listExpenses(String petId) async {
    final localRecords = await _local.listExpenses(petId);
    if (!await _canUseRemote()) return localRecords;
    try {
      final remoteRecords = await _remote.listExpenses(petId);
      await _local.replaceAll(petId, remoteRecords);
      return remoteRecords;
    } catch (_) {
      return localRecords;
    }
  }

  @override
  Future<ExpenseRecord?> getExpense(String petId, String id) async {
    if (await _canUseRemote()) {
      try {
        final remoteRecord = await _remote.getExpense(petId, id);
        if (remoteRecord != null) await _local.upsertExpense(remoteRecord);
        return remoteRecord;
      } catch (_) {
        return _local.getExpense(petId, id);
      }
    }
    return _local.getExpense(petId, id);
  }

  @override
  Future<ExpenseRecord> createExpense(String petId, ExpenseDraft draft) async {
    if (await _canUseRemote()) {
      try {
        final remoteRecord = await _remote.createExpense(petId, draft);
        await _local.upsertExpense(remoteRecord);
        return remoteRecord;
      } catch (_) {
        final localRecord = await _local.createExpense(petId, draft);
        await _changeStore.enqueue(
          expenseSyncChange(record: localRecord, action: 'create'),
        );
        return localRecord;
      }
    }
    return _local.createExpense(petId, draft);
  }

  @override
  Future<ExpenseRecord> updateExpense(
    String petId,
    String id,
    ExpenseDraft draft,
  ) async {
    if (await _canUseRemote()) {
      try {
        final remoteRecord = await _remote.updateExpense(petId, id, draft);
        await _local.upsertExpense(remoteRecord);
        return remoteRecord;
      } catch (_) {
        final localRecord = await _local.updateExpense(petId, id, draft);
        await _changeStore.enqueue(
          expenseSyncChange(record: localRecord, action: 'update'),
        );
        return localRecord;
      }
    }
    return _local.updateExpense(petId, id, draft);
  }

  @override
  Future<void> deleteExpense(String petId, String id) async {
    if (await _canUseRemote()) {
      try {
        await _remote.deleteExpense(petId, id);
      } catch (_) {
        await _local.deleteExpense(petId, id);
        await _changeStore.enqueue(
          tombstoneSyncChange(entityType: 'expense', entityId: id),
        );
        return;
      }
    }
    await _local.deleteExpense(petId, id);
  }

  Future<bool> _canUseRemote() async {
    try {
      return _hasRemoteSession();
    } catch (_) {
      return false;
    }
  }
}
