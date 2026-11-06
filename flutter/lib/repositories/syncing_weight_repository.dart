import '../models/weight_record.dart';
import '../services/sync_change_builder.dart';
import '../services/sync_change_store.dart';
import '../services/media_access_service.dart';
import 'drift_weight_repository.dart';
import 'api_weight_repository.dart';
import 'weight_repository.dart';
import 'record_sync_coordinator.dart';

class SyncingWeightRepository implements WeightRepository {
  SyncingWeightRepository({
    required DriftWeightRepository local,
    required ApiWeightRepository remote,
    required Future<bool> Function() hasRemoteSession,
    bool Function()? isCurrentSession,
    SyncChangeStore changeStore = const SyncChangeStore(),
  }) : _sync = RecordSyncCoordinator<WeightRecord, WeightDraft>(
          database: local.database,
          entityType: 'weight',
          localList: local.listWeights,
          remoteList: remote.listWeights,
          localGet: local.getWeight,
          remoteGet: remote.getWeight,
          localCreate: local.createWeight,
          runCreate: (create) => remote.runCreation(changeStore, create,
              isCurrentSession: isCurrentSession),
          localUpdate: local.updateWeight,
          remoteUpdate: remote.updateWeight,
          localDelete: local.deleteWeight,
          remoteDelete: remote.deleteWeight,
          upsert: local.upsertWeight,
          replace: local.replaceAll,
          change: (record, action) =>
              weightSyncChange(record: record, action: action),
          hasRemoteSession: hasRemoteSession,
          isCurrentSession: isCurrentSession,
          store: changeStore,
          requiresMediaUpload: (draft) => draft.images.any(isManagedLocalMedia),
        );

  final RecordSyncCoordinator<WeightRecord, WeightDraft> _sync;

  @override
  Future<List<WeightRecord>> listWeights(String petId) => _sync.list(petId);

  @override
  Future<WeightRecord?> getWeight(String petId, String id) =>
      _sync.get(petId, id);

  @override
  Future<WeightRecord> createWeight(String petId, WeightDraft draft) =>
      _sync.create(petId, draft);

  @override
  Future<WeightRecord> updateWeight(
          String petId, String id, WeightDraft draft) =>
      _sync.update(petId, id, draft);

  @override
  Future<void> deleteWeight(String petId, String id) => _sync.delete(petId, id);
}
