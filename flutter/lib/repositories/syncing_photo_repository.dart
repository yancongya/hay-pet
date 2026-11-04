import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../database/app_database.dart';
import '../models/photo.dart';
import '../models/sync_change.dart';
import '../services/sync_change_builder.dart';
import '../services/sync_change_store.dart';
import 'photo_repository.dart';
import 'record_sync_coordinator.dart';

class SyncingPhotoRepository implements PhotoRepository {
  const SyncingPhotoRepository({
    required PhotoRepository local,
    required PhotoRepository remote,
    required Future<bool> Function() hasRemoteSession,
    AppDatabase? database,
    bool Function()? isCurrentSession,
    SyncChangeStore changeStore = const SyncChangeStore(),
  })  : _local = local,
        _remote = remote,
        _hasRemoteSession = hasRemoteSession,
        _database = database,
        _isCurrentSession = isCurrentSession,
        _changeStore = changeStore;

  final PhotoRepository _local;
  final PhotoRepository _remote;
  final Future<bool> Function() _hasRemoteSession;
  final AppDatabase? _database;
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
    final useRemote = await _checked(_hasRemoteSession);
    if (useRemote) {
      try {
        return await _checked(
          () => _remote.uploadMedia(petId, filename: filename, bytes: bytes),
        );
      } catch (error) {
        _checkSession();
        if (!_isTransportFailure(error)) rethrow;
      }
    }
    return _cache(
      () => _local.uploadMedia(petId, filename: filename, bytes: bytes),
    );
  }

  Future<List<PetPhoto>> _visibleLocal(String petId) async {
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
    final before = await _cache(() async => (
          rows: {
            for (final photo in await _checked(() => _local.listPhotos(petId)))
              photo.id: _fingerprint(photo),
          },
          pending: await _pending(),
          mutations: Map<String, int>.of(_mutations),
        ));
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
    for (final photo in remote) {
      _validateResponse(photo, petId);
    }
    final accepted = <String, ({String? fingerprint, DateTime? version})>{};
    return _cache(() async {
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
  Future<PetPhoto> createPhoto(String petId, PetPhoto photo) async {
    final useRemote = await _checked(_hasRemoteSession);
    if (useRemote) {
      PetPhoto? remote;
      try {
        remote = await _checked(() => _remote.createPhoto(petId, photo));
      } catch (error) {
        _checkSession();
        if (!_isTransportFailure(error)) rethrow;
      }
      if (remote != null) {
        _checkSession();
        _validateResponse(remote, petId);
        final created = remote;
        return _cache(() => _local.updatePhoto(petId, created),
            onCommitted: (photo) => _markMutation(photo.id));
      }
    }
    // PhotoNotifier owns enqueueing; this transaction covers only the cache.
    return _cache(() => _local.createPhoto(petId, photo),
        onCommitted: (photo) => _markMutation(photo.id));
  }

  @override
  Future<PetPhoto> updatePhoto(String petId, PetPhoto photo) async {
    final useRemote = await _checked(_hasRemoteSession);
    final queued = (await _pending()).containsKey(photo.id);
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
        return _cache(() => _local.updatePhoto(petId, updated),
            onCommitted: (photo) => _markMutation(photo.id));
      }
    }
    return _cache(() => _local.updatePhoto(petId, photo),
        onCommitted: (photo) => _markMutation(photo.id));
  }

  @override
  Future<void> deletePhoto(String petId, String id) async {
    final useRemote = await _checked(_hasRemoteSession);
    final queued = (await _pending()).containsKey(id);
    if (useRemote && !queued) {
      try {
        await _checked(() => _remote.deletePhoto(petId, id));
      } catch (error) {
        _checkSession();
        if (!_isTransportFailure(error)) rethrow;
      }
    }
    return _cache(() => _local.deletePhoto(petId, id),
        onCommitted: (_) => _markMutation(id));
  }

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
