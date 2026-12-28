import '../models/expense_record.dart';
import 'expense_repository.dart';
import 'mock_data.dart';

class InMemoryExpenseRepository implements ExpenseRepository {
  InMemoryExpenseRepository({bool seedMock = false}) : _seedMock = seedMock;

  final bool _seedMock;
  final List<ExpenseRecord> _expenses = [];
  final Set<String> _seededPets = {};

  void _seedOnce(String petId) {
    if (_seedMock &&
        demoSamplePetIds.contains(petId) &&
        _seededPets.add(petId)) {
      _expenses.addAll(mockExpenseRecords(petId));
    }
  }

  @override
  Future<List<ExpenseRecord>> listExpenses(String petId) async {
    _seedOnce(petId);
    return _expenses.where((e) => e.petId == petId).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  @override
  Future<ExpenseRecord?> getExpense(String petId, String id) async {
    _seedOnce(petId);
    return _expenses.where((e) => e.petId == petId && e.id == id).firstOrNull;
  }

  @override
  Future<ExpenseRecord> createExpense(String petId, ExpenseDraft draft) async {
    _seedOnce(petId);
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
    _seedOnce(petId);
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
    _seedOnce(petId);
    _expenses.removeWhere((e) => e.petId == petId && e.id == id);
  }
}
