import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../api/client.dart';
import '../database/app_database.dart';
import '../models/photo.dart';
import '../models/saved_record_creation.dart';
import '../models/sync_change.dart';
import '../services/drift_sync_change_store.dart';
import '../services/media_access_service.dart';
import '../services/native_media_store.dart';
import '../services/native_pet_deletion_store.dart';
import '../services/record_creation_sync.dart';
import '../services/sync_change_builder.dart';
import '../services/sync_change_store.dart';
import '../utils/uuid.dart';
import 'photo_repository.dart';
import 'api_photo_repository.dart';
import 'record_sync_coordinator.dart';

class SyncingPhotoRepository implements PhotoRepository {
  const SyncingPhotoRepository({
    required PhotoRepository local,
    required ApiPhotoRepository remote,
    required Future<bool> Function() hasRemoteSession,
    AppDatabase? database,
    NativeMediaStore? media,
    bool Function()? isCurrentSession,
    SyncChangeStore changeStore = const SyncChangeStore(),
  })  : _local = local,
        _remote = remote,
        _hasRemoteSession = hasRemoteSession,
        _database = database,
        _media = media,
        _isCurrentSession = isCurrentSession,
        _changeStore = changeStore;

  final PhotoRepository _local;
  final ApiPhotoRepository _remote;
  final Future<bool> Function() _hasRemoteSession;
  final AppDatabase? _database;
  final NativeMediaStore? _media;
  final bool Function()? _isCurrentSession;
  final SyncChangeStore _changeStore;

  Map<String, int> get _mutations =>
      _photoMutations[_database ?? _local] ??= <String, int>{};
  RemoteReadTracker get _reads =>
      remoteReadTracker(_database ?? _local, 'photo');

  Future<Map<String, PendingSyncChange>> _pending() async => {
        for (final change in await _checked(_changeStore.listPending))
          if (change.entityType == 'photo') change.entityId: change,
      };

  String? _fingerprint(PetPhoto? photo) => photo == null
      ? null
      : jsonEncode(photoSyncChange(photo: photo, action: 'update').data);

  @override
  Future<Map<String, dynamic>> uploadMedia(
    String petId, {
    required String filename,
    required List<int> bytes,
  }) async {
    final media = _requireMediaStore();
    final content = Uint8List.fromList(bytes);
    final useRemote = await _checked(_hasRemoteSession);
    await _cache(() => _assertWritable(petId));
    // File IO and HTTP must stay outside the business/cache transaction.
    final staged = await _checked(
        () => media.stage(petId, filename: filename, bytes: content));
    final source = staged['url'] as String;
    final parentPending = await _writableCache(
        petId,
        () async => (await _checked(_changeStore.listPending)).any((change) =>
            change.entityType == 'pet' &&
            change.entityId == petId &&
            change.action != 'delete'));
    if (useRemote && !parentPending) {
      try {
        final uploaded = await _checked(() => media.upload(source, _remote));
        if (uploaded['type'] != staged['type']) {
          throw const FormatException('上传回执的媒体类型与原始文件不一致');
        }
        return _writableCache(petId, () async => uploaded);
      } catch (error) {
        _checkSession();
        if (!_isRetryableMediaFailure(error)) rethrow;
      }
    }
    await _checked(() => media.readLocalBytes(source));
    return _writableCache(petId, () async => staged);
  }

  NativeMediaStore _requireMediaStore() {
    _checkSession();
    _requireAtomicStore();
    final media = _media;
    final store = _changeStore as DriftSyncChangeStore;
    if (media == null ||
        !identical(media.database, _database) ||
        media.scope.namespace != store.scope.namespace) {
      throw StateError('媒体文件、照片与同步队列必须使用同一账号数据库');
    }
    return media;
  }

  Future<void> _validateMediaReference(String petId, PetPhoto photo) async {
    if (isManagedLocalMedia(photo.url)) {
      final media = _requireMediaStore();
      // The store checks the exact reference, namespace, file length and hash.
      await _checked(() => media.readLocalBytes(photo.url));
      final id = Uri.parse(photo.url).pathSegments.single.split('.').first;
      await _writableCache(petId, () async {
        final row = await (media.database.select(media.database.nativeMediaRows)
              ..where((row) => row.id.equals(id)))
            .getSingleOrNull();
        if (row == null ||
            row.namespace != media.scope.namespace ||
            row.petId != petId ||
            photo.type != row.mediaType ||
            (photo.mimeType != null && photo.mimeType != row.mimeType) ||
            (photo.sizeBytes != null && photo.sizeBytes != row.sizeBytes) ||
            photo.storageKey != null) {
          throw const FormatException('本地媒体索引与照片归属或元数据不一致');
        }
      });
      return;
    }
    final uri = Uri.tryParse(photo.url);
    if (photo.url.trim().isEmpty ||
        uri == null ||
        (uri.hasScheme && !const {'http', 'https'}.contains(uri.scheme))) {
      throw StateError('媒体文件尚未上传，请联网重新上传');
    }
  }

  Future<List<PetPhoto>> _visibleLocal(String petId) async {
    if (await _isSuppressed(petId)) return <PetPhoto>[];
    final photos = await _checked(() => _local.listPhotos(petId));
    final pending = await _pending();
    return photos
        .where((photo) => pending[photo.id]?.action != 'delete')
        .toList();
  }

  @override
  Future<List<PetPhoto>> listPhotos(String petId) async {
    final useRemote = await _checked(_hasRemoteSession);
    if (!useRemote) {
      return _cache(() => _visibleLocal(petId));
    }
    final before = await _cache(() async {
      if (await _isSuppressed(petId)) return null;
      return (
        rows: {
          for (final photo in await _checked(() => _local.listPhotos(petId)))
            photo.id: _fingerprint(photo),
        },
        pending: await _pending(),
        mutations: Map<String, int>.of(_mutations),
      );
    });
    if (before == null) return <PetPhoto>[];
    final order = _reads.start();
    final List<PetPhoto> remote;
    try {
      remote = await _checked(() => _remote.listPhotos(petId));
    } catch (error) {
      _checkSession();
      if (!_isTransportFailure(error)) rethrow;
      return _cache(() => _visibleLocal(petId));
    }
    _checkSession();
    final accepted = <String, ({String? fingerprint, DateTime? version})>{};
    return _cache(() async {
      if (await _isSuppressed(petId)) return <PetPhoto>[];
      for (final photo in remote) {
        _validateResponse(photo, petId);
      }
      final current = {
        for (final photo in await _checked(() => _local.listPhotos(petId)))
          photo.id: photo,
      };
      final pending = {...before.pending, ...await _pending()};
      final incoming = {for (final photo in remote) photo.id: photo};
      // Ack may remove a queue entry during the request. Fingerprints catch
      // external writes; committed revisions also catch create/delete and ABA.
      for (final id in {...current.keys, ...incoming.keys}) {
        if (pending.containsKey(id) ||
            before.mutations[id] != _mutations[id] ||
            !_reads.canApply(id,
                before: before.rows[id],
                current: _fingerprint(current[id]),
                order: order)) {
          continue;
        }
        final photo = incoming[id];
        if (photo != null) {
          await _checked(() => _local.updatePhoto(petId, photo));
        } else {
          await _checked(() => _local.deletePhoto(petId, id));
        }
        accepted[id] = (fingerprint: null, version: null);
      }
      final stored = await _checked(() => _local.listPhotos(petId));
      final byId = {for (final photo in stored) photo.id: photo};
      for (final id in accepted.keys.toList()) {
        accepted[id] = (fingerprint: _fingerprint(byId[id]), version: null);
      }
      return stored
          .where((photo) => pending[photo.id]?.action != 'delete')
          .toList();
    }, onCommitted: (_) => _reads.committed(order, accepted));
  }

  @override
  Future<PetPhoto> createPhoto(String petId, PetPhoto photo) =>
      _mutation(() async {
        _requireAtomicStore();
        final useRemote = await _checked(_hasRemoteSession);
        if (photo.petId != petId) {
          throw const FormatException('Photo has a different owner');
        }
        if (photo.isRecordAttachment) {
          // The record index owns attachment identities. A temporary UI
          // projection must not become a second server photo during fallback.
          if (!useRemote) {
            throw StateError('附件尚未同步，请联网刷新后重试');
          }
          await _cache(() => _assertWritable(petId));
          final canonical =
              await _checked(() => _remote.createPhoto(petId, photo));
          _validateResponse(canonical, petId);
          return _writableCache(petId, () async {
            final pending = (await _pending())[canonical.id];
            if (pending != null) {
              final current = await _findLocal(petId, canonical.id);
              if (pending.action == 'delete' || current == null) {
                throw StateError('附件有待同步修改，请同步后重试');
              }
              return current;
            }
            return _local.updatePhoto(petId, canonical);
          }, onCommitted: (saved) => _markMutation(saved.id));
        }
        await _validateMediaReference(petId, photo);
        final draft = photo.id.isEmpty ? photo.copyWith(id: uuidV4()) : photo;
        return _remote.runCreation(_changeStore, (pushCreate) async {
          final prepared = await _prepareCreation(petId, draft);
          try {
            if (!useRemote) throw const RecordCreationUnconfirmed();
            await pushCreate(prepared.pending);
            _checkSession();
            final current =
                await _writableCache(petId, () => _findLocal(petId, draft.id));
            if (current == null) throw StateError('照片已被删除，请刷新后重试');
            return current;
          } catch (error) {
            _checkSession();
            final definitive = error is RecordCreationRejected
                ? error.isDefinitive
                : error is ApiException &&
                    const {400, 401, 403, 404, 409, 422}
                        .contains(error.statusCode);
            if (definitive) {
              ({bool removed, PetPhoto? current}) outcome;
              try {
                outcome = await _writableCache(petId, () async {
                  final current = await _findLocal(petId, draft.id);
                  final pending = (await _pending())[draft.id];
                  if (pending != null &&
                      jsonEncode(pending.toPushJson()) ==
                          jsonEncode(prepared.pending.toPushJson()) &&
                      _fingerprint(current) == _fingerprint(prepared.photo)) {
                    await _local.deletePhoto(petId, draft.id);
                    await _changeStore.reconcilePush(
                        submitted: [pending],
                        acknowledgedLocalIds: {pending.localId},
                        isCurrentSession: _isCurrentSession);
                    return (removed: true, current: current);
                  }
                  return (removed: false, current: current);
                }, onCommitted: (result) {
                  if (result.removed) _markMutation(draft.id);
                });
              } catch (cleanupError) {
                _checkSession();
                return _reportSavedCreation(
                    petId, prepared.photo, cleanupError);
              }
              if (!outcome.removed) {
                final current = outcome.current;
                if (current == null) {
                  throw StateError('照片已被删除，请刷新后重试');
                }
                // Preparation can replace URLs without changing localId. A
                // rejection of that mapped request cannot undo this snapshot.
                return _reportSavedCreation(petId, current, error);
              }
              rethrow;
            }
            // The durable identity remains visible even if response parsing or
            // queue acknowledgement fails after the server committed.
            return _reportSavedCreation(petId, prepared.photo, error);
          }
        }, isCurrentSession: _isCurrentSession);
      });

  Future<({PetPhoto photo, PendingSyncChange pending})> _prepareCreation(
      String petId, PetPhoto draft) async {
    ({PetPhoto photo, PendingSyncChange pending})? prepared;
    try {
      return await _writableCache(petId, () async {
        final saved = await _local.createPhoto(petId, draft);
        _validateResponse(saved, petId, id: draft.id);
        final pending = await _enqueue(saved, 'create');
        prepared = (photo: saved, pending: pending);
        return prepared!;
      }, onCommitted: (saved) => _markMutation(saved.photo.id));
    } catch (error) {
      _checkSession();
      final attempted = prepared;
      if (attempted != null) {
        // A driver can fail after COMMIT. Confirm the exact durable snapshot
        // before reporting a failed creation that could be retried with a new ID.
        final durable = await _writableCache(petId, () async {
          final pending = (await _pending())[draft.id];
          return pending != null &&
              jsonEncode(pending.toPushJson()) ==
                  jsonEncode(attempted.pending.toPushJson()) &&
              _fingerprint(await _findLocal(petId, draft.id)) ==
                  _fingerprint(attempted.photo);
        });
        if (durable) {
          _markMutation(draft.id);
          return _reportSavedCreation(petId, attempted.photo, error);
        }
      }
      rethrow;
    }
  }

  @override
  Future<PetPhoto> updatePhoto(String petId, PetPhoto photo) =>
      _mutation(() async {
        _requireAtomicStore();
        _validateResponse(photo, petId);
        final useRemote = await _checked(_hasRemoteSession);
        final queued = await _writableCache(petId, () async {
          if (photo.isRecordAttachment &&
              await _findLocal(petId, photo.id) == null) {
            throw StateError('附件尚未同步，请联网刷新后重试');
          }
          return (await _pending()).containsKey(photo.id);
        });
        if (useRemote && !queued) {
          PetPhoto? remote;
          try {
            remote = await _checked(() => _remote.updatePhoto(petId, photo));
          } catch (error) {
            _checkSession();
            if (!_isTransportFailure(error)) rethrow;
          }
          if (remote != null) {
            _checkSession();
            _validateResponse(remote, petId, id: photo.id);
            final updated = remote;
            return _writableCache(
                petId, () => _local.updatePhoto(petId, updated),
                onCommitted: (photo) => _markMutation(photo.id));
          }
        }
        return _writableCache(petId, () async {
          final saved = await _local.updatePhoto(petId, photo);
          await _enqueue(saved, 'update');
          return saved;
        }, onCommitted: (photo) => _markMutation(photo.id));
      });

  @override
  Future<void> deletePhoto(String petId, String id) => _mutation(() async {
        _requireAtomicStore();
        final useRemote = await _checked(_hasRemoteSession);
        final queued = await _writableCache(petId, () async {
          final photo = await _findLocal(petId, id);
          if (photo?.isRecordAttachment == true) {
            throw StateError('记录附件请在对应记录中删除');
          }
          return (await _pending()).containsKey(id);
        });
        if (useRemote && !queued) {
          try {
            await _checked(() => _remote.deletePhoto(petId, id));
            return _writableCache(petId, () => _local.deletePhoto(petId, id),
                onCommitted: (_) => _markMutation(id));
          } catch (error) {
            _checkSession();
            if (!_isTransportFailure(error)) rethrow;
          }
        }
        return _writableCache(petId, () async {
          final current = await _findLocal(petId, id);
          final pending = (await _pending())[id];
          if (current == null && pending == null) {
            throw StateError('照片尚未缓存，联网刷新后重试');
          }
          await _local.deletePhoto(petId, id);
          await _enqueueDelete(petId, id, pending);
        }, onCommitted: (_) => _markMutation(id));
      });

  Future<PetPhoto?> _findLocal(String petId, String id) async =>
      (await _checked(() => _local.listPhotos(petId)))
          .where((photo) => photo.id == id)
          .firstOrNull;

  Future<PendingSyncChange> _enqueue(PetPhoto photo, String action) async {
    final previous = (await _pending())[photo.id];
    final change =
        _newer(photoSyncChange(photo: photo, action: action), previous);
    await _changeStore.enqueue(change, isCurrentSession: _isCurrentSession);
    return change;
  }

  Future<void> _enqueueDelete(
      String petId, String id, PendingSyncChange? previous) async {
    final change = _newer(
        tombstoneSyncChange(entityType: 'photo', entityId: id)
            .copyWith(data: {'pet_id': petId}),
        previous);
    await _changeStore.enqueue(change, isCurrentSession: _isCurrentSession);
  }

  PendingSyncChange _newer(
      PendingSyncChange next, PendingSyncChange? previous) {
    if (previous == null || next.updatedAt.isAfter(previous.updatedAt)) {
      return next;
    }
    final version = previous.updatedAt.add(const Duration(microseconds: 1));
    return next.copyWith(
        updatedAt: version,
        localId:
            'photo:${next.entityId}:${next.action}:${version.microsecondsSinceEpoch}');
  }

  void _requireAtomicStore() {
    final store = _changeStore;
    if (_database == null ||
        store is! DriftSyncChangeStore ||
        !identical(store.database, _database)) {
      throw StateError('照片与同步队列必须使用同一账号数据库');
    }
  }

  Future<T> _mutation<T>(Future<T> Function() work) =>
      guardRecordMutation(_database ?? _local, 'photo', () async {
        _checkSession();
        return work();
      });

  void _markMutation(String id) => _mutations[id] = (_mutations[id] ?? 0) + 1;

  void _checkSession() {
    if (_isCurrentSession?.call() == false) {
      throw StateError('Session changed; retry with the current account');
    }
  }

  Future<T> _checked<T>(Future<T> Function() operation) async {
    _checkSession();
    try {
      return await operation();
    } finally {
      _checkSession();
    }
  }

  Future<T> _cache<T>(Future<T> Function() operation,
          {void Function(T)? onCommitted}) =>
      _checked(
        () => guardRecordCache(_database ?? _local, () async {
          _checkSession();
          // Native providers supply the local repository's account connection.
          final result =
              await (_database?.transaction(() => _checked(operation)) ??
                  _checked(operation));
          _checkSession();
          onCommitted?.call(result);
          return result;
        }),
      );

  Future<bool> _isSuppressed(String petId) async {
    final database = _database;
    return database != null &&
        await NativePetDeletionStore(database).isSuppressed(petId);
  }

  Future<void> _assertWritable(String petId) async {
    final database = _database;
    if (database != null) {
      await NativePetDeletionStore(database).assertWritable(petId);
    }
  }

  Future<T> _writableCache<T>(String petId, Future<T> Function() operation,
          {void Function(T)? onCommitted}) =>
      _cache(() async {
        await _assertWritable(petId);
        return operation();
      }, onCommitted: onCommitted);

  Future<Never> _reportSavedCreation(
          String petId, PetPhoto saved, Object error) =>
      _writableCache<Never>(petId, () async {
        // Throw inside the guarded read so a failing COMMIT does not replace
        // an already durable outcome. Deleted children never reach this path.
        throw SavedRecordCreation(saved, error);
      });

  void _validateResponse(PetPhoto photo, String petId, {String? id}) {
    if (photo.petId != petId ||
        photo.id.isEmpty ||
        (id != null && photo.id != id)) {
      throw const FormatException('Photo response has a different owner or ID');
    }
  }
}

// Providers recreating wrappers over one cache retain in-flight read guards.
final _photoMutations = Expando<Map<String, int>>();

bool _isTransportFailure(Object error) =>
    error is http.ClientException ||
    error is SocketException ||
    error is TimeoutException;

bool _isRetryableMediaFailure(Object error) =>
    _isTransportFailure(error) ||
    (error is ApiException &&
        const {500, 502, 503, 504}.contains(error.statusCode));
