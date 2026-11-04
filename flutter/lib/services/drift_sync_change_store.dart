import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../database/app_database.dart';
import '../models/sync_change.dart';
import 'account_storage_scope.dart';
import 'sync_change_store.dart';

/// Uses the repository's database so nested writes share its commit/rollback.
class DriftSyncChangeStore extends SyncChangeStore {
  DriftSyncChangeStore(this.database, {required this.scope})
      : super.scoped(scope);

  final AppDatabase database;
  final AccountStorageScope scope;

  Future<T> _transaction<T>(Future<T> Function() operation,
      {bool Function()? isCurrentSession}) async {
    scope.requireUsable();
    _checkSession(isCurrentSession);
    // Do not take the preferences store's isolate-wide gate here: a caller may
    // already hold the database transaction while another caller awaits it.
    return database.transaction(() async {
      await _migrate();
      _checkSession(isCurrentSession);
      final result = await operation();
      _checkSession(isCurrentSession);
      return result;
    });
  }

  Future<void> _migrate() async {
    final state = await (database.select(database.syncOutboxStates)
          ..where((row) => row.id.equals(1)))
        .getSingleOrNull();
    if (state != null) {
      if (state.namespace != scope.namespace) {
        throw StateError('同步队列与当前账号不匹配，已停止读取');
      }
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(scope.preferenceKey('pending_changes'));
    final changes = SyncChangeStore.decodePending(raw);
    _validateUnique(changes);
    // Import and marker are committed together. Original preference bytes are
    // never deleted, and the ambiguous global legacy queue is never consulted.
    for (final change in changes) {
      await _insert(change);
    }
    await database.into(database.syncOutboxStates).insert(
          SyncOutboxStatesCompanion.insert(
            namespace: scope.namespace,
            legacyQueueJson: Value(raw),
            legacyCount:
                Value(prefs.getInt(scope.preferenceKey('pending_count'))),
          ),
        );
  }

  @override
  Future<List<PendingSyncChange>> listPending() => _transaction(_read);

  Future<List<PendingSyncChange>> _read() async {
    final rows = await (database.select(database.syncOutboxRows)
          ..orderBy([(row) => OrderingTerm.asc(row.sequence)]))
        .get();
    return SyncChangeStore.decodePending(
        jsonEncode(rows.map((row) => jsonDecode(row.snapshotJson)).toList()));
  }

  @override
  Future<void> enqueue(PendingSyncChange change,
          {bool Function()? isCurrentSession}) =>
      _transaction(() async {
        await (database.delete(database.syncOutboxRows)
              ..where((row) =>
                  row.entityType.equals(change.entityType) &
                  row.entityId.equals(change.entityId)))
            .go();
        await _insert(change);
      }, isCurrentSession: isCurrentSession);

  Future<void> _insert(PendingSyncChange change) async {
    await database.into(database.syncOutboxRows).insert(
          SyncOutboxRowsCompanion.insert(
            localId: change.localId,
            entityType: change.entityType,
            entityId: change.entityId,
            snapshotJson: jsonEncode(change.toJson()),
          ),
        );
  }

  @override
  Future<void> replaceAll(List<PendingSyncChange> changes) {
    final replacement = List<PendingSyncChange>.of(changes);
    return _transaction(() async {
      _validateUnique(replacement);
      await database.delete(database.syncOutboxRows).go();
      for (final change in replacement) {
        await _insert(change);
      }
    });
  }

  @override
  Future<void> reconcilePush({
    required List<PendingSyncChange> submitted,
    Set<String> acknowledgedLocalIds = const {},
    Map<String, String> retryErrors = const {},
    bool Function()? isCurrentSession,
  }) {
    final snapshots = {
      for (final change in submitted)
        change.localId: jsonEncode(change.toJson()),
    };
    final acknowledged = Set<String>.of(acknowledgedLocalIds);
    final errors = Map<String, String>.of(retryErrors);
    return _transaction(() async {
      for (final current in await _read()) {
        if (snapshots[current.localId] != jsonEncode(current.toJson())) {
          continue;
        }
        if (acknowledged.contains(current.localId)) {
          await (database.delete(database.syncOutboxRows)
                ..where((row) => row.localId.equals(current.localId)))
              .go();
        } else if (errors.containsKey(current.localId)) {
          await (database.update(database.syncOutboxRows)
                ..where((row) => row.localId.equals(current.localId)))
              .write(SyncOutboxRowsCompanion(
            snapshotJson: Value(jsonEncode(current
                .copyWith(
                    retryCount: current.retryCount + 1,
                    lastError: errors[current.localId])
                .toJson())),
          ));
        }
      }
    }, isCurrentSession: isCurrentSession);
  }

  @override
  Future<void> clear() => _transaction(() async {
        await database.delete(database.syncOutboxRows).go();
      });

  static void _checkSession(bool Function()? isCurrentSession) {
    if (isCurrentSession?.call() == false) {
      throw StateError('登录账号已变更，请重试');
    }
  }

  static void _validateUnique(List<PendingSyncChange> changes) {
    final localIds = <String>{};
    final entities = <(String, String)>{};
    for (final change in changes) {
      if (!localIds.add(change.localId) ||
          !entities.add((change.entityType, change.entityId))) {
        throw const FormatException('本地同步队列包含重复记录，已保留原始数据');
      }
    }
  }
}
