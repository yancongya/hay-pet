import '../api/client.dart';
import '../models/event_record.dart';
import '../services/record_creation_sync.dart';
import '../services/sync_change_store.dart';
import 'event_repository.dart';

class ApiEventRepository implements EventRepository {
  ApiEventRepository(this._apiClient);

  final ApiClient _apiClient;

  Future<T> runCreation<T>(
          SyncChangeStore store, Future<T> Function(PushCreation push) create,
          {bool Function()? isCurrentSession}) =>
      runRecordCreation(_apiClient, store, create,
          isCurrentSession: isCurrentSession);

  @override
  Future<List<EventRecord>> listEvents(String petId) async {
    final response =
        await _apiClient.get('/pets/$petId/events') as List<dynamic>;
    return response
        .map((item) => EventRecord.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<EventRecord?> getEvent(String petId, String id) async {
    try {
      final response = await _apiClient.get('/pets/$petId/events/$id')
          as Map<String, dynamic>;
      return EventRecord.fromJson(response);
    } on ApiException catch (error) {
      if (error.statusCode == 404) return null;
      rethrow;
    }
  }

  @override
  Future<EventRecord> createEvent(String petId, EventDraft draft) async {
    final response = await _apiClient.post(
      '/pets/$petId/events',
      body: draft.toApiJson(),
    ) as Map<String, dynamic>;
    return EventRecord.fromJson(response);
  }

  @override
  Future<EventRecord> updateEvent(
    String petId,
    String id,
    EventDraft draft,
  ) async {
    final response = await _apiClient.put(
      '/pets/$petId/events/$id',
      body: draft.toApiJson(),
    ) as Map<String, dynamic>;
    return EventRecord.fromJson(response);
  }

  @override
  Future<void> deleteEvent(String petId, String id) async {
    await _apiClient.delete('/pets/$petId/events/$id');
  }
}
