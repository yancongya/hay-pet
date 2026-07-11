import '../api/client.dart';
import '../models/photo.dart';
import 'photo_repository.dart';

class ApiPhotoRepository implements PhotoRepository {
  ApiPhotoRepository(this._apiClient);

  final ApiClient _apiClient;

  @override
  Future<Map<String, dynamic>> uploadMedia(
    String petId, {
    required String filename,
    required List<int> bytes,
  }) async {
    return await _apiClient.uploadBytes(
      '/pets/$petId/media/upload',
      fieldName: 'file',
      filename: filename,
      bytes: bytes,
    ) as Map<String, dynamic>;
  }

  @override
  Future<List<PetPhoto>> listPhotos(String petId) async {
    final response =
        await _apiClient.get('/pets/$petId/photos') as List<dynamic>;
    return response
        .map((item) => PetPhoto.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<PetPhoto> createPhoto(String petId, PetPhoto photo) async {
    final response = await _apiClient.post(
      '/pets/$petId/photos',
      body: photo.toApiJson(),
    ) as Map<String, dynamic>;
    return PetPhoto.fromJson(response);
  }

  @override
  Future<PetPhoto> updatePhoto(String petId, PetPhoto photo) async {
    final response = await _apiClient.put(
      '/pets/$petId/photos/${photo.id}',
      body: {
        'name': photo.name,
        'tags': photo.tags,
        'is_favorite': photo.isFavorite,
      },
    ) as Map<String, dynamic>;
    return PetPhoto.fromJson(response);
  }

  @override
  Future<void> deletePhoto(String petId, String id) async {
    await _apiClient.delete('/pets/$petId/photos/$id');
  }
}
