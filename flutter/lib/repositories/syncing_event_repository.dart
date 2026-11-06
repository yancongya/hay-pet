import '../models/event_record.dart';
import '../services/sync_change_builder.dart';
import '../services/sync_change_store.dart';
import '../services/media_access_service.dart';
import 'drift_event_repository.dart';
import 'api_event_repository.dart';
import 'event_repository.dart';
import 'record_sync_coordinator.dart';

class SyncingEventRepository implements EventRepository {
  SyncingEventRepository({
    required DriftEventRepository local,
    required ApiEventRepository remote,
    required Future<bool> Function() hasRemoteSession,
    bool Function()? isCurrentSession,
    SyncChangeStore changeStore = const SyncChangeStore(),
  }) : _sync = RecordSyncCoordinator<EventRecord, EventDraft>(
          database: local.database,
          entityType: 'event',
          localList: local.listEvents,
          remoteList: remote.listEvents,
          localGet: local.getEvent,
          remoteGet: remote.getEvent,
          localCreate: local.createEvent,
          runCreate: (create) => remote.runCreation(changeStore, create,
              isCurrentSession: isCurrentSession),
          localUpdate: local.updateEvent,
          remoteUpdate: remote.updateEvent,
          localDelete: local.deleteEvent,
          remoteDelete: remote.deleteEvent,
          upsert: local.upsertEvent,
          replace: local.replaceAll,
          change: (record, action) =>
              eventSyncChange(record: record, action: action),
          hasRemoteSession: hasRemoteSession,
          isCurrentSession: isCurrentSession,
          store: changeStore,
          requiresMediaUpload: (draft) => draft.images.any(isManagedLocalMedia),
        );

  final RecordSyncCoordinator<EventRecord, EventDraft> _sync;

  @override
  Future<List<EventRecord>> listEvents(String petId) => _sync.list(petId);

  @override
  Future<EventRecord?> getEvent(String petId, String id) =>
      _sync.get(petId, id);

  @override
  Future<EventRecord> createEvent(String petId, EventDraft draft) =>
      _sync.create(petId, draft);

  @override
  Future<EventRecord> updateEvent(String petId, String id, EventDraft draft) =>
      _sync.update(petId, id, draft);

  @override
  Future<void> deleteEvent(String petId, String id) => _sync.delete(petId, id);
}
