import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/services/pet_deletion_evidence.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('PetDeletionEvidence', () {
    final expected = DateTime.utc(2026, 11, 5, 8, 0, 0, 123, 456);
    for (final stamp in [
      '2026-11-05T08:00:00.123456',
      '2026-11-05T08:00:00.123456Z',
      '2026-11-05T16:00:00.123456+08:00',
      '2026-11-05T03:00:00.123456-05:00',
      '2026-11-05 08:00:00.123456',
    ]) {
      test('round-trips UTC microseconds from $stamp', () {
        final evidence = PetDeletionEvidence.fromJson(
          _envelope('pet-a', updatedAt: stamp),
        );
        expect(evidence.petId, 'pet-a');
        expect(evidence.changeId, 7);
        expect(evidence.updatedAt, expected);
        expect(evidence.updatedAt.isUtc, isTrue);
        final persisted = evidence.toJson();
        expect(persisted,
            _envelope('pet-a', updatedAt: expected.toIso8601String()));
        final restored = PetDeletionEvidence.fromJson(
          jsonDecode(jsonEncode(persisted)) as Map<String, dynamic>,
        );
        expect(restored.toJson(), persisted);
      });
    }

    test('accepts second precision and valid leap days', () {
      final evidence = PetDeletionEvidence.fromJson(
        _envelope('pet-a', updatedAt: '2024-02-29T23:59:59Z'),
      );
      expect(evidence.updatedAt, DateTime.utc(2024, 2, 29, 23, 59, 59));
    });

    test('constructor normalizes local DateTime for durable round trips', () {
      final local = expected.toLocal();
      final evidence = PetDeletionEvidence(
        petId: 'pet-a',
        changeId: 7,
        updatedAt: local,
      );
      expect(evidence.updatedAt, expected);
      expect(evidence.updatedAt.isUtc, isTrue);
      expect(PetDeletionEvidence.fromJson(evidence.toJson()).toJson(),
          evidence.toJson());
      final json = evidence.toJson()..['entity_id'] = 'changed';
      expect(json['entity_id'], 'changed');
      expect(evidence.petId, 'pet-a');
    });

    for (final id in _invalidIds) {
      test('constructor rejects invalid ID ${jsonEncode(id)}', () {
        expect(
          () => PetDeletionEvidence(
            petId: id,
            changeId: 1,
            updatedAt: expected,
          ),
          throwsArgumentError,
        );
      });
    }
    for (final changeId in [0, -1]) {
      test('constructor rejects change ID $changeId', () {
        expect(
          () => PetDeletionEvidence(
            petId: 'pet-a',
            changeId: changeId,
            updatedAt: expected,
          ),
          throwsArgumentError,
        );
      });
    }
    for (final year in [0, 10000]) {
      test('constructor rejects unsupported API year $year', () {
        expect(
          () => PetDeletionEvidence(
            petId: 'pet-a',
            changeId: 1,
            updatedAt: DateTime.utc(year),
          ),
          throwsArgumentError,
        );
      });
    }
    for (final entry in _malformedEnvelopes().entries) {
      test('rejects ${entry.key}', () {
        expect(() => PetDeletionEvidence.fromJson(entry.value),
            throwsFormatException);
      });
    }
  });

  group('PetDeletionEvidenceApi', () {
    test('empty input performs no HTTP or token lookup', () async {
      var tokenReads = 0;
      final harness = _Harness(tokenProvider: () async {
        tokenReads++;
        return 'account-a';
      });
      expect(await harness.api.lookup(const []), isEmpty);
      expect(harness.requests, isEmpty);
      expect(tokenReads, 0);
    });

    for (final size in [100, 101, 201]) {
      test('$size unique IDs are first-order deduplicated and batched',
          () async {
        final ids = _ids(size);
        final harness = _Harness(onRequest: (request) async {
          final batch = request.url.queryParametersAll['pet_id']!;
          return _response({
            'deletions': batch.reversed.map((id) => _envelope(id)).toList(),
          });
        });
        final result = await harness.api.lookup([
          ids.first,
          ids.first,
          ...ids,
          ...ids.reversed,
        ]);
        expect(result.map((item) => item.petId), ids);
        expect(
          harness.requests
              .map((r) => r.url.queryParametersAll['pet_id']!.length),
          switch (size) {
            100 => [100],
            101 => [100, 1],
            _ => [100, 100, 1],
          },
        );
        expect(
          harness.requests.expand((r) => r.url.queryParametersAll['pet_id']!),
          ids,
        );
        for (final request in harness.requests) {
          expect(request.method, 'GET');
          expect(request.url.origin, 'https://account-a.example');
          expect(request.url.path, '/api/v1/sync/pet-deletions');
          expect(request.url.queryParametersAll.keys, ['pet_id']);
          expect(request.headers['Authorization'], 'Bearer account-a');
          expect(request.body, isEmpty);
        }
        expect(() => result.clear(), throwsUnsupportedError);
      });
    }

    test('encodes reserved characters, whitespace and Unicode IDs exactly',
        () async {
      final ids = [
        'p',
        List.filled(200, 'x').join(),
        'pet&pet_id=foreign?cursor=99#fragment',
        'pet/+%25=:;',
        'internal space',
        '\u5ba0\u7269/\u{1f43e}',
        List.filled(200, '\u{1f43e}').join(),
      ];
      final harness = _Harness();
      final result = await harness.api.lookup(ids);
      final request = harness.requests.single;
      expect(request.url.queryParametersAll, {'pet_id': ids});
      expect(request.url.fragment, isEmpty);
      expect(request.url.path, '/api/v1/sync/pet-deletions');
      expect(result.map((item) => item.petId), ids);
    });

    for (final id in _invalidIds) {
      test('invalid ID ${jsonEncode(id)} rejects before any HTTP', () async {
        var tokenReads = 0;
        final harness = _Harness(tokenProvider: () async {
          tokenReads++;
          return 'account-a';
        });
        await expectLater(
            harness.api.lookup([..._ids(201), id]), throwsArgumentError);
        expect(harness.requests, isEmpty);
        expect(tokenReads, 0);
      });
    }

    test('omitted IDs produce no synthesized evidence', () async {
      final harness = _Harness(
          onRequest: (_) async => _response({
                'deletions': [_envelope('pet-c'), _envelope('pet-a')],
              }));
      final result = await harness.api.lookup(['pet-a', 'pet-b', 'pet-c']);
      expect(result.map((item) => item.petId), ['pet-a', 'pet-c']);
    });

    test('valid empty lists remain empty across batches', () async {
      final harness = _Harness(
        onRequest: (_) async => _response({'deletions': []}),
      );
      expect(await harness.api.lookup(_ids(201)), isEmpty);
      expect(harness.requests, hasLength(3));
    });

    for (final status in [401, 404, 500, 502, 503, 599]) {
      test('HTTP $status is not an empty proof list', () async {
        final harness = _Harness(
          onRequest: (_) async => _response({'deletions': []}, status: status),
        );
        await expectLater(
            harness.api.lookup(['pet-a']), _throwsApiStatus(status));
        expect(harness.requests, hasLength(1));
      });
    }

    for (final root in <Object?>[
      null,
      [],
      'deletions',
      1,
      false,
      {},
      {'deletions': null},
      {'deletions': {}},
      {'deletions': '[]'},
      {'deletions': true},
    ]) {
      test('rejects malformed root ${jsonEncode(root)}', () async {
        final harness = _Harness(onRequest: (_) async => _response(root));
        await expectLater(harness.api.lookup(['pet-a']), throwsFormatException);
      });
    }
    for (final body in ['', '{', '<html>unavailable</html>']) {
      test('rejects invalid JSON body ${jsonEncode(body)}', () async {
        final harness = _Harness(
          onRequest: (_) async => http.Response(body, 200),
        );
        await expectLater(harness.api.lookup(['pet-a']), throwsFormatException);
      });
    }
    for (final raw in <Object?>[null, [], 'pet-a', 1, true]) {
      test('rejects non-object deletion ${jsonEncode(raw)}', () async {
        final harness = _Harness(
            onRequest: (_) async => _response({
                  'deletions': [_envelope('pet-a'), raw],
                }));
        await expectLater(harness.api.lookup(['pet-a']), throwsFormatException);
      });
    }
    for (final entry in _malformedEnvelopes().entries) {
      test('lookup rejects ${entry.key}', () async {
        final harness = _Harness(
            onRequest: (_) async => _response({
                  'deletions': [entry.value],
                }));
        await expectLater(harness.api.lookup(['pet-a']), throwsFormatException);
      });
    }

    test('duplicate evidence rejects even with a different change ID',
        () async {
      final harness = _Harness(
          onRequest: (_) async => _response({
                'deletions': [
                  _envelope('pet-a'),
                  {..._envelope('pet-a'), 'change_id': 8},
                ],
              }));
      await expectLater(
          harness.api.lookup(['pet-a', 'pet-a']), throwsFormatException);
    });

    test('foreign evidence rejects the whole result', () async {
      final harness = _Harness(
          onRequest: (_) async => _response({
                'deletions': [_envelope('pet-a'), _envelope('foreign')],
              }));
      await expectLater(harness.api.lookup(['pet-a']), throwsFormatException);
    });

    test('a globally requested ID cannot appear in an earlier batch', () async {
      final harness = _Harness(
          onRequest: (_) async => _response({
                'deletions': [_envelope('pet-100')],
              }));
      await expectLater(harness.api.lookup(_ids(201)), throwsFormatException);
      expect(harness.requests, hasLength(1));
    });

    for (final failure in [
      'http',
      'transport',
      'malformed',
      'foreign',
      'replay',
    ]) {
      test('second-batch $failure discards all prior results and stops',
          () async {
        var calls = 0;
        final transportError = http.ClientException('connection lost');
        final harness = _Harness(onRequest: (request) async {
          calls++;
          if (calls == 1) return _requestedEvidence(request);
          switch (failure) {
            case 'http':
              return _response({'deletions': []}, status: 503);
            case 'transport':
              throw transportError;
            case 'malformed':
              return _response({'deletions': null});
            case 'foreign':
              return _response({
                'deletions': [_envelope('foreign')],
              });
            default:
              return _response({
                'deletions': [_envelope('pet-0')],
              });
          }
        });
        final matcher = failure == 'http'
            ? _throwsApiStatus(503)
            : failure == 'transport'
                ? throwsA(same(transportError))
                : throwsFormatException;
        await expectLater(harness.api.lookup(_ids(201)), matcher);
        expect(harness.requests, hasLength(2));
      });
    }

    test('a failed lookup leaves no results cached for another lookup',
        () async {
      var calls = 0;
      final harness = _Harness(onRequest: (request) async {
        calls++;
        if (calls == 1) return _requestedEvidence(request);
        if (calls == 2) return _response({}, status: 503);
        return _response({'deletions': []});
      });
      await expectLater(harness.api.lookup(_ids(101)), _throwsApiStatus(503));
      expect(await harness.api.lookup(['pet-0']), isEmpty);
      expect(harness.requests, hasLength(3));
    });

    for (final ids in [
      <String>[],
      ['pet-a']
    ]) {
      test('stale session rejects ${ids.length} IDs before HTTP', () async {
        var tokenReads = 0;
        final harness = _Harness(
          isCurrentSession: () => false,
          tokenProvider: () async {
            tokenReads++;
            return 'account-a';
          },
        );
        await expectLater(harness.api.lookup(ids), throwsStateError);
        expect(harness.requests, isEmpty);
        expect(tokenReads, 0);
      });
    }

    for (final outcome in [
      'success',
      'empty',
      'malformed',
      '401',
      '404',
      '503',
      'transport',
    ]) {
      test('session change during HTTP rejects late $outcome', () async {
        var active = true;
        final started = Completer<void>();
        final response = Completer<http.Response>();
        final harness = _Harness(
          isCurrentSession: () => active,
          onRequest: (_) {
            started.complete();
            return response.future;
          },
        );
        final pending = harness.api.lookup(_ids(201));
        final rejected = expectLater(pending, throwsStateError);
        await started.future;
        active = false;
        if (outcome == 'transport') {
          response.completeError(http.ClientException('late failure'));
        } else if (outcome == 'malformed') {
          response.complete(http.Response('{', 200));
        } else {
          response.complete(_response({
            'deletions': outcome == 'success' ? [_envelope('pet-0')] : [],
          }, status: int.tryParse(outcome) ?? 200));
        }
        await rejected;
        expect(harness.requests, hasLength(1));
      });
    }

    test('session change in a later batch discards successful earlier batches',
        () async {
      var active = true;
      var calls = 0;
      final harness = _Harness(
        isCurrentSession: () => active,
        onRequest: (request) async {
          calls++;
          if (calls == 2) active = false;
          return _requestedEvidence(request);
        },
      );
      await expectLater(harness.api.lookup(_ids(201)), throwsStateError);
      expect(harness.requests, hasLength(2));
    });

    test('rechecks the session before dispatching the next batch', () async {
      var receivedFirst = false;
      var subsequentChecks = 0;
      final harness = _Harness(
        isCurrentSession: () {
          if (!receivedFirst) return true;
          subsequentChecks++;
          return subsequentChecks == 1;
        },
        onRequest: (request) async {
          receivedFirst = true;
          return _requestedEvidence(request);
        },
      );
      await expectLater(harness.api.lookup(_ids(201)), throwsStateError);
      expect(harness.requests, hasLength(1));
      expect(subsequentChecks, 2);
    });

    test('rechecks the session after materializing the input', () async {
      var active = true;
      Iterable<String> ids() sync* {
        yield 'pet-a';
        active = false;
      }

      final harness = _Harness(isCurrentSession: () => active);
      await expectLater(harness.api.lookup(ids()), throwsStateError);
      expect(harness.requests, isEmpty);
    });

    test('token wait never switches to a replacement account', () async {
      var active = true;
      var currentToken = 'account-a';
      final capturedToken = currentToken;
      final tokenStarted = Completer<void>();
      final releaseToken = Completer<void>();
      final harness = _Harness(
        isCurrentSession: () => active,
        tokenProvider: () async {
          tokenStarted.complete();
          await releaseToken.future;
          return capturedToken;
        },
      );
      final pending = harness.api.lookup(['pet-a']);
      final rejected = expectLater(pending, throwsStateError);
      await tokenStarted.future;
      currentToken = 'account-b';
      active = false;
      releaseToken.complete();
      await rejected;
      expect(currentToken, 'account-b');
      expect(
          harness.requests.single.headers['Authorization'], 'Bearer account-a');
    });
  });
}

Map<String, dynamic> _envelope(
  String id, {
  String updatedAt = '2026-11-05T08:00:00.123456Z',
}) =>
    {
      'entity_type': 'pet',
      'entity_id': id,
      'action': 'delete',
      'data': null,
      'change_id': 7,
      'updated_at': updatedAt,
    };

final _invalidIds = [
  '',
  ' ',
  '\t',
  '\n',
  ' leading',
  'trailing ',
  '\tleading',
  'trailing\n',
  '\u00a0',
  '\u00a0pet',
  'pet\u00a0',
  List.filled(201, 'x').join(),
  List.filled(201, '\u{1f43e}').join(),
];

Map<String, Map<String, dynamic>> _malformedEnvelopes() {
  final result = <String, Map<String, dynamic>>{};
  for (final key in _envelope('pet-a').keys) {
    result['missing $key'] = _envelope('pet-a')..remove(key);
  }
  final badFields = <String, List<Object?>>{
    'entity_type': [null, 'photo', 'Pet', '', 1],
    'entity_id': [null, 1, ..._invalidIds],
    'action': [null, 'create', 'update', 'Delete', '', 1],
    'data': [{}, [], '', false, 0],
    'change_id': [null, 0, -1, 1.5, 1.0, '7', true],
    'updated_at': [
      null,
      1,
      true,
      '',
      'not-a-date',
      '2026-11-05',
      ' 2026-11-05T08:00:00Z',
      '2026-11-05T08:00:00Z\n',
      '2026-00-05T08:00:00Z',
      '2026-13-05T08:00:00Z',
      '2026-11-00T08:00:00Z',
      '2026-11-31T08:00:00Z',
      '2026-02-29T08:00:00Z',
      '2026-02-30T08:00:00Z',
      '2026-11-05T24:00:00Z',
      '2026-11-05T08:60:00Z',
      '2026-11-05T08:00:60Z',
      '2026-11-05T08:00:00+24:00',
      '2026-11-05T08:00:00-08:60',
      '2026-11-05T08:00:00.1234567Z',
      '0000-11-05T08:00:00Z',
      '0001-01-01T00:00:00+01:00',
      '9999-12-31T23:59:59-01:00',
    ],
  };
  for (final entry in badFields.entries) {
    for (final value in entry.value) {
      result['invalid ${entry.key} ${jsonEncode(value)}'] = {
        ..._envelope('pet-a'),
        entry.key: value,
      };
    }
  }
  return result;
}

List<String> _ids(int count) => List.generate(count, (index) => 'pet-$index');

http.Response _response(Object? body, {int status = 200}) => http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

http.Response _requestedEvidence(http.Request request) => _response({
      'deletions': request.url.queryParametersAll['pet_id']!
          .map((id) => _envelope(id))
          .toList(),
    });

Matcher _throwsApiStatus(int status) => throwsA(
      isA<ApiException>()
          .having((error) => error.statusCode, 'statusCode', status),
    );

class _Harness {
  _Harness({
    Future<http.Response> Function(http.Request)? onRequest,
    Future<String?> Function()? tokenProvider,
    bool Function()? isCurrentSession,
  }) {
    final transport = MockClient((request) async {
      requests.add(request);
      if (onRequest != null) return onRequest(request);
      return _requestedEvidence(request);
    });
    addTearDown(transport.close);
    api = PetDeletionEvidenceApi(
      apiClient: ApiClient(
        baseUrl: 'https://account-a.example/api/v1',
        httpClient: transport,
        tokenProvider: tokenProvider ?? () async => 'account-a',
      ),
      isCurrentSession: isCurrentSession ?? () => true,
    );
  }

  final requests = <http.Request>[];
  late final PetDeletionEvidenceApi api;
}
