import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/client.dart';
import '../database/app_database.dart';
import '../models/sync_change.dart';
import 'account_storage_scope.dart';
import 'account_settings_store.dart';
import 'native_pet_deletion_store.dart';
import 'sync_change_store.dart';
import 'sync_rejection.dart';
import 'drift_account_settings_store.dart';
import 'settings_field_protocol.dart';
import 'native_media_store.dart';
import 'native_media_sync.dart';
import 'sync_media_references.dart';

/// Uses the repository's database so nested writes share its commit/rollback.
class DriftSyncChangeStore extends SyncChangeStore {
  DriftSyncChangeStore(this.database,
      {required this.scope, NativeMediaStore? media})
      : _media = media,
        super.scoped(scope);

  final AppDatabase database;
  final AccountStorageScope scope;
  final NativeMediaStore? _media;

  NativeMediaStore get nativeMedia =>
      _media ?? NativeMediaStore(database, scope: scope);

  @override
  Future<PendingSyncChange?> prepareForPush(
      PendingSyncChange change, ApiClient client,
      {bool Function()? isCurrentSession}) async {
    if (!hasDeviceOnlyMediaReferences(change)) return change;
    await _transaction(() async {}, isCurrentSession: isCurrentSession);
    return NativeMediaSync(database, scope: scope, media: _media)
        .prepare(change, client, isCurrentSession: isCurrentSession);
  }

  @override
  Future<void> enqueueSettingsFields(List<PendingSyncChange> changes,
          {bool Function()? isCurrentSession}) =>
      _transaction(() async {
        for (final change in changes) {
          await enqueue(change, isCurrentSession: isCurrentSession);
        }
      }, isCurrentSession: isCurrentSession);

  @override
  Future<void> reconcileSettingsPush({
    required List<PendingSyncChange> submitted,
    required Map<String, SettingsFieldReceipt> receipts,
    required Set<String> acknowledgedLocalIds,
    required Map<String, DateTime> acknowledgedVersions,
    required Map<String, String> retryErrors,
    bool Function()? isCurrentSession,
  }) =>
      DriftAccountSettingsStore(database, scope: scope, changeStore: this)
          .acknowledgeFields(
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
                  isCurrentSession: isCurrentSession));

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
      {bool Function()? isCurrentSession}) async {
    final snapshot = _snapshot(change);
    await _transaction(() async {
      await NativePetDeletionStore(database).assertEnqueue(snapshot);
      await nativeMedia.assertReferencesCanBeSaved(snapshot);
      await (database.delete(database.syncOutboxRows)
            ..where((row) =>
                row.entityType.equals(snapshot.entityType) &
                row.entityId.equals(snapshot.entityId)))
          .go();
      await _insert(snapshot);
    }, isCurrentSession: isCurrentSession);
  }

  // Capture nested JSON before the first await: validation and persistence must
  // see identical bytes even if a caller later edits its draft's map or lists.
  static PendingSyncChange _snapshot(PendingSyncChange change) =>
      PendingSyncChange.fromJson(
          jsonDecode(jsonEncode(change.toJson())) as Map<String, dynamic>);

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
  Future<void> replaceAll(List<PendingSyncChange> changes) async {
    final replacement = changes.map(_snapshot).toList();
    await _transaction(() async {
      _validateUnique(replacement);
      await NativePetDeletionStore(database)
          .assertQueueReplacement(replacement);
      for (final change in replacement) {
        await NativePetDeletionStore(database).assertEnqueue(change);
        await nativeMedia.assertReferencesCanBeSaved(change);
      }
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
    final versions = Map<String, DateTime>.of(acknowledgedVersions);
    final errors = Map<String, String>.of(retryErrors);
    return _transaction(() async {
      for (final current in await _read()) {
        if (snapshots[current.localId] != jsonEncode(current.toJson())) {
          continue;
        }
        if (acknowledged.contains(current.localId)) {
          if (current.entityType == 'settings' &&
              current.data?['protocol_version'] == 2 &&
              !receipts.containsKey(current.localId)) {
            throw const FormatException('设置同步回执缺少字段版本，已保留待同步更改');
          }
          await NativePetDeletionStore(database)
              .confirm(current, scope.namespace);
          if (current.entityType == 'settings') {
            final row = await database
                .select(database.accountSettingsRows)
                .getSingleOrNull();
            if (row != null && row.namespace != scope.namespace) {
              throw StateError('本地设置与当前账号不匹配，已停止同步');
            }
            if (row != null && !receipts.containsKey(current.localId)) {
              final document =
                  AccountSettingsStore.decodeStored(row.snapshotJson);
              final metadata = SettingsFieldMetadata.fromLegacy(
                  row.fieldVersionsJson, document, row.versionMicros);
              final accepted = scopedSettingsLeaves(
                  current.entityId, current.action, current.data, metadata);
              final values = settingsLeaves(document);
              final newer = pendingSettingsLeaves(
                  (await _read()).where((other) =>
                      other.localId != current.localId &&
                      other.updatedAt.isAfter(current.updatedAt)),
                  metadata);
              final version = versions[current.localId];
              for (final leaf in accepted.keys) {
                if (values[leaf] != accepted[leaf] || newer.contains(leaf)) {
                  continue;
                }
                if (version == null) {
                  throw const FormatException('设置同步回执缺少有效版本，请升级服务器后重试');
                }
                metadata.legacyTimestamps[leaf] = version;
              }
              await (database.update(database.accountSettingsRows)
                    ..where((row) => row.id.equals(1)))
                  .write(AccountSettingsRowsCompanion(
                      fieldVersionsJson: Value(metadata.encode())));
            }
            if (row?.versionMicros ==
                current.updatedAt.microsecondsSinceEpoch) {
              final version = versions[current.localId];
              if (version == null) {
                throw const FormatException('设置同步回执缺少有效版本，请升级服务器后重试');
              }
              // Only the unchanged submitted document may adopt the server's
              // clock-clamped version. Commit it together with dequeueing.
              await (database.update(database.accountSettingsRows)
                    ..where((row) => row.id.equals(1)))
                  .write(AccountSettingsRowsCompanion(
                      versionMicros: Value(version.microsecondsSinceEpoch)));
            }
          }
          await (database.delete(database.syncOutboxRows)
                ..where((row) => row.localId.equals(current.localId)))
              .go();
        } else if (errors.containsKey(current.localId)) {
          if (isDefinitivePetDeletionRejection(errors[current.localId]!) &&
              await NativePetDeletionStore(database)
                  .restoreRejected(current, scope.namespace)) {
            continue;
          }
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
        await NativePetDeletionStore(database).assertQueueReplacement(const []);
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
