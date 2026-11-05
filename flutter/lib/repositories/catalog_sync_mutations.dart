import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../api/client.dart';
import '../database/app_database.dart';
import '../models/saved_record_creation.dart';
import '../models/sync_change.dart';
import '../services/drift_sync_change_store.dart';
import '../services/record_creation_sync.dart';
import '../services/sync_change_builder.dart';
import '../services/sync_change_store.dart';
import 'record_sync_coordinator.dart';

typedef RunCatalogMutation = Future<T> Function<T>(
    Future<T> Function(PushCreation push) operation);

/// Account catalogs share durable mutations, but retain their own read/merge rules.
class CatalogSyncMutations<R, D> {
  CatalogSyncMutations({
    required this.database,
    required this.entityType,
    required this.store,
    required this.localGet,
    required this.localCreate,
    required this.localUpdate,
    required this.localDelete,
    required this.restore,
    required this.remove,
    required this.change,
    required this.run,
    required this.hasRemoteSession,
    required this.onCommitted,
    this.isDeleted,
    this.isCurrentSession,
  });

  final AppDatabase database;
  final String entityType;
  final SyncChangeStore store;
  final Future<R?> Function(String) localGet;
  final Future<R> Function(D) localCreate;
  final Future<R> Function(String, D) localUpdate;
  final Future<void> Function(String) localDelete, remove;
  final Future<void> Function(R) restore;
  final PendingSyncChange Function(R, String) change;
  final RunCatalogMutation run;
  final Future<bool> Function() hasRemoteSession;
  final void Function(String) onCommitted;
  final bool Function(R)? isDeleted;
  final bool Function()? isCurrentSession;

  Future<R> create(D draft) async =>
      (await _write('create', draft: draft)) as R;
  Future<R> update(String id, D draft) async =>
      (await _write('update', id: id, draft: draft)) as R;
  Future<void> delete(String id) async {
    await _write('delete', id: id);
  }

  Future<R?> _write(String action, {String? id, D? draft}) =>
      guardRecordMutation(database, entityType, () async {
        _checkSession();
        final useRemote = await hasRemoteSession();
        _checkSession();
        if (!useRemote) {
          return _cache(() => _mutate(action, id, draft),
              committed: (value) => onCommitted(id ?? _id(value as R)));
        }
        final queue = store;
        if (queue is! DriftSyncChangeStore ||
            !identical(queue.database, database)) {
          throw StateError('档案、标签与同步队列必须使用同一账号数据库');
        }
        return run<R?>((push) async {
          final prepared = await _prepare(action, id, draft);
          try {
            await push(prepared.pending);
            _checkSession();
          } catch (error) {
            _checkSession();
            if (_definitive(error)) {
              try {
                await _rollback(prepared);
              } catch (rollbackError) {
                _checkSession();
                if (action == 'create') {
                  throw SavedRecordCreation(prepared.after as R, rollbackError);
                }
                rethrow;
              }
              rethrow;
            }
            if (!_uncertain(error)) {
              if (action == 'create') {
                throw SavedRecordCreation(prepared.after as R, error);
              }
              rethrow;
            }
            // The identity is durable. Unknown network results must retry this
            // exact outbox item, never issue another REST creation or PUT.
            if (error is! RecordCreationRejected &&
                error is! RecordCreationUnconfirmed) {
              try {
                await _cache(() async {
                  final current = await _pending(prepared.id);
                  if (current != null && _same(current, prepared.pending)) {
                    await store.reconcilePush(
                        submitted: [current],
                        retryErrors: {current.localId: '同步结果尚未确认，将使用同一变更重试'},
                        isCurrentSession: isCurrentSession);
                  }
                });
              } catch (bookkeepingError) {
                _checkSession();
                if (action == 'create') {
                  throw SavedRecordCreation(
                      prepared.after as R, bookkeepingError);
                }
                rethrow;
              }
            }
          }
          if (action == 'delete') return null;
          try {
            final current = await _cache(() => localGet(prepared.id));
            if (current == null || isDeleted?.call(current) == true) {
              throw StateError('数据已被删除，请刷新后重试');
            }
            return current;
          } catch (error) {
            _checkSession();
            if (action == 'create') {
              throw SavedRecordCreation(prepared.after as R, error);
            }
            rethrow;
          }
        });
      });

  Future<_Prepared<R>> _prepare(String action, String? id, D? draft) async {
    _Prepared<R>? attempted;
    try {
      return await _cache(() async {
        final before = id == null ? null : await localGet(id);
        final previous = id == null ? null : await _pending(id);
        if (action != 'create' &&
            (before == null ||
                previous?.action == 'delete' ||
                isDeleted?.call(before) == true)) {
          throw StateError('数据已被删除或尚未缓存，请刷新后重试');
        }
        final saved = await _mutate(action, id, draft);
        final identity = id ?? _id(saved as R);
        final after = await localGet(identity);
        var pending = action == 'delete'
            ? after == null
                ? tombstoneSyncChange(
                    entityType: entityType, entityId: identity)
                : change(after, 'delete')
            : change(
                saved as R, previous?.action == 'create' ? 'create' : action);
        for (final version in [
          if (before != null) change(before, 'update').updatedAt,
          if (previous != null) previous.updatedAt,
        ]) {
          if (!pending.updatedAt.isAfter(version)) {
            final next = version.add(const Duration(microseconds: 1));
            pending = pending.copyWith(
                updatedAt: next,
                localId:
                    '$entityType:$identity:${pending.action}:${next.microsecondsSinceEpoch}');
          }
        }
        await store.enqueue(pending, isCurrentSession: isCurrentSession);
        attempted = _Prepared(identity, before, after, previous, pending);
        return attempted!;
      }, committed: (saved) => onCommitted(saved.id));
    } catch (error) {
      _checkSession();
      final prepared = attempted;
      if (action == 'create' &&
          prepared != null &&
          await _cache(() => _matches(prepared))) {
        onCommitted(prepared.id);
        throw SavedRecordCreation(prepared.after as R, error);
      }
      rethrow;
    }
  }

  Future<R?> _mutate(String action, String? id, D? draft) async {
    if (action == 'create') return localCreate(draft as D);
    if (action == 'update') return localUpdate(id!, draft as D);
    await localDelete(id!);
    return null;
  }

  Future<void> _rollback(_Prepared<R> prepared) => _cache(() async {
        if (!await _matches(prepared)) return;
        final pending = (await _pending(prepared.id))!;
        if (prepared.before == null) {
          await remove(prepared.id);
        } else {
          await restore(prepared.before as R);
        }
        await store.reconcilePush(
            submitted: [pending],
            acknowledgedLocalIds: {pending.localId},
            isCurrentSession: isCurrentSession);
        if (prepared.previous != null) {
          await store.enqueue(prepared.previous!,
              isCurrentSession: isCurrentSession);
        }
      }, committed: (_) => onCommitted(prepared.id));

  Future<bool> _matches(_Prepared<R> prepared) async {
    final current = await _pending(prepared.id);
    return current != null &&
        _same(current, prepared.pending) &&
        _fingerprint(await localGet(prepared.id)) ==
            _fingerprint(prepared.after);
  }

  String _id(R value) => change(value, 'update').entityId;
  String? _fingerprint(R? value) =>
      value == null ? null : jsonEncode(change(value, 'update').data);
  bool _same(PendingSyncChange a, PendingSyncChange b) =>
      a.localId == b.localId &&
      jsonEncode(a.toPushJson()) == jsonEncode(b.toPushJson());
  Future<PendingSyncChange?> _pending(String id) async =>
      (await store.listPending())
          .where((item) => item.entityType == entityType && item.entityId == id)
          .firstOrNull;

  Future<T> _cache<T>(Future<T> Function() operation,
          {void Function(T)? committed}) =>
      guardRecordCache(database, () async {
        _checkSession();
        final result = await database.transaction(() async {
          _checkSession();
          final result = await operation();
          _checkSession();
          return result;
        });
        _checkSession();
        committed?.call(result);
        return result;
      });

  void _checkSession() {
    if (isCurrentSession?.call() == false) throw StateError('登录账号已变更，请重试');
  }

  bool _definitive(Object error) => error is RecordCreationRejected
      ? error.isDefinitive
      : error is ApiException &&
          const {400, 401, 403, 404, 409, 422}.contains(error.statusCode);
  bool _uncertain(Object error) =>
      error is http.ClientException ||
      error is SocketException ||
      error is TimeoutException ||
      error is FormatException ||
      error is TypeError ||
      error is RecordCreationRejected ||
      (error is ApiException &&
          (error.statusCode >= 500 ||
              error.statusCode == 408 ||
              error.statusCode == 429));
}

class _Prepared<R> {
  const _Prepared(
      this.id, this.before, this.after, this.previous, this.pending);
  final String id;
  final R? before, after;
  final PendingSyncChange? previous;
  final PendingSyncChange pending;
}
