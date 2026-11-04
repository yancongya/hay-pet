import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/expense_record.dart';
import '../models/saved_record_creation.dart';
import '../repositories/expense_repository.dart';
import '../repositories/expense_repository_provider.dart'
    if (dart.library.io) '../repositories/expense_repository_provider_io.dart';
import '../utils/user_facing_error.dart';
import 'pet_providers.dart';

final expenseRepositoryProvider = Provider<ExpenseRepository>((ref) {
  return createExpenseRepository(ref);
});

class ExpenseState {
  final List<ExpenseRecord> records;
  final bool loading;
  final String? error;

  const ExpenseState({
    this.records = const [],
    this.loading = false,
    this.error,
  });

  double get totalAmount => records.fold<double>(0, (sum, r) => sum + r.amount);

  List<({String category, double amount})> get byCategory {
    final map = <String, double>{};
    for (final r in records) {
      map[r.category] = (map[r.category] ?? 0) + r.amount;
    }
    final entries = map.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return entries.map((e) => (category: e.key, amount: e.value)).toList();
  }

  double get averageAmount =>
      records.isEmpty ? 0 : totalAmount / records.length;

  List<ExpenseRecord> get sortedRecords =>
      List.of(records)..sort((a, b) => b.date.compareTo(a.date));

  ExpenseState copyWith({
    List<ExpenseRecord>? records,
    bool? loading,
    String? error,
  }) {
    return ExpenseState(
      records: records ?? this.records,
      loading: loading ?? this.loading,
      error: error,
    );
  }
}

class ExpenseNotifier extends StateNotifier<ExpenseState> {
  ExpenseNotifier(this._repository, this._ref) : super(const ExpenseState()) {
    loadExpenses();
  }

  final ExpenseRepository _repository;
  final Ref _ref;

  String? get _activePetId => _ref.read(petStateProvider).activePet?.id;

  Future<void> loadExpenses() async {
    final petId = _activePetId;
    if (petId == null) {
      state = const ExpenseState();
      return;
    }
    state = state.copyWith(loading: true);
    try {
      final records = await _repository.listExpenses(petId);
      state = state.copyWith(records: records, loading: false);
    } catch (error) {
      state = state.copyWith(
        loading: false,
        error: userFacingError(error, fallback: '花费记录加载失败，请稍后重试'),
      );
    }
  }

  Future<void> addRecord(ExpenseDraft draft) async {
    final petId = _activePetId;
    if (petId == null) return;
    final saved = await recoverSavedRecord<ExpenseRecord>(
        () => _repository.createExpense(petId, draft));
    final record = saved.record;
    state = state.copyWith(
      records: [
        record,
        ...state.records.where((current) => current.id != record.id),
      ]..sort(_sortDesc),
      error: saved.warning,
    );
  }

  Future<void> updateRecord(String id, ExpenseDraft draft) async {
    final petId = _activePetId;
    if (petId == null) return;
    final updated = await _repository.updateExpense(petId, id, draft);
    state = state.copyWith(
      records: [
        for (final r in state.records) r.id == id ? updated : r,
      ]..sort(_sortDesc),
    );
  }

  Future<void> deleteRecord(String id) async {
    final petId = _activePetId;
    if (petId == null) return;
    await _repository.deleteExpense(petId, id);
    state = state.copyWith(
      records: state.records.where((r) => r.id != id).toList(),
    );
  }
}

int _sortDesc(ExpenseRecord a, ExpenseRecord b) => b.date.compareTo(a.date);

final StateNotifierProvider<ExpenseNotifier, ExpenseState>
    expenseStateProvider =
    StateNotifierProvider<ExpenseNotifier, ExpenseState>((ref) {
  ref.listen(petStateProvider.select((state) => state.activePet?.id), (_, __) {
    ref.read(expenseStateProvider.notifier).loadExpenses();
  });
  return ExpenseNotifier(ref.watch(expenseRepositoryProvider), ref);
});
