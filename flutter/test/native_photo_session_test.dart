import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/photo.dart';
import 'package:haypet_mobile/models/saved_record_creation.dart';
import 'package:haypet_mobile/providers/database_providers.dart';
import 'package:haypet_mobile/providers/account_storage_providers.dart';
import 'package:haypet_mobile/providers/photo_providers.dart';
import 'package:haypet_mobile/providers/native_media_providers.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/repositories/api_photo_repository.dart';
import 'package:haypet_mobile/repositories/drift_photo_repository.dart';
import 'package:haypet_mobile/repositories/photo_repository.dart';
import 'package:haypet_mobile/repositories/photo_repository_provider_io.dart'
    as photo_io;
import 'package:haypet_mobile/repositories/record_sync_coordinator.dart';
import 'package:haypet_mobile/repositories/syncing_photo_repository.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/drift_sync_change_store.dart';
import 'package:haypet_mobile/services/native_media_store.dart';
import 'package:haypet_mobile/services/record_creation_sync.dart';
import 'package:haypet_mobile/services/sync_change_builder.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final previousWarning = driftRuntimeOptions.dontWarnAboutMultipleDatabases;
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);
  tearDownAll(() =>
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = previousWarning);
  late _Harness h;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    h = _Harness(
        await Directory.systemTemp.createTemp('haypet-photo-session-'));
    await h.store.listPending();
    await h.cachePet();
  });
  tearDown(() => h.close());

  for (final operation in _operations) {
    group(operation, () {
      test(
          operation == 'create'
              ? 'commits row and outbox before HTTP, then acknowledges the ID'
              : operation == 'upload'
                  ? 'commits input bytes and index before HTTP and retains the receipt'
                  : 'uses remote first and caches only the accepted result',
          () async {
        final before = await h.seedFor(operation);
        final started = Completer<void>();
        final response = Completer<http.Response>();
        h.reply = (_) {
          started.complete();
          return response.future;
        };
        final pending = h.operate(operation);
        try {
          await started.future;
          expect(h.hooks.calls, _snapshotCalls(operation));
          await h.expectAfterRemoteFailure(operation, before);
        } finally {
          response.complete(h.response(operation));
        }
        final result = await pending;
        await h.expectResult(operation, result, remote: true);
        expect(h.requests, _remoteRequestCount(operation));
        expect(await h.store.listPending(), isEmpty);
      });

      test('rejects an invalid session before reading availability', () async {
        final before = await h.seedFor(operation);
        h.active = false;
        await expectLater(h.operate(operation), _staleSession);
        expect(h.sessionChecks, 0);
        expect(h.requests, 0);
        expect(h.hooks.calls, isEmpty);
        expect(await h.rows(), before);
        expect(await h.db.select(h.db.nativeMediaRows).get(), isEmpty);
        expect(await h.store.listPending(), isEmpty);
      });

      for (final available in [true, false]) {
        test('rejects invalidation at availability=$available completion',
            () async {
          final before = await h.seedFor(operation);
          h.sessionCheck = () {
            final future = Future<bool>.value(available);
            unawaited(future.then((_) => h.active = false));
            return future;
          };
          await expectLater(h.operate(operation), _staleSession);
          expect(h.requests, 0);
          expect(h.hooks.calls, isEmpty);
          expect(await h.rows(), before);
          expect(await h.db.select(h.db.nativeMediaRows).get(), isEmpty);
          expect(await h.store.listPending(), isEmpty);
        });
      }

      for (final error in <Object>[
        StateError('session lookup failed'),
        http.ClientException('session lookup transport failed'),
      ]) {
        test('availability ${error.runtimeType} is never offline fallback',
            () async {
          final before = await h.seedFor(operation);
          h.sessionCheck = () async => throw error;
          await expectLater(h.operate(operation), throwsA(same(error)));
          expect(h.requests, 0);
          expect(h.hooks.calls, isEmpty);
          expect(await h.rows(), before);
          expect(await h.db.select(h.db.nativeMediaRows).get(), isEmpty);
          expect(await h.store.listPending(), isEmpty);
        });
      }

      test('stale availability error is rejected as an old session', () async {
        final before = await h.seedFor(operation);
        final started = Completer<void>();
        final availability = Completer<bool>();
        h.sessionCheck = () {
          started.complete();
          return availability.future;
        };
        final rejected = expectLater(h.operate(operation), _staleSession);
        await started.future;
        h.active = false;
        availability.completeError(http.ClientException('old lookup'));
        await rejected;
        expect(h.requests, 0);
        expect(h.hooks.calls, isEmpty);
        expect(await h.rows(), before);
        expect(await h.db.select(h.db.nativeMediaRows).get(), isEmpty);
        expect(await h.store.listPending(), isEmpty);
      });

      for (final status in [400, 401, 403, 404, 409, 422, 500]) {
        test('HTTP $status respects the durable creation boundary', () async {
          final before = await h.seedFor(operation);
          h.reply = (_) async => http.Response('{"detail":"rejected"}', status);
          final cause = isA<ApiException>()
              .having((error) => error.statusCode, 'status', status);
          final unconfirmed = operation == 'create' && status == 500;
          if (operation == 'upload' && status == 500) {
            final result = await h.operate(operation);
            await h.expectResult(operation, result, remote: false);
          } else {
            await expectLater(h.operate(operation),
                unconfirmed ? _savedCreation(cause) : throwsA(cause));
          }
          expect(h.requests, _remoteRequestCount(operation));
          expect(
              h.hooks.calls,
              operation == 'create' && !unconfirmed
                  ? ['create', 'list', 'delete']
                  : _snapshotCalls(operation));
          if (unconfirmed) {
            await h.expectDurableCreation();
          } else {
            expect(await h.rows(), before);
            expect(await h.store.listPending(), isEmpty);
            if (operation == 'upload') await h.expectStagedMedia();
          }
        });
      }

      test('malformed JSON retains only an already committed creation',
          () async {
        final before = await h.seedFor(operation);
        h.reply = (_) async => http.Response('not-json', 200);
        await expectLater(
            h.operate(operation),
            operation == 'create'
                ? _savedCreation(isA<FormatException>())
                : throwsFormatException);
        expect(h.hooks.calls, _snapshotCalls(operation));
        await h.expectAfterRemoteFailure(operation, before);
      });

      if (operation != 'delete') {
        test('response shape errors retain only an already committed creation',
            () async {
          final before = await h.seedFor(operation);
          h.reply = (_) async =>
              http.Response(operation == 'list' ? '{}' : '[]', 200);
          await expectLater(
              h.operate(operation),
              operation == 'create'
                  ? _savedCreation(isA<FormatException>())
                  : operation == 'upload'
                      ? throwsFormatException
                      : throwsA(isA<TypeError>()));
          expect(h.hooks.calls, _snapshotCalls(operation));
          await h.expectAfterRemoteFailure(operation, before);
        });
      }

      for (final error in <Object>[
        const FileSystemException('local media read failed'),
        StateError('unexpected API failure'),
      ]) {
        test('propagates non-transport ${error.runtimeType}', () async {
          final before = await h.seedFor(operation);
          h.reply = (_) async => throw error;
          await expectLater(
              h.operate(operation),
              operation == 'create'
                  ? _savedCreation(same(error))
                  : throwsA(same(error)));
          expect(h.hooks.calls, _snapshotCalls(operation));
          await h.expectAfterRemoteFailure(operation, before);
        });
      }

      for (final error in <Object?>[
        null,
        http.ClientException('old connection closed'),
        const SocketException('old socket closed'),
        TimeoutException('old request timed out'),
        ApiException(statusCode: 401, message: 'old unauthorized'),
        ApiException(statusCode: 403, message: 'old forbidden'),
        ApiException(statusCode: 422, message: 'old invalid request'),
        ApiException(statusCode: 500, message: 'old server error'),
        const FormatException('old malformed response'),
      ]) {
        test(
            'rejects stale remote ${error?.toString() ?? 'success'} '
            '${operation == 'create' ? 'after durable commit' : 'before cache write'}',
            () async {
          final before = await h.seedFor(operation);
          final started = Completer<void>();
          final response = Completer<http.Response>();
          h.reply = (_) {
            started.complete();
            return response.future;
          };
          final rejected = expectLater(h.operate(operation), _staleSession);
          await started.future;
          h.active = false;
          if (error == null) {
            response.complete(h.response(operation));
          } else {
            response.completeError(error);
          }
          await rejected;
          expect(h.requests, _remoteRequestCount(operation));
          expect(h.hooks.calls, _snapshotCalls(operation));
          await h.expectAfterRemoteFailure(operation, before);
        });
      }

      for (final error in <Object?>[
        null,
        http.ClientException('offline'),
        const SocketException('offline'),
        TimeoutException('offline'),
      ]) {
        test(
            'handles ${error?.runtimeType ?? 'no session'} without fake upload',
            () async {
          final before = await h.seedFor(operation);
          if (error == null) {
            h.sessionCheck = () async => false;
          } else {
            h.reply = (_) async => throw error;
          }
          if (operation == 'create') {
            await expectLater(
                h.operate(operation),
                _savedCreation(error == null
                    ? isA<RecordCreationUnconfirmed>()
                    : same(error)));
            await h.expectDurableCreation();
          } else {
            final result = await h.operate(operation);
            await h.expectResult(operation, result, remote: false);
            if (operation == 'upload') expect(await h.rows(), before);
          }
          expect(
              h.requests, error == null ? 0 : _remoteRequestCount(operation));
          expect(
              h.hooks.calls, _offlineCalls(operation, remote: error != null));
          await h.expectOutbox(operation,
              pending:
                  const ['create', 'update', 'delete'].contains(operation));
          final prefs = await SharedPreferences.getInstance();
          expect(prefs.getKeys(), isEmpty);
        });
      }

      test('rejects invalidation while waiting on the shared cache gate',
          () async {
        final before = await h.seedFor(operation);
        final entered = Completer<void>();
        final release = Completer<void>();
        final held = guardRecordCache(h.db, () async {
          entered.complete();
          await release.future;
        });
        await entered.future;
        h.reply = (_) async {
          throw http.ClientException('offline');
        };
        if (operation == 'upload') h.sessionCheck = () async => false;
        final rejected = expectLater(h.operate(operation), _staleSession);
        await Future<void>.delayed(Duration.zero);
        // Updates now check the deletion marker under this gate before HTTP.
        expect(h.requests, 0);
        expect(h.hooks.calls, isEmpty);
        h.active = false;
        release.complete();
        await held;
        await rejected;
        expect(h.hooks.calls, isEmpty);
        expect(await h.rows(), before);
        expect(await h.db.select(h.db.nativeMediaRows).get(), isEmpty);
        expect(await h.store.listPending(), isEmpty);
      });

      for (final error in <Object?>[
        null,
        StateError('old local operation failed'),
        http.ClientException('old local dependency failed'),
      ]) {
        test('rejects stale local ${error?.runtimeType ?? 'success'}',
            () async {
          final before = await h.seedFor(operation);
          final started = Completer<void>();
          final release = Completer<void>();
          h.reply = (_) async => throw http.ClientException('offline');
          if (operation == 'upload') h.sessionCheck = () async => false;
          h.hooks.error = error;
          h.hooks.readHooksToSkip = operation == 'list' ? 1 : 0;
          h.hooks.writeHooksOnly =
              const ['create', 'update', 'delete'].contains(operation);
          h.hooks.afterCall = (_) async {
            started.complete();
            await release.future;
          };
          final rejected = expectLater(h.operate(operation), _staleSession);
          await started.future;
          h.active = false;
          release.complete();
          await rejected;
          expect(h.hooks.calls,
              _offlineCalls(operation, remote: operation != 'upload'));
          expect(await h.rows(), before);
          expect(await h.store.listPending(), isEmpty);
          if (operation == 'upload') await h.expectStagedMedia();
        });
      }

      for (final error in <Object>[
        StateError('storage failed'),
        const FileSystemException('disk full'),
        http.ClientException('local dependency failed'),
        TimeoutException('local dependency timed out'),
      ]) {
        test('does not swallow or retry offline local ${error.runtimeType}',
            () async {
          final before = await h.seedFor(operation);
          h.reply = (_) async => throw http.ClientException('offline');
          if (operation == 'upload') h.sessionCheck = () async => false;
          h.hooks.error = error;
          h.hooks.readHooksToSkip = operation == 'list' ? 1 : 0;
          h.hooks.writeHooksOnly =
              const ['create', 'update', 'delete'].contains(operation);
          await expectLater(h.operate(operation), throwsA(same(error)));
          expect(h.requests,
              const ['create', 'upload'].contains(operation) ? 0 : 1);
          expect(h.hooks.calls,
              _offlineCalls(operation, remote: operation != 'upload'));
          expect(await h.rows(), before);
          expect(await h.store.listPending(), isEmpty);
          if (operation == 'upload') await h.expectStagedMedia();
        });
      }
    });
  }

  for (final operation in ['list', 'create', 'update', 'delete']) {
    test('$operation cache mutation rolls back on invalidation', () async {
      final before = await h.seedFor(operation);
      final started = Completer<void>();
      final release = Completer<void>();
      h.hooks.writeHooksOnly = true;
      h.hooks.afterCall = (_) async {
        started.complete();
        await release.future;
      };
      final rejected = expectLater(h.operate(operation), _staleSession);
      await started.future;
      h.active = false;
      release.complete();
      await rejected;
      expect(h.hooks.writes, 1);
      expect(h.requests, operation == 'create' ? 0 : 1);
      expect(await h.rows(), before);
      expect(await h.store.listPending(), isEmpty);
    });

    for (final error in <Object>[
      StateError('cache write failed'),
      http.ClientException('cache dependency failed'),
      TimeoutException('cache dependency timed out'),
    ]) {
      test('$operation cache write does not mask ${error.runtimeType}',
          () async {
        final before = await h.seedFor(operation);
        h.hooks.error = error;
        h.hooks.writeHooksOnly = true;
        await expectLater(h.operate(operation), throwsA(same(error)));
        expect(h.requests, operation == 'create' ? 0 : 1);
        expect(h.hooks.writes, 1);
        expect(await h.rows(), before);
        expect(await h.store.listPending(), isEmpty);
      });
    }

    test('$operation commit failure rolls back without offline retry',
        () async {
      final before = await h.seedFor(operation);
      h.hooks.writeHooksOnly = true;
      h.hooks.afterCall = (_) async {
        h.interceptor.failCommit = true;
      };
      await expectLater(
        h.operate(operation),
        throwsA(same(h.interceptor.commitError)),
      );
      h.interceptor.failCommit = false;
      expect(h.requests, operation == 'create' ? 0 : 1);
      expect(h.hooks.writes, 1);
      expect(await h.rows(), before);
      expect(await h.store.listPending(), isEmpty);
    });
  }

  test('create acknowledgement commit failure retains row and outbox',
      () async {
    await h.seedFor('create');
    h.reply = (_) async {
      h.interceptor.failCommit = true;
      return h.response('create');
    };
    await expectLater(
        h.operate('create'), _savedCreation(same(h.interceptor.commitError)));
    h.interceptor.failCommit = false;
    expect(h.requests, 1);
    expect(h.hooks.calls, ['create']);
    expect(h.hooks.writes, 1);
    await h.expectDurableCreation();
  });

  for (final source in ['manual', 'course']) {
    for (final id in ['', _photoId]) {
      for (final lostResponse in [false, true]) {
        test('$source notifier creation id="$id", lost response=$lostResponse',
            () async {
          final container = h.container();
          addTearDown(container.dispose);
          await container
              .read(sessionProvider.notifier)
              .setToken('account-a', verifiedUserId: 'account-a');
          final draft = _photo().copyWith(
            id: id,
            source: source,
            type: source == 'course' ? 'audio' : 'image',
            url: source == 'course' ? '/uploads/course.mp3' : _photo().url,
            category: source == 'course' ? 'course_audio' : 'daily',
          );
          String? submittedId;
          var checkedCommittedRequest = false;
          h.reply = (request) async {
            if (request.method == 'GET') return http.Response('[]', 200);
            expect(request.method, 'POST');
            expect(request.url.path, '/api/v1/sync/push');
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            final changes = body['changes'] as List<dynamic>;
            expect(changes, hasLength(1));
            final change = changes.single as Map<String, dynamic>;
            submittedId = change['entity_id'] as String;
            expect(submittedId, isNotEmpty);
            if (id.isNotEmpty) expect(submittedId, id);
            expect(change['entity_type'], 'photo');
            expect(change['action'], 'create');
            final queued = (await h.store.listPending()).single;
            expect(queued.toPushJson(), change);
            final rows = await DriftPhotoRepository(h.db).listPhotos(_petId);
            expect(rows, hasLength(1));
            expect(rows.single.id, submittedId);
            expect(rows.single.toApiJson(), draft.toApiJson());
            checkedCommittedRequest = true;
            if (lostResponse) throw http.ClientException('response lost');
            return http.Response(
                jsonEncode({
                  'results': [
                    {
                      'entity_type': 'photo',
                      'entity_id': submittedId,
                      'status': 'accepted',
                    },
                  ],
                }),
                200);
          };
          final notifier = container.read(photoStateProvider.notifier);
          await notifier.load(_petId);
          final saved = await notifier.addPhoto(draft);
          expect(checkedCommittedRequest, isTrue);
          expect(saved, isNotNull);
          expect(saved!.id, submittedId);
          expect(saved.toApiJson(), draft.toApiJson());
          final state = container.read(photoStateProvider);
          expect(state.photos, hasLength(1));
          expect(state.photos.single.id, submittedId);
          expect(
              state.error, lostResponse ? SavedRecordCreation.warning : null);
          final cached = await DriftPhotoRepository(h.db).listPhotos(_petId);
          expect(cached, hasLength(1));
          expect(cached.single.id, submittedId);
          final queued = await h.store.listPending();
          expect(queued, hasLength(lostResponse ? 1 : 0));
          if (lostResponse) {
            expect(queued.single.entityId, submittedId);
            expect(queued.single.action, 'create');
            expect(queued.single.data,
                photoSyncChange(photo: saved, action: 'create').data);
          }
          expect(h.requests, 2);
        });
      }
    }
  }

  for (final result in ['accepted', 'wrong-owner', 'transport', 'stale']) {
    test('record attachment REST canonicalization: $result', () async {
      final draft = _photo().copyWith(
          id: 'record-event-1-0',
          source: 'record',
          recordId: 'event-1',
          recordType: 'event');
      final canonical = draft.copyWith(
          id: 'canonical-photo',
          petId: result == 'wrong-owner' ? 'another-pet' : _petId);
      final outage = http.ClientException('attachment registration offline');
      h.reply = (request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/v1/pets/$_petId/photos');
        expect(jsonDecode(request.body), draft.toApiJson());
        expect(await h.rows(), isEmpty);
        expect(await h.store.listPending(), isEmpty);
        if (result == 'transport') throw outage;
        if (result == 'stale') h.active = false;
        return http.Response(
            jsonEncode(
                photoSyncChange(photo: canonical, action: 'create').data),
            200);
      };
      final creating = h.repository.createPhoto(_petId, draft);
      if (result == 'accepted') {
        final saved = await creating;
        expect(saved.id, canonical.id);
        expect(saved.toApiJson(), canonical.toApiJson());
        final cached = await DriftPhotoRepository(h.db).listPhotos(_petId);
        expect(cached, hasLength(1));
        expect(cached.single.id, canonical.id);
        expect(h.hooks.calls, ['update']);
      } else {
        await expectLater(
            creating,
            result == 'stale'
                ? _staleSession
                : result == 'transport'
                    ? throwsA(same(outage))
                    : throwsFormatException);
        expect(await h.rows(), isEmpty);
        expect(h.hooks.calls, isEmpty);
      }
      expect(h.requests, 1);
      expect(await h.store.listPending(), isEmpty);
    });
  }

  for (final invalidation in [true, false]) {
    test(
        'list batch rolls back all rows on '
        '${invalidation ? 'invalidation' : 'storage failure'}', () async {
      final before = await h.seedFor('list');
      h.reply = (_) async => http.Response(
            jsonEncode([
              _data(name: 'Remote first'),
              _data(id: 'second', name: 'Remote second'),
              _data(id: 'third', name: 'Remote third'),
            ]),
            200,
          );
      final failure = StateError('second cache row failed');
      h.hooks.afterCall = (_) async {
        if (h.hooks.writes == 2) {
          if (invalidation) {
            h.active = false;
          } else {
            throw failure;
          }
        }
      };
      await expectLater(h.operate('list'),
          invalidation ? _staleSession : throwsA(same(failure)));
      expect(h.hooks.writes, 2);
      expect(await h.rows(), before);
    });
  }

  for (final operation in ['list', 'create', 'update']) {
    test('$operation rejects a different pet before any cache write', () async {
      final before = await h.seedFor(operation);
      final wrong = _data(petId: 'another-pet');
      h.reply = (_) async => http.Response(
          jsonEncode(operation == 'list' ? [_data(), wrong] : wrong), 200);
      await expectLater(
          operation == 'create'
              ? h.repository
                  .createPhoto(_petId, _photo().copyWith(petId: 'another-pet'))
              : h.operate(operation),
          throwsFormatException);
      expect(h.hooks.calls,
          operation == 'create' ? isEmpty : _snapshotCalls(operation));
      expect(h.requests, operation == 'create' ? 0 : 1);
      expect(await h.rows(), before);
      expect(await h.store.listPending(), isEmpty);
    });
  }

  test('update rejects a different response ID before writing', () async {
    final before = await h.seedFor('update');
    h.reply =
        (_) async => http.Response(jsonEncode(_data(id: 'wrong-id')), 200);
    await expectLater(h.operate('update'), throwsFormatException);
    expect(h.hooks.calls, isEmpty);
    expect(await h.rows(), before);
  });

  for (final operation in _operations) {
    for (final action in [
      'switch',
      'same-token',
      'logout',
      'invalidate',
      'dispose'
    ]) {
      for (final failure in ['success', 'transport', 'forbidden']) {
        test('provider $operation rejects $action $failure', () async {
          final before = await h.seedFor(operation);
          final container = h.container();
          var disposed = false;
          addTearDown(() {
            if (!disposed) container.dispose();
          });
          final session = container.read(sessionProvider.notifier);
          await session.setToken('account-a', verifiedUserId: 'account-a');
          final originalSession = container.read(sessionProvider);
          final originalApi = container.read(accountApiClientProvider);
          final provider =
              Provider<PhotoRepository>(photo_io.createPhotoRepository);
          final repository = container.read(provider);
          final started = Completer<void>();
          final response = Completer<http.Response>();
          h.reply = (request) {
            expect(request.headers['Authorization'], 'Bearer account-a');
            started.complete();
            return response.future;
          };
          final rejected =
              expectLater(_operate(repository, operation), _staleSession);
          await started.future;
          PhotoRepository? replacement;
          switch (action) {
            case 'switch':
              await session.setToken('account-b', verifiedUserId: 'account-b');
              replacement = container.read(provider);
            case 'same-token':
              await session.setToken('account-a', verifiedUserId: 'account-a');
              final current = container.read(sessionProvider);
              expect(current.token, originalSession.token);
              expect(current.authRevision,
                  greaterThan(originalSession.authRevision));
              expect(
                  container.read(accountApiClientProvider), same(originalApi));
              replacement = container.read(provider);
            case 'logout':
              await session.logout();
            case 'invalidate':
              container.invalidate(provider);
              replacement = container.read(provider);
            case 'dispose':
              container.dispose();
              disposed = true;
          }
          if (replacement != null) expect(replacement, isNot(same(repository)));
          switch (failure) {
            case 'success':
              response.complete(h.response(operation));
            case 'transport':
              response.completeError(http.ClientException('old closed client'));
            case 'forbidden':
              response.complete(http.Response('{"detail":"forbidden"}', 403));
          }
          await rejected;
          await expectLater(_operate(repository, operation), _staleSession);
          expect(h.requests, _remoteRequestCount(operation));
          await h.expectAfterRemoteFailure(operation, before,
              mediaReceipt: operation == 'upload' &&
                  action == 'invalidate' &&
                  failure == 'success');
          if (replacement != null) {
            h.reply = h.defaultReply;
            final listed = await replacement.listPhotos(_petId);
            final retained = operation == 'create' && action != 'switch';
            expect(listed.single.name, retained ? 'Draft' : 'Remote');
            expect(listed.single.id, _photoId);
            final currentQueue = container.read(syncChangeStoreProvider);
            expect(await currentQueue.countPending(), retained ? 1 : 0);
            expect(h.tokens.last,
                action == 'switch' ? 'Bearer account-b' : 'Bearer account-a');
          }
        });
      }
    }
  }

  test('provider transaction uses the supplied account Drift connection',
      () async {
    final before = await h.seedFor('update');
    final container = h.container();
    addTearDown(container.dispose);
    await container
        .read(sessionProvider.notifier)
        .setToken('account-a', verifiedUserId: 'account-a');
    final provider = Provider<PhotoRepository>(photo_io.createPhotoRepository);
    h.reply = (_) async {
      h.interceptor.failCommit = true;
      return h.response('update');
    };
    await expectLater(_operate(container.read(provider), 'update'),
        throwsA(same(h.interceptor.commitError)));
    h.interceptor.failCommit = false;
    expect(h.requests, 1);
    expect(await h.rows(), before);
  });

  test(
      'production photo factory reads the account queue, not legacy global state',
      () async {
    await h.seedFor('list');
    final container = h.container();
    addTearDown(container.dispose);
    await container
        .read(sessionProvider.notifier)
        .setToken('account-a', verifiedUserId: 'account-a');
    final queue = container.read(syncChangeStoreProvider);
    final local = (await DriftPhotoRepository(h.db).listPhotos(_petId)).single;
    // Deliberate pending fixture: the read must consult the account outbox.
    await queue.enqueue(photoSyncChange(photo: local, action: 'update'));
    final provider = Provider<PhotoRepository>(photo_io.createPhotoRepository);
    final repository = container.read(provider);
    expect((await repository.listPhotos(_petId)).single.name, local.name);
    expect(await queue.listPending(), hasLength(1));
    await queue.clear();
    expect((await repository.listPhotos(_petId)).single.name, 'Remote');
  });

  test('replacement provider uses its supplied account cache only', () async {
    final before = await h.seedFor('update');
    final otherDb = AppDatabase.memory();
    addTearDown(otherDb.close);
    final otherLocal = DriftPhotoRepository(otherDb);
    await otherLocal.createPhoto(_petId, _photo(name: 'Account B local'));
    final container = h.container(otherDatabase: otherDb);
    addTearDown(container.dispose);
    final session = container.read(sessionProvider.notifier);
    await session.setToken('account-a', verifiedUserId: 'account-a');
    final provider = Provider<PhotoRepository>(photo_io.createPhotoRepository);
    final oldRepository = container.read(provider);
    final started = Completer<void>();
    final response = Completer<http.Response>();
    h.reply = (_) {
      started.complete();
      return response.future;
    };
    final rejected =
        expectLater(_operate(oldRepository, 'update'), _staleSession);
    await started.future;
    await session.setToken('account-b', verifiedUserId: 'account-b');
    final currentRepository = container.read(provider);
    response.complete(h.response('update'));
    await rejected;
    h.reply = (_) async => throw http.ClientException('offline');
    final listed = await currentRepository.listPhotos(_petId);
    expect(listed.single.name, 'Account B local');
    expect(h.tokens, ['Bearer account-a', 'Bearer account-b']);
    expect(await h.rows(), before);
    expect(
        (await otherLocal.listPhotos(_petId)).single.name, 'Account B local');
  });
}

const _operations = ['list', 'create', 'update', 'delete', 'upload'];
const _petId = 'pet-1';
const _photoId = 'existing';
const _backend = 'http://test.local/api/v1';
const _uploadBytes = [1, 2, 3];
final _scope =
    AccountStorageScope.account(backendUrl: _backend, userId: 'account-a');
final _staleSession = throwsA(isA<StateError>()
    .having((error) => error.message, 'message', contains('Session changed')));

List<String> _snapshotCalls(String operation) => switch (operation) {
      'list' || 'delete' => ['list'],
      'create' => ['create'],
      'upload' => ['stage'],
      _ => [],
    };

int _remoteRequestCount(String operation) => operation == 'upload' ? 3 : 1;

List<String> _offlineCalls(String operation, {required bool remote}) =>
    switch (operation) {
      'list' => [if (remote) 'list', 'list'],
      'delete' => ['list', 'list', 'delete'],
      'upload' => ['stage'],
      _ => [operation],
    };

Matcher _savedCreation(Matcher cause) =>
    throwsA(isA<SavedRecordCreation<PetPhoto>>()
        .having((saved) => saved.record.id, 'saved ID', _photoId)
        .having((saved) => saved.record.toApiJson(), 'saved draft',
            _photo().toApiJson())
        .having((saved) => saved.cause, 'cause', cause));

PetPhoto _photo({String name = 'Draft'}) =>
    PetPhoto.fromJson(_data(name: name));

Map<String, dynamic> _data({
  String id = _photoId,
  String petId = _petId,
  String name = 'Remote',
}) =>
    {
      'id': id,
      'pet_id': petId,
      'name': name,
      'url': '/uploads/account-a/$_petId/photo.jpg',
      'type': 'image',
      'source': 'manual',
      'tags': ['tag-a'],
      'is_favorite': true,
      'mime_type': 'image/jpeg',
      'size_bytes': 3,
      'storage_key': 'account-a/$_petId/photo.jpg',
      'metadata': {'camera': 'test'},
      'created_at': '2026-11-05T00:00:00Z',
    };

Future<Object?> _operate(PhotoRepository repository, String operation) async {
  switch (operation) {
    case 'list':
      return repository.listPhotos(_petId);
    case 'create':
      return repository.createPhoto(_petId, _photo());
    case 'update':
      return repository.updatePhoto(_petId, _photo());
    case 'delete':
      await repository.deletePhoto(_petId, _photoId);
      return null;
    case 'upload':
      return repository.uploadMedia(_petId,
          filename: 'photo.jpg', bytes: _uploadBytes);
    default:
      throw ArgumentError.value(operation);
  }
}

class _Harness {
  _Harness(this.directory) {
    db = AppDatabase(NativeDatabase.memory().interceptWith(interceptor));
    media = _MediaCache(db, hooks,
        scope: _scope, directory: directory, isCurrentSession: () => active);
    transport = MockClient((request) async {
      requests++;
      tokens.add(request.headers['Authorization']);
      sent.add(request);
      final path = request.url.path;
      if (path.contains('/media/upload-sessions')) {
        expect(request.headers['Authorization'], 'Bearer account-a');
        await expectStagedMedia();
        if (path.endsWith('/upload-sessions')) {
          final input = jsonDecode(request.body) as Map<String, dynamic>;
          final row = await db.select(db.nativeMediaRows).getSingle();
          expect(request.method, 'POST');
          expect(input['filename'], row.originalName);
          expect(input['size_bytes'], row.sizeBytes);
          expect(input['sha256'], row.inputSha256);
          expect(input['upload_key'], row.uploadKey);
          return http.Response(
              jsonEncode({
                ...input,
                'id': 'session',
                'state': 'uploading',
                'chunk_size': _uploadBytes.length,
                'received': [],
              }),
              200);
        }
        if (path.endsWith('/chunks/0')) {
          expect(request.method, 'PUT');
          expect(request.bodyBytes, _uploadBytes);
          uploadedBytes = List<int>.of(request.bodyBytes);
          return http.Response('{}', 200);
        }
        expect(path, endsWith('/session/complete'));
        expect(request.method, 'POST');
        expect(uploadedBytes, _uploadBytes);
      }
      return reply(request);
    });
    store = DriftSyncChangeStore(db, scope: _scope, media: media);
    repository = SyncingPhotoRepository(
      local: _PhotoCache(db, hooks),
      database: db,
      changeStore: store,
      media: media,
      remote: ApiPhotoRepository(ApiClient(
        baseUrl: _backend,
        httpClient: transport,
        tokenProvider: () async => 'account-a',
      )),
      hasRemoteSession: () {
        sessionChecks++;
        return sessionCheck();
      },
      isCurrentSession: () => active,
    );
    reply = defaultReply;
  }

  final Directory directory;
  final hooks = _CacheHooks();
  final interceptor = _CommitInterceptor();
  final tokens = <String?>[];
  final sent = <http.Request>[];
  late final AppDatabase db;
  late final DriftSyncChangeStore store;
  late final NativeMediaStore media;
  late final MockClient transport;
  late final SyncingPhotoRepository repository;
  late Future<http.Response> Function(http.Request) reply;
  Future<bool> Function() sessionCheck = () async => true;
  bool active = true;
  int requests = 0;
  int sessionChecks = 0;
  List<int>? uploadedBytes;

  Future<http.Response> defaultReply(http.Request request) async {
    final operation = request.url.path.contains('/media/upload-sessions')
        ? 'upload'
        : switch (request.method) {
            'GET' => 'list',
            'POST' => 'create',
            'PUT' => 'update',
            'DELETE' => 'delete',
            _ => throw StateError('Unexpected request: ${request.method}'),
          };
    return response(operation);
  }

  http.Response response(String operation) {
    if (operation == 'delete') return http.Response('', 204);
    if (operation == 'upload') {
      return http.Response(
          jsonEncode({
            'name': 'photo.jpg',
            'url': '/uploads/account-a/$_petId/photo.jpg',
            'type': 'image',
            'mime_type': 'image/jpeg',
            'size_bytes': 3,
            'storage_key': 'account-a/$_petId/photo.jpg',
            'input_sha256': sha256.convert(_uploadBytes).toString(),
            'stored_sha256': sha256.convert(_uploadBytes).toString(),
          }),
          200);
    }
    if (operation == 'create') {
      final request = sent.last;
      expect(request.method, 'POST');
      expect(request.url.path, '/api/v1/sync/push');
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      final changes = body['changes'] as List<dynamic>;
      expect(changes, hasLength(1));
      expect(changes.single['entity_type'], 'photo');
      expect(changes.single['entity_id'], _photoId);
      expect(changes.single['action'], 'create');
      expect(changes.single['data'],
          photoSyncChange(photo: _photo(), action: 'create').data);
      return http.Response(
          jsonEncode({
            'results': [
              {
                'entity_type': 'photo',
                'entity_id': changes.single['entity_id'],
                'status': 'accepted',
              },
            ],
          }),
          200);
    }
    return http.Response(
        jsonEncode(operation == 'list' ? [_data()] : _data()), 200);
  }

  Future<List<Map<String, dynamic>>> seedFor(String operation) async {
    if (operation != 'create') {
      await DriftPhotoRepository(db).createPhoto(_petId, _photo(name: 'Local'));
    }
    return rows();
  }

  Future<void> cachePet() async {
    await db.into(db.petRows).insert(PetRowsCompanion.insert(
        id: _petId,
        name: 'Cached pet',
        createdAt: DateTime.utc(2026, 11, 5),
        updatedAt: DateTime.utc(2026, 11, 5)));
  }

  Future<NativeMediaRow> expectStagedMedia({bool receipt = false}) async {
    final row = await db.select(db.nativeMediaRows).getSingle();
    expect(row.namespace, _scope.namespace);
    expect(row.petId, _petId);
    expect(row.originalName, 'photo.jpg');
    expect(row.mimeType, 'image/jpeg');
    expect(row.sizeBytes, _uploadBytes.length);
    expect(row.inputSha256, sha256.convert(_uploadBytes).toString());
    expect(row.uploadKey, matches(RegExp(r'^[a-f0-9]{64}$')));
    expect(row.receiptJson, receipt ? isNotNull : isNull);
    expect(row.remoteUrl,
        receipt ? '/uploads/account-a/$_petId/photo.jpg' : isNull);
    // Inspect the old account's retained data even after its UI session expires.
    final reader = NativeMediaStore(db, scope: _scope, directory: directory);
    final source = 'local-media://${row.namespace}/${row.id}.${row.extension}';
    expect(await reader.readLocalBytes(source), _uploadBytes);
    final fileUrl = await reader.readLocalUrl(source);
    expect(await File.fromUri(Uri.parse(fileUrl!)).readAsBytes(), _uploadBytes);
    return row;
  }

  Future<List<Map<String, dynamic>>> rows() async =>
      (await db.select(db.photoRows).get()).map((row) => row.toJson()).toList();

  Future<Object?> operate(String operation) => _operate(repository, operation);

  Future<void> expectOutbox(String operation, {required bool pending}) async {
    final queued = await store.listPending();
    if (!pending) {
      expect(queued, isEmpty);
      return;
    }
    expect(queued, hasLength(1));
    expect(queued.single.entityType, 'photo');
    expect(queued.single.entityId, _photoId);
    expect(queued.single.action, operation);
    expect(queued.single.retryCount, 0);
    expect(
        queued.single.data,
        operation == 'delete'
            ? {'pet_id': _petId}
            : photoSyncChange(photo: _photo(), action: operation).data);
  }

  Future<void> expectDurableCreation() async {
    final cached = await DriftPhotoRepository(db).listPhotos(_petId);
    expect(cached, hasLength(1));
    expect(cached.single.id, _photoId);
    expect(cached.single.petId, _petId);
    expect(cached.single.toApiJson(), _photo().toApiJson());
    expect(cached.single.createdAt.toUtc(), _photo().createdAt.toUtc());
    await expectOutbox('create', pending: true);
  }

  Future<void> expectAfterRemoteFailure(
      String operation, List<Map<String, dynamic>> before,
      {bool mediaReceipt = false}) async {
    if (operation == 'create') {
      await expectDurableCreation();
    } else {
      expect(await rows(), before);
      expect(await store.listPending(), isEmpty);
      if (operation == 'upload') {
        await expectStagedMedia(receipt: mediaReceipt);
      }
    }
  }

  Future<void> expectResult(String operation, Object? result,
      {required bool remote}) async {
    final cached = await DriftPhotoRepository(db).listPhotos(_petId);
    switch (operation) {
      case 'delete':
        expect(result, isNull);
        expect(cached, isEmpty);
      case 'upload':
        final upload = result! as Map<String, dynamic>;
        final row = await expectStagedMedia(receipt: remote);
        expect(
            upload['url'],
            remote
                ? '/uploads/account-a/$_petId/photo.jpg'
                : 'local-media://${row.namespace}/${row.id}.${row.extension}');
        expect(upload['size_bytes'], 3);
        expect(upload['mime_type'], row.mimeType);
        expect(upload['storage_key'],
            remote ? 'account-a/$_petId/photo.jpg' : isNull);
        expect(cached.single.name, 'Local');
        expect(hooks.calls, ['stage']);
      case 'list':
        final listed = result! as List<PetPhoto>;
        expect(listed.single.name, remote ? 'Remote' : 'Local');
        expect(cached.single.name, listed.single.name);
      case 'create':
      case 'update':
        final photo = result! as PetPhoto;
        expect(
            photo.name, remote && operation == 'update' ? 'Remote' : 'Draft');
        expect(photo.id, _photoId);
        expect(cached, hasLength(1));
        expect(cached.single.id, photo.id);
        expect(cached.single.name, photo.name);
        expect(cached.single.metadata, photo.metadata);
        expect(cached.single.tags, photo.tags);
    }
  }

  ProviderContainer container({AppDatabase? otherDatabase}) {
    final other = otherDatabase ?? AppDatabase.memory();
    if (otherDatabase == null) addTearDown(other.close);
    return ProviderContainer(overrides: [
      apiBaseUrlProvider.overrideWithValue(_backend),
      databaseProvider.overrideWith((ref) {
        final owner = ref.watch(sessionProvider.select((s) => s.accountUserId));
        return owner == 'account-b' ? other : db;
      }),
      accountApiClientProvider.overrideWith((ref) {
        final token = ref.watch(sessionProvider.select((s) => s.token));
        return ApiClient(
          baseUrl: _backend,
          httpClient: transport,
          tokenProvider: () async => token,
        );
      }),
      nativeMediaStoreProvider.overrideWith((ref) {
        final session = ref.watch(sessionProvider);
        var current = true;
        ref.onDispose(() => current = false);
        return _MediaCache(ref.watch(databaseProvider), hooks,
            scope: ref.watch(accountStorageScopeProvider),
            directory: directory,
            isCurrentSession: () =>
                current && identical(ref.read(sessionProvider), session));
      }),
    ]);
  }

  Future<void> close() async {
    transport.close();
    await db.close();
    await directory.delete(recursive: true);
  }
}

class _CacheHooks {
  final calls = <String>[];
  int writes = 0;
  Object? error;
  int readHooksToSkip = 0;
  bool writeHooksOnly = false;
  Future<void> Function(String)? afterCall;

  Future<T> run<T>(String name, Future<T> Function() operation,
      {bool write = false}) async {
    calls.add(name);
    final result = await operation();
    if (write) writes++;
    // Snapshot/readback calls remain counted, but failures can target writes
    // or the offline fallback read instead of the pre-request snapshot.
    if (!write && writeHooksOnly) return result;
    if (!write && readHooksToSkip > 0) {
      readHooksToSkip--;
      return result;
    }
    await afterCall?.call(name);
    final failure = error;
    if (failure != null) throw failure;
    return result;
  }
}

class _PhotoCache extends DriftPhotoRepository {
  _PhotoCache(super.database, this.hooks);
  final _CacheHooks hooks;

  @override
  Future<List<PetPhoto>> listPhotos(String petId) =>
      hooks.run('list', () => super.listPhotos(petId));

  @override
  Future<PetPhoto> createPhoto(String petId, PetPhoto photo) =>
      hooks.run('create', () => super.createPhoto(petId, photo), write: true);

  @override
  Future<PetPhoto> updatePhoto(String petId, PetPhoto photo) =>
      hooks.run('update', () => super.updatePhoto(petId, photo), write: true);

  @override
  Future<void> deletePhoto(String petId, String id) =>
      hooks.run('delete', () => super.deletePhoto(petId, id), write: true);
}

class _MediaCache extends NativeMediaStore {
  _MediaCache(super.database, this.hooks,
      {required super.scope, required super.directory, super.isCurrentSession});

  final _CacheHooks hooks;

  @override
  Future<Map<String, dynamic>> stage(String petId,
          {required String filename, required List<int> bytes}) =>
      hooks.run(
          'stage', () => super.stage(petId, filename: filename, bytes: bytes),
          write: true);
}

class _CommitInterceptor extends QueryInterceptor {
  bool failCommit = false;
  final commitError = StateError('Photo cache commit failed');

  @override
  Future<void> commitTransaction(TransactionExecutor inner) {
    if (failCommit) throw commitError;
    return super.commitTransaction(inner);
  }
}
