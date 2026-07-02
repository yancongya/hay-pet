import '../models/expense_record.dart';
import 'expense_repository.dart';

class InMemoryExpenseRepository implements ExpenseRepository {
  final List<ExpenseRecord> _expenses = [];

  @override
  Future<List<ExpenseRecord>> listExpenses(String petId) async {
    if (_expenses.where((e) => e.petId == petId).isEmpty) {
      _expenses.addAll(_seed(petId));
    }
    return _expenses.where((e) => e.petId == petId).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  @override
  Future<ExpenseRecord?> getExpense(String petId, String id) async {
    return _expenses.where((e) => e.petId == petId && e.id == id).firstOrNull;
  }

  @override
  Future<ExpenseRecord> createExpense(String petId, ExpenseDraft draft) async {
    final now = DateTime.now();
    final record = ExpenseRecord(
      id: 'exp-${now.microsecondsSinceEpoch}',
      petId: petId,
      amount: draft.amount,
      category: draft.category,
      date: draft.date,
      notes: draft.notes,
      images: draft.images,
      createdAt: now,
      updatedAt: now,
    );
    _expenses.add(record);
    return record;
  }

  @override
  Future<ExpenseRecord> updateExpense(
      String petId, String id, ExpenseDraft draft) async {
    final index = _expenses.indexWhere((e) => e.petId == petId && e.id == id);
    if (index == -1) throw StateError('Expense not found: $id');
    final updated = _expenses[index].copyWith(
      amount: draft.amount,
      category: draft.category,
      date: draft.date,
      notes: draft.notes,
      images: draft.images,
      updatedAt: DateTime.now(),
    );
    _expenses[index] = updated;
    return updated;
  }

  @override
  Future<void> deleteExpense(String petId, String id) async {
    _expenses.removeWhere((e) => e.petId == petId && e.id == id);
  }

  List<ExpenseRecord> _seed(String petId) {
    final now = DateTime.now();
    return [
      ExpenseRecord(
        id: '$petId-expense-1',
        petId: petId,
        amount: 88,
        category: 'food',
        date: '2026-06-29',
        notes: '鸟粮补给',
        createdAt: now,
        updatedAt: now,
      ),
      ExpenseRecord(
        id: '$petId-expense-2',
        petId: petId,
        amount: 36,
        category: 'toys',
        date: '2026-06-26',
        notes: '铃铛玩具',
        createdAt: now,
        updatedAt: now,
      ),
      ExpenseRecord(
        id: '$petId-expense-3',
        petId: petId,
        amount: 120,
        category: 'medical',
        date: '2026-06-15',
        notes: '常规体检',
        createdAt: now,
        updatedAt: now,
      ),
    ];
  }
}
