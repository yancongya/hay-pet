import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/repositories/api_pet_config_repository.dart';
import 'package:haypet_mobile/repositories/default_pet_config.dart';
import 'package:haypet_mobile/repositories/pet_config_repository.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('ApiClient can decode pet config response', () async {
    final api = ApiClient(
      baseUrl: 'http://test.local/api/v1',
      httpClient: _FakeClient(
        (request) async => _jsonResponse(_config(version: 9)),
      ),
      tokenProvider: () async => 'real-token',
    );

    final response = await api.get('/pet-config') as Map<String, dynamic>;

    expect(response['version'], 9);
  });

  test('loads pet config from backend with real account token and caches it',
      () async {
    http.Request? capturedRequest;
    final client = _FakeClient((request) async {
      capturedRequest = request;
      return _jsonResponse(_config(version: 7));
    });
    final repository = ApiPetConfigRepository(
      ApiClient(
        baseUrl: 'http://test.local/api/v1',
        httpClient: client,
        tokenProvider: () async => 'real-token',
      ),
      verifiedAccountId: 'account-a',
    );

    final config = await repository.loadConfig();

    expect(capturedRequest?.method, 'GET');
    expect(capturedRequest?.url.path, '/api/v1/pet-config/effective');
    expect(capturedRequest?.headers['Authorization'], 'Bearer real-token');
    expect(config.version, 7);
    expect(config.typeById('parrot')?.label, '鹦鹉');
    expect(config.breedById('budgerigar')?.adultWeightRange?.average, 35);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('pet_config.cache.v1'), isNull);
    final keys = prefs.getKeys().where((key) => key.startsWith('pet_config.'));
    expect(keys, hasLength(1));
    expect(keys.single, startsWith('pet_config.cache.v2.'));
    expect(keys.single, isNot(contains('real-token')));
    expect(prefs.getString(keys.single), isNot(contains('real-token')));
  });

  test('does not expose legacy account cache without a real token', () async {
    SharedPreferences.setMockInitialValues({
      'pet_config.cache.v1': jsonEncode(_config(version: 3)),
    });
    var called = false;
    final repository = ApiPetConfigRepository(
      ApiClient(
        baseUrl: 'http://test.local/api/v1',
        httpClient: _FakeClient((request) async {
          called = true;
          return http.Response('{}', 500);
        }),
        tokenProvider: () async => null,
      ),
    );

    final config = await repository.loadConfig();

    expect(config.version, 1);
    expect(called, isFalse);
  });

  test('does not expose legacy account cache to another failing session',
      () async {
    SharedPreferences.setMockInitialValues({
      'pet_config.cache.v1': jsonEncode(_config(version: 73)),
    });
    final repository = ApiPetConfigRepository(
      ApiClient(
        baseUrl: 'http://test.local/api/v1',
        httpClient: _FakeClient((_) async => http.Response('offline', 503)),
        tokenProvider: () async => 'other-account-token',
      ),
    );

    expect((await repository.loadConfig()).version, 1);
  });

  test('falls back to bundled default config when backend fails', () async {
    final repository = ApiPetConfigRepository(
      ApiClient(
        baseUrl: 'http://test.local/api/v1',
        httpClient: _FakeClient((request) async => http.Response('fail', 500)),
        tokenProvider: () async => 'real-token',
      ),
    );

    final config = await repository.loadConfig();

    expect(config.version, 1);
    expect(
        config.avatarPresets
            .every((item) => item.asset.startsWith('/defaults/')),
        isTrue);
  });

  test(
      'standalone smoke constructor fetches but cannot persist an unknown owner',
      () async {
    var offline = false;
    final repository = _repository(handler: (_) async {
      if (offline) throw http.ClientException('offline');
      return _jsonResponse(_config(version: 7));
    });

    final fresh = await repository.loadConfigResult(forceRefresh: true);
    expect(fresh.source, PetConfigSource.backend);
    expect(fresh.config.version, 7);
    expect(fresh.error, isNull);
    offline = true;
    final fallback = await repository.loadConfigResult();
    expect(fallback.source, PetConfigSource.bundled);
    expect(fallback.config, same(defaultPetConfig));
    expect(fallback.error, isA<http.ClientException>());
    expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
  });

  test('cache is scoped by backend and verified account across A-B-A',
      () async {
    for (final entry in [
      ('account-a', 'http://first.local/api/v1', 11),
      ('account-b', 'http://first.local/api/v1', 22),
      ('account-a', 'http://second.local/api/v1', 33),
      ('account-a', 'http://first.local/other-api/v1', 44),
    ]) {
      await _repository(
        accountId: entry.$1,
        baseUrl: entry.$2,
        handler: (_) async => _jsonResponse(_config(version: entry.$3)),
      ).loadConfig();
    }
    for (final entry in [
      ('account-a', 'http://first.local/api/v1', 11),
      ('account-b', 'http://first.local/api/v1', 22),
      ('account-a', 'http://second.local/api/v1', 33),
      ('account-a', 'http://first.local/other-api/v1', 44),
      ('account-a', 'http://first.local/api/v1/', 11),
    ]) {
      final cached = await _repository(
        accountId: entry.$1,
        baseUrl: entry.$2,
        token: 'replacement-token',
        handler: (_) async => http.Response('offline', 503),
      ).loadConfigResult(forceRefresh: true);
      expect(cached.config.version, entry.$3);
      expect(cached.source, PetConfigSource.cache);
      expect(cached.error, isA<ApiException>());
    }
    expect((await SharedPreferences.getInstance()).getKeys(), hasLength(4));
  });

  for (final token in [null, '', 'demo-token', 'dev-mock-preview']) {
    test('token $token cannot read a verified account cache', () async {
      await _repository(
        accountId: 'account-a',
        handler: (_) async => _jsonResponse(_config(version: 18)),
      ).loadConfig();
      final result = await _repository(
        accountId: 'account-a',
        token: token,
        handler: (_) async => throw StateError('Must not fetch config'),
      ).loadConfigResult();
      expect(result.config, same(defaultPetConfig));
      expect(result.source, PetConfigSource.bundled);
      expect(result.error, isNull);
    });
  }

  for (final code in [401, 403]) {
    test('$code never returns private cache and invalidates only its scope',
        () async {
      for (final account in ['account-a', 'account-b']) {
        await _repository(
          accountId: account,
          handler: (_) async => _jsonResponse(_config(version: 19)),
        ).loadConfig();
      }
      final rejected = await _repository(
        accountId: 'account-a',
        handler: (_) async => http.Response('denied', code),
      ).loadConfigResult();
      expect(rejected.config, same(defaultPetConfig));
      expect(rejected.source, PetConfigSource.bundled);
      expect((rejected.error as ApiException).statusCode, code);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getKeys(), hasLength(1));
      final other = await _repository(
        accountId: 'account-b',
        handler: (_) async => http.Response('offline', 503),
      ).loadConfigResult();
      expect(other.source, PetConfigSource.cache);
      expect(other.config.version, 19);
    });
  }

  for (final response in ['{}', '[]', 'not-json']) {
    test('invalid backend response $response preserves known cache as fallback',
        () async {
      await _repository(
        accountId: 'account-a',
        handler: (_) async => _jsonResponse(_config(version: 19)),
      ).loadConfig();
      final result = await _repository(
        accountId: 'account-a',
        handler: (_) async => http.Response(response, 200),
      ).loadConfigResult();
      expect(result.config.version, 19);
      expect(result.source, PetConfigSource.cache);
      expect(result.error, isA<FormatException>());
    });
  }

  for (final raw in ['{}', '[1]', 'not-json', 42]) {
    test('corrupt scoped cache $raw falls back without hiding remote failure',
        () async {
      await _repository(
        accountId: 'account-a',
        handler: (_) async => _jsonResponse(_config(version: 19)),
      ).loadConfig();
      final prefs = await SharedPreferences.getInstance();
      final key = prefs.getKeys().single;
      if (raw is int) {
        await prefs.setInt(key, raw);
      } else {
        await prefs.setString(key, raw as String);
      }
      final result = await _repository(
        accountId: 'account-a',
        handler: (_) async => throw http.ClientException('offline'),
      ).loadConfigResult();
      expect(result.config, same(defaultPetConfig));
      expect(result.source, PetConfigSource.bundled);
      expect(result.error, isA<http.ClientException>());
    });
  }

  test('latest forced request owns both returned result and persistent cache',
      () async {
    final first = Completer<http.Response>();
    final started = Completer<void>();
    var calls = 0;
    final repository = _repository(
      accountId: 'account-a',
      handler: (_) async {
        if (++calls == 1) {
          started.complete();
          return first.future;
        }
        return _jsonResponse(_config(version: 22));
      },
    );
    final old = repository.loadConfigResult();
    await started.future;
    expect(
        (await repository.loadConfigResult(forceRefresh: true)).config.version,
        22);
    first.complete(_jsonResponse(_config(version: 11)));
    expect((await old).source, PetConfigSource.bundled);
    final cached = await _repository(
      accountId: 'account-a',
      handler: (_) async => http.Response('offline', 503),
    ).loadConfigResult();
    expect(cached.config.version, 22);
  });

  for (final status in [200, 401, 403, 503]) {
    test(
        'obsolete session $status cannot overwrite or delete replacement cache',
        () async {
      final response = Completer<http.Response>();
      final started = Completer<void>();
      var current = true;
      final old = _repository(
        accountId: 'account-a',
        isCurrentSession: () => current,
        handler: (_) async {
          started.complete();
          return response.future;
        },
      ).loadConfigResult();
      await started.future;
      current = false;
      await _repository(
        accountId: 'account-a',
        handler: (_) async => _jsonResponse(_config(version: 22)),
      ).loadConfig();
      response
          .complete(_jsonResponse(_config(version: 11), statusCode: status));
      expect((await old).source, PetConfigSource.bundled);
      final cached = await _repository(
        accountId: 'account-a',
        handler: (_) async => http.Response('offline', 503),
      ).loadConfigResult();
      expect(cached.config.version, 22);
    });
  }
}

ApiPetConfigRepository _repository({
  required Future<http.Response> Function(http.Request) handler,
  String? accountId,
  String? token = 'real-token',
  String baseUrl = 'http://test.local/api/v1',
  bool Function()? isCurrentSession,
}) =>
    ApiPetConfigRepository(
      ApiClient(
        baseUrl: baseUrl,
        httpClient: _FakeClient(handler),
        tokenProvider: () async => token,
      ),
      verifiedAccountId: accountId,
      isCurrentSession: isCurrentSession,
    );

http.Response _jsonResponse(Map<String, dynamic> body, {int statusCode = 200}) {
  return http.Response.bytes(
    utf8.encode(jsonEncode(body)),
    statusCode,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}

Map<String, dynamic> _config({required int version}) {
  return {
    'schema_version': '1.0.0',
    'version': version,
    'updated_at': '2026-07-10T00:00:00Z',
    'units': {'weight': 'g', 'length': 'cm', 'currency': 'CNY'},
    'types': [
      {'id': 'parrot', 'label': '鹦鹉', 'enabled': true},
    ],
    'breeds': [
      {
        'id': 'budgerigar',
        'type': 'parrot',
        'label': '虎皮鹦鹉',
        'enabled': true,
        'weight_ranges': {
          'adult': {'min': 30, 'max': 40, 'average': 35},
        },
        'monthly_expense': {'min': 50, 'max': 150, 'average': 100},
        'common_events': ['checkup'],
        'colors': ['green'],
      },
    ],
    'colors': [
      {'id': 'green', 'label': '绿色', 'hex': '#69a86f'},
    ],
    'avatar_presets': [
      {
        'id': 'parrot-budgerigar-line',
        'name': '虎皮线稿',
        'asset': '/defaults/bird-avatar-green.svg',
      },
    ],
  };
}

class _FakeClient extends http.BaseClient {
  _FakeClient(this._handler);

  final Future<http.Response> Function(http.Request request) _handler;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final body = await request.finalize().bytesToString();
    final copied = http.Request(request.method, request.url)
      ..headers.addAll(request.headers)
      ..body = body;
    final response = await _handler(copied);
    return http.StreamedResponse(
      Stream.value(response.bodyBytes),
      response.statusCode,
      headers: response.headers,
      reasonPhrase: response.reasonPhrase,
    );
  }
}
