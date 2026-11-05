import '../api/client.dart';
import '../models/pet.dart';
import '../services/record_creation_sync.dart';
import '../services/sync_change_store.dart';
import 'pet_repository.dart';

class ApiPetRepository implements PetRepository {
  ApiPetRepository(this._apiClient);

  final ApiClient _apiClient;

  Future<T> runMutation<T>(
          SyncChangeStore store, Future<T> Function(PushCreation) operation,
          {bool Function()? isCurrentSession}) =>
      runRecordCreation(_apiClient, store, operation,
          isCurrentSession: isCurrentSession);

  @override
  Future<List<Pet>> listPets() async {
    final response = await _apiClient.get('/pets') as List<dynamic>;
    return response
        .map((item) => Pet.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<Pet?> getPet(String id) async {
    try {
      final response =
          await _apiClient.get('/pets/$id') as Map<String, dynamic>;
      return Pet.fromJson(response);
    } on ApiException catch (error) {
      if (error.statusCode == 404) return null;
      rethrow;
    }
  }

  @override
  Future<Pet> createPet(PetDraft draft) async {
    final response = await _apiClient.post(
      '/pets',
      body: draft.toApiJson(),
    ) as Map<String, dynamic>;
    return Pet.fromJson(response);
  }

  @override
  Future<Pet> updatePet(String id, PetDraft draft) async {
    final response = await _apiClient.put(
      '/pets/$id',
      body: draft.toApiJson(),
    ) as Map<String, dynamic>;
    return Pet.fromJson(response);
  }

  @override
  Future<void> deletePet(String id) async {
    await _apiClient.delete('/pets/$id');
  }
}
