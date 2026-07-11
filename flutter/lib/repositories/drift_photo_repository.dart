import 'dart:convert';

import 'package:drift/drift.dart';

import '../database/app_database.dart';
import '../models/photo.dart';
import 'photo_repository.dart';

class DriftPhotoRepository implements PhotoRepository {
  DriftPhotoRepository(this._database);

  final AppDatabase _database;

  @override
  Future<Map<String, dynamic>> uploadMedia(
    String petId, {
    required String filename,
    required List<int> bytes,
  }) async {
    return {
      'name': filename,
      'url': 'local://$petId/$filename',
      'type': 'audio',
      'mime_type': 'audio/mpeg',
      'size_bytes': bytes.length,
      'storage_key': 'local/$petId/$filename',
    };
  }

  @override
  Future<List<PetPhoto>> listPhotos(String petId) async {
    final rows = await (_database.select(_database.photoRows)
          ..where((row) => row.petId.equals(petId))
          ..orderBy([(row) => OrderingTerm.desc(row.createdAt)]))
        .get();
    return rows.map(_fromRow).toList();
  }

  @override
  Future<PetPhoto> createPhoto(String petId, PetPhoto photo) async {
    final created = photo.copyWith(petId: petId);
    await _database.into(_database.photoRows).insert(_toCompanion(created));
    return created;
  }

  @override
  Future<PetPhoto> updatePhoto(String petId, PetPhoto photo) async {
    final updated = photo.copyWith(petId: petId);
    await _database
        .into(_database.photoRows)
        .insertOnConflictUpdate(_toCompanion(updated));
    return updated;
  }

  @override
  Future<void> deletePhoto(String petId, String id) async {
    await (_database.delete(_database.photoRows)
          ..where((row) => row.petId.equals(petId) & row.id.equals(id)))
        .go();
  }

  Future<void> upsertPhoto(PetPhoto photo) async {
    await _database
        .into(_database.photoRows)
        .insertOnConflictUpdate(_toCompanion(photo));
  }

  Future<PetPhoto?> getPhoto(String petId, String id) async {
    final row = await (_database.select(_database.photoRows)
          ..where((row) => row.petId.equals(petId) & row.id.equals(id)))
        .getSingleOrNull();
    return row == null ? null : _fromRow(row);
  }

  PetPhoto _fromRow(PhotoRow row) {
    final tags = row.tagsJson == null
        ? <String>[]
        : (jsonDecode(row.tagsJson!) as List<dynamic>)
            .map((tag) => tag.toString())
            .toList();
    return PetPhoto(
      id: row.id,
      petId: row.petId,
      name: row.name,
      url: row.url,
      type: row.type,
      source: row.source,
      recordId: row.recordId,
      recordType: row.recordType,
      category: row.category,
      tags: tags,
      mimeType: row.mimeType,
      sizeBytes: row.sizeBytes,
      durationSeconds: row.durationSeconds,
      storageKey: row.storageKey,
      metadata: row.metadataJson == null
          ? const {}
          : (jsonDecode(row.metadataJson!) as Map<String, dynamic>),
      isFavorite: row.isFavorite,
      takenAt: row.takenAt,
      createdAt: row.createdAt,
    );
  }

  PhotoRowsCompanion _toCompanion(PetPhoto photo) {
    return PhotoRowsCompanion(
      id: Value(photo.id),
      petId: Value(photo.petId),
      name: Value(photo.name),
      url: Value(photo.url),
      type: Value(photo.type),
      source: Value(photo.source),
      recordId: Value(photo.recordId),
      recordType: Value(photo.recordType),
      category: Value(photo.category),
      tagsJson: Value(photo.tags.isEmpty ? null : jsonEncode(photo.tags)),
      mimeType: Value(photo.mimeType),
      sizeBytes: Value(photo.sizeBytes),
      durationSeconds: Value(photo.durationSeconds),
      storageKey: Value(photo.storageKey),
      metadataJson:
          Value(photo.metadata.isEmpty ? null : jsonEncode(photo.metadata)),
      isFavorite: Value(photo.isFavorite),
      takenAt: Value(photo.takenAt),
      createdAt: Value(photo.createdAt),
    );
  }
}
