import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/photo.dart';
import 'package:haypet_mobile/models/sync_change.dart';
import 'package:haypet_mobile/models/weight_record.dart';
import 'package:haypet_mobile/repositories/api_photo_repository.dart';
import 'package:haypet_mobile/repositories/api_weight_repository.dart';
import 'package:haypet_mobile/repositories/drift_photo_repository.dart';
import 'package:haypet_mobile/repositories/drift_weight_repository.dart';
import 'package:haypet_mobile/repositories/record_sync_coordinator.dart';
import 'package:haypet_mobile/repositories/syncing_photo_repository.dart';
import 'package:haypet_mobile/repositories/syncing_weight_repository.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/drift_sync_change_store.dart';
import 'package:haypet_mobile/services/sync_change_builder.dart';
import 'package:haypet_mobile/services/sync_pull_applier_io.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _petId = 'deleted-pet';
const _childId = 'child';
const _wait = Duration(seconds: 5);
const _stamp = '2026-11-05T00:00:00Z';
const _childTypes = {'weight', 'expense', 'event', 'photo'};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final type in ['weight', 'photo']) {
    group('$type parent deletion guard', () {
      late _Harness h;
      setUp(() async {
        SharedPreferences.setMockInitialValues({});
        h = _Harness(type);
        await h.store.listPending();
      });
      tearDown(() => h.close());

      test('a missing parent without a marker does not block children',
          () async {
        await h.seed();
        expect(await h.db.select(h.db.petRows).get(), isEmpty);
        expect(await h.operate('list'), hasLength(1));
        await h.operate('update');
        h.reply = (_) async => throw http.ClientException('offline');
        await h.operate('update');
        expect(await h.rows(), hasLength(1));
        expect((await h.store.listPending()).single.action, 'update');
      });

      for (final confirmed in [false, true]) {
        final state = confirmed ? 'confirmed' : 'pending';

        for (final online in [false, true]) {
          test('$state suppresses prepared reads and writes online=$online',
              () async {
            await h.seed();
            await h.mark(confirmed: confirmed, keepChildren: true);
            h.online = online;
            final before = await h.snapshot();
            expect(await h.operate('list'), isEmpty);
            if (type == 'weight') expect(await h.operate('get'), isNull);
            for (final operation in ['create', 'update', 'delete']) {
              await expectLater(h.operate(operation), throwsStateError);
            }
            expect(h.requests, isEmpty);
            expect(await h.snapshot(), before);
          });
        }

        for (final operation in ['list', if (type == 'weight') 'get']) {
          test('$state hides cached $operation after availability await',
              () async {
            await h.seed();
            final started = Completer<void>();
            final availability = Completer<bool>();
            h.availability = () {
              started.complete();
              return availability.future;
            };
            final result = h.operate(operation);
            try {
              await started.future.timeout(_wait);
              await h.mark(confirmed: confirmed, keepChildren: true);
            } finally {
              availability.complete(false);
            }
            expect(await result.timeout(_wait),
                operation == 'get' ? isNull : isEmpty);
            expect(await h.rows(), hasLength(1));
            expect(h.requests, isEmpty);
          });

          for (final transportFailure in [false, true]) {
            test('$state hides late $operation transport=$transportFailure',
                () async {
              await h.seed();
              final delayed = h.delay();
              final result = h.operate(operation);
              try {
                await delayed.started.future.timeout(_wait);
                // Keep a stale child to prove the marker, not row absence,
                // suppresses the transport fallback and successful response.
                await h.mark(confirmed: confirmed, keepChildren: true);
              } finally {
                delayed.finish(transportFailure ? 'transport' : 'accepted');
              }
              expect(await result.timeout(_wait),
                  operation == 'get' ? isNull : isEmpty);
              final row = (await h.rows()).single;
              expect(row['name'] ?? row['notes'], 'local');
            });
          }
        }

        for (final operation in ['update', 'delete']) {
          for (final transportFailure in [false, true]) {
            test('$state rejects late $operation transport=$transportFailure',
                () async {
              await h.seed();
              final delayed = h.delay();
              final rejected = expectLater(
                  h.operate(operation).timeout(_wait), throwsStateError);
              Map<String, dynamic>? deleted;
              try {
                await delayed.started.future.timeout(_wait);
                await h.mark(confirmed: confirmed);
                deleted = await h.snapshot();
              } finally {
                delayed.finish(transportFailure ? 'transport' : 'accepted');
              }
              await rejected;
              expect(await h.snapshot(), deleted);
              expect(await h.rows(), isEmpty);
            });
          }
        }

        for (final outcome in [
          'accepted',
          'transport',
          'rejected',
          'invalid'
        ]) {
          test('$state rejects late create $outcome without a saved warning',
              () async {
            final delayed = h.delay();
            // StateError deliberately excludes SavedRecordCreation: the latter
            // would publish a deleted child back into provider state.
            final rejected = expectLater(
                h.operate('create').timeout(_wait), throwsStateError);
            Map<String, dynamic>? deleted;
            try {
              await delayed.started.future.timeout(_wait);
              expect(await h.rows(), hasLength(1));
              expect((await h.store.listPending()).single.action, 'create');
              await h.mark(confirmed: confirmed);
              deleted = await h.snapshot();
            } finally {
              delayed.finish(outcome);
            }
            await rejected;
            expect(await h.snapshot(), deleted);
          });
        }

        test('$state blocks definitive create rollback of protected rows',
            () async {
          final delayed = h.delay();
          final rejected =
              expectLater(h.operate('create').timeout(_wait), throwsStateError);
          Map<String, dynamic>? protected;
          try {
            await delayed.started.future.timeout(_wait);
            // Adversarial retained rows/outbox expose an unguarded cleanup.
            await h.mark(confirmed: confirmed, keepChildren: true);
            protected = await h.snapshot();
          } finally {
            delayed.finish('rejected');
          }
          await rejected;
          expect(await h.snapshot(), protected);
        });

        if (type == 'photo') {
          test('$state blocks a late canonical attachment registration',
              () async {
            final delayed = h.delay();
            final rejected = expectLater(
                h.photos.createPhoto(_petId,
                    _photo().copyWith(source: 'record', recordId: 'record')),
                throwsStateError);
            try {
              await delayed.started.future.timeout(_wait);
              await h.mark(confirmed: confirmed);
            } finally {
              delayed.finish('accepted');
            }
            await rejected.timeout(_wait);
            expect(await h.rows(), isEmpty);
            expect(
                (await h.store.listPending())
                    .where((change) => change.entityType == 'photo'),
                isEmpty);
          });
        }
      }

      test('an invalidated session still rejects a suppressed late read',
          () async {
        await h.seed();
        final delayed = h.delay();
        final rejected =
            expectLater(h.operate('list').timeout(_wait), throwsStateError);
        try {
          await delayed.started.future.timeout(_wait);
          await h.mark(confirmed: true);
          h.active = false;
        } finally {
          delayed.finish('accepted');
        }
        await rejected;
        expect(await h.rows(), isEmpty);
      });
    });
  }

  group('pull parent deletion disposition', () {
    late _Harness h;
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      h = _Harness('weight');
      await h.store.listPending();
    });
    tearDown(() => h.close());

    for (final confirmed in [false, true]) {
      test('confirmed=$confirmed protects all child types and parent',
          () async {
        await h.mark(confirmed: confirmed, childIds: {
          for (final type in _childTypes) type: ['known-$type'],
        });
        final before = await h.snapshot();
        final changes = <Map<String, dynamic>>[
          _pull('pet', _petId, {'id': _petId}, 'update'),
          _pull('pet', _petId, null, 'delete'),
          for (final type in _childTypes) ...[
            _pull(type, 'unknown-$type', _data(type, id: 'unknown-$type')),
            // Sparse updates and tombstones have no pet_id. childIds owns
            // their association even after every cached row was removed.
            _pull(type, 'known-$type', {'notes': 'late'}, 'update'),
            _pull(type, 'known-$type', null, 'delete'),
          ],
        ];
        final result = await h.applier.applyChanges(changes).timeout(_wait);
        expect((result.applied, result.skipped),
            confirmed ? (changes.length, 0) : (0, changes.length));
        expect(await h.snapshot(), before);
        expect(await h.db.select(h.db.expenseRows).get(), isEmpty);
        expect(await h.db.select(h.db.eventRows).get(), isEmpty);
        expect(await h.db.select(h.db.photoRows).get(), isEmpty);
        expect(await h.db.select(h.db.petRows).get(), isEmpty);
      });
    }

    test('unmatched children need no parent and still honor their own pending',
        () async {
      await h.mark(confirmed: true);
      final changes = [
        for (final type in _childTypes)
          _pull(type, 'other-$type',
              _data(type, id: 'other-$type', petId: 'other-pet')),
      ];
      final result = await h.applier.applyChanges(changes);
      expect((result.applied, result.skipped), (4, 0));
      await h.store.enqueue(PendingSyncChange(
          localId: 'pending-other',
          entityType: 'weight',
          entityId: 'other-weight',
          action: 'update',
          data: {'pet_id': 'other-pet'},
          updatedAt: DateTime.parse(_stamp)));
      final pending = await h.applier.applyChanges([
        _pull('weight', 'other-weight', {'weight': 99}, 'update'),
        _pull('pet', 'other-pet', null, 'delete'),
      ]);
      expect((pending.applied, pending.skipped), (0, 2));
      expect(
          (await DriftWeightRepository(h.db)
                  .getWeight('other-pet', 'other-weight'))!
              .weight,
          10);
    });

    test('pull waits for the existing cache gate before marker lookup',
        () async {
      final locked = Completer<void>();
      final release = Completer<void>();
      final owner = guardRecordCache(h.db, () async {
        locked.complete();
        await release.future.timeout(_wait);
        await h.markUnlocked(confirmed: false);
      });
      await locked.future.timeout(_wait);
      final pulling = h.applier.applyChanges([
        _pull('weight', _childId, _data('weight')),
      ]);
      release.complete();
      await owner.timeout(_wait);
      final result = await pulling.timeout(_wait);
      expect((result.applied, result.skipped), (0, 1));
      expect(await h.rows(), isEmpty);
    });

    test('stale sessions do not consume even confirmed no-op changes',
        () async {
      await h.mark(confirmed: true);
      h.active = false;
      final result = await h.applier.applyChanges([
        _pull('weight', _childId, _data('weight')),
      ]);
      expect((result.applied, result.skipped), (0, 1));
    });
  });
}

Map<String, dynamic> _data(String type,
        {String id = _childId,
        String petId = _petId,
        String label = 'remote'}) =>
    {
      'id': id,
      'pet_id': petId,
      'date': '2026-11-05',
      'created_at': _stamp,
      'updated_at': _stamp,
      'notes': label,
      if (type == 'weight') 'weight': 10.0,
      if (type == 'expense') ...{'amount': 10.0, 'category': 'food'},
      if (type == 'event') ...{'record_type': 'note', 'description': label},
      if (type == 'photo') ...{
        'name': label,
        'url': '/uploads/account-a/$petId/image.jpg',
        'source': 'manual',
      },
    };

PetPhoto _photo() => PetPhoto.fromJson(_data('photo'));

Map<String, dynamic> _pull(String type, String id, Map<String, dynamic>? data,
        [String action = 'create']) =>
    {
      'entity_type': type,
      'entity_id': id,
      'action': action,
      'updated_at': _stamp,
      'data': data,
    };

class _DelayedReply {
  _DelayedReply(this.h);
  final _Harness h;
  final started = Completer<http.Request>();
  final response = Completer<http.Response>();

  Future<http.Response> call(http.Request request) {
    started.complete(request);
    return response.future;
  }

  void finish(String outcome) {
    if (response.isCompleted) return;
    if (!started.isCompleted) {
      response.complete(http.Response('{}', 500));
    } else if (outcome == 'transport') {
      response.completeError(http.ClientException('response lost'));
    } else if (outcome == 'rejected') {
      response.complete(http.Response('{"detail":"invalid"}', 422));
    } else if (outcome == 'invalid') {
      response.complete(http.Response('invalid-json', 200));
    } else {
      response.complete(h.respond(h.requests.last));
    }
  }
}

class _Harness {
  _Harness(this.type) {
    store = DriftSyncChangeStore(db,
        scope: AccountStorageScope.account(
            backendUrl: 'http://test.local/api/v1', userId: 'account-a'));
    client = MockClient((request) {
      requests.add(request);
      return reply?.call(request) ?? Future.value(respond(request));
    });
    final api = ApiClient(
        baseUrl: 'http://test.local/api/v1',
        httpClient: client,
        tokenProvider: () async => 'account-a');
    weights = SyncingWeightRepository(
        local: DriftWeightRepository(db),
        remote: ApiWeightRepository(api),
        changeStore: store,
        hasRemoteSession: () => availability?.call() ?? Future.value(online),
        isCurrentSession: () => active);
    photos = SyncingPhotoRepository(
        local: DriftPhotoRepository(db),
        remote: ApiPhotoRepository(api),
        database: db,
        changeStore: store,
        hasRemoteSession: () => availability?.call() ?? Future.value(online),
        isCurrentSession: () => active);
  }

  final String type;
  final db = AppDatabase.memory();
  late final DriftSyncChangeStore store;
  late final MockClient client;
  late final SyncingWeightRepository weights;
  late final SyncingPhotoRepository photos;
  final requests = <http.Request>[];
  Future<http.Response> Function(http.Request)? reply;
  Future<bool> Function()? availability;
  bool online = true;
  bool active = true;

  SyncPullApplier get applier => SyncPullApplier(
      database: db, changeStore: store, isCurrentSession: () => active);

  _DelayedReply delay() {
    final delayed = _DelayedReply(this);
    reply = delayed.call;
    return delayed;
  }

  http.Response respond(http.Request request) {
    if (request.method == 'DELETE') return http.Response('', 204);
    if (request.url.path.endsWith('/sync/push')) {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      return http.Response(
          jsonEncode({
            'results': [
              for (final change in body['changes'] as List)
                {
                  'entity_type': change['entity_type'],
                  'entity_id': change['entity_id'],
                  'status': 'accepted',
                },
            ],
          }),
          200);
    }
    final data = _data(type);
    final isList =
        request.method == 'GET' && !request.url.path.endsWith('/$_childId');
    return http.Response(jsonEncode(isList ? [data] : data), 200);
  }

  Future<void> seed() async {
    if (type == 'weight') {
      await DriftWeightRepository(db)
          .upsertWeight(WeightRecord.fromJson(_data(type, label: 'local')));
    } else {
      await DriftPhotoRepository(db)
          .upsertPhoto(PetPhoto.fromJson(_data(type, label: 'local')));
    }
  }

  Future<Object?> operate(String operation) async {
    const draft = WeightDraft(weight: 20, date: '2026-11-05');
    if (operation == 'delete') {
      if (type == 'weight') {
        await weights.deleteWeight(_petId, _childId);
      } else {
        await photos.deletePhoto(_petId, _childId);
      }
      return null;
    }
    if (type == 'weight') {
      return switch (operation) {
        'list' => weights.listWeights(_petId),
        'get' => weights.getWeight(_petId, _childId),
        'create' => weights.createWeight(_petId, draft),
        'update' => weights.updateWeight(_petId, _childId, draft),
        _ => throw ArgumentError.value(operation),
      };
    }
    return switch (operation) {
      'list' => photos.listPhotos(_petId),
      'create' => photos.createPhoto(_petId, _photo()),
      'update' => photos.updatePhoto(_petId, _photo()),
      _ => throw ArgumentError.value(operation),
    };
  }

  Future<List<Map<String, dynamic>>> rows() async => type == 'weight'
      ? (await db.select(db.weightRows).get())
          .map((row) => row.toJson())
          .toList()
      : (await db.select(db.photoRows).get())
          .map((row) => row.toJson())
          .toList();

  Future<Map<String, dynamic>> snapshot() async => {
        'rows': await rows(),
        'outbox':
            (await store.listPending()).map((item) => item.toJson()).toList(),
        'markers': (await db.select(db.petDeletionRows).get())
            .map((row) => row.toJson())
            .toList(),
      };

  Future<void> mark(
          {required bool confirmed,
          bool keepChildren = false,
          Map<String, List<String>>? childIds}) =>
      guardRecordCache(
          db,
          () => markUnlocked(
              confirmed: confirmed,
              keepChildren: keepChildren,
              childIds: childIds));

  Future<void> markUnlocked(
          {required bool confirmed,
          bool keepChildren = false,
          Map<String, List<String>>? childIds}) =>
      db.transaction(() async {
        final ids = childIds ??
            {
              type: [for (final row in await rows()) row['id'] as String],
            };
        final request =
            tombstoneSyncChange(entityType: 'pet', entityId: _petId);
        if (!keepChildren) {
          await (db.delete(db.weightRows)
                ..where((row) => row.petId.equals(_petId)))
              .go();
          await (db.delete(db.photoRows)
                ..where((row) => row.petId.equals(_petId)))
              .go();
          final pending = await store.listPending();
          await store.replaceAll(pending
              .where((item) =>
                  !_childTypes.contains(item.entityType) ||
                  (item.data?['pet_id'] != _petId &&
                      !(ids[item.entityType]?.contains(item.entityId) ??
                          false)))
              .toList());
        }
        if (!confirmed) await store.enqueue(request);
        await db
            .into(db.petDeletionRows)
            .insert(PetDeletionRowsCompanion.insert(
                petId: _petId,
                namespace: store.scope.namespace,
                requestJson: jsonEncode(request.toJson()),
                // Read guards must not parse compensation snapshots.
                snapshotJson: Value(confirmed ? null : 'not-a-snapshot'),
                childIdsJson: jsonEncode(ids),
                confirmed: Value(confirmed)));
      });

  Future<void> close() async {
    client.close();
    await db.close();
  }
}
