import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../database/app_database.dart';
import '../models/sync_change.dart';
import '../services/sync_change_builder.dart';
import '../services/sync_change_store.dart';

class RecordSyncCoordinator<R, D> {
  RecordSyncCoordinator({
    required this.database,
    required this.entityType,
    required this.localList,
    required this.remoteList,
    required this.localGet,
    required this.remoteGet,
    required this.localCreate,
    required this.remoteCreate,
    required this.localUpdate,
    required this.remoteUpdate,
    required this.localDelete,
    required this.remoteDelete,
    required this.upsert,
    required this.replace,
    required this.change,
    required this.hasRemoteSession,
    required this.store,
    this.isCurrentSession,
  }) : _gates = _cacheGates[database] ??= _RecordGates();

  final AppDatabase database;
  final String entityType;
  final Future<List<R>> Function(String) localList, remoteList;
  final Future<R?> Function(String, String) localGet, remoteGet;
  final Future<R> Function(String, D) localCreate, remoteCreate;
  final Future<R> Function(String, String, D) localUpdate, remoteUpdate;
  final Future<void> Function(String, String) localDelete, remoteDelete;
  final Future<void> Function(R) upsert;
  final Future<void> Function(String, List<R>) replace;
  final PendingSyncChange Function(R, String) change;
  final Future<bool> Function() hasRemoteSession;
  final bool Function()? isCurrentSession;
  final SyncChangeStore store;
  final _RecordGates _gates;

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
    final before = await _cache(() async => (
          rows: {for (final row in await localList(petId)) _id(row): row},
          pending: await _pending(),
        ));
    if (!await hasRemoteSession()) return before.rows.values.toList();
    _checkSession();
    final order = ++_gates.sequence;
    final List<R> remote;
    try {
      remote = await remoteList(petId);
    } catch (error) {
      if (!_isTransportFailure(error)) rethrow;
      return _cache(() => localList(petId));
    }
    for (final row in remote) {
      _validate(row, petId);
    }
    return _cache(() async {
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
    final before = await _cache(() async => (
          row: await localGet(petId, id),
          pending: (await _pending())[id],
        ));
    if (before.pending?.action == 'delete') return null;
    if (before.pending != null || !await hasRemoteSession()) return before.row;
    _checkSession();
    final order = ++_gates.sequence;
    final R? remote;
    try {
      remote = await remoteGet(petId, id);
    } catch (error) {
      if (!_isTransportFailure(error)) rethrow;
      return _cache(() => localGet(petId, id));
    }
    if (remote != null) _validate(remote, petId, id);
    return _cache(() async {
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
          return _cache(() => localCreate(petId, draft));
        }
        _checkSession();
        final order = ++_gates.sequence;
        final R remote;
        try {
          remote = await remoteCreate(petId, draft);
        } catch (error) {
          if (!_isTransportFailure(error)) rethrow;
          return _cache(() async {
            final record = await localCreate(petId, draft);
            await _enqueue(change(record, 'create'));
            return record;
          });
        }
        _validate(remote, petId);
        // Local persistence failures must not run the offline-create branch.
        return _cache(() async {
          final id = _id(remote);
          if (!_canApplyRemote(id, remote, order)) {
            final current = await localGet(petId, id);
            if (current == null) throw StateError('记录已被删除，请刷新后重试');
            return current;
          }
          await upsert(remote);
          _rememberRemote(id, remote, await localGet(petId, id), order);
          return remote;
        });
      });

  Future<R> update(String petId, String id, D draft) => _mutation(() async {
        if (!await hasRemoteSession()) {
          return _cache(() => localUpdate(petId, id, draft));
        }
        final before = await _cache(() async => (
              row: await localGet(petId, id),
              queued: (await _pending()).containsKey(id),
            ));
        Future<R> savePending() => _cache(() async {
              final record = await localUpdate(petId, id, draft);
              await _enqueue(change(record, 'update'));
              return record;
            });
        // A pending create may not exist on the server yet. Keep the same ID
        // and coalesce its next edit instead of sending a premature REST PUT.
        if (before.queued) return savePending();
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
        return _cache(() async {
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
          return _cache(() => localDelete(petId, id));
        }
        Future<void> savePending() => _cache(() async {
              await localDelete(petId, id);
              await _enqueue(
                  tombstoneSyncChange(entityType: entityType, entityId: id));
            });
        if (await _cache(() async => (await _pending()).containsKey(id))) {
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
        return _cache(() async {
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
