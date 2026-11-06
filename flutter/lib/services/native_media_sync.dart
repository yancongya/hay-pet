import 'dart:convert';

import 'package:drift/drift.dart';

import '../api/client.dart';
import '../database/app_database.dart';
import '../models/sync_change.dart';
import '../repositories/api_photo_repository.dart';
import '../repositories/drift_event_repository.dart';
import '../repositories/drift_expense_repository.dart';
import '../repositories/drift_photo_repository.dart';
import '../repositories/drift_weight_repository.dart';
import '../repositories/record_sync_coordinator.dart';
import 'account_storage_scope.dart';
import 'media_access_service.dart';
import 'native_media_store.dart';
import 'native_pet_deletion_store.dart';
import 'sync_change_builder.dart';
import 'sync_media_references.dart';

/// Upload prerequisites for the existing outbox, before its first business push.
class NativeMediaSync {
  NativeMediaSync(this.database, {required this.scope, NativeMediaStore? media})
      : _media = media {
    if (media != null &&
        (!identical(media.database, database) ||
            media.scope.namespace != scope.namespace)) {
      throw ArgumentError('Native media must share the account database');
    }
  }

  final AppDatabase database;
  final AccountStorageScope scope;
  final NativeMediaStore? _media;
  static final _reference =
      RegExp(r'^local-media://([a-f0-9]{64})/([a-f0-9]{32})\.([a-z0-9]+)$');
  static const _processedMetadata = [
    'thumbnail_url',
    'thumbnail_storage_key',
    'original_size_bytes',
    'compressed',
    'width',
    'height',
  ];

  /// The engine owns parent confirmation and the push lock. Do not call from a
  /// cache gate or database transaction: neither may remain held during HTTP.
  Future<PendingSyncChange?> prepare(PendingSyncChange change, ApiClient client,
      {bool Function()? isCurrentSession}) async {
    final references = pendingMediaReferences(change);
    if (references.isEmpty) {
      if (hasDeviceOnlyMediaReferences(change)) {
        throw const FormatException('Unmanaged device media cannot be pushed');
      }
      return change;
    }
    if (change.entityType == 'pet') {
      throw UnsupportedError(
          'Pending pet media requires the avatar upload path');
    }
    if (!const {'create', 'update'}.contains(change.action)) {
      throw const FormatException('Invalid media change action');
    }
    scope.requireUsable();
    if (!scope.isAccount ||
        normalizeAccountBackend(client.baseUrl) != scope.backendUrl) {
      throw MediaAccessException(MediaAccessFailure.forbidden);
    }

    // Freeze caller-owned maps before the first await, including retry metadata.
    final frozen = change.copyWith(
        data: jsonDecode(jsonEncode(change.data)) as Map<String, dynamic>,
        lastError: change.lastError);
    final petId = frozen.data?['pet_id'];
    if (petId is! String ||
        petId.isEmpty ||
        (frozen.data!.containsKey('id') &&
            frozen.data!['id'] != frozen.entityId)) {
      throw const FormatException('Media change has no matching pet identity');
    }
    if (frozen.entityType != 'photo' && frozen.data!['images'] is! List) {
      throw const FormatException('Record media must be an image list');
    }
    final values = frozen.entityType == 'photo'
        ? [frozen.data!['url']]
        : frozen.data!['images'] as List;
    if (values.any((value) =>
        value is! String ||
        RegExp(r'^(?:local|file):', caseSensitive: false)
            .hasMatch(value.trimLeft()))) {
      throw const FormatException('Unmanaged device media cannot be pushed');
    }
    final encoded = jsonEncode(frozen.toJson());
    var mappingStarted = false;
    try {
      final before = await _cache(() async {
        final current = await _current(frozen, encoded, petId);
        if (current == null) return null;
        final indexed = await _ownedReferences(references, petId);
        return _Preparation(current.$1, current.$2, indexed);
      }, isCurrentSession);
      if (before == null) return null;

      Future<void> requireCurrent() async {
        final current = await _cache(
            () => _unchanged(frozen, encoded, petId, before), isCurrentSession);
        if (!current) throw const _StalePreparation();
      }

      final remote = _GuardedMediaRepository(client, requireCurrent);
      // Receipts remain in this account's media index even if an edit/delete
      // prevents mapping. No new queue and no cleanup on a failed preparation.
      final media = _media ?? NativeMediaStore(database, scope: scope);
      final uploads = <String, Map<String, dynamic>>{};
      for (final source in references) {
        await requireCurrent();
        final receipt = await media.upload(source, remote);
        _validateReceipt(receipt, before.references[source]!, petId);
        uploads[source] = receipt;
      }

      final result = await _cache(() async {
        if (!await _unchanged(frozen, encoded, petId, before)) return null;
        final data = _mappedData(frozen, uploads, before.business);
        final mapped = frozen.copyWith(data: data, lastError: frozen.lastError);
        if (hasDeviceOnlyMediaReferences(mapped)) {
          throw const FormatException(
              'Unmanaged device media cannot be pushed');
        }
        mappingStarted = true;
        final changed = await _writeBusiness(mapped, petId);
        if (changed != 1) throw const _StalePreparation();
        final queued = await (database.update(database.syncOutboxRows)
              ..where((row) =>
                  row.sequence.equals(before.outbox.sequence) &
                  row.localId.equals(frozen.localId) &
                  row.snapshotJson.equals(before.outbox.snapshotJson)))
            .write(SyncOutboxRowsCompanion(
                snapshotJson: Value(jsonEncode(mapped.toJson()))));
        if (queued != 1) throw const _StalePreparation();
        return mapped;
      }, isCurrentSession);
      _checkSession(isCurrentSession);
      return result;
    } on _StalePreparation {
      return null;
    } catch (_) {
      if (isCurrentSession?.call() == false) return null;
      if (!mappingStarted) {
        try {
          if (await _cache(
                  () => _current(frozen, encoded, petId), isCurrentSession) ==
              null) {
            return null;
          }
        } on _StalePreparation {
          return null;
        } catch (_) {
          // Preserve the original transfer/read failure if rechecking fails.
        }
      }
      rethrow;
    }
  }

  Future<T> _cache<T>(
          Future<T> Function() operation, bool Function()? isCurrentSession) =>
      guardRecordCache(database, () async {
        _checkSession(isCurrentSession);
        return database.transaction(() async {
          await _checkNamespace();
          _checkSession(isCurrentSession);
          final result = await operation();
          _checkSession(isCurrentSession);
          return result;
        });
      });

  static void _checkSession(bool Function()? isCurrentSession) {
    if (isCurrentSession?.call() == false) throw const _StalePreparation();
  }

  Future<void> _checkNamespace() async {
    final outbox =
        await database.select(database.syncOutboxStates).getSingleOrNull();
    final media =
        await database.select(database.nativeMediaStates).getSingleOrNull();
    final settings =
        await database.select(database.accountSettingsRows).getSingleOrNull();
    if (outbox?.namespace != scope.namespace ||
        media?.namespace != scope.namespace ||
        (settings != null && settings.namespace != scope.namespace)) {
      throw MediaAccessException(MediaAccessFailure.forbidden);
    }
  }

  Future<(SyncOutboxRow, Map<String, dynamic>)?> _current(
      PendingSyncChange change, String encoded, String petId) async {
    final queued = await (database.select(database.syncOutboxRows)
          ..where((row) => row.localId.equals(change.localId)))
        .getSingleOrNull();
    if (queued == null ||
        queued.snapshotJson != encoded ||
        queued.entityType != change.entityType ||
        queued.entityId != change.entityId) {
      return null;
    }
    final deletion = NativePetDeletionStore(database);
    if (await deletion.isSuppressed(petId)) return null;
    await deletion.assertWritable(petId);
    final pet = await (database.select(database.petRows)
          ..where((row) => row.id.equals(petId)))
        .getSingleOrNull();
    if (pet == null) return null;
    final pendingParent = await (database.select(database.syncOutboxRows)
          ..where((row) =>
              row.entityType.equals('pet') & row.entityId.equals(petId)))
        .getSingleOrNull();
    if (pendingParent != null) return null;
    final business = await _business(change, petId);
    if (business == null) return null;
    for (final entry in change.data!.entries) {
      if (business.containsKey(entry.key) &&
          !_sameValue(entry.value, business[entry.key])) {
        return null;
      }
    }
    if (business['updated_at'] is String &&
        !DateTime.parse(business['updated_at'] as String)
            .isAtSameMomentAs(change.updatedAt)) {
      return null;
    }
    return (queued, business);
  }

  Future<bool> _unchanged(PendingSyncChange change, String encoded,
      String petId, _Preparation before) async {
    final current = await _current(change, encoded, petId);
    if (current == null ||
        current.$1 != before.outbox ||
        !_sameValue(current.$2, before.business)) {
      return false;
    }
    final indexed = await _ownedReferences(before.references.keys, petId);
    for (final source in indexed.keys) {
      final original = before.references[source]!;
      final now = indexed[source]!;
      if (now.copyWith(
              receiptJson: const Value(null), remoteUrl: const Value(null)) !=
          original.copyWith(
              receiptJson: const Value(null), remoteUrl: const Value(null))) {
        return false;
      }
    }
    return true;
  }

  Future<Map<String, NativeMediaRow>> _ownedReferences(
      Iterable<String> sources, String petId) async {
    final indexed = <String, NativeMediaRow>{};
    for (final source in sources) {
      final match = _reference.firstMatch(source);
      if (match == null) {
        throw MediaAccessException(MediaAccessFailure.invalidSource);
      }
      if (match[1] != scope.namespace) {
        throw MediaAccessException(MediaAccessFailure.forbidden);
      }
      final row = await (database.select(database.nativeMediaRows)
            ..where((row) => row.id.equals(match[2]!)))
          .getSingleOrNull();
      if (row == null) throw MediaAccessException(MediaAccessFailure.notFound);
      if (row.namespace != scope.namespace || row.petId != petId) {
        throw MediaAccessException(MediaAccessFailure.forbidden);
      }
      if (row.extension != match[3]) {
        throw MediaAccessException(MediaAccessFailure.invalidSource);
      }
      indexed[source] = row;
    }
    return indexed;
  }

  Future<Map<String, dynamic>?> _business(
      PendingSyncChange change, String petId) async {
    switch (change.entityType) {
      case 'weight':
        final row = await DriftWeightRepository(database)
            .getWeight(petId, change.entityId);
        return row == null
            ? null
            : weightSyncChange(record: row, action: change.action).data;
      case 'expense':
        final row = await DriftExpenseRepository(database)
            .getExpense(petId, change.entityId);
        return row == null
            ? null
            : expenseSyncChange(record: row, action: change.action).data;
      case 'event':
        final row = await DriftEventRepository(database)
            .getEvent(petId, change.entityId);
        return row == null
            ? null
            : eventSyncChange(record: row, action: change.action).data;
      case 'photo':
        final row = await DriftPhotoRepository(database)
            .getPhoto(petId, change.entityId);
        return row == null
            ? null
            : photoSyncChange(photo: row, action: change.action).data;
      default:
        throw UnsupportedError('Unsupported native media entity');
    }
  }

  void _validateReceipt(
      Map<String, dynamic> receipt, NativeMediaRow original, String petId) {
    ApiPhotoRepository.validateUploadResult(
        receipt, petId, original.inputSha256);
    if ((receipt['storage_key'] as String).split('/').first != scope.userId ||
        receipt['type'] != original.mediaType) {
      throw MediaAccessException(MediaAccessFailure.forbidden);
    }
    final thumbnail = receipt['thumbnail_url'];
    final key = receipt['thumbnail_storage_key'];
    if ((thumbnail == null) != (key == null) ||
        (key != null &&
            (key is! String ||
                !RegExp(r'^[A-Za-z0-9_-]+/[A-Za-z0-9_-]+/[A-Za-z0-9_.-]+$')
                    .hasMatch(key) ||
                key.split('/')[0] != scope.userId ||
                key.split('/')[1] != petId ||
                const {'.', '..'}.contains(key.split('/').last) ||
                thumbnail != '/uploads/$key'))) {
      throw const FormatException('Invalid uploaded thumbnail identity');
    }
    for (final field in ['width', 'height', 'original_size_bytes']) {
      final value = receipt[field];
      if (value != null && (value is! int || value <= 0)) {
        throw const FormatException(
            'Invalid processed media dimensions or size');
      }
    }
    final duration = receipt['duration_seconds'];
    if ((duration != null && (duration is! int || duration < 0)) ||
        (receipt['compressed'] != null && receipt['compressed'] is! bool) ||
        (receipt['original_size_bytes'] != null &&
            receipt['original_size_bytes'] != original.sizeBytes)) {
      throw const FormatException('Invalid processed media metadata');
    }
  }

  Map<String, dynamic> _mappedData(
      PendingSyncChange change,
      Map<String, Map<String, dynamic>> uploads,
      Map<String, dynamic> business) {
    final data = Map<String, dynamic>.of(change.data!);
    if (change.entityType != 'photo') {
      data['images'] = [
        for (final source in data['images'] as List)
          uploads[source]?['url'] ?? source,
      ];
      return data;
    }
    final result = uploads[data['url']]!;
    for (final field in [
      'url',
      'type',
      'mime_type',
      'size_bytes',
      'storage_key'
    ]) {
      data[field] = result[field];
    }
    if (result.containsKey('duration_seconds')) {
      data['duration_seconds'] = result['duration_seconds'];
    }
    final originalMetadata =
        data.containsKey('metadata') ? data['metadata'] : business['metadata'];
    final metadata = originalMetadata == null
        ? <String, dynamic>{}
        : Map<String, dynamic>.from(originalMetadata as Map);
    for (final field in _processedMetadata) {
      if (metadata.containsKey(field) || result.containsKey(field)) {
        metadata[field] = result[field];
      }
    }
    data['metadata'] = metadata;
    return data;
  }

  Future<int> _writeBusiness(PendingSyncChange change, String petId) {
    final data = change.data!;
    switch (change.entityType) {
      case 'weight':
        return (database.update(database.weightRows)
              ..where((row) =>
                  row.id.equals(change.entityId) & row.petId.equals(petId)))
            .write(WeightRowsCompanion(
                imagesJson: Value(jsonEncode(data['images']))));
      case 'expense':
        return (database.update(database.expenseRows)
              ..where((row) =>
                  row.id.equals(change.entityId) & row.petId.equals(petId)))
            .write(ExpenseRowsCompanion(
                imagesJson: Value(jsonEncode(data['images']))));
      case 'event':
        return (database.update(database.eventRows)
              ..where((row) =>
                  row.id.equals(change.entityId) & row.petId.equals(petId)))
            .write(EventRowsCompanion(
                imagesJson: Value(jsonEncode(data['images']))));
      case 'photo':
        return (database.update(database.photoRows)
              ..where((row) =>
                  row.id.equals(change.entityId) & row.petId.equals(petId)))
            .write(PhotoRowsCompanion(
          url: Value(data['url'] as String),
          type: Value(data['type'] as String),
          mimeType: Value(data['mime_type'] as String),
          sizeBytes: Value(data['size_bytes'] as int),
          storageKey: Value(data['storage_key'] as String),
          durationSeconds: data.containsKey('duration_seconds')
              ? Value(data['duration_seconds'] as int?)
              : const Value.absent(),
          metadataJson: Value(jsonEncode(data['metadata'])),
        ));
      default:
        throw UnsupportedError('Unsupported native media entity');
    }
  }
}

class _Preparation {
  const _Preparation(this.outbox, this.business, this.references);
  final SyncOutboxRow outbox;
  final Map<String, dynamic> business;
  final Map<String, NativeMediaRow> references;
}

class _StalePreparation implements Exception {
  const _StalePreparation();
}

class _GuardedMediaRepository extends ApiPhotoRepository {
  _GuardedMediaRepository(super.client, this.requireCurrent);
  final Future<void> Function() requireCurrent;

  @override
  Future<Map<String, dynamic>> uploadInChunks(String petId,
          {required String filename,
          required List<int> bytes,
          String? uploadKey,
          Future<void> Function()? beforeSend}) =>
      super.uploadInChunks(petId,
          filename: filename,
          bytes: bytes,
          uploadKey: uploadKey, beforeSend: () async {
        await beforeSend?.call();
        // ApiClient invokes this after asynchronous token lookup, every request.
        await requireCurrent();
      });
}

bool _sameValue(Object? a, Object? b) {
  if (a is Map && b is Map) {
    return a.length == b.length &&
        a.keys.every((key) => b.containsKey(key) && _sameValue(a[key], b[key]));
  }
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var index = 0; index < a.length; index++) {
      if (!_sameValue(a[index], b[index])) return false;
    }
    return true;
  }
  return a == b;
}
