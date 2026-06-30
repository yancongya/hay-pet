import 'dart:convert';

import 'package:drift/drift.dart';

import '../database/app_database.dart';
import '../models/weight_record.dart';
import 'weight_repository.dart';

class DriftWeightRepository implements WeightRepository {
  DriftWeightRepository(this._database);

  final AppDatabase _database;

  @override
  Future<List<WeightRecord>> listWeights(String petId) async {
    final rows = await (_database.select(_database.weightRows)
          ..where((row) => row.petId.equals(petId))
          ..orderBy([(row) => OrderingTerm.desc(row.date)]))
        .get();
    if (rows.isEmpty) {
      await _seedWeights(petId);
      return listWeights(petId);
    }
    return rows.map(_fromRow).toList();
  }

  @override
  Future<WeightRecord?> getWeight(String petId, String id) async {
    final row = await (_database.select(_database.weightRows)
          ..where((row) => row.petId.equals(petId) & row.id.equals(id)))
        .getSingleOrNull();
    return row == null ? null : _fromRow(row);
  }

  @override
  Future<WeightRecord> createWeight(String petId, WeightDraft draft) async {
    final now = DateTime.now();
    final record = WeightRecord(
      id: 'weight-${now.microsecondsSinceEpoch}',
      petId: petId,
      weight: draft.weight,
      unit: draft.unit,
      date: draft.date,
      notes: draft.notes,
      images: draft.images,
      createdAt: now,
      updatedAt: now,
    );
    await _database.into(_database.weightRows).insert(_toCompanion(record));
    return record;
  }

  @override
  Future<WeightRecord> updateWeight(
    String petId,
    String id,
    WeightDraft draft,
  ) async {
    final existing = await getWeight(petId, id);
    if (existing == null) throw StateError('Weight record not found: $id');
    final updated = existing.copyWith(
      weight: draft.weight,
      unit: draft.unit,
      date: draft.date,
      notes: draft.notes,
      images: draft.images,
      updatedAt: DateTime.now(),
    );
    await (_database.update(_database.weightRows)
          ..where((row) => row.petId.equals(petId) & row.id.equals(id)))
        .write(_toCompanion(updated));
    return updated;
  }

  @override
  Future<void> deleteWeight(String petId, String id) async {
    await (_database.delete(_database.weightRows)
          ..where((row) => row.petId.equals(petId) & row.id.equals(id)))
        .go();
  }

  Future<void> upsertWeight(WeightRecord record) async {
    await _database
        .into(_database.weightRows)
        .insertOnConflictUpdate(_toCompanion(record));
  }

  Future<void> replaceAll(String petId, List<WeightRecord> records) async {
    await _database.transaction(() async {
      await (_database.delete(_database.weightRows)
            ..where((row) => row.petId.equals(petId)))
          .go();
      await _database.batch((batch) {
        batch.insertAll(_database.weightRows, records.map(_toCompanion));
      });
    });
  }

  Future<void> _seedWeights(String petId) async {
    final now = DateTime.now();
    final records = [
      WeightRecord(
        id: '$petId-weight-1',
        petId: petId,
        weight: 42,
        unit: 'g',
        date: '2026-06-29',
        notes: 'Morning check',
        createdAt: now,
        updatedAt: now,
      ),
      WeightRecord(
        id: '$petId-weight-2',
        petId: petId,
        weight: 41,
        unit: 'g',
        date: '2026-06-20',
        createdAt: now,
        updatedAt: now,
      ),
      WeightRecord(
        id: '$petId-weight-3',
        petId: petId,
        weight: 39,
        unit: 'g',
        date: '2026-06-10',
        createdAt: now,
        updatedAt: now,
      ),
    ];
    await _database.batch((batch) {
      batch.insertAll(
        _database.weightRows,
        records.map(_toCompanion).toList(),
        mode: InsertMode.insertOrIgnore,
      );
    });
  }

  WeightRecord _fromRow(WeightRow row) {
    final images = row.imagesJson == null
        ? <String>[]
        : (jsonDecode(row.imagesJson!) as List<dynamic>)
            .map((image) => image.toString())
            .toList();
    return WeightRecord(
      id: row.id,
      petId: row.petId,
      weight: row.weight,
      unit: row.unit,
      date: row.date,
      notes: row.notes,
      images: images,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
    );
  }

  WeightRowsCompanion _toCompanion(WeightRecord record) {
    return WeightRowsCompanion(
      id: Value(record.id),
      petId: Value(record.petId),
      weight: Value(record.weight),
      unit: Value(record.unit),
      date: Value(record.date),
      notes: Value(record.notes),
      imagesJson:
          Value(record.images.isEmpty ? null : jsonEncode(record.images)),
      createdAt: Value(record.createdAt),
      updatedAt: Value(record.updatedAt),
    );
  }
}
