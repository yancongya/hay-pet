import '../api/client.dart';
import '../models/expense_record.dart';
import '../services/record_creation_sync.dart';
import '../services/sync_change_store.dart';
import 'expense_repository.dart';

class ApiExpenseRepository implements ExpenseRepository {
  ApiExpenseRepository(this._apiClient);

  final ApiClient _apiClient;

  Future<T> runCreation<T>(
          SyncChangeStore store, Future<T> Function(PushCreation push) create,
          {bool Function()? isCurrentSession}) =>
      runRecordCreation(_apiClient, store, create,
          isCurrentSession: isCurrentSession);

  @override
  Future<List<ExpenseRecord>> listExpenses(String petId) async {
    final response =
        await _apiClient.get('/pets/$petId/expenses') as List<dynamic>;
    return response
        .map((item) => ExpenseRecord.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<ExpenseRecord?> getExpense(String petId, String id) async {
    try {
      final response = await _apiClient.get('/pets/$petId/expenses/$id')
          as Map<String, dynamic>;
      return ExpenseRecord.fromJson(response);
    } on ApiException catch (error) {
      if (error.statusCode == 404) return null;
      rethrow;
    }
  }

  @override
  Future<ExpenseRecord> createExpense(String petId, ExpenseDraft draft) async {
    final response = await _apiClient.post(
      '/pets/$petId/expenses',
      body: draft.toApiJson(),
    ) as Map<String, dynamic>;
    return ExpenseRecord.fromJson(response);
  }

  @override
  Future<ExpenseRecord> updateExpense(
    String petId,
    String id,
    ExpenseDraft draft,
  ) async {
    final response = await _apiClient.put(
      '/pets/$petId/expenses/$id',
      body: draft.toApiJson(),
    ) as Map<String, dynamic>;
    return ExpenseRecord.fromJson(response);
  }

  @override
  Future<void> deleteExpense(String petId, String id) async {
    await _apiClient.delete('/pets/$petId/expenses/$id');
  }
}
