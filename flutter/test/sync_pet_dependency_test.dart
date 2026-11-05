import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/sync_change.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/drift_sync_change_store.dart';
import 'package:haypet_mobile/services/record_creation_sync.dart';
import 'package:haypet_mobile/services/sync_change_store.dart';
import 'package:haypet_mobile/services/sync_engine.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final type in ['weight', 'expense', 'event', 'photo']) {
    for (final action in ['update', 'delete']) {
      test('$type $action waits for its coalesced pending pet', () async {
        const store = SyncChangeStore();
        final child = _child(type, action: action);
        final pet = _pet(action: 'update');
        await store.replaceAll([child, pet]);
        final batches = <List<Map<String, dynamic>>>[];
        final result = await _engine(store, (request) async {
          final batch = _batch(request);
          batches.add(batch);
          expect(batch,
              [batches.length == 1 ? pet.toPushJson() : child.toPushJson()]);
          return _receipt(batch);
        }).pushPending(localIds: {child.localId});
        expect((result.accepted, batches.length), (2, 2));
        expect(await store.listPending(), isEmpty);
      });
    }
    for (final parentAction in ['create', 'update']) {
      for (final selected in [false, true]) {
        test('$type waits for $parentAction pet; selected=$selected', () async {
          const store = SyncChangeStore();
          final child = _child(type);
          final pet = _pet(action: parentAction);
          final unrelated = _unrelated();
          await store.replaceAll([child, pet, unrelated]);
          final batches = <List<Map<String, dynamic>>>[];
          final engine = _engine(store, (request) async {
            final batch = _batch(request);
            batches.add(batch);
            if (batches.length == 1) {
              expect(batch, [
                pet.toPushJson(),
                if (!selected) unrelated.toPushJson(),
              ]);
            } else {
              expect(batch, [child.toPushJson()]);
              expect(
                  (await store.listPending())
                      .any((item) => item.entityType == 'pet'),
                  isFalse);
            }
            return _receipt(batch);
          });
          final result = await engine.pushPending(
              localIds: selected ? {child.localId} : null);
          expect(batches, hasLength(2));
          expect(result.accepted, selected ? 2 : 3);
          expect(result.rejected, 0);
          expect((await store.listPending()).map((item) => item.toJson()),
              selected ? [unrelated.toJson()] : isEmpty);
        });
      }
    }

    for (final outcome in ['rejected', 'missing', 'invalid', 'http', 'lost']) {
      test('$type remains untouched when pet receipt is $outcome', () async {
        const store = SyncChangeStore();
        final child = _child(type).copyWith(retryCount: 3, lastError: 'keep');
        final pet = _pet();
        await store.replaceAll([child, pet]);
        var requests = 0;
        final engine = _engine(store, (request) async {
          requests++;
          expect(_batch(request), [pet.toPushJson()]);
          return switch (outcome) {
            'rejected' => _receipt([pet.toPushJson()], status: 'rejected'),
            'missing' => _receipt([]),
            'invalid' => http.Response('{"results":[true]}', 200),
            'http' => http.Response('{"detail":"unavailable"}', 503),
            _ => throw http.ClientException('response lost'),
          };
        });
        if (outcome == 'rejected' || outcome == 'missing') {
          final result = await engine.pushPending(localIds: {child.localId});
          expect(
              result.results.any((item) => item.entityType == type), isFalse);
          expect(result.accepted, 0);
          expect(result.rejected, outcome == 'rejected' ? 1 : 0);
        } else {
          await expectLater(engine.pushPending(localIds: {child.localId}),
              throwsA(isA<Exception>()));
        }
        expect(requests, 1);
        expect((await store.listPending()).first.toJson(), child.toJson());
      });
    }

    for (final selected in [false, true]) {
      test('$type cannot overtake pet deletion; selected=$selected', () async {
        const store = SyncChangeStore();
        final child = _child(type);
        final pet = _pet(action: 'delete');
        await store.replaceAll([child, pet]);
        var requests = 0;
        final engine = _engine(store, (request) async {
          requests++;
          expect(_batch(request), [pet.toPushJson()]);
          return _receipt(_batch(request));
        });
        final result = await engine.pushPending(
            localIds: selected ? {child.localId} : null);
        expect(requests, selected ? 0 : 1);
        expect(result.results.any((item) => item.entityType == type), isFalse);
        expect((await store.listPending()).first.toJson(), child.toJson());
      });
    }
  }

  test('idempotent parent receipt unlocks a queued child', () async {
    const store = SyncChangeStore();
    final child = _child('weight');
    await store.replaceAll([child, _pet()]);
    var requests = 0;
    final result = await _engine(store, (request) async {
      final batch = _batch(request);
      requests++;
      return _receipt(batch,
          status:
              batch.single['entity_type'] == 'pet' ? 'skipped' : 'accepted');
    }).pushPending();
    expect((result.accepted, result.skipped, requests), (1, 1, 2));
    expect(await store.listPending(), isEmpty);
  });

  test('parent rejection does not become a definitive child creation failure',
      () async {
    const store = SyncChangeStore();
    final child = _child('weight');
    final pet = _pet();
    await store.replaceAll([child, pet]);
    final api = _api((request) async {
      expect(_batch(request), [pet.toPushJson()]);
      return _receipt(_batch(request), status: 'rejected');
    });
    await expectLater(runRecordCreation(api, store, (push) => push(child)),
        throwsA(isA<RecordCreationUnconfirmed>()));
    expect((await store.listPending()).first.toJson(), child.toJson());
  });

  for (final modification in ['parent', 'child', 'retry', 'remove']) {
    test('concurrent $modification replacement cannot release stale children',
        () async {
      const store = SyncChangeStore();
      final pet = _pet();
      final child = _child('event');
      await store.replaceAll([child, pet]);
      var requests = 0;
      final engine = _engine(store, (request) async {
        requests++;
        expect(_batch(request), [pet.toPushJson()]);
        if (modification == 'parent') {
          await store.enqueue(_pet(version: 2));
        } else if (modification == 'child') {
          await store.enqueue(_child('event', version: 2));
        } else if (modification == 'retry') {
          await store.reconcilePush(
              submitted: [child],
              retryErrors: {child.localId: 'other attempt'});
        } else {
          await store.replaceAll([pet]);
        }
        return _receipt(_batch(request));
      });
      expect((await engine.pushPending()).accepted, 1);
      expect(requests, 1);
      final pending = await store.listPending();
      if (modification == 'parent') {
        expect(pending.map((row) => row.toJson()),
            [child.toJson(), _pet(version: 2).toJson()]);
      } else if (modification == 'child') {
        expect(pending.single.toJson(), _child('event', version: 2).toJson());
      } else if (modification == 'retry') {
        expect(pending.single.retryCount, 1);
      } else {
        expect(pending, isEmpty);
      }
    });
  }

  test('one rejected pet does not block another confirmed tree', () async {
    const store = SyncChangeStore();
    final a = _child('expense');
    final b = _child('photo', petId: 'pet-b');
    await store.replaceAll([a, _pet(), b, _pet(id: 'pet-b')]);
    final batches = <List<Map<String, dynamic>>>[];
    final result = await _engine(store, (request) async {
      final batch = _batch(request);
      batches.add(batch);
      return http.Response(
          jsonEncode({
            'results': [
              for (final item in batch)
                _result(item,
                    item['entity_id'] == 'pet-a' ? 'rejected' : 'accepted')
            ]
          }),
          200);
    }).pushPending();
    expect(batches, hasLength(2));
    expect(batches.last, [b.toPushJson()]);
    expect((result.accepted, result.rejected), (2, 1));
    expect((await store.listPending()).first.toJson(), a.toJson());
  });

  test('queue removal without a positive parent receipt does not release child',
      () async {
    const store = SyncChangeStore();
    final child = _child('weight');
    await store.replaceAll([child, _pet()]);
    var requests = 0;
    final result = await _engine(store, (request) async {
      requests++;
      expect(_batch(request), [_pet().toPushJson()]);
      await store.replaceAll([child]);
      return _receipt([]);
    }).pushPending();
    expect(requests, 1);
    expect(result.results, isEmpty);
    expect((await store.listPending()).single.toJson(), child.toJson());
  });

  test('second batch failure keeps only unconfirmed children for exact retry',
      () async {
    const store = SyncChangeStore();
    final child = _child('weight');
    await store.replaceAll([child, _pet()]);
    var requests = 0;
    final engine = _engine(store, (request) async {
      requests++;
      if (requests == 2) return http.Response('{"results":[true]}', 200);
      return _receipt(_batch(request));
    });
    await expectLater(engine.pushPending(), throwsFormatException);
    expect((await store.listPending()).single.toJson(), child.toJson());
    expect((await engine.pushPending()).accepted, 1);
    expect(requests, 3);
    expect(await store.listPending(), isEmpty);
  });

  for (final failure in ['storage', 'session']) {
    test('$failure after parent response stops the child batch', () async {
      final store = _BoundaryStore();
      final child = _child('weight');
      final pet = _pet();
      await store.replaceAll([child, pet]);
      var current = true;
      store.afterReconcile = () {
        if (failure == 'storage') throw StateError('injected commit failure');
        current = false;
      };
      var requests = 0;
      final engine = _engine(store, (request) async {
        requests++;
        expect(_batch(request), [pet.toPushJson()]);
        return _receipt(_batch(request));
      }, isCurrentSession: () => current);
      await expectLater(engine.pushPending(), throwsStateError);
      expect(requests, 1);
      expect((await store.listPending()).first.toJson(), child.toJson());
    });
  }

  test('unknown legacy child ownership is not inferred from another pet',
      () async {
    const store = SyncChangeStore();
    final unknown = PendingSyncChange(
        localId: 'legacy',
        entityType: 'photo',
        entityId: 'legacy',
        action: 'delete',
        updatedAt: DateTime.utc(2026, 11, 5));
    await store.replaceAll([unknown, _pet()]);
    final result = await _engine(store, (request) async {
      expect(_batch(request), [unknown.toPushJson()]);
      return _receipt(_batch(request));
    }).pushPending(localIds: {unknown.localId});
    expect(result.accepted, 1);
    expect((await store.listPending()).single.entityType, 'pet');
  });

  test('failed parent ACK transaction retains all children across file reopen',
      () async {
    final directory = await Directory.systemTemp.createTemp('pet-dependency-');
    final scope = AccountStorageScope.account(
        backendUrl: 'http://dependency.test/api/v1', userId: 'account-a');
    var db = AppDatabase.open(directory: directory, scope: scope);
    DriftSyncChangeStore store() => DriftSyncChangeStore(db, scope: scope);
    addTearDown(() async {
      await db.close();
      await directory.delete(recursive: true);
    });
    final children = [
      for (final type in ['weight', 'expense', 'event', 'photo']) _child(type)
    ];
    final pet = _pet();
    await store().replaceAll([...children, pet]);
    await db.customStatement(
        "CREATE TRIGGER fail_ack BEFORE DELETE ON sync_outbox_rows BEGIN SELECT RAISE(ABORT, 'injected parent ACK failure'); END");
    var requests = 0;
    Future<http.Response> send(http.Request request) async {
      requests++;
      final batch = _batch(request);
      if (requests < 3) {
        expect(batch, [pet.toPushJson()]);
      } else {
        expect(batch, children.map((row) => row.toPushJson()).toList());
      }
      return _receipt(batch, status: requests == 2 ? 'skipped' : 'accepted');
    }

    await expectLater(
        _engine(store(), send).pushPending(),
        throwsA(predicate<Object>((error) =>
            error.toString().contains('injected parent ACK failure'))));
    expect(requests, 1);
    await db.close();
    db = AppDatabase.open(directory: directory, scope: scope);
    expect((await store().listPending()).map((row) => row.toJson()),
        [...children, pet].map((row) => row.toJson()));
    await db.customStatement('DROP TRIGGER fail_ack');
    final result = await _engine(store(), send).pushPending();
    expect((result.accepted, result.skipped, requests), (4, 1, 3));
    await db.close();
    db = AppDatabase.open(directory: directory, scope: scope);
    expect(await store().listPending(), isEmpty);
  });

  for (final replacement in ['child', 'parent', 'session']) {
    test('$replacement change during child token lookup cancels stale HTTP',
        () async {
      const store = SyncChangeStore();
      final child = _child('event');
      final parent = _pet();
      await store.replaceAll([child, parent]);
      var current = true;
      var tokenReads = 0;
      var requests = 0;
      final client = MockClient((request) async {
        requests++;
        expect(_batch(request), [parent.toPushJson()]);
        return _receipt(_batch(request));
      });
      addTearDown(client.close);
      final api = ApiClient(
          baseUrl: 'http://dependency.test/api/v1',
          httpClient: client,
          tokenProvider: () async {
            if (++tokenReads == 2) {
              if (replacement == 'child') {
                await store.enqueue(_child('event', version: 2));
              } else if (replacement == 'parent') {
                await store.enqueue(_pet(version: 2));
              } else {
                current = false;
              }
            }
            return 'test-token';
          });
      final push = SyncEngine(
          apiClient: api,
          store: store,
          isCurrentSession: () => current).pushPending();
      if (replacement == 'session') {
        await expectLater(push, throwsStateError);
      } else {
        expect((await push).accepted, 1);
      }
      expect(requests, 1);
      expect(
          (await store.listPending()).first.toJson(),
          (replacement == 'child' ? _child('event', version: 2) : child)
              .toJson());
    });
  }
}

PendingSyncChange _pet(
        {String id = 'pet-a', String action = 'create', int version = 1}) =>
    PendingSyncChange(
        localId: '$id:$version',
        entityType: 'pet',
        entityId: id,
        action: action,
        data: action == 'delete' ? null : {'name': 'Pet-$version'},
        updatedAt: DateTime.utc(2026, 11, 5, 0, 0, version));

PendingSyncChange _child(String type,
        {String petId = 'pet-a', int version = 1, String action = 'create'}) =>
    PendingSyncChange(
        localId: '$type:$petId:$version',
        entityType: type,
        entityId: '$type-$petId',
        action: action,
        data: {'pet_id': petId, 'notes': '$version'},
        updatedAt: DateTime.utc(2026, 11, 5, 0, 0, version));

PendingSyncChange _unrelated() => PendingSyncChange(
    localId: 'tag',
    entityType: 'user_tag',
    entityId: 'tag',
    action: 'create',
    updatedAt: DateTime.utc(2026, 11, 5));

List<Map<String, dynamic>> _batch(http.Request request) =>
    (jsonDecode(request.body)['changes'] as List).cast<Map<String, dynamic>>();

Map<String, dynamic> _result(Map<String, dynamic> item, String status) => {
      'entity_type': item['entity_type'],
      'entity_id': item['entity_id'],
      'status': status,
      if (status == 'rejected') 'reason': 'invalid_pet_payload',
      if (status == 'skipped') 'reason': 'idempotent',
    };

http.Response _receipt(List<Map<String, dynamic>> batch,
        {String status = 'accepted'}) =>
    http.Response(
        jsonEncode({
          'results': [for (final item in batch) _result(item, status)]
        }),
        200);

ApiClient _api(Future<http.Response> Function(http.Request) send) {
  final client = MockClient(send);
  addTearDown(client.close);
  return ApiClient(
      baseUrl: 'http://dependency.test/api/v1',
      httpClient: client,
      tokenProvider: () async => 'test-token');
}

SyncEngine _engine(SyncChangeStore store,
        Future<http.Response> Function(http.Request) send,
        {bool Function()? isCurrentSession}) =>
    SyncEngine(
        apiClient: _api(send),
        store: store,
        isCurrentSession: isCurrentSession);

class _BoundaryStore extends SyncChangeStore {
  void Function()? afterReconcile;

  @override
  Future<void> reconcilePush(
      {required List<PendingSyncChange> submitted,
      Set<String> acknowledgedLocalIds = const {},
      Map<String, DateTime> acknowledgedVersions = const {},
      Map<String, String> retryErrors = const {},
      bool Function()? isCurrentSession}) async {
    await super.reconcilePush(
        submitted: submitted,
        acknowledgedLocalIds: acknowledgedLocalIds,
        acknowledgedVersions: acknowledgedVersions,
        retryErrors: retryErrors,
        isCurrentSession: isCurrentSession);
    afterReconcile?.call();
  }
}
