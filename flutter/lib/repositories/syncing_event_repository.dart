import '../models/event_record.dart';
import '../services/sync_change_builder.dart';
import '../services/sync_change_store.dart';
import 'drift_event_repository.dart';
import 'event_repository.dart';

class SyncingEventRepository implements EventRepository {
  SyncingEventRepository({
    required DriftEventRepository local,
    required EventRepository remote,
    required Future<bool> Function() hasRemoteSession,
    SyncChangeStore changeStore = const SyncChangeStore(),
  })  : _local = local,
        _remote = remote,
        _hasRemoteSession = hasRemoteSession,
        _changeStore = changeStore;

  final DriftEventRepository _local;
  final EventRepository _remote;
  final Future<bool> Function() _hasRemoteSession;
  final SyncChangeStore _changeStore;

  @override
  Future<List<EventRecord>> listEvents(String petId) async {
    final localRecords = await _local.listEvents(petId);
    if (!await _canUseRemote()) return localRecords;
    try {
      final remoteRecords = await _remote.listEvents(petId);
      await _local.replaceAll(petId, remoteRecords);
      return remoteRecords;
    } catch (_) {
      return localRecords;
    }
  }

  @override
  Future<EventRecord?> getEvent(String petId, String id) async {
    if (await _canUseRemote()) {
      try {
        final remoteRecord = await _remote.getEvent(petId, id);
        if (remoteRecord != null) await _local.upsertEvent(remoteRecord);
        return remoteRecord;
      } catch (_) {
        return _local.getEvent(petId, id);
      }
    }
    return _local.getEvent(petId, id);
  }

  @override
  Future<EventRecord> createEvent(String petId, EventDraft draft) async {
    if (await _canUseRemote()) {
      try {
        final remoteRecord = await _remote.createEvent(petId, draft);
        await _local.upsertEvent(remoteRecord);
        return remoteRecord;
      } catch (_) {
        final localRecord = await _local.createEvent(petId, draft);
        await _changeStore.enqueue(
          eventSyncChange(record: localRecord, action: 'create'),
        );
        return localRecord;
      }
    }
    return _local.createEvent(petId, draft);
  }

  @override
  Future<EventRecord> updateEvent(
    String petId,
    String id,
    EventDraft draft,
  ) async {
    if (await _canUseRemote()) {
      try {
        final remoteRecord = await _remote.updateEvent(petId, id, draft);
        await _local.upsertEvent(remoteRecord);
        return remoteRecord;
      } catch (_) {
        final localRecord = await _local.updateEvent(petId, id, draft);
        await _changeStore.enqueue(
          eventSyncChange(record: localRecord, action: 'update'),
        );
        return localRecord;
      }
    }
    return _local.updateEvent(petId, id, draft);
  }

  @override
  Future<void> deleteEvent(String petId, String id) async {
    if (await _canUseRemote()) {
      try {
        await _remote.deleteEvent(petId, id);
      } catch (_) {
        await _local.deleteEvent(petId, id);
        await _changeStore.enqueue(
          tombstoneSyncChange(entityType: 'event', entityId: id),
        );
        return;
      }
    }
    await _local.deleteEvent(petId, id);
  }

  Future<bool> _canUseRemote() async {
    try {
      return _hasRemoteSession();
    } catch (_) {
      return false;
    }
  }
}
