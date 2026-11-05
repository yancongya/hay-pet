import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/models/saved_record_creation.dart';
import 'package:haypet_mobile/models/sync_change.dart';
import 'package:haypet_mobile/models/user_tag.dart';
import 'package:haypet_mobile/repositories/api_pet_repository.dart';
import 'package:haypet_mobile/repositories/api_user_tag_repository.dart';
import 'package:haypet_mobile/repositories/drift_pet_repository.dart';
import 'package:haypet_mobile/repositories/drift_user_tag_repository.dart';
import 'package:haypet_mobile/repositories/syncing_pet_repository.dart';
import 'package:haypet_mobile/repositories/syncing_user_tag_repository.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/drift_sync_change_store.dart';
import 'package:haypet_mobile/services/record_creation_sync.dart';
import 'package:haypet_mobile/services/sync_change_builder.dart';
import 'package:haypet_mobile/services/sync_change_store.dart';
import 'package:haypet_mobile/services/sync_engine.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _backend = 'https://catalog-durability.test/api/v1';
const _deadline = Duration(seconds: 10);
const _operations = ['create', 'update', 'delete'];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final previousWarning = driftRuntimeOptions.dontWarnAboutMultipleDatabases;
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);
  tearDownAll(() =>
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = previousWarning);

  for (final type in ['pet', 'user_tag']) {
    group(type, () {
      late _Files files;
      late _Harness h;
      setUp(() async {
        SharedPreferences.setMockInitialValues({});
        files = _Files(
            await Directory.systemTemp.createTemp('haypet-catalog-mutation-'));
        h = _Harness(type, files, _scope('a'));
        await h.store.listPending();
      });
      tearDown(() async {
        h.transport.close();
        await files.dispose();
      });

      for (final operation in _operations) {
        for (final rollback in [false, true]) {
          test(
              '$operation row and queue are atomically visible, rollback=$rollback',
              () async {
            await h.seedFor(operation, previousPending: true);
            final reader = files.open(h.scope);
            final before = await h.snapshot(reader);
            final entered = Completer<void>();
            final release = Completer<void>();
            final error = StateError('Controlled failure after queue insert');
            h.offline = true;
            h.store.afterEnqueue = (change) async {
              await h.expectSaved(operation, change: change);
              entered.complete();
              await release.future.timeout(_deadline);
              if (rollback) throw error;
            };
            final writing = h.mutate(operation);
            final checked = expectLater(
                writing, rollback ? throwsA(same(error)) : completes);
            try {
              await entered.future.timeout(_deadline);
              // Raw SELECTs avoid the queue's write transaction on this reader.
              expect(await h.snapshot(reader).timeout(_deadline), before);
              expect(h.sent, isEmpty);
            } finally {
              release.complete();
              await checked.timeout(_deadline);
            }
            if (rollback) {
              expect(await h.snapshot(), before);
              expect(h.sent, isEmpty);
            } else {
              await h.expectSaved(operation);
              expect(h.sent, hasLength(1));
              expect((await h.store.listPending()).first.toJson(),
                  _unrelated().toJson());
            }
            final committed = await h.snapshot();
            expect(await h.snapshot(reader), committed);
            await h.reopen();
            expect(await h.snapshot(), committed);
          });
        }

        for (final failure in ['row', 'outbox', 'commit']) {
          test(
              '$operation $failure failure restores prior file state before HTTP',
              () async {
            await h.seedFor(operation, previousPending: true);
            final before = await h.snapshot();
            if (failure == 'commit') {
              h.store.afterEnqueue = (_) async => h.interceptor.failNext = true;
            } else {
              final table = failure == 'outbox'
                  ? 'sync_outbox_rows'
                  : type == 'pet'
                      ? 'pet_rows'
                      : 'user_tag_rows';
              final event = failure == 'outbox' || operation == 'create'
                  ? 'INSERT'
                  : operation == 'delete' && type == 'pet'
                      ? 'DELETE'
                      : 'UPDATE';
              await h.db.customStatement('''
                CREATE TRIGGER reject_catalog_write BEFORE $event ON $table
                BEGIN SELECT RAISE(ABORT, 'controlled catalog write failure'); END
              ''');
            }
            await expectLater(
                h.mutate(operation),
                failure == 'commit'
                    ? throwsStateError
                    : throwsA(isA<SqliteException>()));
            expect(h.sent, isEmpty);
            expect(await h.snapshot(), before);
            await h.reopen();
            expect(await h.snapshot(), before);
          });
        }

        for (final rejection in [
          '400',
          '401',
          '403',
          '404',
          '409',
          '422',
          'receipt'
        ]) {
          final uncertainDeletion =
              type == 'pet' && operation == 'delete' && rejection != 'receipt';
          test(
              '$operation rejection $rejection ${uncertainDeletion ? 'retains durable deletion without entity receipt' : 'restores exact row and pending'}',
              () async {
            await h.seedFor(operation, previousPending: true);
            final before = await h.snapshot();
            if (rejection == 'receipt') {
              h.rejection = type == 'pet'
                  ? 'invalid_pet_payload'
                  : 'invalid_user_tag_payload';
            } else {
              h.status = int.parse(rejection);
            }
            h.beforeSend = (_) async {
              await h.expectSaved(operation);
              expect(await h.snapshot(), isNot(before));
            };
            await expectLater(
                h.mutate(operation),
                throwsA(rejection == 'receipt'
                    ? isA<RecordCreationRejected>()
                        .having((error) => error.reason, 'reason', h.rejection)
                    : isA<ApiException>().having(
                        (error) => error.statusCode, 'status', h.status)));
            expect(h.sent, hasLength(1));
            expect(h.sent.single, hasLength(1));
            if (uncertainDeletion) {
              await h.expectDeleted();
              expect((await h.catalogPending()).single.action, 'delete');
              expect(
                  (await h.db.select(h.db.petDeletionRows).getSingle())
                      .snapshotJson,
                  isNotNull);
            } else {
              expect(await h.snapshot(), before);
            }
            expect(h.serverRows, isEmpty);
            final after = await h.snapshot();
            await h.reopen();
            expect(await h.snapshot(), after);
          });
        }

        for (final newerAction in ['update', 'delete']) {
          test(
              '$operation rejection cannot roll back a newer $newerAction or its queue',
              () async {
            await h.seedFor(operation, previousPending: true);
            h.rejection = type == 'pet'
                ? 'invalid_pet_payload'
                : 'invalid_user_tag_payload';
            late Map<String, Object?> newerState;
            h.beforeSend = (changes) async {
              h.id = changes.single['entity_id'] as String;
              final submitted = (await h.catalogPending()).single;
              if (operation == 'delete') {
                // Simulate a newer producer restoring the same identity while
                // the older deletion waits for its first server result.
                await h.restoreForNextEdit();
              }
              await h.replaceLocally(newerAction,
                  reuseLocalId: submitted.localId);
              newerState = await h.snapshot();
            };
            await expectLater(
                h.mutate(operation), throwsA(isA<RecordCreationRejected>()));
            expect(await h.snapshot(), newerState);
            expect((await h.catalogPending()).single.action, newerAction);
            expect((await h.store.listPending()).first.toJson(),
                _unrelated().toJson());
            await h.reopen();
            expect(await h.snapshot(), newerState);
            if (newerAction == 'update') {
              expect((await h.localRows()).single['name'], 'Newer');
              expect((await h.catalogPending()).single.data!['name'], 'Newer');
            } else {
              await h.expectDeleted();
            }
          });
        }

        test('$operation is committed to disk before its HTTP request',
            () async {
          await h.seedFor(operation);
          final reader = files.open(h.scope);
          final before = await h.snapshot(reader);
          h.beforeSend = (changes) async {
            await h.expectSaved(operation);
            expect(changes, hasLength(1));
            final durable = await h.snapshot(reader);
            expect(durable, await h.snapshot());
            expect(durable, isNot(before));
            final queued = (await h.catalogPending()).single;
            expect(changes.single, queued.toPushJson());
          };
          await h.mutate(operation);
          expect(await h.catalogPending(), isEmpty);
          expect((await h.store.listPending()).single.toJson(),
              _unrelated().toJson());
          final committed = await h.snapshot();
          await h.reopen();
          expect(await h.snapshot(), committed);
        });

        for (final failure in [
          'transport',
          '500',
          'malformed',
          'missing-receipt',
          'unknown-rejection'
        ]) {
          test(
              '$operation $failure retains durable work and retries the same identity',
              () async {
            await h.seedFor(operation);
            h.offline = failure == 'transport';
            h.status = failure == '500' ? 500 : 200;
            h.badReceipt = failure == 'malformed';
            h.missingReceipt = failure == 'missing-receipt';
            h.rejection = failure == 'unknown-rejection'
                ? 'unknown_catalog_failure'
                : null;
            await h.mutate(operation);
            await h.expectSaved(operation);
            final pending = (await h.catalogPending()).single;
            expect(pending.retryCount, greaterThan(0));
            expect(pending.lastError, isNotEmpty);
            expect(h.sent.single.single, pending.toPushJson());
            final durable = await h.snapshot();
            await h.reopen();
            expect(await h.snapshot(), durable);
            h.offline = false;
            h.status = 200;
            h.badReceipt = false;
            h.missingReceipt = false;
            h.rejection = null;
            final summary =
                await h.engine.pushPending(localIds: {pending.localId});
            expect(summary.rejected, 0);
            expect(await h.catalogPending(), isEmpty);
            expect(h.sent.last.single, pending.toPushJson());
            expect(h.serverRows.keys,
                operation == 'delete' ? isEmpty : [pending.entityId]);
          });
        }

        test(
            '$operation session change before commit restores A and leaves B alone',
            () async {
          await h.seedFor(operation, previousPending: true);
          final other = _Harness(type, files, _scope('b'));
          addTearDown(other.transport.close);
          await other.seedFor('update', previousPending: true);
          final beforeA = await h.snapshot();
          final beforeB = await other.snapshot();
          h.store.afterEnqueue = (_) async => h.active = false;
          await expectLater(h.mutate(operation), throwsStateError);
          expect(h.sent, isEmpty);
          expect(await h.snapshot(), beforeA);
          expect(await other.snapshot(), beforeB);
          await h.reopen();
          await other.reopen();
          expect(await h.snapshot(), beforeA);
          expect(await other.snapshot(), beforeB);
        });

        for (final lostResponse in [false, true]) {
          test(
              '$operation stale HTTP completion preserves old-account disk work, lost=$lostResponse',
              () async {
            await h.seedFor(operation);
            final other = _Harness(type, files, _scope('b'));
            addTearDown(other.transport.close);
            await other.seedFor('update', previousPending: true);
            final beforeB = await other.snapshot();
            final entered = Completer<void>();
            final release = Completer<void>();
            h.loseResponse = lostResponse;
            h.beforeSend = (_) async {
              entered.complete();
              await release.future.timeout(_deadline);
            };
            final writing = h.mutate(operation);
            final rejected = expectLater(writing, throwsStateError);
            late Map<String, Object?> durableA;
            try {
              await entered.future.timeout(_deadline);
              await h.expectSaved(operation);
              durableA = await h.snapshot();
              h.active = false;
            } finally {
              release.complete();
              await rejected.timeout(_deadline);
            }
            expect(await h.snapshot(), durableA);
            expect(await other.snapshot(), beforeB);
            await expectLater(h.mutate(operation), throwsStateError);
            expect(h.sent, hasLength(1));
            await h.reopen();
            await other.reopen();
            expect(await h.snapshot(), durableA);
            expect(await other.snapshot(), beforeB);
          });
        }

        for (final wrong in [
          'preferences',
          'connection',
          'scope',
          'unverified'
        ]) {
          test(
              '$operation rejects $wrong queue without writing either database',
              () async {
            await h.seedFor(operation, previousPending: true);
            final other = files.open(h.scope);
            final before = await h.snapshot();
            final SyncChangeStore invalid = switch (wrong) {
              'preferences' => SyncChangeStore.scoped(h.scope),
              'connection' => DriftSyncChangeStore(other, scope: h.scope),
              'scope' => DriftSyncChangeStore(h.db, scope: _scope('b')),
              _ => DriftSyncChangeStore(h.db,
                  scope: AccountStorageScope.unverified(backendUrl: _backend)),
            };
            await expectLater(() async {
              h.bindRepositories(queue: invalid);
              await h.mutate(operation);
            }, throwsStateError);
            expect(h.sent, isEmpty);
            expect(await h.snapshot(), before);
            expect(await h.snapshot(other), before);
            await h.reopen();
            expect(await h.snapshot(), before);
          });
        }
      }

      test(
          'lost committed create response reopens and acknowledges exactly once',
          () async {
        h.loseResponse = true;
        final created = (await h.mutate('create'))!;
        final id = created['id'] as String;
        expect(
            id,
            matches(RegExp(
                r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')));
        final pending = (await h.catalogPending()).single;
        expect(pending.entityId, id);
        expect(h.serverRows.keys, [id]);
        expect(h.serverMutations, 1);
        final durable = await h.snapshot();
        await h.reopen();
        expect(await h.snapshot(), durable);
        final summary = await h.engine.pushPending();
        expect(
            (summary.accepted, summary.skipped, summary.rejected), (0, 1, 0));
        expect(h.serverMutations, 1);
        expect(h.sent.map((batch) => batch.single['entity_id']), [id, id]);
        expect(await h.catalogPending(), isEmpty);
        expect((await h.localRows()).single['id'], id);
        expect((await h.localRows()).single['name'], 'New');
        await h.reopen();
        expect(await h.catalogPending(), isEmpty);
        expect((await h.localRows()).single['id'], id);
      });

      test('post-COMMIT driver failure retains the durable creation identity',
          () async {
        await h.seedFor('create');
        final reader = files.open(h.scope);
        await h.snapshot(reader);
        Map<String, Object?>? committed;
        h.store.afterEnqueue = (_) async {
          h.interceptor.after = () async {
            committed = await h.snapshot(reader);
            throw const FileSystemException('Failure after actual COMMIT');
          };
        };
        SavedRecordCreation? failure;
        try {
          await h.mutate('create');
          fail('Expected a saved creation outcome');
        } on SavedRecordCreation catch (error) {
          failure = error;
        }
        expect(committed, isNotNull);
        expect(await h.snapshot(), committed);
        expect(h.sent, isEmpty);
        final pending = (await h.catalogPending()).single;
        final record = failure.record;
        expect(record is Pet ? record.id : (record as UserTag).id,
            pending.entityId);
        expect((await h.localRows()).single['id'], pending.entityId);
        await h.reopen();
        expect(await h.snapshot(), committed);
        expect(
            (await h.engine.pushPending(localIds: {pending.localId})).accepted,
            1);
        expect(await h.catalogPending(), isEmpty);
        expect(h.serverRows.keys, [pending.entityId]);
        expect((await h.store.listPending()).single.toJson(),
            _unrelated().toJson());
      });

      for (final failure in [
        'acknowledgement',
        'retry bookkeeping',
        'internal HTTP error'
      ]) {
        test(
            'create $failure exposes SavedRecordCreation with its durable identity',
            () async {
          h.offline = failure == 'retry bookkeeping';
          if (failure == 'internal HTTP error') {
            h.beforeSend =
                (_) async => throw StateError('Internal bookkeeping error');
          } else {
            h.store.failReconciliation = true;
          }
          SavedRecordCreation? saved;
          try {
            await h.mutate('create');
            fail('Expected a saved creation outcome');
          } on SavedRecordCreation catch (error) {
            saved = error;
          }
          final outcome = saved;
          expect(outcome.cause, isA<StateError>());
          final id = type == 'pet'
              ? (outcome.record as Pet).id
              : (outcome.record as UserTag).id;
          expect((await h.localRows()).single['id'], id);
          expect((await h.catalogPending()).single.entityId, id);
          final durable = await h.snapshot();
          await h.reopen();
          expect(await h.snapshot(), durable);
          h.offline = false;
          h.beforeSend = null;
          await h.engine.pushPending();
          expect(h.serverRows.keys, [id]);
          expect(h.serverMutations, 1);
          expect(await h.catalogPending(), isEmpty);
        });
      }

      for (final operation in ['update', 'delete']) {
        test(
            '$operation bookkeeping error propagates while durable mutation survives',
            () async {
          await h.seedFor(operation);
          h.store.failReconciliation = true;
          await expectLater(h.mutate(operation), throwsStateError);
          await h.expectSaved(operation);
          final durable = await h.snapshot();
          await h.reopen();
          expect(await h.snapshot(), durable);
          final pending = (await h.catalogPending()).single;
          await h.engine.pushPending(localIds: {pending.localId});
          expect(await h.catalogPending(), isEmpty);
        });
      }

      test(
          'recreated wrappers serialize update, update and delete through HTTP acknowledgement',
          () async {
        await h.seedFor('update');
        final entered = Completer<void>();
        final release = Completer<void>();
        h.beforeSend = (_) async {
          if (h.sent.length == 1) {
            entered.complete();
            await release.future.timeout(_deadline);
          }
        };
        final first = h.mutate('update', name: 'First');
        final firstChecked = expectLater(first, completes);
        Future<void>? secondChecked;
        Future<void>? deleteChecked;
        try {
          await entered.future.timeout(_deadline);
          final firstState = await h.snapshot();
          h.bindRepositories();
          secondChecked =
              expectLater(h.mutate('update', name: 'Second'), completes);
          h.bindRepositories();
          deleteChecked = expectLater(h.mutate('delete'), completes);
          await Future<void>.delayed(Duration.zero);
          expect(h.sent, hasLength(1));
          expect(await h.snapshot(), firstState);
        } finally {
          release.complete();
          await Future.wait([
            firstChecked,
            if (secondChecked != null) secondChecked,
            if (deleteChecked != null) deleteChecked,
          ]).timeout(_deadline);
        }
        expect(h.sent.map((batch) => batch.single['action']),
            ['update', 'update', 'delete']);
        expect(h.sent[0].single['data']['name'], 'First');
        expect(h.sent[1].single['data']['name'], 'Second');
        expect(
            h.sent.map((batch) => batch.single['entity_id']).toSet(), {h.id});
        expect(await h.catalogPending(), isEmpty);
        expect(h.serverRows, isEmpty);
        await h.expectDeleted();
        final committed = await h.snapshot();
        await h.reopen();
        expect(await h.snapshot(), committed);
      });

      for (final operation in _operations) {
        test(
            '$operation reserves the existing push gate before preparing local work',
            () async {
          await h.seedFor(operation, previousPending: true);
          final before = await h.snapshot();
          final entered = Completer<void>();
          final release = Completer<void>();
          final background = h.engine.withPushLock((push) async {
            entered.complete();
            await release.future.timeout(_deadline);
            expect(await h.snapshot(), before);
          });
          await entered.future.timeout(_deadline);
          h.rejection = type == 'pet'
              ? 'invalid_pet_payload'
              : 'invalid_user_tag_payload';
          final rejected =
              expectLater(h.mutate(operation), throwsA(isA<ApiException>()));
          try {
            await Future<void>.delayed(Duration.zero);
            expect(await h.snapshot(), before);
            expect(h.sent, isEmpty);
          } finally {
            release.complete();
            await background.timeout(_deadline);
            await rejected.timeout(_deadline);
          }
          expect(await h.snapshot(), before);
        });
      }

      for (final newerAction in ['update', 'delete']) {
        test(
            'older HTTP acknowledgement cannot clear newer $newerAction with reused local ID',
            () async {
          h.offline = true;
          await h.mutate('create');
          final older = (await h.catalogPending()).single;
          h.offline = false;
          final entered = Completer<void>();
          final release = Completer<void>();
          h.beforeSend = (_) async {
            entered.complete();
            await release.future.timeout(_deadline);
          };
          final pushing = h.engine.pushPending();
          final pushed = expectLater(pushing, completes);
          late Map<String, Object?> newerState;
          try {
            await entered.future.timeout(_deadline);
            // A different producer can enqueue while SyncEngine awaits HTTP.
            await h.replaceLocally(newerAction, reuseLocalId: older.localId);
            newerState = await h.snapshot();
            final newer = (await h.catalogPending()).single;
            expect(newer.localId, older.localId);
            expect(newer.toPushJson(), isNot(older.toPushJson()));
          } finally {
            release.complete();
            await pushed.timeout(_deadline);
          }
          expect(await h.snapshot(), newerState);
          await h.reopen();
          expect(await h.snapshot(), newerState);
          h.beforeSend = null;
          await h.engine.pushPending();
          expect(await h.catalogPending(), isEmpty);
          if (newerAction == 'delete') {
            await h.expectDeleted();
            expect(h.serverRows, isEmpty);
          } else {
            expect((await h.localRows()).single['name'], 'Newer');
            expect(h.serverRows[h.id]!['name'], 'Newer');
          }
        });
      }

      test(
          'account files keep identical entity IDs and pending versions isolated',
          () async {
        final other = _Harness(type, files, _scope('b'));
        addTearDown(other.transport.close);
        await h.seedFor('update', previousPending: true);
        await other.seedFor('update', previousPending: true);
        h.offline = true;
        other.offline = true;
        await h.mutate('update', name: 'Account A');
        await other.mutate('update', name: 'Account B');
        expect(h.id, other.id);
        expect(h.scope.databaseFileName, isNot(other.scope.databaseFileName));
        final beforeA = await h.snapshot();
        final beforeB = await other.snapshot();
        await h.reopen();
        await other.reopen();
        expect(await h.snapshot(), beforeA);
        expect(await other.snapshot(), beforeB);
        expect((await h.localRows()).single['name'], 'Account A');
        expect((await other.localRows()).single['name'], 'Account B');
        expect((await h.catalogPending()).single.data!['name'], 'Account A');
        expect(
            (await other.catalogPending()).single.data!['name'], 'Account B');
        h.offline = false;
        await h.engine
            .pushPending(localIds: {(await h.catalogPending()).single.localId});
        expect(await h.catalogPending(), isEmpty);
        expect(await other.snapshot(), beforeB);
      });
    });
  }
}

AccountStorageScope _scope(String user) =>
    AccountStorageScope.account(backendUrl: _backend, userId: user);

PendingSyncChange _unrelated() => PendingSyncChange(
    localId: 'unrelated-event',
    entityType: 'event',
    entityId: 'unrelated-event',
    action: 'update',
    updatedAt: DateTime.utc(2026, 11, 5, 0, 0, 0, 123, 456),
    data: const {'description': 'Keep this pending'},
    retryCount: 4,
    lastError: 'Previous outage',
    deviceId: 'other-device');

class _Harness {
  _Harness(this.type, this.files, this.scope) {
    transport = MockClient(_send);
    api = ApiClient(
        baseUrl: scope.backendUrl,
        httpClient: transport,
        tokenProvider: () async => 'token-${scope.userId}');
    bind();
  }

  final String type;
  final _Files files;
  final AccountStorageScope scope;
  final interceptor = _CommitInterceptor();
  late AppDatabase db;
  late _Queue store;
  late DriftPetRepository petLocal;
  late DriftUserTagRepository tagLocal;
  late SyncingPetRepository pet;
  late SyncingUserTagRepository tag;
  late final MockClient transport;
  late final ApiClient api;
  final sent = <List<Map<String, dynamic>>>[];
  final serverRows = <String, Map<String, dynamic>>{};
  final _receipts = <String>{};
  int serverMutations = 0;
  int status = 200;
  String id = 'existing';
  bool active = true;
  bool offline = false;
  bool loseResponse = false;
  bool badReceipt = false;
  bool missingReceipt = false;
  bool seededPendingCreate = false;
  String? rejection;
  Future<void> Function(List<Map<String, dynamic>>)? beforeSend;

  SyncEngine get engine =>
      SyncEngine(apiClient: api, store: store, isCurrentSession: () => active);

  void bind() {
    db = files.open(scope, interceptor: interceptor);
    store = _Queue(db, scope: scope);
    petLocal = DriftPetRepository(db);
    tagLocal = DriftUserTagRepository(db);
    bindRepositories();
  }

  void bindRepositories({SyncChangeStore? queue}) {
    pet = SyncingPetRepository(
        local: petLocal,
        database: db,
        remote: ApiPetRepository(api),
        changeStore: queue ?? store,
        hasRemoteSession: () async => true,
        isCurrentSession: () => active);
    tag = SyncingUserTagRepository(
        local: tagLocal,
        remote: ApiUserTagRepository(api),
        changeStore: queue ?? store,
        hasRemoteSession: () async => true,
        isCurrentSession: () => active);
  }

  Future<void> reopen() async {
    await files.close(db);
    bind();
  }

  Future<void> seedFor(String operation, {bool previousPending = false}) async {
    seededPendingCreate = previousPending && operation != 'create';
    await store.enqueue(_unrelated());
    if (operation == 'create') return;
    final data = <String, dynamic>{
      'id': id,
      'user_id': scope.userId,
      'name': 'Original',
      'type': 'parrot',
      'species': 'budgerigar',
      'notes': 'Original notes',
      'personality_tags': ['curious'],
      'scope': 'event',
      'normalized_name': 'original',
      'icon': 'heart',
      'color': '#123456',
      'sort': 7,
      'enabled': false,
      'version': 3,
      'created_at': '2026-11-05T00:00:00.123456Z',
      'updated_at': '2026-11-05T00:00:01.654321Z',
    };
    if (type == 'pet') {
      await petLocal.upsertPet(Pet.fromJson(data));
    } else {
      await tagLocal.upsertTag(UserTag.fromJson(data));
    }
    if (previousPending) {
      final previous = await localChange('create');
      await store.enqueue(previous.copyWith(
          retryCount: 3,
          lastError: 'Original retry error',
          deviceId: 'native-a'));
    }
  }

  Future<Map<String, dynamic>?> mutate(String action,
      {String name = 'New'}) async {
    if (type == 'pet') {
      final draft = PetDraft(
          name: name,
          type: 'parrot',
          notes: 'Draft notes',
          personalityTags: const ['calm'],
          habitTags: const ['training']);
      if (action == 'delete') {
        await pet.deletePet(id);
        return null;
      }
      final saved = action == 'create'
          ? await pet.createPet(draft)
          : await pet.updatePet(id, draft);
      id = saved.id;
      return saved.toJson();
    }
    final draft = UserTagDraft(
        scope: UserTagScope.photo,
        name: name,
        icon: 'star',
        color: '#abcdef',
        sort: 19,
        enabled: true);
    if (action == 'delete') {
      await tag.deleteTag(id);
      return null;
    }
    final saved = action == 'create'
        ? await tag.createTag(draft)
        : await tag.updateTag(id, draft);
    id = saved.id;
    return saved.toJson();
  }

  Future<List<Map<String, dynamic>>> localRows() async => type == 'pet'
      ? (await petLocal.listPets())
          .map((row) => petSyncChange(pet: row, action: 'update').data!)
          .toList()
      : (await tagLocal.listTags(includeDeleted: true))
          .map((row) => row.toJson())
          .toList();

  Future<List<PendingSyncChange>> catalogPending() async =>
      (await store.listPending())
          .where((change) => change.entityType == type)
          .toList();

  Future<PendingSyncChange> localChange(String action) async => type == 'pet'
      ? petSyncChange(pet: (await petLocal.getPet(id))!, action: action)
      : userTagSyncChange(tag: (await tagLocal.getTag(id))!, action: action);

  Future<void> restoreForNextEdit() async {
    final now = DateTime.now().toUtc();
    if (type == 'pet') {
      await petLocal.upsertPet(Pet(
          id: id,
          name: 'Restored',
          type: 'parrot',
          createdAt: now,
          updatedAt: now));
    } else {
      await tagLocal.upsertTag(UserTag(
          id: id,
          userId: scope.userId!,
          scope: UserTagScope.photo,
          name: 'Restored',
          normalizedName: 'restored',
          createdAt: now,
          updatedAt: now));
    }
  }

  Future<void> replaceLocally(String action, {required String reuseLocalId}) =>
      db.transaction(() async {
        late PendingSyncChange change;
        if (action == 'delete') {
          if (type == 'pet') {
            await petLocal.evictPet(id);
            change = tombstoneSyncChange(entityType: type, entityId: id);
          } else {
            await tagLocal.deleteTag(id);
            change = await localChange('delete');
          }
        } else {
          if (type == 'pet') {
            // Simulate a legacy/external producer that bypasses current write
            // guards. A stale receipt must still preserve these newer bytes.
            await (db.update(db.petRows)..where((row) => row.id.equals(id)))
                .write(PetRowsCompanion(
                    name: const Value('Newer'),
                    updatedAt: Value(DateTime.now())));
          } else {
            await tagLocal.updateTag(id,
                const UserTagDraft(scope: UserTagScope.photo, name: 'Newer'));
          }
          change = await localChange('update');
        }
        final newer = change.copyWith(localId: reuseLocalId);
        if (type == 'pet') {
          await (db.delete(db.syncOutboxRows)
                ..where((row) =>
                    row.entityType.equals(type) & row.entityId.equals(id)))
              .go();
          await db.into(db.syncOutboxRows).insert(
              SyncOutboxRowsCompanion.insert(
                  localId: newer.localId,
                  entityType: newer.entityType,
                  entityId: newer.entityId,
                  snapshotJson: jsonEncode(newer.toJson())));
        } else {
          await store.enqueue(newer);
        }
      });

  Future<void> expectSaved(String operation,
      {PendingSyncChange? change}) async {
    final pending = change ?? (await catalogPending()).single;
    expect(pending.entityType, type);
    expect(pending.action,
        operation == 'update' && seededPendingCreate ? 'create' : operation);
    if (operation == 'delete') {
      expect(pending.entityId, id);
      expect(pending.data, isNull);
      await expectDeleted();
      return;
    }
    final row = (await localRows()).single;
    expect(row['id'], pending.entityId);
    expect(row['name'], 'New');
    expect(pending.data!['id'], pending.entityId);
    expect(pending.data!['name'], 'New');
    expect(pending.data!['updated_at'], row['updated_at']);
    if (type == 'pet') {
      expect(pending.data!['notes'], 'Draft notes');
      expect(pending.data!['personality_tags'], ['calm']);
      expect(pending.data!['habit_tags'], ['training']);
    } else {
      expect(pending.data!['scope'], 'photo');
      expect(pending.data!['icon'], 'star');
      expect(pending.data!['color'], '#abcdef');
      expect(pending.data!['sort'], 19);
      expect(pending.data!['enabled'], isTrue);
      expect(pending.data!['deleted_at'], isNull);
    }
  }

  Future<void> expectDeleted() async {
    final rows = await localRows();
    if (type == 'pet') {
      expect(rows, isEmpty);
    } else {
      expect(rows.single['id'], id);
      expect(rows.single['deleted_at'], isNotNull);
      expect(rows.single['enabled'], isFalse);
      expect(await tagLocal.listTags(), isEmpty);
    }
  }

  Future<Map<String, Object?>> snapshot([AppDatabase? connection]) async {
    final database = connection ?? db;
    const serializer =
        ValueSerializer.defaults(serializeDateTimeValuesAsString: true);
    return {
      'pets': [
        for (final row in await database.select(database.petRows).get())
          row.toJson(serializer: serializer)
      ],
      'tags': [
        for (final row in await database.select(database.userTagRows).get())
          row.toJson(serializer: serializer)
      ],
      'queue': [
        for (final row in await (database.select(database.syncOutboxRows)
              ..orderBy([(row) => OrderingTerm.asc(row.sequence)]))
            .get())
          jsonDecode(row.snapshotJson)
      ],
      'scope': [
        for (final row
            in await database.select(database.syncOutboxStates).get())
          row.toJson()
      ],
    };
  }

  Future<http.Response> _send(http.Request request) async {
    expect(request.method, 'POST');
    expect(request.url.path, '/api/v1/sync/push');
    expect(request.headers['Authorization'], 'Bearer token-${scope.userId}');
    final body = jsonDecode(request.body) as Map<String, dynamic>;
    final changes = (body['changes'] as List<dynamic>)
        .map((value) => Map<String, dynamic>.from(value as Map))
        .toList();
    sent.add(changes);
    await beforeSend?.call(changes);
    if (offline) throw http.ClientException('Controlled transport outage');
    if (status != 200) return http.Response('{"detail":"rejected"}', status);
    final results = <Map<String, dynamic>>[];
    for (final change in changes) {
      final identity = change['entity_id'] as String;
      final fingerprint = jsonEncode(change);
      final repeated = _receipts.contains(fingerprint);
      if (rejection == null && !repeated) {
        _receipts.add(fingerprint);
        serverMutations++;
        if (change['action'] == 'delete') {
          serverRows.remove(identity);
        } else {
          serverRows[identity] =
              Map<String, dynamic>.from(change['data'] as Map);
        }
      }
      results.add({
        'entity_type': change['entity_type'],
        'entity_id': identity,
        'status': rejection != null
            ? 'rejected'
            : repeated
                ? 'skipped'
                : 'accepted',
        if (rejection != null) 'reason': rejection,
        'effective_updated_at': change['updated_at'],
      });
    }
    if (loseResponse) {
      loseResponse = false;
      throw http.ClientException('Committed response was lost');
    }
    return http.Response(
        badReceipt
            ? 'not-json'
            : jsonEncode({
                'results': missingReceipt ? [] : results,
              }),
        200);
  }
}

class _Queue extends DriftSyncChangeStore {
  _Queue(super.database, {required super.scope});
  Future<void> Function(PendingSyncChange)? afterEnqueue;
  bool failReconciliation = false;

  @override
  Future<void> enqueue(PendingSyncChange change,
      {bool Function()? isCurrentSession}) async {
    await super.enqueue(change, isCurrentSession: isCurrentSession);
    await afterEnqueue?.call(change);
  }

  @override
  Future<void> reconcilePush({
    required List<PendingSyncChange> submitted,
    Set<String> acknowledgedLocalIds = const {},
    Map<String, DateTime> acknowledgedVersions = const {},
    Map<String, String> retryErrors = const {},
    bool Function()? isCurrentSession,
  }) async {
    if (failReconciliation) throw StateError('Controlled bookkeeping failure');
    await super.reconcilePush(
        submitted: submitted,
        acknowledgedLocalIds: acknowledgedLocalIds,
        acknowledgedVersions: acknowledgedVersions,
        retryErrors: retryErrors,
        isCurrentSession: isCurrentSession);
  }
}

class _CommitInterceptor extends QueryInterceptor {
  bool failNext = false;
  Future<void> Function()? after;

  @override
  Future<void> commitTransaction(TransactionExecutor inner) async {
    if (failNext) {
      failNext = false;
      throw StateError('Controlled catalog commit failure');
    }
    await super.commitTransaction(inner);
    final callback = after;
    after = null;
    await callback?.call();
  }
}

class _Files {
  _Files(this.directory);
  final Directory directory;
  final Set<AppDatabase> _open = {};

  AppDatabase open(AccountStorageScope scope,
      {_CommitInterceptor? interceptor}) {
    final executor =
        NativeDatabase(File('${directory.path}/${scope.databaseFileName}'));
    final database = AppDatabase(
        interceptor == null ? executor : executor.interceptWith(interceptor));
    _open.add(database);
    return database;
  }

  Future<void> close(AppDatabase database) async {
    if (_open.remove(database)) await database.close();
  }

  Future<void> dispose() async {
    for (final database in _open.toList()) {
      await close(database);
    }
    await directory.delete(recursive: true);
  }
}
