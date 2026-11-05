import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/repositories/api_photo_repository.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  for (final lost in ['create', 'chunk', 'complete']) {
    test('recreated repository resumes after committed $lost reply loss',
        () async {
      final server = _UploadServer()..lose = lost;
      addTearDown(server.client.close);
      await expectLater(server.upload(), throwsA(isA<http.ClientException>()));
      final result = await server.upload();
      expect(server.keys.toSet(), hasLength(1));
      expect(
          server.chunks.values.expand((part) => part).toList(), server.bytes);
      expect(result['url'], '/uploads/owner/pet/one.wav');
      expect(server.completed, 1);
      expect(server.puts, [0, 1, 2]);
      final replay = await server.upload();
      expect(replay, result);
      expect(server.completed, 1);
      expect(server.puts, [0, 1, 2]);
    });
  }

  test('unchanged small media keeps the multipart compatibility path',
      () async {
    final client = MockClient((request) async {
      expect(request.url.path, '/api/v1/pets/pet/media/upload');
      expect(request.headers['content-type'], startsWith('multipart/'));
      return http.Response('{"url":"/uploads/owner/pet/one.wav"}', 200);
    });
    addTearDown(client.close);
    final result = await ApiPhotoRepository(ApiClient(
            baseUrl: 'http://test/api/v1',
            httpClient: client,
            tokenProvider: () async => 'test'))
        .uploadMedia('pet', filename: 'one.wav', bytes: [1, 2, 3]);
    expect(result['url'], '/uploads/owner/pet/one.wav');
  });

  test('caller buffer mutation after dispatch cannot change the input',
      () async {
    final server = _UploadServer();
    addTearDown(server.client.close);
    final picked = List<int>.of(server.bytes);
    server.onCreate = () => picked.fillRange(0, picked.length, 255);
    await server.upload(bytes: picked);
    expect(server.chunks.values.expand((part) => part).toList(), server.bytes);
    expect(picked, everyElement(255));
  });

  test('default task survives a failed reply but not a completed new intent',
      () async {
    final server = _UploadServer()..lose = 'complete';
    addTearDown(server.client.close);
    final repository = server.repository();
    Future<Map<String, dynamic>> upload() => repository.uploadInChunks('pet',
        filename: 'one.wav', bytes: server.bytes);
    await expectLater(upload(), throwsA(isA<http.ClientException>()));
    await upload();
    expect(server.keys, hasLength(2));
    expect(server.keys[0], server.keys[1]);
    await upload();
    expect(server.keys.last, isNot(server.keys.first));
  });

  for (final status in [401, 404, 409, 413, 500, 503]) {
    test('default retry identity after HTTP $status', () async {
      final keys = <String>[];
      final client = MockClient((request) async {
        keys.add((jsonDecode(request.body) as Map)['upload_key'] as String);
        return http.Response('{"detail":"controlled failure"}', status);
      });
      addTearDown(client.close);
      final repository = ApiPhotoRepository(ApiClient(
          baseUrl: 'http://test/api/v1',
          httpClient: client,
          tokenProvider: () async => 'test'));
      for (var attempt = 0; attempt < 2; attempt++) {
        await expectLater(
            repository
                .uploadInChunks('pet', filename: 'one.wav', bytes: [1, 2]),
            throwsA(isA<ApiException>()));
      }
      expect(keys[0] == keys[1], status >= 500);
    });
  }

  test('filename, pet and bytes all participate in the stable upload key',
      () async {
    final keys = <String>{};
    final client = MockClient((request) async {
      keys.add((jsonDecode(request.body) as Map)['upload_key'] as String);
      throw http.ClientException('Controlled create loss');
    });
    addTearDown(client.close);
    final repository = ApiPhotoRepository(ApiClient(
        baseUrl: 'http://test/api/v1',
        httpClient: client,
        tokenProvider: () async => 'test'));
    for (final input in [
      ('pet', 'one.wav', [1, 2]),
      ('pet', 'two.wav', [1, 2]),
      ('other-pet', 'one.wav', [1, 2]),
      ('pet', 'one.wav', [1, 3]),
      ('pet', 'one.wav', [1, 2, 3]),
      ('pet', 'one.wav', [1, 2]),
    ]) {
      await expectLater(
          repository.uploadInChunks(input.$1,
              filename: input.$2, bytes: input.$3),
          throwsA(isA<http.ClientException>()));
    }
    expect(keys, hasLength(5));
  });

  for (final entry in <String, Map<String, dynamic>>{
    'zero chunk size': {'chunk_size': 0},
    'negative chunk size': {'chunk_size': -1},
    'fractional chunk size': {'chunk_size': 1.5},
    'oversized chunk size': {'chunk_size': 6 * 1024 * 1024},
    'traversal session': {'id': '../other'},
    'empty session': {'id': ''},
    'missing key': {'upload_key': null},
    'different key': {'upload_key': '0' * 64},
    'different hash': {'sha256': '0' * 64},
    'different input size': {'size_bytes': 999},
    'unknown state': {'state': 'done'},
    'negative chunk': {
      'received': [-1]
    },
    'out-of-range chunk': {
      'received': [3]
    },
    'fractional chunk': {
      'received': [0.5]
    },
    'string chunk': {
      'received': ['0']
    },
    'duplicate chunks': {
      'received': [0, 0]
    },
    'missing chunks': {'received': null},
    'missing completion': {'state': 'completed'},
  }.entries) {
    test('invalid session stops before any PUT: ${entry.key}', () async {
      final server = _UploadServer()..sessionOverride = entry.value;
      addTearDown(server.client.close);
      await expectLater(server.upload(), throwsA(isA<FormatException>()));
      expect(server.puts, isEmpty);
      expect(server.completed, 0);
    });
  }

  for (final entry in <String, Map<String, dynamic>>{
    'wrong input hash': {'input_sha256': '0' * 64},
    'missing stored hash': {'stored_sha256': null},
    'invalid stored hash': {'stored_sha256': 'not-a-hash'},
    'empty output': {'size_bytes': 0},
    'oversized output': {'size_bytes': 101 * 1024 * 1024},
    'foreign pet': {
      'storage_key': 'owner/other/one.wav',
      'url': '/uploads/owner/other/one.wav'
    },
    'path traversal': {
      'storage_key': 'owner/pet/..',
      'url': '/uploads/owner/pet/..'
    },
    'absolute URL': {'url': 'https://other/uploads/owner/pet/one.wav'},
    'ephemeral grant': {'url': '/uploads/owner/pet/one.wav?access=temporary'},
    'missing MIME': {'mime_type': null},
    'unknown type': {'type': 'document'},
  }.entries) {
    for (final alreadyCompleted in [false, true]) {
      test('invalid result rejected (${entry.key}, replay=$alreadyCompleted)',
          () async {
        final server = _UploadServer()..resultOverride = entry.value;
        addTearDown(server.client.close);
        if (alreadyCompleted) server.completed = 1;
        await expectLater(server.upload(), throwsA(isA<FormatException>()));
      });
    }
  }

  test('processed media may have different stored hash and size', () async {
    final server = _UploadServer()
      ..resultOverride = {'stored_sha256': 'f' * 64, 'size_bytes': 6};
    addTearDown(server.client.close);
    final result = await server.upload();
    expect(result['size_bytes'], 6);
    expect(result['stored_sha256'], isNot(result['input_sha256']));
  });

  test('invalid local input fails without network traffic', () async {
    final server = _UploadServer();
    addTearDown(server.client.close);
    for (final input in [
      ('../pet', 'one.wav', [1]),
      ('pet', '', [1]),
      ('pet', 'one.wav', <int>[]),
    ]) {
      await expectLater(
          server
              .repository()
              .uploadInChunks(input.$1, filename: input.$2, bytes: input.$3),
          throwsA(isA<FormatException>()));
    }
    expect(server.keys, isEmpty);
  });
}

class _UploadServer {
  final bytes = List<int>.generate(12, (index) => index);
  final chunks = <int, List<int>>{};
  final puts = <int>[];
  final keys = <String>[];
  int completed = 0;
  String? lose;
  void Function()? onCreate;
  Map<String, dynamic> sessionOverride = {};
  Map<String, dynamic> resultOverride = {};
  late final http.Client client = MockClient(_send);

  ApiPhotoRepository repository() => ApiPhotoRepository(ApiClient(
      baseUrl: 'http://test/api/v1',
      httpClient: client,
      tokenProvider: () async => 'test'));

  Future<Map<String, dynamic>> upload({List<int>? bytes}) =>
      repository().uploadInChunks('pet',
          filename: 'one.wav', bytes: bytes ?? this.bytes, uploadKey: '1' * 64);

  Map<String, dynamic> get result => {
        'name': 'one.wav',
        'url': '/uploads/owner/pet/one.wav',
        'storage_key': 'owner/pet/one.wav',
        'mime_type': 'audio/wav',
        'type': 'audio',
        'size_bytes': bytes.length,
        'input_sha256': sha256.convert(bytes).toString(),
        'stored_sha256': sha256.convert(bytes).toString(),
        ...resultOverride,
      };

  void _drop(String phase) {
    if (lose == phase) {
      lose = null;
      throw http.ClientException('Controlled $phase reply loss');
    }
  }

  Future<http.Response> _send(http.Request request) async {
    if (request.url.path.endsWith('/upload-sessions')) {
      final input = jsonDecode(request.body) as Map<String, dynamic>;
      expect(input['sha256'], sha256.convert(bytes).toString());
      expect(input['size_bytes'], bytes.length);
      keys.add(input['upload_key'] as String);
      onCreate?.call();
      _drop('create');
      return http.Response(
          jsonEncode({
            'id': 'stable-session',
            'state': completed > 0 ? 'completed' : 'uploading',
            'chunk_size': 4,
            'received': chunks.keys.toList(),
            'sha256': input['sha256'],
            'upload_key': input['upload_key'],
            'size_bytes': input['size_bytes'],
            if (completed > 0) 'result': result,
            ...sessionOverride,
          }),
          200);
    }
    if (request.url.path.contains('/chunks/')) {
      final index = int.parse(request.url.pathSegments.last);
      expect(chunks.containsKey(index), isFalse);
      chunks[index] = request.bodyBytes;
      puts.add(index);
      _drop('chunk');
      return http.Response('{"ok":true}', 200);
    }
    if (request.url.path.endsWith('/complete')) {
      expect(chunks.keys.toList(), [0, 1, 2]);
      completed++;
      _drop('complete');
      return http.Response(jsonEncode(result), 200);
    }
    throw StateError('Unexpected upload request');
  }
}
