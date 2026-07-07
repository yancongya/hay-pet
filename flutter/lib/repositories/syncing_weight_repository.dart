import '../models/weight_record.dart';
import '../services/sync_change_builder.dart';
import '../services/sync_change_store.dart';
import 'drift_weight_repository.dart';
import 'weight_repository.dart';

class SyncingWeightRepository implements WeightRepository {
  SyncingWeightRepository({
    required DriftWeightRepository local,
    required WeightRepository remote,
    required Future<bool> Function() hasRemoteSession,
    SyncChangeStore changeStore = const SyncChangeStore(),
  })  : _local = local,
        _remote = remote,
        _hasRemoteSession = hasRemoteSession,
        _changeStore = changeStore;

  final DriftWeightRepository _local;
  final WeightRepository _remote;
  final Future<bool> Function() _hasRemoteSession;
  final SyncChangeStore _changeStore;

  @override
  Future<List<WeightRecord>> listWeights(String petId) async {
    final localRecords = await _local.listWeights(petId);
    if (!await _canUseRemote()) return localRecords;
    try {
      final remoteRecords = await _remote.listWeights(petId);
      await _local.replaceAll(petId, remoteRecords);
      return remoteRecords;
    } catch (_) {
      return localRecords;
    }
  }

  @override
  Future<WeightRecord?> getWeight(String petId, String id) async {
    if (await _canUseRemote()) {
      try {
        final remoteRecord = await _remote.getWeight(petId, id);
        if (remoteRecord != null) await _local.upsertWeight(remoteRecord);
        return remoteRecord;
      } catch (_) {
        return _local.getWeight(petId, id);
      }
    }
    return _local.getWeight(petId, id);
  }

  @override
  Future<WeightRecord> createWeight(String petId, WeightDraft draft) async {
    if (await _canUseRemote()) {
      try {
        final remoteRecord = await _remote.createWeight(petId, draft);
        await _local.upsertWeight(remoteRecord);
        return remoteRecord;
      } catch (_) {
        final localRecord = await _local.createWeight(petId, draft);
        await _changeStore.enqueue(
          weightSyncChange(record: localRecord, action: 'create'),
        );
        return localRecord;
      }
    }
    return _local.createWeight(petId, draft);
  }

  @override
  Future<WeightRecord> updateWeight(
    String petId,
    String id,
    WeightDraft draft,
  ) async {
    if (await _canUseRemote()) {
      try {
        final remoteRecord = await _remote.updateWeight(petId, id, draft);
        await _local.upsertWeight(remoteRecord);
        return remoteRecord;
      } catch (_) {
        final localRecord = await _local.updateWeight(petId, id, draft);
        await _changeStore.enqueue(
          weightSyncChange(record: localRecord, action: 'update'),
        );
        return localRecord;
      }
    }
    return _local.updateWeight(petId, id, draft);
  }

  @override
  Future<void> deleteWeight(String petId, String id) async {
    if (await _canUseRemote()) {
      try {
        await _remote.deleteWeight(petId, id);
      } catch (_) {
        await _local.deleteWeight(petId, id);
        await _changeStore.enqueue(
          tombstoneSyncChange(entityType: 'weight', entityId: id),
        );
        return;
      }
    }
    await _local.deleteWeight(petId, id);
  }

  Future<bool> _canUseRemote() async {
    try {
      return _hasRemoteSession();
    } catch (_) {
      return false;
    }
  }
}
