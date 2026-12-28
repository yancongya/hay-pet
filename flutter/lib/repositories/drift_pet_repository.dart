import 'package:drift/drift.dart';
import 'dart:convert';

import '../database/app_database.dart';
import '../models/pet.dart';
import '../services/native_pet_deletion_store.dart';
import '../utils/uuid.dart';
import 'pet_repository.dart';

class DriftPetRepository implements PetRepository {
  DriftPetRepository(this._database, {String? localDeletionNamespace})
      : _localDeletionNamespace = localDeletionNamespace;

  final AppDatabase _database;
  final String? _localDeletionNamespace;
  AppDatabase get database => _database;

  @override
  Future<List<Pet>> listPets() async {
    final rows = await (_database.select(_database.petRows)
          ..orderBy([(row) => OrderingTerm.asc(row.createdAt)]))
        .get();
    return rows.map(_fromRow).toList();
  }

  @override
  Future<Pet?> getPet(String id) async {
    final row = await (_database.select(_database.petRows)
          ..where((row) => row.id.equals(id)))
        .getSingleOrNull();
    return row == null ? null : _fromRow(row);
  }

  @override
  Future<Pet> createPet(PetDraft draft) async {
    validatePetDraftFields(draft);
    final now = DateTime.now();
    final pet = Pet(
      id: uuidV4(),
      name: draft.name,
      type: draft.type,
      species: draft.species,
      color: draft.color,
      gender: draft.gender,
      birthDate: draft.birthDate,
      contractDate: draft.contractDate,
      acquisitionPrice:
          draft.clearAcquisitionPrice ? null : draft.acquisitionPrice,
      profileFieldOrder: draft.profileFieldOrder ?? const [],
      hiddenProfileFields: draft.hiddenProfileFields ?? const [],
      customProfileFields: draft.customProfileFields ?? const [],
      bandNumber: draft.bandNumber,
      birthplace: draft.birthplace,
      breeder: draft.breeder,
      avatarUrl: draft.avatarUrl,
      coverUrl: draft.coverUrl,
      notes: draft.notes,
      personalityTags: draft.personalityTags,
      habitTags: draft.habitTags,
      neutered: draft.neutered,
      allergies: draft.allergies,
      medicalHistory: draft.medicalHistory,
      createdAt: now,
      updatedAt: now,
    );
    await _database.into(_database.petRows).insert(_toCompanion(pet));
    return pet;
  }

  @override
  Future<Pet> updatePet(String id, PetDraft draft) async {
    await NativePetDeletionStore(_database).assertWritable(id);
    final existing = await getPet(id);
    if (existing == null) {
      throw StateError('Pet not found: $id');
    }
    validatePetDraftFields(draft);
    final updated = Pet(
      id: existing.id,
      name: draft.name,
      type: draft.type,
      species: draft.species,
      color: draft.color,
      gender: draft.gender,
      birthDate: draft.birthDate,
      contractDate: draft.contractDate,
      acquisitionPrice: draft.clearAcquisitionPrice
          ? null
          : draft.acquisitionPrice ?? existing.acquisitionPrice,
      profileFieldOrder: draft.profileFieldOrder ?? existing.profileFieldOrder,
      hiddenProfileFields:
          draft.hiddenProfileFields ?? existing.hiddenProfileFields,
      customProfileFields:
          draft.customProfileFields ?? existing.customProfileFields,
      bandNumber: draft.bandNumber,
      birthplace: draft.birthplace,
      breeder: draft.breeder,
      avatarUrl: draft.avatarUrl,
      coverUrl: draft.coverUrl,
      notes: draft.notes,
      personalityTags: draft.personalityTags,
      habitTags: draft.habitTags,
      neutered: draft.neutered,
      allergies: draft.allergies,
      medicalHistory: draft.medicalHistory,
      createdAt: existing.createdAt,
      updatedAt: _nextVersion(existing.updatedAt),
    );
    await (_database.update(_database.petRows)
          ..where((row) => row.id.equals(id)))
        .write(_toCompanion(updated));
    return updated;
  }

  @override
  Future<void> deletePet(String id) async {
    await _database.transaction(() async {
      if (await getPet(id) == null) return;
      final state =
          await _database.select(_database.syncOutboxStates).getSingleOrNull();
      await NativePetDeletionStore(_database).prepare(id,
          namespace:
              state?.namespace ?? _localDeletionNamespace ?? 'local-only',
          localOnly: true);
    });
  }

  /// A missing REST-list row is cache eviction, not proof of permanent deletion.
  Future<void> evictPet(String id) async {
    await (_database.delete(_database.petRows)
          ..where((row) => row.id.equals(id)))
        .go();
  }

  Future<void> upsertPet(Pet pet) async {
    await _database
        .into(_database.petRows)
        .insertOnConflictUpdate(_toCompanion(pet));
  }

  Future<void> replaceAll(List<Pet> pets) async {
    await _database.transaction(() async {
      await _database.delete(_database.petRows).go();
      await _database.batch((batch) {
        batch.insertAll(_database.petRows, pets.map(_toCompanion).toList());
      });
    });
  }

  Pet _fromRow(PetRow row) {
    return Pet(
      id: row.id,
      name: row.name,
      type: row.type,
      species: row.species,
      color: row.color,
      gender: row.gender,
      birthDate: row.birthDate,
      contractDate: row.contractDate,
      acquisitionPrice: row.acquisitionPrice,
      profileFieldOrder: _decodeTags(row.profileFieldOrderJson),
      hiddenProfileFields: _decodeTags(row.hiddenProfileFieldsJson),
      customProfileFields:
          decodeCustomFields(jsonDecode(row.customProfileFieldsJson)),
      bandNumber: row.bandNumber,
      birthplace: row.birthplace,
      breeder: row.breeder,
      avatarUrl: row.avatarUrl,
      coverUrl: row.coverUrl,
      notes: row.notes,
      personalityTags: _decodeTags(row.personalityTagsJson),
      habitTags: _decodeTags(row.habitTagsJson),
      neutered: row.neutered,
      allergies: row.allergies,
      medicalHistory: row.medicalHistory,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
    );
  }

  PetRowsCompanion _toCompanion(Pet pet) {
    return PetRowsCompanion(
      id: Value(pet.id),
      name: Value(pet.name),
      type: Value(pet.type),
      species: Value(pet.species),
      color: Value(pet.color),
      gender: Value(pet.gender),
      birthDate: Value(pet.birthDate),
      contractDate: Value(pet.contractDate),
      acquisitionPrice: Value(pet.acquisitionPrice),
      profileFieldOrderJson: Value(jsonEncode(pet.profileFieldOrder)),
      hiddenProfileFieldsJson: Value(jsonEncode(pet.hiddenProfileFields)),
      customProfileFieldsJson: Value(
          jsonEncode(pet.customProfileFields.map((f) => f.toJson()).toList())),
      bandNumber: Value(pet.bandNumber),
      birthplace: Value(pet.birthplace),
      breeder: Value(pet.breeder),
      avatarUrl: Value(pet.avatarUrl),
      coverUrl: Value(pet.coverUrl),
      notes: Value(pet.notes),
      personalityTagsJson: Value(jsonEncode(pet.personalityTags)),
      habitTagsJson: Value(jsonEncode(pet.habitTags)),
      neutered: Value(pet.neutered),
      allergies: Value(pet.allergies),
      medicalHistory: Value(pet.medicalHistory),
      createdAt: Value(pet.createdAt),
      updatedAt: Value(pet.updatedAt),
    );
  }

  List<String> _decodeTags(String value) => (jsonDecode(value) as List<dynamic>)
      .map((item) => item.toString())
      .toList();

  DateTime _nextVersion(DateTime previous) {
    final now = DateTime.now();
    return now.isAfter(previous)
        ? now
        : previous.add(const Duration(microseconds: 1));
  }
}
