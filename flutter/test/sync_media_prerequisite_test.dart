import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/models/sync_change.dart';
import 'package:haypet_mobile/services/record_creation_sync.dart';
import 'package:haypet_mobile/services/sync_change_store.dart';
import 'package:haypet_mobile/services/sync_engine.dart';
import 'package:haypet_mobile/services/sync_media_references.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _local = 'local-media://test/file.wav';
const _canonical = '/uploads/account/pet/audio.wav';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('selected lesson waits for pet, media preparation and audio ACK',
      () async {
    final store = _PreparingStore();
    final lesson = _lesson();
    final audio = _audio();
    final pet = _change('pet', 'pet', {'name': 'Pet'});
    await store.replaceAll([lesson, audio, pet]);
    final order = <String>[];
    store.prepare = (change) async {
      if (pendingMediaReferences(change).isEmpty) return change;
      expect(
          (await store.listPending()).any((item) => item.entityType == 'pet'),
          isFalse);
      order.add('upload');
      return store.mapAudio(change);
    };
    final api = _api((batch) async {
      expect(batch, hasLength(1));
      order.add(batch.single['entity_type'] as String);
      if (batch.single['entity_type'] == 'photo') {
        expect(batch.single['data']['url'], _canonical);
      }
      return _receipt(batch);
    });
    final summary = await SyncEngine(apiClient: api, store: store)
        .pushPending(localIds: {lesson.localId});
    expect(order, ['pet', 'upload', 'photo', 'event']);
    expect(summary.accepted, 3);
    expect(await store.listPending(), isEmpty);
  });

  test('failed upload defers only its audio and dependent lesson, then retries',
      () async {
    final store = _PreparingStore();
    final audio = _audio();
    final lesson = _lesson();
    final weight =
        _change('weight', 'weight', {'pet_id': 'other', 'weight': 40});
    await store.replaceAll([audio, lesson, weight]);
    var offline = true;
    var uploads = 0;
    store.prepare = (change) async {
      if (pendingMediaReferences(change).isEmpty) return change;
      uploads++;
      if (offline) throw http.ClientException('network unavailable');
      return store.mapAudio(change);
    };
    final batches = <List<Map<String, dynamic>>>[];
    final engine = SyncEngine(
        apiClient: _api((batch) async {
          batches.add(batch);
          return _receipt(batch);
        }),
        store: store);
    final first = await engine.pushPending();
    expect(first.accepted, 1);
    expect(first.rejected, 0);
    expect(first.results.where((item) => item.isDeferred).single.displayStatus,
        '待上传');
    expect(batches.single, [weight.toPushJson()]);
    final remaining = await store.listPending();
    expect(remaining.map((item) => item.entityId), ['audio', 'lesson']);
    expect(remaining.first.retryCount, 1);
    expect(remaining.last.toJson(), lesson.toJson());
    offline = false;
    expect((await engine.pushPending()).accepted, 2);
    expect(uploads, 2);
    expect(await store.listPending(), isEmpty);
  });

  test('lost business response retries committed canonical snapshot, not bytes',
      () async {
    final store = _PreparingStore();
    final audio = _audio();
    await store.enqueue(audio);
    var uploads = 0;
    store.prepare = (change) async {
      if (pendingMediaReferences(change).isEmpty) return change;
      uploads++;
      return store.mapAudio(change);
    };
    final batches = <List<Map<String, dynamic>>>[];
    final engine = SyncEngine(
        apiClient: _api((batch) async {
          batches.add(batch);
          if (batches.length == 1) {
            throw http.ClientException('committed reply lost');
          }
          return _receipt(batch);
        }),
        store: store);
    await expectLater(
        engine.pushPending(), throwsA(isA<http.ClientException>()));
    final pending = (await store.listPending()).single;
    expect(pending.localId, audio.localId);
    expect(pending.updatedAt, audio.updatedAt);
    expect(pending.data!['url'], _canonical);
    expect((await engine.pushPending()).accepted, 1);
    expect(batches.first, batches.last);
    expect(uploads, 1);
  });

  test('superseded upload preparation cannot restore or dispatch stale change',
      () async {
    final store = _PreparingStore();
    final original = _audio();
    final replacement = original.copyWith(
        localId: 'newer', data: {...original.data!, 'name': 'New name'});
    await store.enqueue(original);
    store.prepare = (change) async {
      await store.enqueue(replacement);
      return null;
    };
    final api = _api((_) async => throw StateError('must not dispatch'));
    expect(
        (await SyncEngine(apiClient: api, store: store).pushPending()).accepted,
        0);
    expect((await store.listPending()).single.toJson(), replacement.toJson());
  });

  test('session change during media preparation does not mark another queue',
      () async {
    final store = _PreparingStore();
    final audio = _audio();
    await store.enqueue(audio);
    var current = true;
    store.prepare = (change) async {
      current = false;
      throw http.ClientException('late failure');
    };
    await expectLater(
        SyncEngine(
            apiClient: _api((_) async => throw StateError('must not dispatch')),
            store: store,
            isCurrentSession: () => current).pushPending(),
        throwsStateError);
    expect((await store.listPending()).single.toJson(), audio.toJson());
  });

  for (final source in [
    _local,
    'file:///tmp/private.wav',
    'local://pet/a.wav'
  ]) {
    test('non-native store does not send device reference $source', () async {
      const store = SyncChangeStore();
      await store
          .enqueue(_audio().copyWith(data: {'pet_id': 'pet', 'url': source}));
      final result = await SyncEngine(
              apiClient:
                  _api((_) async => throw StateError('must not dispatch')),
              store: store)
          .pushPending();
      expect(result.results.single.isDeferred, isTrue);
      expect(result.rejected, 0);
      expect((await store.listPending()).single.data!['url'], source);
    });
  }

  test('deferred create is a saved unconfirmed result, not a server rejection',
      () async {
    const store = SyncChangeStore();
    final audio = _audio();
    await store.enqueue(audio);
    final api = _api((_) async => throw StateError('must not dispatch'));
    await expectLater(runRecordCreation(api, store, (push) => push(audio)),
        throwsA(isA<RecordCreationUnconfirmed>()));
    expect((await store.listPending()).single.localId, audio.localId);
  });

  test('pending audio deletion cannot release its lesson event', () async {
    const store = SyncChangeStore();
    final deleted =
        _audio().copyWith(action: 'delete', data: {'pet_id': 'pet'});
    final lesson = _lesson();
    await store.replaceAll([lesson, deleted]);
    final batches = <List<Map<String, dynamic>>>[];
    final result = await SyncEngine(
            apiClient: _api((batch) async {
              batches.add(batch);
              return _receipt(batch);
            }),
            store: store)
        .pushPending();
    expect(result.accepted, 1);
    expect(batches.single, [deleted.toPushJson()]);
    expect((await store.listPending()).single.toJson(), lesson.toJson());
  });

  test('device-like free text is not rewritten or blocked', () async {
    const store = SyncChangeStore();
    final item = _change('event', 'note', {
      'pet_id': 'pet',
      'notes': 'file:///example is a note',
      'description': _local,
      'images': <String>[],
    });
    await store.enqueue(item);
    final result = await SyncEngine(
            apiClient: _api((batch) async {
              expect(batch, [item.toPushJson()]);
              return _receipt(batch);
            }),
            store: store)
        .pushPending();
    expect(result.accepted, 1);
  });
}

PendingSyncChange _change(String type, String id, Map<String, dynamic> data) =>
    PendingSyncChange(
        localId: '$type:$id:1',
        entityType: type,
        entityId: id,
        action: 'create',
        updatedAt: DateTime.utc(2026, 11, 6),
        data: data);

PendingSyncChange _audio() => _change('photo', 'audio', {
      'pet_id': 'pet',
      'url': _local,
      'type': 'audio',
      'name': 'Lesson',
    });

PendingSyncChange _lesson() => _change('event', 'lesson', {
      'pet_id': 'pet',
      'record_type': 'online_lesson',
      'metadata': {'audio_id': 'audio', 'played_seconds': 30},
    });

ApiClient _api(
    Future<http.Response> Function(List<Map<String, dynamic>>) send) {
  final client = MockClient((request) => send(
      (jsonDecode(request.body)['changes'] as List)
          .cast<Map<String, dynamic>>()));
  addTearDown(client.close);
  return ApiClient(
      baseUrl: 'http://media.test/api/v1',
      httpClient: client,
      tokenProvider: () async => 'test-token');
}

http.Response _receipt(List<Map<String, dynamic>> batch) => http.Response(
    jsonEncode({
      'results': [
        for (final item in batch)
          {
            'entity_type': item['entity_type'],
            'entity_id': item['entity_id'],
            'status': 'accepted',
          }
      ]
    }),
    200);

class _PreparingStore extends SyncChangeStore {
  Future<PendingSyncChange?> Function(PendingSyncChange)? prepare;

  @override
  Future<PendingSyncChange?> prepareForPush(
          PendingSyncChange change, ApiClient client,
          {bool Function()? isCurrentSession}) async =>
      prepare == null ? change : await prepare!(change);

  Future<PendingSyncChange> mapAudio(PendingSyncChange change) async {
    final mapped = change.copyWith(data: {...change.data!, 'url': _canonical});
    await enqueue(mapped);
    return mapped;
  }
}
