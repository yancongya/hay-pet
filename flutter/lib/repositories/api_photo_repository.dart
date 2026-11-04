import '../api/client.dart';
import '../models/photo.dart';
import '../services/record_creation_sync.dart';
import '../services/sync_change_store.dart';
import 'photo_repository.dart';

class ApiPhotoRepository implements PhotoRepository {
  ApiPhotoRepository(this._apiClient);

  final ApiClient _apiClient;

  Future<PetPhoto> runCreation(
          SyncChangeStore store, Future<PetPhoto> Function(PushCreation) create,
          {bool Function()? isCurrentSession}) =>
      runRecordCreation(_apiClient, store, create,
          isCurrentSession: isCurrentSession);

  @override
  Future<Map<String, dynamic>> uploadMedia(
    String petId, {
    required String filename,
    required List<int> bytes,
  }) async {
    const chunkThreshold = 8 * 1024 * 1024;
    if (bytes.length > chunkThreshold) {
      final session = await _apiClient.post(
        '/pets/$petId/media/upload-sessions',
        body: {
          'filename': filename,
          'content_type': 'application/octet-stream',
          'size_bytes': bytes.length,
        },
      ) as Map<String, dynamic>;
      final sessionId = session['id'] as String;
      final chunkSize = session['chunk_size'] as int;
      final received = ((session['received'] as List<dynamic>?) ?? const [])
          .map((value) => value as int)
          .toSet();
      for (var index = 0, offset = 0;
          offset < bytes.length;
          index += 1, offset += chunkSize) {
        if (received.contains(index)) continue;
        final end = offset + chunkSize < bytes.length
            ? offset + chunkSize
            : bytes.length;
        await _apiClient.putBytes(
          '/pets/$petId/media/upload-sessions/$sessionId/chunks/$index',
          bytes.sublist(offset, end),
        );
      }
      return await _apiClient.post(
        '/pets/$petId/media/upload-sessions/$sessionId/complete',
      ) as Map<String, dynamic>;
    }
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
        'metadata': photo.metadata,
      },
    ) as Map<String, dynamic>;
    return PetPhoto.fromJson(response);
  }

  @override
  Future<void> deletePhoto(String petId, String id) async {
    await _apiClient.delete('/pets/$petId/photos/$id');
  }
}
