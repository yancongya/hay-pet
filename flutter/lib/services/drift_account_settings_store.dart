import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../database/app_database.dart';
import '../models/sync_change.dart';
import 'account_settings_store.dart';
import 'account_storage_scope.dart';
import 'drift_sync_change_store.dart';
import 'sync_change_store.dart';
import 'sync_change_builder.dart';
import 'settings_field_protocol.dart';

class DriftAccountSettingsStore extends AccountSettingsStore {
  const DriftAccountSettingsStore(this.database,
      {required AccountStorageScope scope,
      required DriftSyncChangeStore changeStore,
      DateTime Function()? now})
      : _changeStore = changeStore,
        _now = now,
        super(scope);

  final AppDatabase database;
  final DriftSyncChangeStore _changeStore;
  final DateTime Function()? _now;

  @override
  DateTime fieldNow() => _now?.call() ?? super.fieldNow();

  @override
  Future<T> fieldTransaction<T>(
          Future<T> Function(Map<String, dynamic>, SettingsFieldMetadata,
                  SettingsFieldWriter)
              operation,
          {bool Function()? isCurrentSession}) =>
      _transaction(() async {
        final row = await _row();
        final current = await _read();
        final metadata = SettingsFieldMetadata.fromLegacy(
            row.fieldVersionsJson, current, row.versionMicros);
        if (row.fieldVersionsJson == null) {
          await (database.update(database.accountSettingsRows)
                ..where((row) => row.id.equals(1)))
              .write(AccountSettingsRowsCompanion(
                  fieldVersionsJson: Value(metadata.encode())));
        }
        return operation(current, metadata, (next, afterPersist) async {
          await (database.update(database.accountSettingsRows)
                ..where((row) => row.id.equals(1)))
              .write(AccountSettingsRowsCompanion(
            snapshotJson: Value(jsonEncode(next)),
            fieldVersionsJson: Value(metadata.encode()),
          ));
          await afterPersist?.call();
        });
      }, isCurrentSession);

  void _requireQueue(SyncChangeStore queue) {
    if (queue is! DriftSyncChangeStore ||
        !identical(queue.database, database) ||
        queue.scope.namespace != scope.namespace) {
      throw StateError('设置与同步队列必须使用同一账号数据库');
    }
  }

  @override
  Future<Map<String, dynamic>> saveFields(Map<String, dynamic> patch,
      {required SyncChangeStore changeStore,
      bool enqueue = true,
      bool Function()? isCurrentSession}) {
    _requireQueue(changeStore);
    return super.saveFields(patch,
        changeStore: changeStore,
        enqueue: enqueue,
        isCurrentSession: isCurrentSession);
  }

  @override
  Future<void> applyFieldSnapshot(Map<String, dynamic> response,
      {required SyncChangeStore changeStore,
      bool Function()? isCurrentSession}) {
    _requireQueue(changeStore);
    return super.applyFieldSnapshot(response,
        changeStore: changeStore, isCurrentSession: isCurrentSession);
  }

  @override
  Future<bool> applySettingsChange(Map<String, dynamic> change,
      {required SyncChangeStore changeStore,
      bool Function()? isCurrentSession}) {
    _requireQueue(changeStore);
    return super.applySettingsChange(change,
        changeStore: changeStore, isCurrentSession: isCurrentSession);
  }

  @override
  Future<Map<String, dynamic>> read({bool Function()? isCurrentSession}) {
    if (!scope.isUsable) return Future.value({});
    return _transaction(_read, isCurrentSession);
  }

  @override
  Future<Map<String, dynamic>> update(Map<String, dynamic> patch,
      {bool Function()? isCurrentSession,
      Future<void> Function(Map<String, dynamic>)? afterPersist}) {
    final validated = AccountSettingsStore.normalizePatch(patch);
    return _transaction(() async {
      final current = await _read();
      if (validated.isEmpty) return current;
      final next = AccountSettingsStore.merge(current, validated);
      var version = (_now?.call() ?? DateTime.now()).microsecondsSinceEpoch;
      final row = await _row();
      final previous = row.versionMicros;
      if (previous != null && previous >= version) version = previous + 1;
      final metadata = SettingsFieldMetadata.fromLegacy(
          row.fieldVersionsJson, current, row.versionMicros);
      version = settingsWriteTime(
              settingsLeaves(next).keys.toSet(),
              metadata,
              const [],
              DateTime.fromMicrosecondsSinceEpoch(version, isUtc: true))
          .microsecondsSinceEpoch;
      for (final pending in await _changeStore.listPending()) {
        if (pending.entityType == 'settings' &&
            pending.updatedAt.microsecondsSinceEpoch >= version) {
          version = pending.updatedAt.microsecondsSinceEpoch + 1;
        }
      }
      await _write(next, version);
      if (afterPersist != null) await afterPersist(next);
      // Keep callbacks using the existing builder safe as well as the provider
      // path, which enqueues with createSyncChange's exact persisted version.
      for (final pending in await _changeStore.listPending()) {
        if (pending.entityType == 'settings' &&
            pending.updatedAt.microsecondsSinceEpoch > version) {
          version = pending.updatedAt.microsecondsSinceEpoch;
        }
      }
      if (version != (await _row()).versionMicros) await _write(next, version);
      return next;
    }, isCurrentSession);
  }

  @override
  Future<bool> applyRemote(Map<String, dynamic> patch,
      {required SyncChangeStore changeStore,
      bool Function()? isCurrentSession,
      DateTime? updatedAt}) {
    final validated = AccountSettingsStore.normalizePatch(patch);
    return _transaction(() async {
      if (!scope.isAccount) {
        throw StateError('设置同步需要已确认的登录账号');
      }
      if (changeStore is! DriftSyncChangeStore ||
          !identical(changeStore.database, database) ||
          changeStore.scope.namespace != scope.namespace) {
        throw StateError('设置与同步队列必须使用同一账号数据库');
      }
      if (validated.isEmpty) return false;
      if (updatedAt == null) throw const FormatException('设置同步缺少有效版本');
      final pending = await _changeStore.listPending();
      if (pending.any((item) => item.entityType == 'settings')) return false;
      final current = await _read();
      final previous = (await _row()).versionMicros;
      final version = updatedAt.microsecondsSinceEpoch;
      // This is a provably obsolete page, not unresolved pending work. Consume
      // it without mutation so the cursor can reach newer server changes.
      if (previous != null && version < previous) return true;
      if (previous == version && _conflicts(current, validated)) {
        throw StateError('设置版本冲突，已保留本地更改');
      }
      final next = AccountSettingsStore.merge(current, validated);
      await _write(next, version);
      return true;
    }, isCurrentSession);
  }

  @override
  Future<PendingSyncChange> createSyncChange({
    required String key,
    required Map<String, dynamic> data,
    bool Function()? isCurrentSession,
  }) =>
      _transaction(() async {
        final row = await _row();
        final persisted = row.versionMicros;
        if (persisted == null) throw StateError('请先保存设置再生成同步变更');
        final metadata = SettingsFieldMetadata.decode(row.fieldVersionsJson);
        final version = settingsWriteTime(
                scopedSettingsLeaves(key, 'update', data, metadata)
                    .keys
                    .toSet(),
                metadata,
                const [],
                DateTime.fromMicrosecondsSinceEpoch(persisted, isUtc: true))
            .microsecondsSinceEpoch;
        if (version != persisted) await _write(await _read(), version);
        return settingsSyncChange(key: key, data: data).copyWith(
          updatedAt: DateTime.fromMicrosecondsSinceEpoch(version, isUtc: true),
          localId: 'settings:$key:update:$version',
        );
      }, isCurrentSession);

  bool _conflicts(Map<String, dynamic> current, Map<String, dynamic> patch) {
    for (final entry in current.entries) {
      if (!patch.containsKey(entry.key)) continue;
      if (entry.key == 'media') {
        if (_conflicts(entry.value as Map<String, dynamic>,
            patch[entry.key] as Map<String, dynamic>)) {
          return true;
        }
      } else if (entry.value != patch[entry.key]) {
        return true;
      }
    }
    return false;
  }

  Future<T> _transaction<T>(
      Future<T> Function() action, bool Function()? isCurrentSession) async {
    _checkSession(isCurrentSession);
    if (!identical(_changeStore.database, database) ||
        _changeStore.scope.namespace != scope.namespace) {
      throw StateError('设置与同步队列必须使用同一账号数据库');
    }
    // Use Drift serialization, not the preferences adapter's process-wide gate:
    // callbacks enqueue through this same connection in the active transaction.
    return database.transaction(() async {
      await _migrate();
      _checkSession(isCurrentSession);
      final result = await action();
      _checkSession(isCurrentSession);
      return result;
    });
  }

  Future<void> _migrate() async {
    // This also validates/imports the account-bound outbox in this transaction.
    await _changeStore.listPending();
    final row =
        await database.select(database.accountSettingsRows).getSingleOrNull();
    if (row != null) {
      if (row.namespace != scope.namespace) {
        throw StateError('本地设置与当前账号不匹配，已停止读取');
      }
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(preferenceKey);
    final snapshot = AccountSettingsStore.decodeStored(raw);
    await database.into(database.accountSettingsRows).insert(
          AccountSettingsRowsCompanion.insert(
            namespace: scope.namespace,
            snapshotJson: jsonEncode(snapshot),
            legacyJson: Value(raw),
          ),
        );
  }

  Future<Map<String, dynamic>> _read() async {
    final row = await _row();
    return AccountSettingsStore.decodeStored(row.snapshotJson);
  }

  Future<AccountSettingsRow> _row() =>
      database.select(database.accountSettingsRows).getSingle();

  Future<void> _write(Map<String, dynamic> snapshot, int version) async {
    final previous = await _row();
    final metadata = SettingsFieldMetadata.fromLegacy(
        previous.fieldVersionsJson,
        AccountSettingsStore.decodeStored(previous.snapshotJson),
        previous.versionMicros);
    await (database.update(database.accountSettingsRows)
          ..where((row) => row.id.equals(1)))
        .write(AccountSettingsRowsCompanion(
            snapshotJson: Value(jsonEncode(snapshot)),
            fieldVersionsJson: Value(metadata.encode()),
            versionMicros: Value(version)));
  }

  void _checkSession(bool Function()? isCurrentSession) {
    scope.requireUsable();
    if (isCurrentSession?.call() == false) {
      throw StateError('登录账号已变更，请重试');
    }
  }
}
