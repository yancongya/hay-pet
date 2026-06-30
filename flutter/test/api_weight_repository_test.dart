import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/models/weight_record.dart';
import 'package:haypet_mobile/repositories/api_weight_repository.dart';
import 'package:http/http.dart' as http;

void main() {
  test('ApiWeightRepository lists weights from nested pet endpoint', () async {
    final client = _FakeClient((request) async {
      expect(request.method, 'GET');
      expect(request.url.path, '/api/v1/pets/pet-1/weights');
      expect(request.headers['Authorization'], 'Bearer token');
      return http.Response(
        jsonEncode([
          {
            'id': 'weight-1',
            'pet_id': 'pet-1',
            'weight': 42,
            'unit': 'g',
            'date': '2026-06-29',
            'notes': 'Morning',
            'images': [],
            'created_at': '2026-06-29T10:00:00',
          },
        ]),
        200,
      );
    });
    final repository = ApiWeightRepository(
      ApiClient(
        baseUrl: 'http://test.local/api/v1',
        httpClient: client,
        tokenProvider: () async => 'token',
      ),
    );

    final records = await repository.listWeights('pet-1');

    expect(records, hasLength(1));
    expect(records.single.weight, 42);
    expect(records.single.updatedAt, records.single.createdAt);
  });

  test('ApiWeightRepository creates and updates weights with backend paths', () async {
    final methods = <String>[];
    final client = _FakeClient((request) async {
      methods.add('${request.method} ${request.url.path}');
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      expect(body['weight'], 43.5);
      expect(body['unit'], 'g');
      return http.Response(
        jsonEncode({
          'id': 'weight-1',
          'pet_id': 'pet-1',
          'weight': body['weight'],
          'unit': body['unit'],
          'date': body['date'],
          'notes': body['notes'],
          'images': body['images'],
          'created_at': '2026-06-29T10:00:00',
        }),
        200,
      );
    });
    final repository = ApiWeightRepository(
      ApiClient(
        baseUrl: 'http://test.local/api/v1',
        httpClient: client,
        tokenProvider: () async => null,
      ),
    );
    const draft = WeightDraft(weight: 43.5, unit: 'g', date: '2026-06-29');

    await repository.createWeight('pet-1', draft);
    await repository.updateWeight('pet-1', 'weight-1', draft);

    expect(methods, [
      'POST /api/v1/pets/pet-1/weights',
      'PUT /api/v1/pets/pet-1/weights/weight-1',
    ]);
  });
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
