import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../api/client.dart';
import '../models/sync_change.dart';
import 'account_storage_scope.dart';
import 'account_settings_store.dart';
import 'settings_field_protocol.dart';
import 'sync_media_references.dart';

class SyncChangeStore {
  // Unscoped construction is retained for isolated protocol/legacy tests only.
  // Application entrypoints must use syncChangeStoreProvider.
  const SyncChangeStore() : _scope = null;
  const SyncChangeStore.scoped(AccountStorageScope scope) : _scope = scope;

  final AccountStorageScope? _scope;
  String get _queueKey =>
      _scope?.preferenceKey('pending_changes') ?? 'sync.pending_changes.v1';
  String get _countKey =>
      _scope?.preferenceKey('pending_count') ?? 'sync.pending_count';
  // Shared by every store instance in this isolate, including reads and resets.
  static Future<void>? _operations;

  /// Native stores may upload and atomically replace references before dispatch.
  /// Preference/Web stores must never publish device-only media references.
  Future<PendingSyncChange?> prepareForPush(
      PendingSyncChange change, ApiClient client,
      {bool Function()? isCurrentSession}) async {
    _checkSession(isCurrentSession);
    if (hasDeviceOnlyMediaReferences(change)) {
      throw const FormatException('媒体文件尚未上传，已保留本地记录');
    }
    return change;
  }

  Future<void> enqueueSettingsFields(List<PendingSyncChange> changes,
          {bool Function()? isCurrentSession}) =>
      _serialized(() async {
        if (changes.isEmpty) return;
        _checkSession(isCurrentSession);
        final prefs = await SharedPreferences.getInstance();
        final current = _readPending(prefs);
        final ids = changes.map((change) => change.entityId).toSet();
        await _writePending(
            prefs,
            [
              for (final item in current)
                if (item.entityType != 'settings' ||
                    !ids.contains(item.entityId))
                  item,
              ...changes,
            ],
            isCurrentSession: isCurrentSession);
      });

  Future<void> reconcileSettingsPush({
    required List<PendingSyncChange> submitted,
    required Map<String, SettingsFieldReceipt> receipts,
    required Set<String> acknowledgedLocalIds,
    required Map<String, DateTime> acknowledgedVersions,
    required Map<String, String> retryErrors,
    bool Function()? isCurrentSession,
  }) async {
    final scope = _scope;
    if (scope == null) {
      throw StateError('设置同步需要账号范围');
    }
    await AccountSettingsStore(scope).acknowledgeFields(
      submitted: submitted,
      receipts: receipts,
      changeStore: this,
      isCurrentSession: isCurrentSession,
      reconcile: () => _reconcilePush(
          submitted: submitted,
          receipts: receipts,
          acknowledgedLocalIds: acknowledgedLocalIds,
          acknowledgedVersions: acknowledgedVersions,
          retryErrors: retryErrors,
          isCurrentSession: isCurrentSession),
    );
  }

  Future<List<PendingSyncChange>> listPending() => _serialized(() async {
        _scope?.requireUsable();
        final prefs = await SharedPreferences.getInstance();
        return _readPending(prefs);
      });

  List<PendingSyncChange> _readPending(SharedPreferences prefs) {
    _scope?.requireUsable();
    return decodePending(prefs.getString(_queueKey));
  }

  /// Shared validation for preference migration and durable outbox snapshots.
  static List<PendingSyncChange> decodePending(String? raw) {
    if (raw == null) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) throw const FormatException();
      final changes = <PendingSyncChange>[];
      for (final item in decoded) {
        if (item is! Map<String, dynamic>) throw const FormatException();
        for (final key in ['local_id', 'entity_type', 'entity_id']) {
          if (item[key] is! String || (item[key] as String).trim().isEmpty) {
            throw const FormatException();
          }
        }
        if (!const {'create', 'update', 'delete'}.contains(item['action']) ||
            item['updated_at'] is! String ||
            DateTime.tryParse(item['updated_at'] as String) == null ||
            (item['data'] != null && item['data'] is! Map<String, dynamic>) ||
            (item['retry_count'] != null &&
                (item['retry_count'] is! int || item['retry_count'] < 0))) {
          throw const FormatException();
        }
        changes.add(PendingSyncChange.fromJson(item));
      }
      return changes;
    } catch (_) {
      // Never turn unreadable pending writes into an empty, overwritable queue.
      throw const FormatException('本地同步队列损坏，已保留原始数据，请勿清空应用数据');
    }
  }

  Future<int> countPending() async {
    final changes = await listPending();
    return changes.length;
  }

  /// Rejects stale sessions and restores the prior queue on failed persistence.
  /// Rollback stays inside the store gate; this is not crash-atomic storage.
  Future<void> enqueue(PendingSyncChange change,
          {bool Function()? isCurrentSession}) =>
      _serialized(() async {
        _checkSession(isCurrentSession);
        final prefs = await SharedPreferences.getInstance();
        final changes = _readPending(prefs);
        final withoutSameEntity = changes
            .where(
              (item) =>
                  item.entityType != change.entityType ||
                  item.entityId != change.entityId,
            )
            .toList();
        await _writePending(prefs, [...withoutSameEntity, change],
            isCurrentSession: isCurrentSession);
      });

  /// Explicitly replaces the queue. Push results must use [reconcilePush].
  Future<void> replaceAll(List<PendingSyncChange> changes) {
    final replacement = List<PendingSyncChange>.of(changes);
    return _serialized(() async {
      final prefs = await SharedPreferences.getInstance();
      await _writePending(prefs, replacement);
    });
  }

  /// Reconciles only unchanged submitted snapshots, including retry metadata.
  /// Missing, replaced, or otherwise modified entries are never restored or
  /// overwritten. Unmentioned results leave their entries unchanged.
  Future<void> reconcilePush({
    required List<PendingSyncChange> submitted,
    Set<String> acknowledgedLocalIds = const {},
    Map<String, DateTime> acknowledgedVersions = const {},
    Map<String, String> retryErrors = const {},
    bool Function()? isCurrentSession,
  }) =>
      _reconcilePush(
          submitted: submitted,
          acknowledgedLocalIds: acknowledgedLocalIds,
          acknowledgedVersions: acknowledgedVersions,
          retryErrors: retryErrors,
          isCurrentSession: isCurrentSession);

  Future<void> _reconcilePush({
    required List<PendingSyncChange> submitted,
    Set<String> acknowledgedLocalIds = const {},
    Map<String, DateTime> acknowledgedVersions = const {},
    Map<String, String> retryErrors = const {},
    Map<String, SettingsFieldReceipt> receipts = const {},
    bool Function()? isCurrentSession,
  }) {
    final snapshots = {
      for (final change in submitted)
        change.localId: jsonEncode(change.toJson()),
    };
    final acknowledged = Set<String>.of(acknowledgedLocalIds);
    final errors = Map<String, String>.of(retryErrors);
    return _serialized(() async {
      _checkSession(isCurrentSession);
      final prefs = await SharedPreferences.getInstance();
      final remaining = <PendingSyncChange>[];
      for (final current in _readPending(prefs)) {
        if (snapshots[current.localId] != jsonEncode(current.toJson())) {
          remaining.add(current);
          continue;
        }
        if (acknowledged.contains(current.localId)) {
          if (current.entityType == 'settings' &&
              current.data?['protocol_version'] == 2 &&
              !receipts.containsKey(current.localId)) {
            throw const FormatException('设置同步回执缺少字段版本，已保留待同步更改');
          }
          continue;
        }
        final error = errors[current.localId];
        remaining.add(error == null
            ? current
            : current.copyWith(
                retryCount: current.retryCount + 1,
                lastError: error,
              ));
      }
      await _writePending(prefs, remaining, isCurrentSession: isCurrentSession);
    });
  }

  Future<void> _writePending(
    SharedPreferences prefs,
    List<PendingSyncChange> changes, {
    bool Function()? isCurrentSession,
  }) async {
    _scope?.requireUsable();
    final encoded =
        jsonEncode(changes.map((change) => change.toJson()).toList());
    final previousQueue = prefs.getString(_queueKey);
    final previousCount = prefs.getInt(_countKey);
    _checkSession(isCurrentSession);
    try {
      _requirePersisted(await prefs.setString(_queueKey, encoded), _queueKey);
      _checkSession(isCurrentSession);
      _requirePersisted(
          await prefs.setInt(_countKey, changes.length), _countKey);
      _checkSession(isCurrentSession);
    } catch (error) {
      try {
        await _restorePending(prefs, previousQueue, previousCount);
      } catch (rollbackError) {
        throw StateError('Pending sync write failed ($error); $rollbackError');
      }
      rethrow;
    }
  }

  Future<void> _restorePending(
    SharedPreferences prefs,
    String? queue,
    int? count,
  ) async {
    final failures = <String>[];
    Future<void> restore(String key, Future<bool> Function() write) async {
      try {
        _requirePersisted(await write(), key);
      } catch (error) {
        failures.add('$key: $error');
      }
    }

    // Setters change the preference cache before their platform Future settles.
    // Restore both raw values even if one restoration reports a failure.
    await restore(
        _queueKey,
        () => queue == null
            ? prefs.remove(_queueKey)
            : prefs.setString(_queueKey, queue));
    await restore(
        _countKey,
        () => count == null
            ? prefs.remove(_countKey)
            : prefs.setInt(_countKey, count));
    if (failures.isNotEmpty) {
      throw StateError('Queue rollback failed: ${failures.join('; ')}');
    }
  }

  static void _checkSession(bool Function()? isCurrentSession) {
    if (isCurrentSession?.call() == false) {
      throw StateError('Session changed before pending sync enqueue completed');
    }
  }

  static void _requirePersisted(bool success, String key) {
    if (!success) throw StateError('Failed to persist $key');
  }

  Future<void> clear() => _serialized(() async {
        final prefs = await SharedPreferences.getInstance();
        await _writePending(prefs, const []);
      });

  static Future<T> _serialized<T>(Future<T> Function() operation) async {
    final previous = _operations;
    final completion = Completer<void>();
    _operations = completion.future;
    try {
      if (previous != null) await previous;
      return await operation();
    } finally {
      // Do not retain a completed Future tied to an earlier caller's zone.
      if (identical(_operations, completion.future)) _operations = null;
      completion.complete();
    }
  }
}
