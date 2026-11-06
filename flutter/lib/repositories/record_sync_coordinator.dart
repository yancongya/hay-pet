import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../api/client.dart';
import '../database/app_database.dart';
import '../models/sync_change.dart';
import '../models/saved_record_creation.dart';
import '../services/native_pet_deletion_store.dart';
import '../services/sync_change_builder.dart';
import '../services/sync_change_store.dart';
import '../services/record_creation_sync.dart';

class RecordSyncCoordinator<R, D> {
  RecordSyncCoordinator({
    required this.database,
    required this.entityType,
    required this.localList,
    required this.remoteList,
    required this.localGet,
    required this.remoteGet,
    required this.localCreate,
    required this.runCreate,
    required this.localUpdate,
    required this.remoteUpdate,
    required this.localDelete,
    required this.remoteDelete,
    required this.upsert,
    required this.replace,
    required this.change,
    required this.hasRemoteSession,
    required this.store,
    this.requiresMediaUpload,
    this.isCurrentSession,
  })  : _gates = _cacheGates[database] ??= _RecordGates(),
        _deletions = NativePetDeletionStore(database);

  final AppDatabase database;
  final String entityType;
  final Future<List<R>> Function(String) localList, remoteList;
  final Future<R?> Function(String, String) localGet, remoteGet;
  final Future<R> Function(String, D) localCreate;
  final Future<R> Function(Future<R> Function(PushCreation)) runCreate;
  final Future<R> Function(String, String, D) localUpdate, remoteUpdate;
  final Future<void> Function(String, String) localDelete, remoteDelete;
  final Future<void> Function(R) upsert;
  final Future<void> Function(String, List<R>) replace;
  final PendingSyncChange Function(R, String) change;
  final Future<bool> Function() hasRemoteSession;
  final bool Function()? isCurrentSession;
  final SyncChangeStore store;
  final bool Function(D)? requiresMediaUpload;
  final _RecordGates _gates;
  final NativePetDeletionStore _deletions;

  void _checkSession() {
    if (isCurrentSession?.call() == false) {
      throw StateError('登录账号已变更，请重试');
    }
  }

  Future<T> _cache<T>(Future<T> Function() operation) =>
      _gates.cache.run(() async {
        _checkSession();
        final previous = Map<String, _RemoteSnapshot>.of(_gates.remote);
        try {
          return await database.transaction(() async {
            final result = await operation();
            _checkSession();
            return result;
          });
        } catch (_) {
          _gates.remote
            ..clear()
            ..addAll(previous);
          rethrow;
        }
      });

  Future<T> _writableCache<T>(String petId, Future<T> Function() operation) =>
      _cache(() async {
        await _deletions.assertWritable(petId);
        return operation();
      });

  Future<T> _mutation<T>(Future<T> Function() operation) =>
      (_gates.mutations[entityType] ??= _Serial()).run(() {
        _checkSession();
        return operation();
      });

  String _id(R record) => change(record, 'update').entityId;
  String? _fingerprint(R? record) =>
      record == null ? null : jsonEncode(change(record, 'update').data);

  String _key(String id) => '$entityType::$id';

  bool _locallyChanged(String id, R? before, R? current) {
    if (_fingerprint(before) == _fingerprint(current)) return false;
    final known = _gates.remote[_key(id)];
    return known == null || known.fingerprint != _fingerprint(current);
  }

  bool _canApplyRemote(String id, R? incoming, int order) {
    final known = _gates.remote[_key(id)];
    if (known == null) return true;
    if (known.version != null && incoming != null) {
      final comparison =
          change(incoming, 'update').updatedAt.compareTo(known.version!);
      if (comparison != 0) return comparison > 0;
    }
    return order >= known.order;
  }

  void _rememberRemote(String id, R? incoming, R? stored, int order) {
    _gates.remote[_key(id)] = _RemoteSnapshot(
      fingerprint: _fingerprint(stored),
      version: incoming == null ? null : change(incoming, 'update').updatedAt,
      order: order,
    );
  }

  Future<void> _enqueue(PendingSyncChange pending) async {
    _checkSession();
    await store.enqueue(pending, isCurrentSession: isCurrentSession);
  }

  void _validate(R record, String petId, [String? id]) {
    final snapshot = change(record, 'update');
    if (snapshot.data?['pet_id'] != petId ||
        (id != null && snapshot.entityId != id)) {
      throw const FormatException(
          'Record response has a different owner or ID');
    }
  }

  Future<Map<String, PendingSyncChange>> _pending() async => {
        for (final item in await store.listPending())
          if (item.entityType == entityType) item.entityId: item,
      };

  Future<List<R>> list(String petId) async {
    final before = await _cache(() async {
      if (await _deletions.isSuppressed(petId)) return null;
      return (
        rows: {for (final row in await localList(petId)) _id(row): row},
        pending: await _pending(),
      );
    });
    if (before == null) return <R>[];
    Future<List<R>> visibleLocal() => _cache(() async {
          if (await _deletions.isSuppressed(petId)) return <R>[];
          return localList(petId);
        });
    if (!await hasRemoteSession()) return visibleLocal();
    _checkSession();
    final order = ++_gates.sequence;
    final List<R> remote;
    try {
      remote = await remoteList(petId);
    } catch (error) {
      if (!_isTransportFailure(error)) rethrow;
      return visibleLocal();
    }
    return _cache(() async {
      if (await _deletions.isSuppressed(petId)) return <R>[];
      for (final row in remote) {
        _validate(row, petId);
      }
      final current = {for (final row in await localList(petId)) _id(row): row};
      final pending = {...before.pending, ...await _pending()};
      final incoming = {for (final row in remote) _id(row): row};
      final merged = <String, R>{};
      final accepted = <String>{};
      // A queue item may be acknowledged during this read. Compare full local
      // snapshots too; second-precision timestamps cannot identify every edit.
      for (final id in {
        ...before.rows.keys,
        ...current.keys,
        ...incoming.keys,
        ...pending.keys,
      }) {
        if (pending[id]?.action == 'delete') {
          continue;
        } else if (pending.containsKey(id) ||
            _locallyChanged(id, before.rows[id], current[id]) ||
            !_canApplyRemote(id, incoming[id], order)) {
          if (current.containsKey(id)) {
            merged[id] = current[id] as R;
          }
        } else {
          accepted.add(id);
          if (incoming.containsKey(id)) merged[id] = incoming[id] as R;
        }
      }
      _checkSession();
      await replace(petId, merged.values.toList());
      final stored = await localList(petId);
      final byId = {for (final row in stored) _id(row): row};
      for (final id in accepted) {
        _rememberRemote(id, incoming[id], byId[id], order);
      }
      return stored;
    });
  }

  Future<R?> get(String petId, String id) async {
    final before = await _cache(() async {
      if (await _deletions.isSuppressed(petId)) return null;
      return (
        row: await localGet(petId, id),
        pending: (await _pending())[id],
      );
    });
    if (before == null) return null;
    Future<R?> visibleLocal() => _cache(() async {
          if (await _deletions.isSuppressed(petId) ||
              (await _pending())[id]?.action == 'delete') {
            return null;
          }
          return localGet(petId, id);
        });
    if (before.pending?.action == 'delete') return null;
    if (before.pending != null || !await hasRemoteSession()) {
      return visibleLocal();
    }
    _checkSession();
    final order = ++_gates.sequence;
    final R? remote;
    try {
      remote = await remoteGet(petId, id);
    } catch (error) {
      if (!_isTransportFailure(error)) rethrow;
      return visibleLocal();
    }
    return _cache(() async {
      if (await _deletions.isSuppressed(petId)) return null;
      if (remote != null) _validate(remote, petId, id);
      final current = await localGet(petId, id);
      if ((await _pending()).containsKey(id) ||
          _locallyChanged(id, before.row, current) ||
          !_canApplyRemote(id, remote, order)) {
        return current;
      }
      _checkSession();
      if (remote == null) {
        await localDelete(petId, id);
      } else {
        await upsert(remote);
      }
      _rememberRemote(id, remote, await localGet(petId, id), order);
      return remote;
    });
  }

  Future<R> create(String petId, D draft) => _mutation(() async {
        if (!await hasRemoteSession()) {
          return _writableCache(petId, () => localCreate(petId, draft));
        }
        return runCreate((pushCreate) async {
          _checkSession();
          final order = ++_gates.sequence;
          final prepared = await _writableCache(petId, () async {
            final record = await localCreate(petId, draft);
            _validate(record, petId);
            final pending = change(record, 'create');
            await _enqueue(pending);
            return (
              record: record,
              pending: pending,
              fingerprint: _fingerprint(await localGet(petId, _id(record)))
            );
          });
          final id = _id(prepared.record);
          try {
            await pushCreate(prepared.pending);
          } catch (error) {
            _checkSession();
            if (_isDefinitiveCreateFailure(error)) {
              final outcome = await _afterDurableCreate(
                  petId,
                  prepared.record,
                  () => _writableCache(petId, () async {
                        final pending = (await _pending())[id];
                        final current = await localGet(petId, id);
                        if (pending != null &&
                            _sameMutation(pending, prepared.pending) &&
                            _fingerprint(current) == prepared.fingerprint) {
                          await localDelete(petId, id);
                          await store.reconcilePush(
                              submitted: [pending],
                              acknowledgedLocalIds: {pending.localId},
                              isCurrentSession: isCurrentSession);
                          return (removed: true, current: current);
                        }
                        return (removed: false, current: current);
                      }));
              if (!outcome.removed) {
                final current = outcome.current;
                if (current == null) throw StateError('记录已被删除，请刷新后重试');
                // Media preparation or a concurrent edit can replace the
                // snapshot without replacing this already-saved record ID.
                return _reportSavedCreation(petId, current, error);
              }
              rethrow;
            }
            if (!_isUncertainCreateFailure(error)) {
              return _reportSavedCreation(petId, prepared.record, error);
            }
            return _afterDurableCreate(
                petId,
                prepared.record,
                () => _writableCache(petId, () async {
                      final pending = (await _pending())[id];
                      if (pending != null &&
                          _sameMutation(pending, prepared.pending) &&
                          error is! RecordCreationRejected &&
                          error is! RecordCreationUnconfirmed) {
                        await store.reconcilePush(submitted: [
                          pending
                        ], retryErrors: {
                          pending.localId: '创建结果尚未确认，将使用同一记录重试'
                        }, isCurrentSession: isCurrentSession);
                      }
                      final current = await localGet(petId, id);
                      if (current == null) throw StateError('记录已被删除，请刷新后重试');
                      return _fingerprint(current) == prepared.fingerprint
                          ? prepared.record
                          : current;
                    }));
          }
          return _afterDurableCreate(
              petId,
              prepared.record,
              () => _writableCache(petId, () async {
                    final current = await localGet(petId, id);
                    if (current == null) throw StateError('记录已被删除，请刷新后重试');
                    if (!(await _pending()).containsKey(id) &&
                        _fingerprint(current) == prepared.fingerprint) {
                      // A confirmed push has a known request order, but its server version
                      // may be clock-clamped. The next fresh pull/read supplies that version.
                      _gates.remote[_key(id)] = _RemoteSnapshot(
                          fingerprint: _fingerprint(current),
                          version: null,
                          order: order);
                    }
                    return _fingerprint(current) == prepared.fingerprint
                        ? prepared.record
                        : current;
                  }));
        });
      });

  Future<T> _afterDurableCreate<T>(
      String petId, R saved, Future<T> Function() work) async {
    try {
      return await work();
    } catch (error) {
      _checkSession();
      return _reportSavedCreation(petId, saved, error);
    }
  }

  Future<Never> _reportSavedCreation(String petId, R saved, Object error) =>
      _writableCache<Never>(petId, () async {
        // Check before publishing the saved child, then roll back this read-only
        // transaction. A failing COMMIT must not erase a durable saved outcome.
        throw SavedRecordCreation(saved, error);
      });

  bool _sameMutation(PendingSyncChange current, PendingSyncChange submitted) =>
      current.localId == submitted.localId &&
      jsonEncode(current.toPushJson()) == jsonEncode(submitted.toPushJson());

  bool _isDefinitiveCreateFailure(Object error) {
    if (error is RecordCreationRejected) return error.isDefinitive;
    return error is ApiException &&
        const {400, 401, 403, 404, 409, 422}.contains(error.statusCode);
  }

  bool _isUncertainCreateFailure(Object error) =>
      _isTransportFailure(error) ||
      error is FormatException ||
      error is TypeError ||
      error is RecordCreationRejected ||
      (error is ApiException &&
          (error.statusCode >= 500 ||
              error.statusCode == 408 ||
              error.statusCode == 429));

  Future<R> update(String petId, String id, D draft) => _mutation(() async {
        if (!await hasRemoteSession()) {
          return _writableCache(petId, () => localUpdate(petId, id, draft));
        }
        final before = await _writableCache(
            petId,
            () async => (
                  row: await localGet(petId, id),
                  queued: (await _pending()).containsKey(id),
                ));
        Future<R> savePending() => _writableCache(petId, () async {
              final record = await localUpdate(petId, id, draft);
              await _enqueue(change(record, 'update'));
              return record;
            });
        // A pending create may not exist on the server yet. Keep the same ID
        // and coalesce its next edit instead of sending a premature REST PUT.
        if (before.queued || requiresMediaUpload?.call(draft) == true) {
          return savePending();
        }
        _checkSession();
        final order = ++_gates.sequence;
        final R remote;
        try {
          remote = await remoteUpdate(petId, id, draft);
        } catch (error) {
          if (!_isTransportFailure(error)) rethrow;
          return savePending();
        }
        _validate(remote, petId, id);
        return _writableCache(petId, () async {
          final current = await localGet(petId, id);
          if (_locallyChanged(id, before.row, current) ||
              !_canApplyRemote(id, remote, order)) {
            if (current == null) throw StateError('记录已被删除，请刷新后重试');
            return current;
          }
          await upsert(remote);
          _rememberRemote(id, remote, await localGet(petId, id), order);
          return remote;
        });
      });

  Future<void> delete(String petId, String id) => _mutation(() async {
        if (!await hasRemoteSession()) {
          return _writableCache(petId, () => localDelete(petId, id));
        }
        Future<void> savePending() => _writableCache(petId, () async {
              await localDelete(petId, id);
              await _enqueue(tombstoneSyncChange(
                  entityType: entityType, entityId: id, petId: petId));
            });
        if (await _writableCache(
            petId, () async => (await _pending()).containsKey(id))) {
          return savePending();
        }
        _checkSession();
        final order = ++_gates.sequence;
        try {
          await remoteDelete(petId, id);
        } catch (error) {
          if (!_isTransportFailure(error)) rethrow;
          return savePending();
        }
        return _writableCache(petId, () async {
          if (!_canApplyRemote(id, null, order) &&
              await localGet(petId, id) != null) {
            throw StateError('记录已发生变化，请刷新后重试');
          }
          await localDelete(petId, id);
          _rememberRemote(id, null, null, order);
        });
      });
}

bool _isTransportFailure(Object error) =>
    error is http.ClientException ||
    error is SocketException ||
    error is TimeoutException;

// Re-created repositories sharing one Drift connection must use the same gates.
final _cacheGates = Expando<_RecordGates>();

final _remoteReadTrackers = Expando<Map<String, RemoteReadTracker>>();

RemoteReadTracker remoteReadTracker(Object scope, String entityType) =>
    (_remoteReadTrackers[scope] ??= {})[entityType] ??= RemoteReadTracker();

class RemoteReadTracker {
  int _sequence = 0;
  final _known = <String, _RemoteSnapshot>{};

  int start() => ++_sequence;

  bool canApply(String id,
      {required String? before,
      required String? current,
      required int order,
      DateTime? version}) {
    final known = _known[id];
    if (before != current && (known == null || known.fingerprint != current)) {
      return false;
    }
    if (known == null) return true;
    if (known.version != null && version != null) {
      final comparison = version.compareTo(known.version!);
      if (comparison != 0) return comparison > 0;
    }
    return order >= known.order;
  }

  // Call under the cache gate, after the database transaction has committed.
  void committed(int order,
      Map<String, ({String? fingerprint, DateTime? version})> snapshots) {
    for (final entry in snapshots.entries) {
      _known[entry.key] = _RemoteSnapshot(
        fingerprint: entry.value.fingerprint,
        version: entry.value.version,
        order: order,
      );
    }
  }
}

Future<T> guardRecordCache<T>(Object scope, Future<T> Function() operation) =>
    (_cacheGates[scope] ??= _RecordGates()).cache.run(operation);

Future<T> guardRecordMutation<T>(
        Object scope, String entityType, Future<T> Function() operation) =>
    ((_cacheGates[scope] ??= _RecordGates()).mutations[entityType] ??=
            _Serial())
        .run(operation);

void rememberPulledRecord(
  Object scope, {
  required String entityType,
  required String entityId,
  required Map<String, dynamic>? stored,
  required DateTime? version,
}) {
  final gates = _cacheGates[scope] ??= _RecordGates();
  gates.remote['$entityType::$entityId'] = _RemoteSnapshot(
    fingerprint: stored == null ? null : jsonEncode(stored),
    version: version,
    order: ++gates.sequence,
  );
}

class _RecordGates {
  final cache = _Serial();
  final mutations = <String, _Serial>{};
  final remote = <String, _RemoteSnapshot>{};
  int sequence = 0;
}

class _RemoteSnapshot {
  const _RemoteSnapshot(
      {required this.fingerprint, required this.version, required this.order});
  final String? fingerprint;
  final DateTime? version;
  final int order;
}

class _Serial {
  Future<void>? _tail;

  Future<T> run<T>(Future<T> Function() operation) {
    final previous = _tail;
    final done = Completer<void>();
    _tail = done.future;
    return () async {
      if (previous != null) await previous;
      try {
        return await operation();
      } finally {
        if (identical(_tail, done.future)) _tail = null;
        done.complete();
      }
    }();
  }
}
