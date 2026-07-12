import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/repositories/api_pet_config_repository.dart';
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
    );

    final config = await repository.loadConfig();

    expect(capturedRequest?.method, 'GET');
    expect(capturedRequest?.url.path, '/api/v1/pet-config/effective');
    expect(capturedRequest?.headers['Authorization'], 'Bearer real-token');
    expect(config.version, 7);
    expect(config.typeById('parrot')?.label, '鹦鹉');
    expect(config.breedById('budgerigar')?.adultWeightRange?.average, 35);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('pet_config.cache.v1'), isNotNull);
  });

  test('uses cached config without real token', () async {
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

    expect(config.version, 3);
    expect(called, isFalse);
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
}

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
