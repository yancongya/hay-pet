import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/models/sync_change.dart';
import 'package:haypet_mobile/repositories/api_pet_repository.dart';
import 'package:haypet_mobile/repositories/drift_pet_repository.dart';
import 'package:haypet_mobile/repositories/syncing_pet_repository.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/drift_sync_change_store.dart';
import 'package:haypet_mobile/services/native_pet_deletion_store.dart';
import 'package:haypet_mobile/services/record_creation_sync.dart';
import 'package:haypet_mobile/services/sync_engine.dart';
import 'package:haypet_mobile/utils/media_cleanup.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _scope = AccountStorageScope.account(
    backendUrl: 'https://pet-delete.test/api/v1', userId: 'account-a');
final _time = DateTime.utc(2026, 11, 5, 1, 2, 3, 456, 789);
const _tables = [
  'pet_rows',
  'weight_rows',
  'expense_rows',
  'event_rows',
  'photo_rows',
  'sync_outbox_rows',
  'pet_deletion_rows'
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  late AppDatabase db;
  DriftSyncChangeStore queue() => DriftSyncChangeStore(db, scope: _scope);
  NativePetDeletionStore deletions() => NativePetDeletionStore(db);
  Future<void> reopen() async {
    await db.close();
    db = AppDatabase.open(scope: _scope, directory: directory);
  }

  Future<PendingSyncChange> prepare() => db.transaction(() async {
        final store = queue();
        await store.listPending();
        final change =
            (await deletions().prepare('pet-a', namespace: _scope.namespace))!;
        await store.enqueue(change);
        return change;
      });
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    directory = await Directory.systemTemp.createTemp('haypet-pet-delete-');
    db = AppDatabase.open(scope: _scope, directory: directory);
    await queue().listPending();
    await _seed(db, queue());
  });
  tearDown(() async {
    await db.close();
    await directory.delete(recursive: true);
  });

  test('prepare removes complete tree and only owned queue entries atomically',
      () async {
    final old = await queue().listPending();
    final request = await prepare();
    expect(
        request.updatedAt.isAfter(old
            .map((row) => row.updatedAt)
            .reduce((a, b) => a.isAfter(b) ? a : b)),
        isTrue);
    for (final table in _tables.take(5)) {
      final rows = await db.customSelect('SELECT * FROM $table').get();
      expect(
          rows.every((row) =>
              row.data[table == 'pet_rows' ? 'id' : 'pet_id'] != 'pet-a'),
          isTrue,
          reason: table);
    }
    expect((await queue().listPending()).map((row) => row.entityId),
        ['other', 'unknown-child', 'pet-a']);
    final marker = await db.select(db.petDeletionRows).getSingle();
    expect(marker.confirmed, isFalse);
    expect(jsonDecode(marker.childIdsJson)['weight'],
        ['weight-a', 'weight-offline']);
    final committed = await _snapshot(db);
    await reopen();
    expect(await _snapshot(db), committed);
    expect((await prepare()).toJson(), request.toJson());
  });

  for (final failure in [
    'pet_deletion_rows',
    'weight_rows',
    'expense_rows',
    'event_rows',
    'photo_rows',
    'pet_rows',
    'sync_outbox_rows'
  ]) {
    test('prepare $failure failure preserves exact tree/outbox after reopen',
        () async {
      final before = await _snapshot(db);
      final operation = failure == 'pet_deletion_rows' ? 'INSERT' : 'DELETE';
      await db.customStatement(
          'CREATE TRIGGER injected BEFORE $operation ON $failure BEGIN SELECT RAISE(ABORT, \'injected failure\'); END');
      await expectLater(prepare(), _sqliteFailure('injected failure'));
      expect(await _snapshot(db), before);
      await reopen();
      expect(await _snapshot(db), before);
    });
  }

  for (final status in ['accepted', 'skipped', 'rejected']) {
    test(
        'background $status after restart reconciles exact tree and retry metadata',
        () async {
      final before = await _snapshot(db);
      final request = await prepare();
      await queue().reconcilePush(
          submitted: [request],
          retryErrors: {request.localId: 'network unavailable'});
      await reopen();
      final retried = (await queue().listPending()).last;
      expect(retried.retryCount, 1);
      expect(retried.toPushJson(), request.toPushJson());
      final transport = MockClient((httpRequest) async {
        expect(jsonDecode(httpRequest.body)['changes'], [request.toPushJson()]);
        return http.Response(
            jsonEncode({
              'results': [
                {
                  'entity_type': 'pet',
                  'entity_id': 'pet-a',
                  'status': status,
                  if (status == 'skipped') 'reason': 'idempotent',
                  if (status == 'rejected') 'reason': 'invalid_pet_payload',
                }
              ]
            }),
            200);
      });
      addTearDown(transport.close);
      await SyncEngine(
              apiClient:
                  ApiClient(baseUrl: _scope.backendUrl, httpClient: transport),
              store: queue())
          .pushPending(localIds: {retried.localId});
      if (status == 'rejected') {
        expect(await _snapshot(db), before);
        expect(await deletions().isSuppressed('pet-a'), isFalse);
      } else {
        final marker = await db.select(db.petDeletionRows).getSingle();
        expect(marker.confirmed, isTrue);
        expect(marker.snapshotJson, isNull);
        expect((await queue().listPending()).map((row) => row.entityId),
            ['other', 'unknown-child']);
        expect(await deletions().isSuppressed('pet-a'), isTrue);
      }
      final after = await _snapshot(db);
      await reopen();
      expect(await _snapshot(db), after);
    });
  }

  for (final response in [
    http.Response('forbidden', 403),
    http.Response('broken', 200),
    http.Response('{"results":[]}', 200)
  ]) {
    test(
        'unconfirmed HTTP ${response.statusCode} ${response.body} never restores after reopen',
        () async {
      await prepare();
      await reopen();
      final before = await _snapshot(db);
      final transport = MockClient((_) async => response);
      addTearDown(transport.close);
      final engine = SyncEngine(
          apiClient:
              ApiClient(baseUrl: _scope.backendUrl, httpClient: transport),
          store: queue());
      if (response.body == '{"results":[]}') {
        await engine.pushPending();
        expect((await queue().listPending()).last.retryCount, 1);
      } else {
        await expectLater(engine.pushPending(), throwsA(anything));
        expect(await _snapshot(db), before);
      }
      expect(
          await db
              .select(db.petDeletionRows)
              .getSingle()
              .then((row) => row.confirmed),
          isFalse);
      expect(await DriftPetRepository(db).getPet('pet-a'), isNull);
    });
  }

  for (final conflict in [
    'parent',
    'existing-child',
    'new-child',
    'foreign-child',
    'new-queue'
  ]) {
    test('rejection never overwrites $conflict produced after deletion',
        () async {
      final request = await prepare();
      await reopen();
      if (conflict == 'parent') {
        await db.into(db.petRows).insert(PetRowsCompanion.insert(
            id: 'pet-a', name: 'Newer', createdAt: _time, updatedAt: _time));
      } else if (conflict == 'new-queue') {
        final newer = _change('event', 'event-new', petId: 'pet-a');
        await db.into(db.syncOutboxRows).insert(SyncOutboxRowsCompanion.insert(
            localId: newer.localId,
            entityType: newer.entityType,
            entityId: newer.entityId,
            snapshotJson: jsonEncode(newer.toJson())));
      } else {
        await db.into(db.weightRows).insert(WeightRowsCompanion.insert(
            id: conflict == 'new-child' ? 'weight-new' : 'weight-a',
            petId: conflict == 'foreign-child' ? 'pet-b' : 'pet-a',
            weight: 999,
            date: '2026-11-05',
            createdAt: _time,
            updatedAt: _time));
      }
      final before = await _snapshot(db);
      await expectLater(
          queue().reconcilePush(
              submitted: [request],
              retryErrors: {request.localId: 'invalid_pet_payload'}),
          throwsStateError);
      expect(await _snapshot(db), before);
      await reopen();
      expect(await _snapshot(db), before);
    });
  }

  for (final table in [
    'pet_rows',
    'weight_rows',
    'expense_rows',
    'event_rows',
    'photo_rows',
    'sync_outbox_rows',
    'pet_deletion_rows'
  ]) {
    test('rejection restore $table failure rolls back all restored rows',
        () async {
      final request = await prepare();
      final before = await _snapshot(db);
      final event = table == 'pet_deletion_rows' ? 'DELETE' : 'INSERT';
      await db.customStatement(
          'CREATE TRIGGER injected BEFORE $event ON $table BEGIN SELECT RAISE(ABORT, \'restore failure\'); END');
      await expectLater(
          queue().reconcilePush(
              submitted: [request],
              retryErrors: {request.localId: 'invalid_pet_payload'}),
          _sqliteFailure('restore failure'));
      expect(await _snapshot(db), before);
      await reopen();
      expect(await _snapshot(db), before);
    });
  }

  test('ack failure retains durable compensation and exact request', () async {
    final request = await prepare();
    final before = await _snapshot(db);
    await db.customStatement(
        'CREATE TRIGGER injected BEFORE DELETE ON sync_outbox_rows BEGIN SELECT RAISE(ABORT, \'ack failure\'); END');
    await expectLater(
        queue().reconcilePush(
            submitted: [request], acknowledgedLocalIds: {request.localId}),
        _sqliteFailure('ack failure'));
    expect(await _snapshot(db), before);
    await reopen();
    expect(await _snapshot(db), before);
  });

  test('pending marker protects queue replacement and child enqueue', () async {
    await prepare();
    final before = await _snapshot(db);
    await expectLater(queue().clear(), throwsStateError);
    await expectLater(queue().replaceAll([]), throwsStateError);
    await expectLater(queue().enqueue(_change('weight', 'new', petId: 'pet-a')),
        throwsStateError);
    await expectLater(
        queue().enqueue(_change('pet', 'pet-a')), throwsStateError);
    expect(await _snapshot(db), before);
  });

  for (final confirmed in [false, true]) {
    test('replacement cannot bypass deletion guards, confirmed=$confirmed',
        () async {
      final request = await prepare();
      if (confirmed) {
        await queue().reconcilePush(
            submitted: [request], acknowledgedLocalIds: {request.localId});
      }
      final before = await _snapshot(db);
      await expectLater(
          queue().replaceAll([
            ...await queue().listPending(),
            _change('event', 'new', petId: 'pet-a'),
          ]),
          throwsStateError);
      expect(await _snapshot(db), before);
    });
  }

  for (final reason in ['older_than_existing', 'version_conflict']) {
    for (final background in [false, true]) {
      test(
          '$reason restores tree and allows a new decision, background=$background',
          () async {
        final before = await _snapshot(db);
        final transport = MockClient((_) async => http.Response(
            jsonEncode({
              'results': [
                {
                  'entity_type': 'pet',
                  'entity_id': 'pet-a',
                  'status': 'rejected',
                  'reason': reason,
                }
              ]
            }),
            200));
        addTearDown(transport.close);
        final api =
            ApiClient(baseUrl: _scope.backendUrl, httpClient: transport);
        if (background) {
          final request = await prepare();
          await reopen();
          final result = await SyncEngine(apiClient: api, store: queue())
              .pushPending(localIds: {request.localId});
          expect(result.rejected, 1);
        } else {
          final repo = SyncingPetRepository(
              local: DriftPetRepository(db),
              remote: ApiPetRepository(api),
              changeStore: queue(),
              hasRemoteSession: () async => true);
          await expectLater(
              repo.deletePet('pet-a'), throwsA(isA<RecordCreationRejected>()));
        }
        expect(await deletions().isSuppressed('pet-a'), isFalse);
        expect(await _snapshot(db), before);
        await reopen();
        expect(await _snapshot(db), before);
      });
    }
  }

  test('list begun during deletion returns restoration after a delayed GET',
      () async {
    await queue().clear();
    final pet = (await DriftPetRepository(db).getPet('pet-a'))!;
    final request = await prepare();
    final entered = Completer<void>();
    final release = Completer<void>();
    final transport = MockClient((_) async {
      entered.complete();
      await release.future;
      return http.Response(
          jsonEncode([
            {
              ...pet.toJson(),
              'created_at': pet.createdAt.toUtc().toIso8601String(),
              'updated_at': pet.updatedAt.toUtc().toIso8601String(),
            }
          ]),
          200);
    });
    addTearDown(transport.close);
    final repo = SyncingPetRepository(
        local: DriftPetRepository(db),
        remote: ApiPetRepository(
            ApiClient(baseUrl: _scope.backendUrl, httpClient: transport)),
        changeStore: queue(),
        hasRemoteSession: () async => true);
    final pendingRead = repo.listPets();
    await entered.future.timeout(const Duration(seconds: 3));
    await queue().reconcilePush(
        submitted: [request],
        retryErrors: {request.localId: 'invalid_pet_payload'});
    release.complete();
    expect((await pendingRead).map((row) => row.id), contains('pet-a'));
  });

  test('conflicting child ownership fails before removing any rows', () async {
    // Use a preexisting legacy request to exercise the preparation proof gate.
    await queue().enqueue(_change('weight', 'weight-a', petId: 'pet-b'));
    final before = await _snapshot(db);
    await expectLater(prepare(), throwsStateError);
    expect(await _snapshot(db), before);
  });

  test('late stale pet REST response cannot resurrect confirmed deletion',
      () async {
    final old = (await DriftPetRepository(db).getPet('pet-a'))!;
    final request = await prepare();
    await queue().reconcilePush(
        submitted: [request], acknowledgedLocalIds: {request.localId});
    await reopen();
    await DriftPetRepository(db).upsertPet(old);
    final transport = MockClient((_) async => http.Response(
        jsonEncode([
          {
            ...old.toJson(),
            'created_at': old.createdAt.toUtc().toIso8601String(),
            'updated_at': old.updatedAt.toUtc().toIso8601String(),
          }
        ]),
        200));
    addTearDown(transport.close);
    final repo = SyncingPetRepository(
        local: DriftPetRepository(db),
        remote: ApiPetRepository(
            ApiClient(baseUrl: _scope.backendUrl, httpClient: transport)),
        changeStore: queue(),
        hasRemoteSession: () async => true);
    expect((await repo.listPets()).where((pet) => pet.id == 'pet-a'), isEmpty);
    expect(await repo.getPet('pet-a'), isNull);
    expect((await DriftPetRepository(db).getPet('pet-a'))?.name, old.name,
        reason:
            'Unexpected legacy data is retained for recovery, not displayed');
  });

  test('media scan and post-confirmation cleanup protect pending compensation',
      () async {
    await prepare();
    final scan = await scanOrphanMediaFiles({}, changeStore: queue());
    expect(scan.available, isFalse);
    await expectLater(
        deleteOrphanMediaFiles([], changeStore: queue()), throwsStateError);
  });

  test(
      'local-only deletion cascades but cache eviction does not create markers',
      () async {
    await queue().clear();
    final local = DriftPetRepository(db);
    await local.evictPet('pet-a');
    expect(await deletions().isSuppressed('pet-a'), isFalse);
    expect(
        (await db.select(db.weightRows).get())
            .any((row) => row.petId == 'pet-a'),
        isTrue);
    await local.upsertPet(_pet('pet-a'));
    await local.deletePet('pet-a');
    expect(await deletions().isSuppressed('pet-a'), isTrue);
    expect(await deletions().hasPending(), isFalse);
    expect(await queue().listPending(), isEmpty);
    expect(
        (await db.select(db.weightRows).get())
            .any((row) => row.petId == 'pet-a'),
        isFalse);
  });

  test('v11 upgrade only adds markers and preserves prior microseconds/outbox',
      () async {
    final before = await _snapshot(db);
    await db.customStatement('DROP TABLE pet_deletion_rows');
    await db.customStatement('DROP TABLE remote_pet_deletion_rows');
    await db.customStatement(
        'ALTER TABLE account_settings_rows DROP COLUMN field_versions_json');
    await db.customStatement('DROP TABLE native_media_rows');
    await db.customStatement('DROP TABLE native_media_states');
    await db.customStatement('ALTER TABLE pet_rows DROP COLUMN acquisition_price');
    await db.customStatement('ALTER TABLE pet_rows DROP COLUMN profile_field_order_json');
    await db.customStatement('ALTER TABLE pet_rows DROP COLUMN hidden_profile_fields_json');
    await db.customStatement('ALTER TABLE pet_rows DROP COLUMN custom_profile_fields_json');
    await db.customStatement('PRAGMA user_version = 11');
    await reopen();
    expect(db.schemaVersion, 19);
    expect(await _snapshot(db), before);
    expect(
        (await db.customSelect('PRAGMA user_version').getSingle())
            .read<int>('user_version'),
        19);
    await reopen();
    expect(await _snapshot(db), before);
  });
}

Future<Map<String, Object?>> _snapshot(AppDatabase db) async => {
      for (final table in _tables)
        table: (await db
                .customSelect(
                    'SELECT * FROM $table ORDER BY ${table == 'sync_outbox_rows' ? 'sequence' : table == 'pet_deletion_rows' ? 'pet_id' : 'id'}')
                .get())
            .map((row) => row.data)
            .toList(),
    };

Matcher _sqliteFailure(String message) => throwsA(predicate<Object>(
    (error) =>
        error.toString().contains('SqliteException(1811)') &&
        error.toString().contains(message),
    'SQLite trigger failure, including its isolate wrapper'));

Pet _pet(String id) => Pet(
    id: id,
    name: 'Pet $id',
    type: 'parrot',
    gender: 'unknown',
    createdAt: _time,
    updatedAt: _time,
    personalityTags: const ['talkative'],
    notes: 'Preserve profile');
PendingSyncChange _change(String type, String id, {String? petId}) =>
    PendingSyncChange(
        localId: '$type:$id:create',
        entityType: type,
        entityId: id,
        action: 'create',
        data: {if (petId != null) 'pet_id': petId, 'id': id},
        updatedAt: _time.add(const Duration(days: 1000)),
        retryCount: 3,
        lastError: 'original retry');

Future<void> _seed(AppDatabase db, DriftSyncChangeStore queue) async {
  for (final id in ['pet-a', 'pet-b']) {
    await DriftPetRepository(db).upsertPet(_pet(id));
  }
  await db.into(db.weightRows).insert(WeightRowsCompanion.insert(
      id: 'weight-a',
      petId: 'pet-a',
      weight: 48.5,
      date: '2026-11-05',
      notes: const Value('notes'),
      imagesJson: const Value('["file:///photo.png"]'),
      createdAt: _time,
      updatedAt: _time));
  await db.into(db.expenseRows).insert(ExpenseRowsCompanion.insert(
      id: 'expense-a',
      petId: 'pet-a',
      amount: 21.5,
      category: 'food',
      date: '2026-11-05',
      createdAt: _time,
      updatedAt: _time));
  await db.into(db.eventRows).insert(EventRowsCompanion.insert(
      id: 'event-a',
      petId: 'pet-a',
      recordType: 'course',
      description: 'Learning',
      date: '2026-11-05',
      metadataJson:
          const Value('{"duration":125,"audio":"file:///lesson.mp3"}'),
      tagIdsJson: const Value('["tag-a"]'),
      totalCheckins: const Value(3),
      createdAt: _time,
      updatedAt: _time));
  await db.into(db.eventRows).insert(EventRowsCompanion.insert(
      id: 'event-checkin',
      petId: 'pet-a',
      recordType: 'checkin',
      description: 'Check in',
      date: '2026-11-05',
      parentTaskId: const Value('event-a'),
      createdAt: _time,
      updatedAt: _time));
  await db.into(db.photoRows).insert(PhotoRowsCompanion.insert(
      id: 'photo-a',
      petId: 'pet-a',
      name: 'Bird',
      url: 'file:///photo.png',
      source: const Value('record'),
      recordId: const Value('weight-a'),
      recordType: const Value('weight'),
      sizeBytes: const Value(12345),
      createdAt: _time));
  for (final pending in [
    _change('pet', 'pet-a'),
    _change('event', 'other', petId: 'pet-b'),
    _change('weight', 'weight-a'),
    _change('expense', 'expense-a', petId: 'pet-a'),
    _change('event', 'event-a', petId: 'pet-a'),
    _change('photo', 'photo-a', petId: 'pet-a'),
    _change('weight', 'weight-offline', petId: 'pet-a'),
    _change('weight', 'unknown-child'),
  ]) {
    await queue.enqueue(pending);
  }
}
