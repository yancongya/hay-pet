import '../models/expense_record.dart';

abstract class ExpenseRepository {
  Future<List<ExpenseRecord>> listExpenses(String petId);

  Future<ExpenseRecord?> getExpense(String petId, String id);

  Future<ExpenseRecord> createExpense(String petId, ExpenseDraft draft);

  Future<ExpenseRecord> updateExpense(
    String petId,
    String id,
    ExpenseDraft draft,
  );

  Future<void> deleteExpense(String petId, String id);
}
