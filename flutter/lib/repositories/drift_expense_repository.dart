import 'dart:convert';

import 'package:drift/drift.dart';

import '../database/app_database.dart';
import '../models/expense_record.dart';
import '../utils/uuid.dart';
import 'expense_repository.dart';

class DriftExpenseRepository implements ExpenseRepository {
  DriftExpenseRepository(this._database);

  final AppDatabase _database;

  AppDatabase get database => _database;

  @override
  Future<List<ExpenseRecord>> listExpenses(String petId) async {
    final rows = await (_database.select(_database.expenseRows)
          ..where((row) => row.petId.equals(petId))
          ..orderBy([(row) => OrderingTerm.desc(row.date)]))
        .get();
    return rows.map(_fromRow).toList();
  }

  @override
  Future<ExpenseRecord?> getExpense(String petId, String id) async {
    final row = await (_database.select(_database.expenseRows)
          ..where((row) => row.petId.equals(petId) & row.id.equals(id)))
        .getSingleOrNull();
    return row == null ? null : _fromRow(row);
  }

  @override
  Future<ExpenseRecord> createExpense(String petId, ExpenseDraft draft) async {
    final now = DateTime.now();
    final record = ExpenseRecord(
      id: 'expense-${uuidV4()}',
      petId: petId,
      amount: draft.amount,
      category: draft.category,
      date: draft.date,
      notes: draft.notes,
      images: draft.images,
      createdAt: now,
      updatedAt: now,
    );
    await _database.into(_database.expenseRows).insert(_toCompanion(record));
    return record;
  }

  @override
  Future<ExpenseRecord> updateExpense(
    String petId,
    String id,
    ExpenseDraft draft,
  ) async {
    final existing = await getExpense(petId, id);
    if (existing == null) throw StateError('Expense record not found: $id');
    final updated = existing.copyWith(
      amount: draft.amount,
      category: draft.category,
      date: draft.date,
      notes: draft.notes,
      images: draft.images,
      updatedAt: DateTime.now(),
      clearNotes: draft.hasNotes && draft.notes == null,
    );
    await (_database.update(_database.expenseRows)
          ..where((row) => row.petId.equals(petId) & row.id.equals(id)))
        .write(_toCompanion(updated));
    return updated;
  }

  @override
  Future<void> deleteExpense(String petId, String id) async {
    await (_database.delete(_database.expenseRows)
          ..where((row) => row.petId.equals(petId) & row.id.equals(id)))
        .go();
  }

  Future<void> upsertExpense(ExpenseRecord record) async {
    await _database
        .into(_database.expenseRows)
        .insertOnConflictUpdate(_toCompanion(record));
  }

  Future<void> replaceAll(String petId, List<ExpenseRecord> records) async {
    await _database.transaction(() async {
      await (_database.delete(_database.expenseRows)
            ..where((row) => row.petId.equals(petId)))
          .go();
      await _database.batch((batch) {
        batch.insertAll(_database.expenseRows, records.map(_toCompanion));
      });
    });
  }

  ExpenseRecord _fromRow(ExpenseRow row) {
    final images = row.imagesJson == null
        ? <String>[]
        : (jsonDecode(row.imagesJson!) as List<dynamic>)
            .map((image) => image.toString())
            .toList();
    return ExpenseRecord(
      id: row.id,
      petId: row.petId,
      amount: row.amount,
      category: row.category,
      date: row.date,
      notes: row.notes,
      images: images,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
    );
  }

  ExpenseRowsCompanion _toCompanion(ExpenseRecord record) {
    return ExpenseRowsCompanion(
      id: Value(record.id),
      petId: Value(record.petId),
      amount: Value(record.amount),
      category: Value(record.category),
      date: Value(record.date),
      notes: Value(record.notes),
      imagesJson:
          Value(record.images.isEmpty ? null : jsonEncode(record.images)),
      createdAt: Value(record.createdAt),
      updatedAt: Value(record.updatedAt),
    );
  }
}
