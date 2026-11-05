import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/models/photo.dart';
import 'package:haypet_mobile/repositories/api_photo_repository.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  for (final timestamp in [
    '2026-11-05T00:00:00.123456',
    '2026-11-05T00:00:00.123456Z',
    '2026-11-05T08:00:00.123456+08:00',
  ]) {
    test('photo timestamp preserves UTC instant: $timestamp', () {
      final photo = PetPhoto.fromJson({
        'id': 'photo',
        'pet_id': 'pet',
        'name': 'Photo',
        'url': '/uploads/photo.jpg',
        'created_at': timestamp,
      });
      expect(photo.createdAt.isUtc, isFalse);
      expect(photo.createdAt.toUtc(),
          DateTime.utc(2026, 11, 5, 0, 0, 0, 123, 456));
    });
  }

  test('online photo edit persists metadata and explicit empty tags', () async {
    final original = PetPhoto(
        id: 'photo',
        petId: 'pet',
        name: 'Renamed',
        url: '/uploads/photo.jpg',
        isFavorite: true,
        metadata: const {'edition': 2},
        createdAt: DateTime.utc(2026, 11, 5));
    final client = MockClient((request) async {
      expect(request.method, 'PUT');
      expect(request.url.path, '/api/v1/pets/pet/photos/photo');
      expect(jsonDecode(request.body), {
        'name': 'Renamed',
        'tags': [],
        'is_favorite': true,
        'metadata': {'edition': 2},
      });
      return http.Response(
          jsonEncode({
            ...original.toApiJson(),
            'id': original.id,
            'pet_id': original.petId,
            'created_at': '2026-11-05T00:00:00',
          }),
          200);
    });
    final repository = ApiPhotoRepository(ApiClient(
        baseUrl: 'http://test.local/api/v1',
        httpClient: client,
        tokenProvider: () async => 'real-token'));
    final saved = await repository.updatePhoto('pet', original);
    expect(saved.metadata, original.metadata);
    expect(saved.createdAt.toUtc(), original.createdAt);
  });

  test('large media uses resumable chunk upload', () async {
    final paths = <String>[];
    final chunkSizes = <int>[];
    late String inputHash;
    final client = MockClient((request) async {
      paths.add(request.url.path);
      if (request.url.path.endsWith('/upload-sessions')) {
        final input = jsonDecode(request.body) as Map<String, dynamic>;
        inputHash = input['sha256'] as String;
        return http.Response(
          jsonEncode({
            'id': 'session1',
            'state': 'uploading',
            'chunk_size': 5 * 1024 * 1024,
            'received': [],
            'upload_key': input['upload_key'],
            'sha256': input['sha256'],
            'size_bytes': input['size_bytes'],
          }),
          200,
        );
      }
      if (request.url.path.contains('/chunks/')) {
        chunkSizes.add(request.bodyBytes.length);
        return http.Response(jsonEncode({'ok': true}), 200);
      }
      if (request.url.path.endsWith('/complete')) {
        return http.Response(
          jsonEncode({
            'name': 'video.mp4',
            'url': '/uploads/account/pet-1/video.mp4',
            'type': 'video',
            'mime_type': 'video/mp4',
            'size_bytes': 9 * 1024 * 1024,
            'storage_key': 'account/pet-1/video.mp4',
            'input_sha256': inputHash,
            'stored_sha256': inputHash,
          }),
          200,
        );
      }
      return http.Response('not found', 404);
    });
    final repository = ApiPhotoRepository(
      ApiClient(
        baseUrl: 'http://test.local/api/v1',
        httpClient: client,
        tokenProvider: () async => 'real-token',
      ),
    );

    final result = await repository.uploadMedia(
      'pet-1',
      filename: 'video.mp4',
      bytes: List<int>.filled(9 * 1024 * 1024, 1),
    );

    expect(result['type'], 'video');
    expect(chunkSizes, [5 * 1024 * 1024, 4 * 1024 * 1024]);
    expect(paths.where((path) => path.contains('/chunks/')), hasLength(2));
    expect(paths.last,
        '/api/v1/pets/pet-1/media/upload-sessions/session1/complete');
  });
}
