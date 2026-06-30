import 'dart:convert';

import 'package:drift/drift.dart';

import '../database/app_database.dart';
import '../models/expense_record.dart';
import 'expense_repository.dart';

class DriftExpenseRepository implements ExpenseRepository {
  DriftExpenseRepository(this._database);

  final AppDatabase _database;

  @override
  Future<List<ExpenseRecord>> listExpenses(String petId) async {
    final rows = await (_database.select(_database.expenseRows)
          ..where((row) => row.petId.equals(petId))
          ..orderBy([(row) => OrderingTerm.desc(row.date)]))
        .get();
    if (rows.isEmpty) {
      await _seedExpenses(petId);
      return listExpenses(petId);
    }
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
      id: 'expense-${now.microsecondsSinceEpoch}',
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

  Future<void> _seedExpenses(String petId) async {
    final now = DateTime.now();
    final records = [
      ExpenseRecord(
        id: '$petId-expense-1',
        petId: petId,
        amount: 120,
        category: 'food',
        date: '2026-06-29',
        notes: 'Premium parrot seed mix',
        createdAt: now,
        updatedAt: now,
      ),
      ExpenseRecord(
        id: '$petId-expense-2',
        petId: petId,
        amount: 45,
        category: 'toys',
        date: '2026-06-25',
        notes: 'New bell toy',
        createdAt: now,
        updatedAt: now,
      ),
      ExpenseRecord(
        id: '$petId-expense-3',
        petId: petId,
        amount: 200,
        category: 'medical',
        date: '2026-06-15',
        notes: 'Annual checkup',
        createdAt: now,
        updatedAt: now,
      ),
    ];
    await _database.batch((batch) {
      batch.insertAll(
        _database.expenseRows,
        records.map(_toCompanion).toList(),
        mode: InsertMode.insertOrIgnore,
      );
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
