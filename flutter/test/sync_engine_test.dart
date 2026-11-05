import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/sync_change.dart';
import 'package:haypet_mobile/models/photo.dart';
import 'package:haypet_mobile/repositories/api_photo_repository.dart';
import 'package:haypet_mobile/repositories/drift_event_repository.dart';
import 'package:haypet_mobile/repositories/drift_photo_repository.dart';
import 'package:haypet_mobile/repositories/drift_weight_repository.dart';
import 'package:haypet_mobile/repositories/syncing_photo_repository.dart';
import 'package:haypet_mobile/services/drift_sync_change_store.dart';
import 'package:haypet_mobile/services/sync_change_builder.dart';
import 'package:haypet_mobile/services/sync_change_store.dart';
import 'package:haypet_mobile/services/sync_engine.dart';
import 'package:haypet_mobile/services/account_settings_store.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/sync_pull_applier.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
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
    expect(summary.results, hasLength(2));
    expect(summary.results.last.entityType, 'event');
    expect(summary.results.last.status, 'rejected');
    expect(summary.results.last.reason, 'older_than_existing');
    expect(pending, hasLength(1));
    expect(pending.single.entityId, 'rejected');
    expect(pending.single.retryCount, 1);
    expect(pending.single.lastError, 'older_than_existing');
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

  test('SyncPullApplier applies pulled photo changes into local cache',
      () async {
    final database = AppDatabase.memory();
    addTearDown(database.close);
    final applier = SyncPullApplier(database: database);

    final summary = await applier.applyChanges([
      {
        'entity_type': 'photo',
        'entity_id': 'photo-remote',
        'action': 'update',
        'data': {
          'id': 'photo-remote',
          'pet_id': 'pet-1',
          'name': '远端照片',
          'url': 'https://example.com/photo.jpg',
          'type': 'image',
          'source': 'manual',
          'tags': ['体重记录'],
          'is_favorite': true,
          'created_at': '2026-07-07T09:00:00Z',
        },
      },
    ]);

    final cached =
        await DriftPhotoRepository(database).getPhoto('pet-1', 'photo-remote');
    expect(summary.applied, 1);
    expect(summary.skipped, 0);
    expect(cached?.name, '远端照片');
    expect(cached?.isFavorite, isTrue);
    expect(cached?.tags, contains('体重记录'));
  });

  test('SyncingPhotoRepository caches remote photos into local store',
      () async {
    final database = AppDatabase.memory();
    addTearDown(database.close);
    final local = DriftPhotoRepository(database);
    final remotePhoto = PetPhoto(
      id: 'remote-photo-1',
      petId: 'pet-1',
      name: '远端视频',
      url: 'https://example.com/video.mp4',
      type: 'video',
      source: 'record',
      recordType: 'event',
      tags: const ['事件记录'],
      createdAt: DateTime.utc(2026, 7, 7, 9),
    );
    var requests = 0;
    final client = MockClient((request) async {
      requests++;
      expect(request.method, 'GET');
      expect(request.url.path, '/api/v1/pets/pet-1/photos');
      expect(request.headers['Authorization'], 'Bearer token');
      return http.Response(
        jsonEncode([
          photoSyncChange(photo: remotePhoto, action: 'update').data,
        ]),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
    addTearDown(client.close);
    final store = DriftSyncChangeStore(
      database,
      scope: AccountStorageScope.account(
        backendUrl: 'http://test.local/api/v1',
        userId: 'photo-user',
      ),
    );
    final repository = SyncingPhotoRepository(
      local: local,
      database: database,
      changeStore: store,
      remote: ApiPhotoRepository(ApiClient(
        baseUrl: 'http://test.local/api/v1',
        httpClient: client,
        tokenProvider: () async => 'token',
      )),
      hasRemoteSession: () async => true,
    );

    final listed = await repository.listPhotos('pet-1');
    final cached = await local.getPhoto('pet-1', 'remote-photo-1');

    expect(listed.single.id, 'remote-photo-1');
    expect(cached?.type, 'video');
    expect(cached?.source, 'record');
    expect(cached?.tags, contains('事件记录'));
    expect(requests, 1);
    expect(await store.listPending(), isEmpty);
  });

  test('SyncPullApplier applies settings snapshot only to the account document',
      () async {
    final database = AppDatabase.memory();
    addTearDown(database.close);
    final scope = AccountStorageScope.account(
        backendUrl: 'https://test.local/api/v1', userId: 'settings-user');
    final settingsStore = AccountSettingsStore(scope);
    final applier = SyncPullApplier(
      database: database,
      settingsStore: settingsStore,
      changeStore: SyncChangeStore.scoped(scope),
    );

    final summary = await applier.applyChanges([
      {
        'entity_type': 'settings',
        'entity_id': 'appearance',
        'action': 'update',
        'change_id': 1,
        'updated_at': '2026-11-05T00:00:00Z',
        'data': {
          'settings': {
            'theme': 'dark',
            'showSystemLogs': false,
            'media.maxVideoSize': 80,
          },
        },
      },
    ]);

    final prefs = await SharedPreferences.getInstance();
    expect(summary.applied, 1);
    expect(summary.skipped, 0);
    final settings = await settingsStore.read();
    expect(settings['theme'], 'dark');
    expect(settings['show_system_logs'], isFalse);
    expect(settings['media']['max_video_size'], 80);
    expect(prefs.getString('theme'), isNull);
    expect(prefs.getBool('showSystemLogs'), isNull);
    expect(prefs.getInt('media.maxVideoSize'), isNull);
  });

  test('SyncPullApplier applies system audit events as event records',
      () async {
    final database = AppDatabase.memory();
    addTearDown(database.close);
    final applier = SyncPullApplier(database: database);

    final summary = await applier.applyChanges([
      {
        'entity_type': 'event',
        'entity_id': 'audit-1',
        'action': 'update',
        'data': {
          'id': 'audit-1',
          'pet_id': 'pet-1',
          'record_type': 'settings_change',
          'description': '设置更新',
          'date': '2026-07-07',
          'notes': '系统日志',
          'images': [],
          'event_category': 'system',
          'created_at': '2026-07-07T09:00:00Z',
          'updated_at': '2026-07-07T09:00:00Z',
        },
      },
    ]);

    final cached =
        await DriftEventRepository(database).getEvent('pet-1', 'audit-1');
    expect(summary.applied, 1);
    expect(summary.skipped, 0);
    expect(cached?.isSystem, isTrue);
    expect(cached?.recordType, 'settings_change');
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
