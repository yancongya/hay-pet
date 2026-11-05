import 'dart:async';

import '../api/client.dart';
import '../database/app_database.dart';
import '../repositories/record_sync_coordinator.dart';
import '../repositories/photo_repository.dart';
import 'account_storage_scope.dart';
import 'drift_sync_change_store.dart';
import 'media_access_service.dart';
import 'native_pet_restoration_executor.dart';
import 'native_pet_tree_snapshot.dart';
import 'native_remote_pet_deletion_store.dart';
import 'pet_deletion_evidence.dart';
import 'remote_pet_deletion_recovery.dart';
import 'sync_engine.dart';

class NativeRemotePetDeletionRecovery extends RemotePetDeletionRecovery {
  NativeRemotePetDeletionRecovery({
    required this.store,
    required this.apiClient,
    required this.isCurrentSession,
    this.evidenceTimeout = const Duration(seconds: 15),
    this.media,
    this.photos,
    this.restorationIoTimeout = const Duration(minutes: 2),
    this.restorationRunTimeout = const Duration(minutes: 10),
  });

  final DriftSyncChangeStore store;
  final ApiClient apiClient;
  final bool Function() isCurrentSession;
  final Duration evidenceTimeout;
  final MediaAccessService? media;
  final PhotoRepository? photos;
  final Duration restorationIoTimeout, restorationRunTimeout;
  late final _restoration = NativePetRestorationExecutor(
    store: store,
    apiClient: apiClient,
    checkSession: _checkSession,
    media: media,
    photos: photos,
    ioTimeout: restorationIoTimeout,
    runTimeout: restorationRunTimeout,
  );

  @override
  Future<RemotePetRecoveryPreview> preview(RemotePetRecoveryItem item) =>
      _restoration.preview(item);

  @override
  Future<RemotePetRecoveryResult> restore(
          RemotePetRecoveryItem item, RemotePetRecoveryDestination destination,
          {bool restart = false,
          void Function(RemotePetRecoveryProgress)? onProgress}) =>
      _restoration.restore(item, destination,
          restart: restart, onProgress: onProgress);

  @override
  void cancel() => _restoration.cancel();
  AppDatabase get database => store.database;
  NativeRemotePetDeletionStore get _recovery =>
      NativeRemotePetDeletionStore(database);

  void _checkSession() {
    store.scope.requireUsable();
    if (!store.scope.isAccount || !isCurrentSession()) {
      throw StateError('登录账号已变更，请重试');
    }
    if (normalizeAccountBackend(apiClient.baseUrl) != store.scope.backendUrl) {
      throw StateError('同步服务器与当前账号不匹配，已停止操作');
    }
  }

  @override
  Future<int> prepare(
          {List<Map<String, dynamic>> incomingChanges = const []}) =>
      SyncEngine(
        apiClient: apiClient,
        store: store,
        isCurrentSession: isCurrentSession,
      ).withPushLock((_) async {
        _checkSession();
        final candidates = await guardRecordCache(database, () async {
          _checkSession();
          return database.transaction(() async {
            await store.listPending();
            final result = await _candidateParents(incomingChanges);
            _checkSession();
            return result;
          });
        });
        if (candidates.isEmpty) return 0;
        final List<PetDeletionEvidence> proofs;
        var acceptingProof = true;
        try {
          proofs = await PetDeletionEvidenceApi(
                  apiClient: apiClient,
                  isCurrentSession: () => acceptingProof && isCurrentSession())
              .lookup(candidates)
              .timeout(evidenceTimeout,
                  onTimeout: () => throw TimeoutException(
                      '读取宠物删除凭证超时，请重试', evidenceTimeout));
        } on ApiException catch (error) {
          _checkSession();
          if (error.statusCode == 404) {
            throw StateError('服务器尚不支持删除冲突恢复，请升级后重试');
          }
          rethrow;
        } finally {
          acceptingProof = false;
        }
        _checkSession();
        if (proofs.isEmpty) return 0;
        return guardRecordCache(database, () async {
          _checkSession();
          return database.transaction(() async {
            await store.listPending();
            var preserved = 0;
            for (final proof in proofs) {
              _checkSession();
              if (await _recovery.preserve(proof, store.scope.namespace)) {
                preserved++;
              }
            }
            _checkSession();
            return preserved;
          });
        });
      });

  Future<Set<String>> _candidateParents(
      List<Map<String, dynamic>> incomingChanges) async {
    final pending = (await database.select(database.syncOutboxRows).get())
        .map(NativePetTreeSnapshot.pending)
        .toList();
    final candidates =
        await NativePetTreeSnapshot.pendingParentIds(database, pending);
    // Prove child-first cascades even with no pending work, so a later local
    // edit cannot start after a dependency was removed by an earlier page.
    for (final change in incomingChanges) {
      if (change['action'] != 'delete') continue;
      final type = change['entity_type'];
      final id = change['entity_id'];
      if (type is! String || id is! String || id.isEmpty) continue;
      final data = change['data'];
      final parent = await NativePetTreeSnapshot.parentId(
          database, type, id, data is Map<String, dynamic> ? data : null);
      if (parent != null) candidates.add(parent);
    }
    final localDeletions = {
      for (final row in await database.select(database.petDeletionRows).get())
        row.petId,
    };
    return candidates.difference(localDeletions);
  }

  @override
  Future<bool> isSuppressed(String petId) async {
    _checkSession();
    final result = await _recovery.marker(petId) != null;
    _checkSession();
    return result;
  }

  @override
  Future<List<RemotePetRecoveryItem>> list() async {
    _checkSession();
    final result = await guardRecordCache(database, () async {
      await store.listPending();
      return _recovery.list();
    });
    _checkSession();
    return result;
  }

  @override
  Future<void> discard(RemotePetRecoveryItem item) => SyncEngine(
        apiClient: apiClient,
        store: store,
        isCurrentSession: isCurrentSession,
      ).withPushLock((_) => guardRecordCache(database, () async {
            _checkSession();
            await database.transaction(() async {
              await _recovery.discard(item.petId,
                  expectedChangeId: item.changeId);
              _checkSession();
            });
          }));
}
