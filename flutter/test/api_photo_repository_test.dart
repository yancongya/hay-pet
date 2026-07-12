import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/repositories/api_photo_repository.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('large media uses resumable chunk upload', () async {
    final paths = <String>[];
    final chunkSizes = <int>[];
    final client = MockClient((request) async {
      paths.add(request.url.path);
      if (request.url.path.endsWith('/upload-sessions')) {
        return http.Response(
          jsonEncode({
            'id': 'session1',
            'chunk_size': 5 * 1024 * 1024,
            'received': []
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
            'url': '/uploads/account/pet/video.mp4',
            'type': 'video',
            'mime_type': 'video/mp4',
            'size_bytes': 9 * 1024 * 1024,
            'storage_key': 'account/pet/video.mp4',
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
