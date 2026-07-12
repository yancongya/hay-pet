import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/sync_change.dart';
import 'package:haypet_mobile/repositories/drift_event_repository.dart';
import 'package:haypet_mobile/services/sync_change_store.dart';
import 'package:haypet_mobile/services/sync_engine.dart';
import 'package:haypet_mobile/services/sync_pull_applier.dart';
import 'package:haypet_mobile/services/sync_realtime_service.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('offline pending queue survives service restart', () async {
    const firstStore = SyncChangeStore();
    await firstStore.enqueue(_pending('offline'));

    const restartedStore = SyncChangeStore();
    final restored = await restartedStore.listPending();

    expect(restored, hasLength(1));
    expect(restored.single.entityId, 'offline');
    expect(restored.single.data?['description'], 'offline edit');
  });

  test('reconnect burst is debounced into one pull', () async {
    var pulls = 0;
    final service = SyncRealtimeService(onRemoteChange: () async => pulls++);
    addTearDown(service.dispose);
    service.configureForTest(deviceId: 'device-a');

    for (var i = 0; i < 3; i++) {
      service.handleTestMessage(jsonEncode({
        'type': 'sync_change',
        'device_id': 'device-b',
        'entity_type': 'event',
        'entity_id': 'event-$i',
        'action': 'update',
      }));
    }
    await Future<void>.delayed(const Duration(milliseconds: 1100));

    expect(pulls, 1);
  });

  test('accepted and skipped leave queue while rejected remains', () async {
    const store = SyncChangeStore();
    await store.replaceAll([
      _pending('accepted'),
      _pending('skipped'),
      _pending('rejected'),
    ]);
    final engine = SyncEngine(
      apiClient: ApiClient(
        baseUrl: 'http://test.local/api/v1',
        tokenProvider: () async => 'token',
        httpClient: _FakeClient((_) async => http.Response(
            jsonEncode({
              'results': [
                _result('accepted', 'accepted'),
                _result('skipped', 'skipped', reason: 'idempotent'),
                _result('rejected', 'rejected', reason: 'older_than_existing'),
              ],
            }),
            200)),
      ),
      store: store,
    );

    final summary = await engine.pushPending();
    final remaining = await store.listPending();

    expect((summary.accepted, summary.skipped, summary.rejected), (1, 1, 1));
    expect(remaining.map((change) => change.entityId), ['rejected']);
    expect(remaining.single.retryCount, 1);
    expect(remaining.single.lastError, 'older_than_existing');
  });

  test('duplicate tombstone apply stays deleted without resurrection',
      () async {
    final database = AppDatabase.memory();
    addTearDown(database.close);
    final repository = DriftEventRepository(database);
    final applier = SyncPullApplier(database: database);
    final tombstone = {
      'entity_type': 'event',
      'entity_id': 'deleted-event',
      'action': 'delete',
      'data': null,
    };

    final first = await applier.applyChanges([tombstone]);
    final duplicate = await applier.applyChanges([tombstone]);

    expect(first.applied, 1);
    expect(duplicate.applied, 1);
    expect(await repository.getEvent('pet-1', 'deleted-event'), isNull);
  });
}

PendingSyncChange _pending(String id) => PendingSyncChange(
      localId: 'event:$id:update:1',
      entityType: 'event',
      entityId: id,
      action: 'update',
      data: {'description': '$id edit'},
      deviceId: 'device-a',
      updatedAt: DateTime.utc(2026, 7, 13, 8),
    );

Map<String, dynamic> _result(String id, String status, {String? reason}) => {
      'entity_type': 'event',
      'entity_id': id,
      'status': status,
      if (reason != null) 'reason': reason,
    };

class _FakeClient extends http.BaseClient {
  _FakeClient(this.handler);

  final Future<http.Response> Function(http.Request request) handler;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final copied = http.Request(request.method, request.url)
      ..headers.addAll(request.headers)
      ..body = await request.finalize().bytesToString();
    final response = await handler(copied);
    return http.StreamedResponse(
      Stream.value(response.bodyBytes),
      response.statusCode,
      headers: response.headers,
    );
  }
}
