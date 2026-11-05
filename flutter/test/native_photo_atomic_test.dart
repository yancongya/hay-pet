import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/photo.dart';
import 'package:haypet_mobile/models/saved_record_creation.dart';
import 'package:haypet_mobile/models/sync_change.dart';
import 'package:haypet_mobile/providers/account_storage_providers.dart';
import 'package:haypet_mobile/providers/database_providers.dart';
import 'package:haypet_mobile/providers/photo_providers.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/repositories/api_photo_repository.dart';
import 'package:haypet_mobile/repositories/drift_photo_repository.dart';
import 'package:haypet_mobile/repositories/photo_repository.dart';
import 'package:haypet_mobile/repositories/photo_repository_provider_io.dart'
    as photo_io;
import 'package:haypet_mobile/repositories/syncing_photo_repository.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/drift_sync_change_store.dart';
import 'package:haypet_mobile/services/record_creation_sync.dart';
import 'package:haypet_mobile/services/sync_change_builder.dart';
import 'package:haypet_mobile/services/sync_change_store.dart';
import 'package:haypet_mobile/services/sync_engine.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _backend = 'https://photo-atomic.test/api/v1';
const _petId = 'pet';
const _deadline = Duration(seconds: 10);
const _actions = ['create', 'update', 'delete'];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // These cases deliberately open separate SQLite connections and accounts.
  final previousWarning = driftRuntimeOptions.dontWarnAboutMultipleDatabases;
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);
  tearDownAll(() =>
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = previousWarning);
  late _Harness h;

  setUp(() async {
    // Preferences are only the empty legacy-migration input, never the outbox.
    SharedPreferences.setMockInitialValues({});
    h = await _Harness.open('account-a');
  });
  tearDown(() => h.close());

  for (final action in _actions) {
    group('atomic $action', () {
      for (final boundary in ['row', 'enqueue', 'commit']) {
        test('$boundary failure restores both rows and prior pending snapshots',
            () async {
          final target = await h.prepare(action);
          final before = await _snapshot(h.database);
          final error = StateError('Controlled $action $boundary failure');
          h.available = true;
          switch (boundary) {
            case 'row':
              h.local.afterWrite = () async => throw error;
            case 'enqueue':
              h.store.afterEnqueue = (_) async => throw error;
            case 'commit':
              h.store.afterEnqueue = (_) async {
                h.commits.before = () async => throw error;
              };
          }

          await expectLater(h.mutate(action, target), throwsA(same(error)));

          expect(await _snapshot(h.database), before);
          expect(h.requests, isEmpty);
          await h.reopen();
          expect(await _snapshot(h.database), before);
          expect((await h.store.listPending()).map((item) => item.toJson()),
              before['pending']);
          expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
        });
      }

      test('offline row and complete pending snapshot survive file reopen',
          () async {
        final target = await h.prepare(action, pendingTarget: false);
        final oldPending = (await h.store.listPending()).single.toJson();
        if (action == 'create') {
          await h.createPending(target);
        } else {
          await h.mutate(action, target);
        }
        await _expectMutation(h.database, target, action);
        final after = await _snapshot(h.database);
        expect((await h.store.listPending()).first.toJson(), oldPending);

        await h.reopen();

        expect(await _snapshot(h.database), after);
        await _expectMutation(h.database, target, action);
        expect((await h.store.listPending()).first.toJson(), oldPending);
        expect(h.requests, isEmpty);
      });

      for (final boundary in ['row', 'enqueue']) {
        test('session change after $boundary rolls back before commit',
            () async {
          final target = await h.prepare(action);
          final before = await _snapshot(h.database);
          h.available = true;
          if (boundary == 'row') {
            h.local.afterWrite = () async {
              h.active = false;
            };
          } else {
            h.store.afterEnqueue = (_) async {
              h.active = false;
            };
          }

          await expectLater(h.mutate(action, target), throwsStateError);

          expect(await _snapshot(h.database), before);
          expect(h.requests, isEmpty);
          await h.reopen();
          expect(await _snapshot(h.database), before);
        });
      }

      test('session change after commit keeps A durable and B untouched',
          () async {
        final target = await h.prepare(action);
        final other = await _Harness.open('account-b');
        addTearDown(other.close);
        await other.createPending(target.copyWith(name: 'Account B'));
        final beforeB = await _snapshot(other.database);
        h.available = true;
        h.store.afterEnqueue = (_) async {
          h.commits.after = () async {
            h.active = false;
          };
        };

        await expectLater(h.mutate(action, target), throwsStateError);

        await _expectMutation(h.database, target, action);
        expect(await _snapshot(other.database), beforeB);
        expect(h.requests, isEmpty);
        final afterA = await _snapshot(h.database);
        await h.reopen();
        await other.reopen();
        expect(await _snapshot(h.database), afterA);
        expect(await _snapshot(other.database), beforeB);
        h.active = true;
        h.available = false;
        expect((await h.repository.listPhotos(_petId)).map((photo) => photo.id),
            action == 'delete' ? ['unrelated'] : contains(target.id));
      });

      for (final rollback in [false, true]) {
        test(
            'independent reader sees neither uncommitted write, '
            'rollback=$rollback', () async {
          final target = await h.prepare(action);
          final reader = AppDatabase(NativeDatabase(h.file));
          addTearDown(reader.close);
          final before = await _snapshot(reader);
          final entered = Completer<void>();
          final release = Completer<void>();
          final error = StateError('Controlled uncommitted rollback');
          h.store.afterEnqueue = (_) async {
            await _expectMutation(h.database, target, action);
            entered.complete();
            await release.future;
            if (rollback) throw error;
          };
          final completion = expectLater(
              h.mutate(action, target),
              rollback
                  ? throwsA(same(error))
                  : action == 'create'
                      ? throwsA(isA<SavedRecordCreation<PetPhoto>>())
                      : completes);
          try {
            await entered.future.timeout(_deadline);
            // Store.listPending starts an immediate transaction. Raw selects
            // on an independent connection observe only committed SQLite data.
            expect(await _snapshot(reader).timeout(_deadline), before);
            expect(h.requests, isEmpty);
          } finally {
            release.complete();
            await completion.timeout(_deadline);
          }
          if (rollback) {
            expect(await _snapshot(reader), before);
          } else {
            await _expectMutation(reader, target, action);
          }
          final expected = await _snapshot(reader);
          await h.reopen();
          expect(await _snapshot(h.database), expected);
        });
      }
    });
  }

  group('durable creation transport', () {
    test('post-COMMIT storage callback failure returns the saved creation ID',
        () async {
      await h.createPending(_photo(id: 'unrelated', name: 'Keep pending'));
      final oldPending = (await h.store.listPending()).single.toJson();
      final reader = AppDatabase(NativeDatabase(h.file));
      addTearDown(reader.close);
      await _snapshot(reader);
      h.available = true;
      const storageError =
          FileSystemException('Controlled post-COMMIT failure');
      Map<String, Object>? committedSnapshot;
      h.store.afterEnqueue = (_) async {
        h.commits.after = () async {
          // The real executor has completed COMMIT before this callback runs.
          committedSnapshot = await _snapshot(reader);
          throw storageError;
        };
      };
      final draft = _photo(id: '');
      Object? failure;

      try {
        await h.repository.createPhoto(_petId, draft);
      } catch (error) {
        failure = error;
      }

      expect(h.active, isTrue);
      expect(committedSnapshot, isNotNull);
      expect(await _snapshot(reader), committedSnapshot);
      final pending = (await _pending(reader))
          .where((change) => change.entityId != 'unrelated')
          .single;
      expect(pending.entityId, isNotEmpty);
      expect(pending.action, 'create');
      final expected = draft.copyWith(id: pending.entityId);
      await _expectMutation(reader, expected, 'create');
      expect((await _pending(reader)).first.toJson(), oldPending);
      expect(h.requests, isEmpty);
      await h.reopen();
      expect(await _snapshot(h.database), committedSnapshot);

      expect(failure, isA<SavedRecordCreation<PetPhoto>>());
      final saved = failure as SavedRecordCreation<PetPhoto>;
      expect(_data(saved.record), _data(expected));
      expect(saved.toString(), SavedRecordCreation.warning);
      final retry = await h.engine.pushPending(localIds: {pending.localId});
      expect(retry.accepted, 1);
      expect(_submitted(h.requests.single).single, pending.toPushJson());
      expect((await h.store.listPending()).single.toJson(), oldPending);
      expect(_data((await h.local.getPhoto(_petId, saved.record.id))!),
          _data(saved.record));
    });

    for (final source in ['manual', 'course']) {
      for (final suppliedId in ['', 'caller-stable-id']) {
        test('$source commits a stable ID before first HTTP, id=$suppliedId',
            () async {
          await h.createPending(_photo(id: 'unrelated', name: 'Keep pending'));
          final oldPending = (await h.store.listPending()).single.toJson();
          final draft = _photo(id: suppliedId, source: source);
          h.available = true;
          final held = h.holdRequest();
          final creation = h.repository.createPhoto(_petId, draft);
          final completion = expectLater(creation, completes);
          PetPhoto? durable;
          try {
            final request = await held.started.future.timeout(_deadline);
            expect(request.method, 'POST');
            expect(request.url.path, '/api/v1/sync/push');
            expect(request.headers['Authorization'], 'Bearer account-a');
            final submitted = _submitted(request).single;
            expect(submitted['entity_type'], 'photo');
            expect(submitted['action'], 'create');
            final id = submitted['entity_id'] as String;
            expect(id, isNotEmpty);
            if (suppliedId.isNotEmpty) expect(id, suppliedId);
            final reader = AppDatabase(NativeDatabase(h.file));
            try {
              durable = await DriftPhotoRepository(reader).getPhoto(_petId, id);
              expect(durable, isNotNull);
              final stored = durable!;
              expect(_data(stored), _data(draft.copyWith(id: id)));
              final pending = await _pending(reader);
              expect(pending, hasLength(2));
              expect(pending.first.toJson(), oldPending);
              expect(pending.last.toPushJson(), submitted);
              expect(pending.last.data, _data(stored));
            } finally {
              await reader.close();
            }
          } finally {
            held.accept();
            await completion.timeout(_deadline);
          }
          final saved = durable;
          expect((await creation).id, saved.id);
          expect(h.requests, hasLength(1));
          expect((await h.store.listPending()).single.toJson(), oldPending);
          await h.reopen();
          expect(
              _data((await h.local.getPhoto(_petId, saved.id))!), _data(saved));
          expect((await h.store.listPending()).single.toJson(), oldPending);
        });
      }
    }

    for (final failure in [
      'transport',
      'socket',
      'timeout',
      'http-500',
      'malformed-receipt',
      'receipt-storage',
    ]) {
      test('$failure returns saved warning and retries the same durable ID',
          () async {
        h.available = true;
        final storageError = StateError('Controlled receipt storage failure');
        h.reply = (request) async {
          switch (failure) {
            case 'transport':
              throw http.ClientException('Response lost after submission');
            case 'socket':
              throw const SocketException('Connection lost');
            case 'timeout':
              throw TimeoutException('Response timed out');
            case 'http-500':
              return http.Response('{"detail":"Unavailable"}', 500);
            case 'malformed-receipt':
              return http.Response('not-json', 200);
            default:
              h.commits.before = () async => throw storageError;
              return _accepted(request);
          }
        };
        final outcome = await recoverSavedRecord<PetPhoto>(
            () => h.repository.createPhoto(_petId, _photo(id: '')));

        expect(outcome.warning, SavedRecordCreation.warning);
        expect(outcome.record.id, isNotEmpty);
        final submitted = _submitted(h.requests.single).single;
        final pending = (await h.store.listPending()).single;
        expect(submitted['entity_id'], outcome.record.id);
        expect(pending.toPushJson(), submitted);
        expect(_data((await h.local.getPhoto(_petId, outcome.record.id))!),
            _data(outcome.record));
        final before = await _snapshot(h.database);
        await h.reopen();
        expect(await _snapshot(h.database), before);
        h.reply = h.respond;

        final retried = await h.engine.pushPending();

        expect(retried.rejected, 0);
        expect(retried.accepted, 1);
        expect(_submitted(h.requests.last).single, submitted);
        expect(h.requests.map((request) => request.url.path),
            ['/api/v1/sync/push', '/api/v1/sync/push']);
        expect(await h.store.listPending(), isEmpty);
        expect((await h.local.listPhotos(_petId)).single.id, outcome.record.id);
      });
    }

    for (final status in [401, 403, 422]) {
      test('definitive HTTP $status removes only the rejected new creation',
          () async {
        await h.createPending(_photo(id: 'unrelated', name: 'Keep pending'));
        final before = await _snapshot(h.database);
        h.available = true;
        h.reply = (_) async => http.Response('{"detail":"Rejected"}', status);

        await expectLater(
            h.repository.createPhoto(_petId, _photo()),
            throwsA(isA<ApiException>()
                .having((error) => error.statusCode, 'status', status)));

        expect(await _snapshot(h.database), before);
        await h.reopen();
        expect(await _snapshot(h.database), before);
      });
    }

    for (final parentAction in ['create', 'update']) {
      for (final failure in [
        'http-401',
        'http-403',
        'http-422',
        'http-503',
        'lost-response',
        'malformed-receipt',
      ]) {
        test(
            'pending pet $parentAction $failure preserves an unsubmitted '
            'photo creation across reopen', () async {
          final parent = PendingSyncChange(
              localId: 'pet:$_petId:$parentAction:1',
              entityType: 'pet',
              entityId: _petId,
              action: parentAction,
              updatedAt: DateTime.utc(2026, 11, 5),
              data: const {'id': _petId, 'name': 'Pending pet', 'species': ''});
          await h.store.enqueue(parent);
          final draft = _photo(id: '');
          PendingSyncChange? childBeforeSend;
          PetPhoto? photoBeforeSend;
          h.available = true;
          h.reply = (request) async {
            if (childBeforeSend == null) {
              final child = (await h.store.listPending())
                  .where((change) => change.entityType == 'photo')
                  .single;
              childBeforeSend = child;
              photoBeforeSend = await h.local.getPhoto(_petId, child.entityId);
            }
            switch (failure) {
              case 'http-401':
                return http.Response('{"detail":"Unauthorized"}', 401);
              case 'http-403':
                return http.Response('{"detail":"Forbidden"}', 403);
              case 'http-422':
                return http.Response('{"detail":"Invalid parent"}', 422);
              case 'http-503':
                return http.Response('{"detail":"Unavailable"}', 503);
              case 'lost-response':
                await h.respond(request);
                throw http.ClientException('Parent response lost');
              default:
                return http.Response('{"results":[true]}', 200);
            }
          };
          PetPhoto? created;
          String? warning;
          Object? creationError;
          try {
            final outcome = await recoverSavedRecord<PetPhoto>(
                () => h.repository.createPhoto(_petId, draft));
            created = outcome.record;
            warning = outcome.warning;
          } catch (error) {
            creationError = error;
          }

          expect(h.requests, hasLength(1));
          final request = h.requests.single;
          expect(request.method, 'POST');
          expect(request.url.path, '/api/v1/sync/push');
          expect(_submitted(request), [parent.toPushJson()]);
          expect(childBeforeSend, isNotNull);
          expect(photoBeforeSend, isNotNull);
          final attempted = childBeforeSend!;
          final expectedPhoto = _data(draft.copyWith(id: attempted.entityId));
          expect(attempted.entityId, isNotEmpty);
          expect(attempted.action, 'create');
          expect(attempted.data, expectedPhoto);
          expect(_data(photoBeforeSend!), expectedPhoto);
          expect(attempted.retryCount, 0);
          expect(attempted.lastError, isNull);

          final after = await _snapshot(h.database);
          final photosAfter = await h.local.listPhotos(_petId);
          final pendingAfter = await h.store.listPending();
          await h.reopen();
          expect(await _snapshot(h.database), after);
          expect(photosAfter.map(_data), [expectedPhoto]);
          expect(
              (await h.local.listPhotos(_petId)).map(_data), [expectedPhoto]);
          for (final queue in [pendingAfter, await h.store.listPending()]) {
            expect(queue, hasLength(2));
            final child =
                queue.where((change) => change.entityType == 'photo').single;
            expect(child.toJson(), attempted.toJson());
            expect(child.retryCount, 0);
            expect(child.lastError, attempted.lastError);
          }
          expect(creationError, isNull);
          expect(created?.id, attempted.entityId);
          expect(warning, SavedRecordCreation.warning);
          expect(h.requests, hasLength(1));
        });
      }
    }

    for (final reason in [
      'invalid_photo_payload',
      'photo_not_found',
      'photo_identity_mismatch',
      'photo_url_not_syncable',
      'photo_storage_key_mismatch',
      'photo_media_not_found',
      'photo_not_record_attachment',
      'photo_canonical_id_mismatch',
      'photo_deleted',
    ]) {
      test('definitive photo receipt $reason rolls back only the new creation',
          () async {
        await h.createPending(_photo(id: 'unrelated', name: 'Keep pending'));
        final before = await _snapshot(h.database);
        h.available = true;
        h.reply = (request) async => _rejected(request, reason);

        await expectLater(
            h.repository.createPhoto(_petId, _photo()),
            throwsA(isA<RecordCreationRejected>()
                .having((error) => error.reason, 'reason', reason)
                .having((error) => error.isDefinitive, 'definitive', isTrue)));

        expect(h.requests.single.url.path, '/api/v1/sync/push');
        expect(_submitted(h.requests.single).single['entity_id'], 'target');
        expect(await _snapshot(h.database), before);
        await h.reopen();
        expect(await _snapshot(h.database), before);
      });
    }

    test('photo_projection_missing receipt keeps a saved pending creation',
        () async {
      await h.createPending(_photo(id: 'unrelated', name: 'Keep pending'));
      final oldPending = (await h.store.listPending()).single.toJson();
      h.available = true;
      h.reply =
          (request) async => _rejected(request, 'photo_projection_missing');
      Object? failure;

      try {
        await h.repository.createPhoto(_petId, _photo(id: ''));
      } catch (error) {
        failure = error;
      }

      expect(
          failure,
          isA<SavedRecordCreation<PetPhoto>>().having(
              (saved) => saved.cause,
              'cause',
              isA<RecordCreationRejected>()
                  .having((error) => error.reason, 'reason',
                      'photo_projection_missing')
                  .having(
                      (error) => error.isDefinitive, 'definitive', isFalse)));
      final saved = failure as SavedRecordCreation<PetPhoto>;
      final pending = (await h.store.listPending()).last;
      final submitted = _submitted(h.requests.single).single;
      expect(saved.record.id, isNotEmpty);
      expect(pending.entityId, saved.record.id);
      expect(pending.toPushJson(), submitted);
      expect(pending.retryCount, 1);
      expect(pending.lastError, 'photo_projection_missing');
      await _expectMutation(h.database, saved.record, 'create');
      final before = await _snapshot(h.database);
      await h.reopen();
      expect(await _snapshot(h.database), before);

      final retry = await h.engine.pushPending(localIds: {pending.localId});

      expect(retry.rejected, 1);
      expect(retry.accepted, 0);
      expect(_submitted(h.requests.last).single, submitted);
      final retained = await h.store.listPending();
      expect(retained, hasLength(2));
      expect(retained.first.toJson(), oldPending);
      expect(retained.last.entityId, saved.record.id);
      expect(retained.last.retryCount, 2);
      await _expectMutation(h.database, saved.record, 'create');
    });
  });

  group('pending coalescing', () {
    for (final action in ['update', 'delete']) {
      test('create then $action keeps its ID and bypasses premature REST',
          () async {
        final created = await h.createPending(_photo()
            .copyWith(createdAt: DateTime.utc(2099, 1, 1, 0, 0, 0, 0, 7)));
        final original = (await h.store.listPending()).single;
        await h.reopen();
        h.available = true;
        h.reply = (_) async => http.Response('{"detail":"Not found"}', 404);
        final edited = created.copyWith(
            name: 'Edited', tags: ['new-tag'], isFavorite: false);

        await h.mutate(action, edited);

        expect(h.requests, isEmpty);
        final pending = (await h.store.listPending()).single;
        expect(pending.entityId, created.id);
        expect(pending.action, action);
        expect(pending.updatedAt.isAfter(original.updatedAt), isTrue);
        await _expectMutation(h.database, edited, action);
        final before = await _snapshot(h.database);
        await h.reopen();
        expect(await _snapshot(h.database), before);
        h.reply = h.respond;
        await h.engine.pushPending();
        expect(_submitted(h.requests.single).single, pending.toPushJson());
        expect(await h.store.listPending(), isEmpty);
        expect((await h.local.listPhotos(_petId)).map((photo) => photo.id),
            action == 'delete' ? isEmpty : [created.id]);
      });

      test('transport-failed clean REST $action atomically queues its fallback',
          () async {
        final target = _photo(name: 'Edited');
        await h.local.upsertPhoto(target.copyWith(name: 'Before'));
        h.available = true;
        h.reply = (_) async => throw http.ClientException('Controlled outage');

        await h.mutate(action, target);

        expect(h.requests, hasLength(1));
        expect(h.requests.single.method, action == 'update' ? 'PUT' : 'DELETE');
        await _expectMutation(h.database, target, action);
        final before = await _snapshot(h.database);
        await h.reopen();
        expect(await _snapshot(h.database), before);
      });
    }
  });

  group('native production factory and notifier', () {
    for (final mismatch in [
      'preferences',
      'other-database',
      'other-connection',
      'other-account',
    ]) {
      for (final action in _actions) {
        test('factory fails closed for $mismatch during $action', () async {
          final target = await h.prepare(action);
          final other = await _Harness.open('account-b');
          addTearDown(other.close);
          final secondConnection = AppDatabase(NativeDatabase(h.file));
          addTearDown(secondConnection.close);
          await _snapshot(secondConnection);
          final before = await _snapshot(h.database);
          final beforeB = await _snapshot(other.database);
          final SyncChangeStore wrong = switch (mismatch) {
            'preferences' => SyncChangeStore.scoped(h.scope),
            'other-database' => other.store,
            'other-connection' =>
              DriftSyncChangeStore(secondConnection, scope: h.scope),
            _ => DriftSyncChangeStore(h.database, scope: other.scope),
          };
          final container = _container(h, other: other, store: wrong);
          addTearDown(container.dispose);
          await _login(container, 'account-a');
          final preferencesBefore =
              (await SharedPreferences.getInstance()).getKeys();

          await expectLater(Future<void>(() async {
            final repository = container.read(_nativeRepositoryProvider);
            await _mutate(repository, action, target);
          }), throwsStateError);

          expect(h.requests, isEmpty);
          expect(other.requests, isEmpty);
          expect(await _snapshot(h.database), before);
          expect(await _snapshot(other.database), beforeB);
          expect((await SharedPreferences.getInstance()).getKeys(),
              preferencesBefore);
        });
      }
    }

    test('confirmed create, favorite and delete are never enqueued again by UI',
        () async {
      final container = _container(h);
      addTearDown(container.dispose);
      await _login(container, 'account-a');
      final store = container.read(syncChangeStoreProvider);
      expect(store, isA<DriftSyncChangeStore>());
      expect((store as DriftSyncChangeStore).database, same(h.database));
      final notifier = container.read(_notifierProvider.notifier);
      await notifier.load(_petId);
      h.requests.clear();

      final created = await notifier.addPhoto(_photo());

      expect(created, isNotNull);
      expect(await store.listPending(), isEmpty);
      expect(container.read(_notifierProvider).photos.single.id, created!.id);
      await notifier.toggleFavorite(created);
      expect(await store.listPending(), isEmpty);
      expect(
          container.read(_notifierProvider).photos.single.isFavorite, isFalse);
      await notifier.deletePhoto(created);
      expect(await store.listPending(), isEmpty);
      expect(container.read(_notifierProvider).photos, isEmpty);
      expect(await h.local.listPhotos(_petId), isEmpty);
      expect(h.requests.map((request) => request.method),
          ['POST', 'PUT', 'DELETE']);
      expect(h.requests.first.url.path, '/api/v1/sync/push');
      await h.reopen();
      expect(await h.local.listPhotos(_petId), isEmpty);
      expect(await h.store.listPending(), isEmpty);
    });

    test('saved warning publishes the persisted ID without a second enqueue',
        () async {
      final container = _container(h, store: h.store);
      addTearDown(container.dispose);
      await _login(container, 'account-a');
      final notifier = container.read(_notifierProvider.notifier);
      await notifier.load(_petId);
      h.requests.clear();
      h.reply = (_) async => throw http.ClientException('Lost response');
      final beforeEnqueues = h.store.enqueues;

      final saved = await notifier.addPhoto(_photo(id: ''));

      expect(saved, isNotNull);
      expect(saved!.id, isNotEmpty);
      final state = container.read(_notifierProvider);
      expect(state.photos.single.id, saved.id);
      expect(state.error, SavedRecordCreation.warning);
      expect(h.store.enqueues, beforeEnqueues + 1);
      expect((await h.store.listPending()).single.entityId, saved.id);
      expect(h.requests.single.url.path, '/api/v1/sync/push');
    });

    test('late A creation receipt cannot publish or acknowledge in B',
        () async {
      final other = await _Harness.open('account-b');
      addTearDown(other.close);
      await other.createPending(_photo(id: 'same-id', name: 'Account B'));
      final beforeB = await _snapshot(other.database);
      final container = _container(h, other: other);
      addTearDown(container.dispose);
      await _login(container, 'account-a');
      final oldNotifier = container.read(_notifierProvider.notifier);
      await oldNotifier.load(_petId);
      h.requests.clear();
      final held = h.holdRequest();
      final rejected = expectLater(
          oldNotifier.addPhoto(_photo(id: 'same-id', name: 'Account A')),
          throwsStateError);
      try {
        await held.started.future.timeout(_deadline);
        final durableA = await _snapshot(h.database);
        expect((await _pending(h.database)).single.entityId, 'same-id');
        await _login(container, 'account-b');
        final newNotifier = container.read(_notifierProvider.notifier);
        expect(newNotifier, isNot(same(oldNotifier)));
        await newNotifier.load(_petId);
        held.accept();
        await rejected.timeout(_deadline);
        expect(
            container.read(_notifierProvider).photos.single.name, 'Account B');
        expect(await _snapshot(h.database), durableA);
        expect(await _snapshot(other.database), beforeB);
        expect(h.requests.single.headers['Authorization'], 'Bearer account-a');
        expect(
            other.requests.last.headers['Authorization'], 'Bearer account-b');
      } finally {
        held.accept();
        await rejected.timeout(_deadline);
      }
      final afterA = await _snapshot(h.database);
      await h.reopen();
      await other.reopen();
      expect(await _snapshot(h.database), afterA);
      expect(await _snapshot(other.database), beforeB);
    });
  });

  group('record attachment identity', () {
    for (final action in ['create', 'update']) {
      test('offline $action cannot register a synthetic record projection',
          () async {
        await h.createPending(_photo(id: 'unrelated'));
        final before = await _snapshot(h.database);
        final projection = _photo(id: 'record-event-1-0', source: 'record');

        await expectLater(h.mutate(action, projection), throwsStateError);

        expect(await _snapshot(h.database), before);
        expect(h.requests, isEmpty);
        await h.reopen();
        expect(await _snapshot(h.database), before);
      });
    }

    test('failed registration does not turn a record projection into a draft',
        () async {
      h.available = true;
      h.reply = (_) async => throw http.ClientException('Offline');
      final before = await _snapshot(h.database);

      await expectLater(
          h.repository.createPhoto(
              _petId, _photo(id: 'record-event-1-0', source: 'record')),
          throwsA(isA<http.ClientException>()));

      expect(await _snapshot(h.database), before);
      expect(h.requests.single.url.path, '/api/v1/pets/$_petId/photos');
    });

    test('online registration caches only the server canonical identity',
        () async {
      h.available = true;
      final canonical = _photo(id: 'canonical-photo', source: 'record');
      h.reply = (_) async => http.Response(jsonEncode(_data(canonical)), 200);

      final registered = await h.repository.createPhoto(
          _petId, _photo(id: 'record-event-1-0', source: 'record'));

      expect(registered.id, canonical.id);
      expect((await h.local.listPhotos(_petId)).single.id, canonical.id);
      expect(await h.store.listPending(), isEmpty);
      await h.reopen();
      expect((await h.local.listPhotos(_petId)).single.id, canonical.id);
      expect(await h.store.listPending(), isEmpty);
    });

    test('canonical registration preserves pending favorite and tag edits',
        () async {
      final canonical = _photo(id: 'canonical-photo', source: 'record');
      final projection = _photo(id: 'record-event-1-0', source: 'record');
      h.available = true;
      h.reply = (_) async => http.Response(jsonEncode(_data(canonical)), 200);
      final registered = await h.repository.createPhoto(_petId, projection);
      h.available = false;
      final edited = registered.copyWith(
          isFavorite: false, tags: ['pending-tag', 'another-pending-tag']);
      await h.repository.updatePhoto(_petId, edited);
      final before = await _snapshot(h.database);
      final pending = (await h.store.listPending()).single.toJson();
      final enqueues = h.store.enqueues;
      h.requests.clear();
      h.available = true;
      final held = h.holdRequest();
      final registration = h.repository.createPhoto(_petId, projection);
      final completion = expectLater(registration, completes);
      try {
        final request = await held.started.future.timeout(_deadline);
        expect(request.method, 'POST');
        expect(request.url.path, '/api/v1/pets/$_petId/photos');
        expect(await _snapshot(h.database), before);
      } finally {
        held.response
            .complete(http.Response(jsonEncode(_data(canonical)), 200));
        await completion.timeout(_deadline);
      }

      expect(_data(await registration), _data(edited));
      expect(await _snapshot(h.database), before);
      expect((await h.store.listPending()).single.toJson(), pending);
      expect(h.store.enqueues, enqueues);
      expect(h.requests, hasLength(1));
      expect((await h.local.listPhotos(_petId)).single.id, canonical.id);
      await h.reopen();
      expect(await _snapshot(h.database), before);
      expect(_data((await h.local.getPhoto(_petId, canonical.id))!),
          _data(edited));
    });
  });
}

PetPhoto _photo({
  String id = 'target',
  String name = 'After',
  String source = 'manual',
}) =>
    PetPhoto(
      id: id,
      petId: _petId,
      name: name,
      url: source == 'course' ? '/uploads/lesson.mp3' : '/uploads/photo.jpg',
      type: source == 'course' ? 'audio' : 'image',
      source: source,
      recordId: source == 'record' ? 'event-1' : null,
      recordType: source == 'record' ? 'event' : null,
      category: source == 'course' ? 'course_audio' : 'daily',
      tags: const ['tag-a', 'tag-b'],
      mimeType: source == 'course' ? 'audio/mpeg' : 'image/jpeg',
      sizeBytes: 321,
      durationSeconds: source == 'course' ? 43 : null,
      storageKey: source == 'course' ? 'pet/lesson.mp3' : 'pet/photo.jpg',
      metadata: {
        'origin': source == 'course' ? 'online_lessons' : 'album',
        'nested': {'rating': 4},
      },
      isFavorite: true,
      takenAt: '2026-11-05T00:00:00.123456Z',
      createdAt: DateTime.utc(2026, 11, 5, 0, 0, 0, 123, 456),
    );

Map<String, dynamic> _data(PetPhoto photo) =>
    photoSyncChange(photo: photo, action: 'create').data!;

Future<List<PendingSyncChange>> _pending(AppDatabase database) async {
  final rows = await (database.select(database.syncOutboxRows)
        ..orderBy([(row) => OrderingTerm.asc(row.sequence)]))
      .get();
  return rows
      .map((row) => PendingSyncChange.fromJson(
          jsonDecode(row.snapshotJson) as Map<String, dynamic>))
      .toList();
}

Future<Map<String, Object>> _snapshot(AppDatabase database) async => {
      'photos': (await (database.select(database.photoRows)
                ..orderBy([(row) => OrderingTerm.asc(row.id)]))
              .get())
          .map((row) => row.toJson())
          .toList(),
      'pending':
          (await _pending(database)).map((item) => item.toJson()).toList(),
      'outboxRows': (await (database.select(database.syncOutboxRows)
                ..orderBy([(row) => OrderingTerm.asc(row.sequence)]))
              .get())
          .map((row) => row.toJson())
          .toList(),
      'outboxStates': (await database.select(database.syncOutboxStates).get())
          .map((row) => row.toJson())
          .toList(),
    };

Future<void> _expectMutation(
    AppDatabase database, PetPhoto photo, String action) async {
  final pending = (await _pending(database))
      .where((item) => item.entityType == 'photo' && item.entityId == photo.id)
      .single;
  expect(pending.localId, isNotEmpty);
  expect(pending.action, action);
  final row = await DriftPhotoRepository(database).getPhoto(_petId, photo.id);
  if (action == 'delete') {
    expect(row, isNull);
    expect(pending.data == null || pending.data!['pet_id'] == _petId, isTrue);
  } else {
    expect(row, isNotNull);
    expect(_data(row!), _data(photo));
    expect(pending.data, _data(photo));
  }
}

Future<PetPhoto?> _mutate(
    PhotoRepository repository, String action, PetPhoto photo) async {
  switch (action) {
    case 'create':
      return repository.createPhoto(_petId, photo);
    case 'update':
      return repository.updatePhoto(_petId, photo);
    case 'delete':
      await repository.deletePhoto(_petId, photo.id);
      return null;
    default:
      throw ArgumentError.value(action);
  }
}

List<Map<String, dynamic>> _submitted(http.Request request) =>
    ((jsonDecode(request.body) as Map<String, dynamic>)['changes'] as List)
        .cast<Map<String, dynamic>>();

http.Response _accepted(http.Request request) => http.Response(
    jsonEncode({
      'results': _submitted(request)
          .map((change) => {
                'entity_type': change['entity_type'],
                'entity_id': change['entity_id'],
                'status': 'accepted',
              })
          .toList(),
    }),
    200);

http.Response _rejected(http.Request request, String reason) => http.Response(
    jsonEncode({
      'results': _submitted(request)
          .map((change) => {
                'entity_type': change['entity_type'],
                'entity_id': change['entity_id'],
                'status': 'rejected',
                'reason': reason,
              })
          .toList(),
    }),
    200);

final _nativeRepositoryProvider =
    Provider<PhotoRepository>(photo_io.createPhotoRepository);
final _notifierProvider = StateNotifierProvider<PhotoNotifier, PhotoState>(
    (ref) => PhotoNotifier(ref, ref.watch(_nativeRepositoryProvider)));

ProviderContainer _container(_Harness h,
        {_Harness? other, SyncChangeStore? store}) =>
    ProviderContainer(overrides: [
      apiBaseUrlProvider.overrideWithValue(_backend),
      databaseProvider.overrideWith((ref) {
        final owner = ref.watch(sessionProvider.select((s) => s.accountUserId));
        return owner == 'account-b' ? other!.database : h.database;
      }),
      accountApiClientProvider.overrideWith((ref) {
        final session = ref.watch(sessionProvider);
        final transport = session.accountUserId == 'account-b'
            ? other!.transport
            : h.transport;
        final token = session.token;
        return ApiClient(
            baseUrl: _backend,
            httpClient: transport,
            tokenProvider: () async => token);
      }),
      if (store != null) syncChangeStoreProvider.overrideWithValue(store),
    ]);

Future<void> _login(ProviderContainer container, String account) async {
  expect(
      await container
          .read(sessionProvider.notifier)
          .setToken(account, verifiedUserId: account),
      isTrue);
}

class _Harness {
  _Harness(this.directory, this.account) {
    scope = AccountStorageScope.account(backendUrl: _backend, userId: account);
    file = File('${directory.path}/${scope.databaseFileName}');
    transport = MockClient((request) async {
      requests.add(request);
      return reply(request);
    });
    api = ApiClient(
        baseUrl: _backend,
        httpClient: transport,
        tokenProvider: () async => account);
    reply = respond;
  }

  static Future<_Harness> open(String account) async {
    final result = _Harness(
        await Directory.systemTemp.createTemp('haypet-photo-atomic-'), account);
    await result.bind();
    return result;
  }

  final Directory directory;
  final String account;
  late final AccountStorageScope scope;
  late final File file;
  late final MockClient transport;
  late final ApiClient api;
  final requests = <http.Request>[];
  late Future<http.Response> Function(http.Request) reply;
  late AppDatabase database;
  late _PhotoCache local;
  late _AtomicStore store;
  late _CommitBoundary commits;
  late SyncingPhotoRepository repository;
  bool available = false;
  bool active = true;

  SyncEngine get engine => SyncEngine(apiClient: api, store: store);

  Future<void> bind() async {
    commits = _CommitBoundary();
    database = AppDatabase(NativeDatabase(file).interceptWith(commits));
    local = _PhotoCache(database);
    store = _AtomicStore(database, scope: scope);
    await store.listPending();
    repository = SyncingPhotoRepository(
      local: local,
      remote: ApiPhotoRepository(api),
      database: database,
      hasRemoteSession: () async => available,
      isCurrentSession: () => active,
      changeStore: store,
    );
  }

  Future<PetPhoto> createPending(PetPhoto photo) async {
    final outcome = await recoverSavedRecord<PetPhoto>(
        () => repository.createPhoto(_petId, photo));
    expect(outcome.warning, SavedRecordCreation.warning);
    return outcome.record;
  }

  Future<PetPhoto> prepare(String action, {bool pendingTarget = true}) async {
    await createPending(_photo(id: 'unrelated', name: 'Keep pending'));
    final target = _photo();
    if (action != 'create') {
      final before = target.copyWith(name: 'Before', tags: ['before-tag']);
      if (pendingTarget) {
        await createPending(before);
      } else {
        await local.upsertPhoto(before);
      }
    }
    return target;
  }

  Future<PetPhoto?> mutate(String action, PetPhoto photo) =>
      _mutate(repository, action, photo);

  Future<http.Response> respond(http.Request request) async {
    if (request.method == 'POST' && request.url.path.endsWith('/sync/push')) {
      return _accepted(request);
    }
    if (request.method == 'GET') return http.Response('[]', 200);
    if (request.method == 'DELETE') return http.Response('', 204);
    if (request.method == 'PUT') {
      final current =
          await local.getPhoto(_petId, request.url.pathSegments.last);
      return http.Response(
          jsonEncode({
            ..._data(current!),
            ...(jsonDecode(request.body) as Map<String, dynamic>),
          }),
          200);
    }
    throw StateError(
        'Unexpected request: ${request.method} ${request.url.path}');
  }

  _HeldRequest holdRequest() {
    final held = _HeldRequest();
    reply = (request) {
      if (!held.started.isCompleted) {
        held.request = request;
        held.started.complete(request);
      }
      return held.response.future;
    };
    return held;
  }

  Future<void> reopen() async {
    await database.close();
    await bind();
  }

  Future<void> close() async {
    transport.close();
    await database.close();
    await directory.delete(recursive: true);
  }
}

class _HeldRequest {
  final started = Completer<http.Request>();
  final response = Completer<http.Response>();
  http.Request? request;

  void accept() {
    if (!response.isCompleted) {
      final sent = request;
      if (sent == null || !sent.url.path.endsWith('/sync/push')) {
        response
            .complete(http.Response('{"detail":"Unexpected request"}', 500));
        return;
      }
      try {
        response.complete(_accepted(sent));
      } catch (error, stack) {
        // A malformed request must still release the production push gate.
        response.completeError(error, stack);
      }
    }
  }
}

class _PhotoCache extends DriftPhotoRepository {
  _PhotoCache(super.database);
  Future<void> Function()? afterWrite;

  Future<T> _write<T>(Future<T> Function() write) async {
    final result = await write();
    final hook = afterWrite;
    afterWrite = null;
    await hook?.call();
    return result;
  }

  @override
  Future<PetPhoto> createPhoto(String petId, PetPhoto photo) =>
      _write(() => super.createPhoto(petId, photo));

  @override
  Future<PetPhoto> updatePhoto(String petId, PetPhoto photo) =>
      _write(() => super.updatePhoto(petId, photo));

  @override
  Future<void> deletePhoto(String petId, String id) =>
      _write(() => super.deletePhoto(petId, id));
}

class _AtomicStore extends DriftSyncChangeStore {
  _AtomicStore(super.database, {required super.scope});
  Future<void> Function(PendingSyncChange)? afterEnqueue;
  int enqueues = 0;

  @override
  Future<void> enqueue(PendingSyncChange change,
      {bool Function()? isCurrentSession}) async {
    await super.enqueue(change, isCurrentSession: isCurrentSession);
    enqueues++;
    final hook = afterEnqueue;
    afterEnqueue = null;
    await hook?.call(change);
  }
}

class _CommitBoundary extends QueryInterceptor {
  Future<void> Function()? before;
  Future<void> Function()? after;

  @override
  Future<void> commitTransaction(TransactionExecutor inner) async {
    final beforeCommit = before;
    final afterCommit = after;
    before = null;
    after = null;
    await beforeCommit?.call();
    await super.commitTransaction(inner);
    await afterCommit?.call();
  }
}
