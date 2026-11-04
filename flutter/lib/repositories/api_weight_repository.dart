import '../api/client.dart';
import '../models/weight_record.dart';
import '../services/record_creation_sync.dart';
import '../services/sync_change_store.dart';
import 'weight_repository.dart';

class ApiWeightRepository implements WeightRepository {
  ApiWeightRepository(this._apiClient);

  final ApiClient _apiClient;

  Future<T> runCreation<T>(
          SyncChangeStore store, Future<T> Function(PushCreation push) create,
          {bool Function()? isCurrentSession}) =>
      runRecordCreation(_apiClient, store, create,
          isCurrentSession: isCurrentSession);

  @override
  Future<List<WeightRecord>> listWeights(String petId) async {
    final response =
        await _apiClient.get('/pets/$petId/weights') as List<dynamic>;
    return response
        .map((item) => WeightRecord.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<WeightRecord?> getWeight(String petId, String id) async {
    try {
      final response = await _apiClient.get('/pets/$petId/weights/$id')
          as Map<String, dynamic>;
      return WeightRecord.fromJson(response);
    } on ApiException catch (error) {
      if (error.statusCode == 404) return null;
      rethrow;
    }
  }

  @override
  Future<WeightRecord> createWeight(String petId, WeightDraft draft) async {
    final response = await _apiClient.post(
      '/pets/$petId/weights',
      body: draft.toApiJson(),
    ) as Map<String, dynamic>;
    return WeightRecord.fromJson(response);
  }

  @override
  Future<WeightRecord> updateWeight(
    String petId,
    String id,
    WeightDraft draft,
  ) async {
    final response = await _apiClient.put(
      '/pets/$petId/weights/$id',
      body: draft.toApiJson(),
    ) as Map<String, dynamic>;
    return WeightRecord.fromJson(response);
  }

  @override
  Future<void> deleteWeight(String petId, String id) async {
    await _apiClient.delete('/pets/$petId/weights/$id');
  }
}
