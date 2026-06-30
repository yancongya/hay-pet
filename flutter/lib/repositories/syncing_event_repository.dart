import '../models/event_record.dart';
import 'drift_event_repository.dart';
import 'event_repository.dart';

class SyncingEventRepository implements EventRepository {
  SyncingEventRepository({
    required DriftEventRepository local,
    required EventRepository remote,
    required Future<bool> Function() hasRemoteSession,
  })  : _local = local,
        _remote = remote,
        _hasRemoteSession = hasRemoteSession;

  final DriftEventRepository _local;
  final EventRepository _remote;
  final Future<bool> Function() _hasRemoteSession;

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
        return _local.createEvent(petId, draft);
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
        return _local.updateEvent(petId, id, draft);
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
