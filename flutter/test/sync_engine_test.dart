import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/sync_change.dart';
import 'package:haypet_mobile/repositories/drift_weight_repository.dart';
import 'package:haypet_mobile/services/sync_change_store.dart';
import 'package:haypet_mobile/services/sync_engine.dart';
import 'package:haypet_mobile/services/sync_pull_applier.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('SyncChangeStore persists pending changes', () async {
    const store = SyncChangeStore();
    await store.enqueue(
      PendingSyncChange(
        localId: 'weight:weight-1:update:1',
        entityType: 'weight',
        entityId: 'weight-1',
        action: 'update',
        data: const {'weight': 43.5},
        updatedAt: DateTime.utc(2026, 7, 7, 9),
      ),
    );

    final pending = await store.listPending();

    expect(pending, hasLength(1));
    expect(pending.single.entityType, 'weight');
    expect(pending.single.data?['weight'], 43.5);
    expect(await store.countPending(), 1);
  });

  test('SyncEngine pushes queue and keeps rejected changes', () async {
    const store = SyncChangeStore();
    await store.replaceAll([
      PendingSyncChange(
        localId: 'weight:accepted:update:1',
        entityType: 'weight',
        entityId: 'accepted',
        action: 'update',
        data: const {'weight': 43.5},
        updatedAt: DateTime.utc(2026, 7, 7, 9),
      ),
      PendingSyncChange(
        localId: 'event:rejected:update:1',
        entityType: 'event',
        entityId: 'rejected',
        action: 'update',
        data: const {'description': 'old'},
        updatedAt: DateTime.utc(2026, 7, 7, 9),
      ),
    ]);
    final client = _FakeClient((request) async {
      expect(request.method, 'POST');
      expect(request.url.path, '/api/v1/sync/push');
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      expect(body['changes'], hasLength(2));
      return http.Response(
        jsonEncode({
          'results': [
            {
              'entity_type': 'weight',
              'entity_id': 'accepted',
              'status': 'accepted',
            },
            {
              'entity_type': 'event',
              'entity_id': 'rejected',
              'status': 'rejected',
              'reason': 'older_than_existing',
            },
          ],
        }),
        200,
      );
    });

    final summary = await SyncEngine(
      apiClient: ApiClient(
        baseUrl: 'http://test.local/api/v1',
        httpClient: client,
        tokenProvider: () async => 'token',
      ),
      store: store,
    ).pushPending();

    final pending = await store.listPending();
    expect(summary.accepted, 1);
    expect(summary.rejected, 1);
    expect(summary.skipped, 0);
    expect(pending, hasLength(1));
    expect(pending.single.entityId, 'rejected');
    expect(pending.single.retryCount, 1);
  });

  test('SyncPullApplier applies pulled weight changes into local cache',
      () async {
    final database = AppDatabase.memory();
    addTearDown(database.close);
    final applier = SyncPullApplier(database: database);

    final summary = await applier.applyChanges([
      {
        'entity_type': 'weight',
        'entity_id': 'weight-remote',
        'action': 'update',
        'data': {
          'id': 'weight-remote',
          'pet_id': 'pet-1',
          'weight': 44.0,
          'unit': 'g',
          'date': '2026-07-07',
          'notes': 'remote',
          'images': [],
          'created_at': '2026-07-07T09:00:00Z',
          'updated_at': '2026-07-07T09:00:00Z',
        },
      },
    ]);

    final cached = await DriftWeightRepository(database)
        .getWeight('pet-1', 'weight-remote');
    expect(summary.applied, 1);
    expect(summary.skipped, 0);
    expect(cached?.weight, 44.0);
    expect(cached?.notes, 'remote');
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
