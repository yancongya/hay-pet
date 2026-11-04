import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/photo.dart';
import 'package:haypet_mobile/providers/database_providers.dart';
import 'package:haypet_mobile/providers/account_storage_providers.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/repositories/api_photo_repository.dart';
import 'package:haypet_mobile/repositories/drift_photo_repository.dart';
import 'package:haypet_mobile/repositories/photo_repository.dart';
import 'package:haypet_mobile/repositories/photo_repository_provider_io.dart'
    as photo_io;
import 'package:haypet_mobile/repositories/record_sync_coordinator.dart';
import 'package:haypet_mobile/repositories/syncing_photo_repository.dart';
import 'package:haypet_mobile/services/sync_change_builder.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late _Harness h;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    h = _Harness();
  });
  tearDown(() => h.close());

  for (final operation in _operations) {
    group(operation, () {
      test('uses remote first and caches only the accepted result', () async {
        final before = await h.seedFor(operation);
        final started = Completer<void>();
        final response = Completer<http.Response>();
        h.reply = (_) {
          started.complete();
          return response.future;
        };
        final pending = h.operate(operation);
        await started.future;
        expect(h.hooks.calls, _snapshotCalls(operation));
        expect(await h.rows(), before);
        response.complete(h.response(operation));
        final result = await pending;
        await h.expectResult(operation, result, remote: true);
        expect(h.requests, 1);
      });

      test('rejects an invalid session before reading availability', () async {
        final before = await h.seedFor(operation);
        h.active = false;
        await expectLater(h.operate(operation), _staleSession);
        expect(h.sessionChecks, 0);
        expect(h.requests, 0);
        expect(h.hooks.calls, isEmpty);
        expect(await h.rows(), before);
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
      });

      for (final status in [401, 403, 409, 422, 500]) {
        test('propagates HTTP $status without touching local data', () async {
          final before = await h.seedFor(operation);
          h.reply = (_) async => http.Response('{"detail":"rejected"}', status);
          await expectLater(
            h.operate(operation),
            throwsA(isA<ApiException>()
                .having((error) => error.statusCode, 'status', status)),
          );
          expect(h.requests, 1);
          expect(h.hooks.calls, _snapshotCalls(operation));
          expect(await h.rows(), before);
        });
      }

      test('propagates malformed JSON without touching local data', () async {
        final before = await h.seedFor(operation);
        h.reply = (_) async => http.Response('not-json', 200);
        await expectLater(h.operate(operation), throwsFormatException);
        expect(h.hooks.calls, _snapshotCalls(operation));
        expect(await h.rows(), before);
      });

      if (operation != 'delete') {
        test('propagates response shape errors without touching local data',
            () async {
          final before = await h.seedFor(operation);
          h.reply = (_) async =>
              http.Response(operation == 'list' ? '{}' : '[]', 200);
          await expectLater(h.operate(operation), throwsA(isA<TypeError>()));
          expect(h.hooks.calls, _snapshotCalls(operation));
          expect(await h.rows(), before);
        });
      }

      for (final error in <Object>[
        const FileSystemException('local media read failed'),
        StateError('unexpected API failure'),
      ]) {
        test('propagates non-transport ${error.runtimeType}', () async {
          final before = await h.seedFor(operation);
          h.reply = (_) async => throw error;
          await expectLater(h.operate(operation), throwsA(same(error)));
          expect(h.hooks.calls, _snapshotCalls(operation));
          expect(await h.rows(), before);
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
        test('rejects stale remote ${error?.toString() ?? 'success'}',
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
          expect(h.requests, 1);
          expect(h.hooks.calls, _snapshotCalls(operation));
          expect(await h.rows(), before);
        });
      }

      for (final error in <Object?>[
        null,
        http.ClientException('offline'),
        const SocketException('offline'),
        TimeoutException('offline'),
      ]) {
        test('allows local work for ${error?.runtimeType ?? 'no session'}',
            () async {
          await h.seedFor(operation);
          if (error == null) {
            h.sessionCheck = () async => false;
          } else {
            h.reply = (_) async => throw error;
          }
          final result = await h.operate(operation);
          await h.expectResult(operation, result, remote: false);
          expect(h.requests, error == null ? 0 : 1);
          expect(h.hooks.calls,
              [if (error != null) ..._snapshotCalls(operation), operation]);
          // Enqueueing remains the notifier's responsibility.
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
        h.reply = (_) async => throw http.ClientException('offline');
        final rejected = expectLater(h.operate(operation), _staleSession);
        await Future<void>.delayed(Duration.zero);
        expect(h.requests, operation == 'list' ? 0 : 1);
        expect(h.hooks.calls, isEmpty);
        h.active = false;
        release.complete();
        await held;
        await rejected;
        expect(h.hooks.calls, isEmpty);
        expect(await h.rows(), before);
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
          h.hooks.error = error;
          h.hooks.readHooksToSkip = operation == 'list' ? 1 : 0;
          h.hooks.afterCall = (_) async {
            started.complete();
            await release.future;
          };
          final rejected = expectLater(h.operate(operation), _staleSession);
          await started.future;
          h.active = false;
          release.complete();
          await rejected;
          expect(h.hooks.calls, [..._snapshotCalls(operation), operation]);
          expect(await h.rows(), before);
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
          h.hooks.error = error;
          h.hooks.readHooksToSkip = operation == 'list' ? 1 : 0;
          await expectLater(h.operate(operation), throwsA(same(error)));
          expect(h.requests, 1);
          expect(h.hooks.calls, [..._snapshotCalls(operation), operation]);
          expect(await h.rows(), before);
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
      expect(await h.rows(), before);
    });

    for (final error in <Object>[
      StateError('cache write failed'),
      http.ClientException('cache dependency failed'),
      TimeoutException('cache dependency timed out'),
    ]) {
      test('$operation remote success does not mask ${error.runtimeType}',
          () async {
        final before = await h.seedFor(operation);
        h.hooks.error = error;
        h.hooks.writeHooksOnly = true;
        await expectLater(h.operate(operation), throwsA(same(error)));
        expect(h.requests, 1);
        expect(h.hooks.writes, 1);
        expect(await h.rows(), before);
      });
    }

    test('$operation commit failure rolls back without offline retry',
        () async {
      final before = await h.seedFor(operation);
      h.reply = (_) async {
        h.interceptor.failCommit = true;
        return h.response(operation);
      };
      await expectLater(
        h.operate(operation),
        throwsA(same(h.interceptor.commitError)),
      );
      h.interceptor.failCommit = false;
      expect(h.requests, 1);
      expect(h.hooks.writes, 1);
      expect(await h.rows(), before);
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
      await expectLater(h.operate(operation), throwsFormatException);
      expect(h.hooks.calls, _snapshotCalls(operation));
      expect(await h.rows(), before);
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
          expect(h.requests, 1);
          expect(await h.rows(), before);
          if (replacement != null) {
            h.reply = h.defaultReply;
            final listed = await replacement.listPhotos(_petId);
            expect(listed.single.name, 'Remote');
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
final _staleSession = throwsA(isA<StateError>()
    .having((error) => error.message, 'message', contains('Session changed')));

List<String> _snapshotCalls(String operation) =>
    operation == 'list' ? ['list'] : [];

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
      return repository
          .uploadMedia(_petId, filename: 'photo.jpg', bytes: [1, 2, 3]);
    default:
      throw ArgumentError.value(operation);
  }
}

class _Harness {
  _Harness() {
    db = AppDatabase(NativeDatabase.memory().interceptWith(interceptor));
    transport = MockClient((request) {
      requests++;
      tokens.add(request.headers['Authorization']);
      return reply(request);
    });
    repository = SyncingPhotoRepository(
      local: _PhotoCache(db, hooks),
      database: db,
      remote: ApiPhotoRepository(ApiClient(
        baseUrl: 'http://test.local/api/v1',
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

  final hooks = _CacheHooks();
  final interceptor = _CommitInterceptor();
  final tokens = <String?>[];
  late final AppDatabase db;
  late final MockClient transport;
  late final SyncingPhotoRepository repository;
  late Future<http.Response> Function(http.Request) reply;
  Future<bool> Function() sessionCheck = () async => true;
  bool active = true;
  int requests = 0;
  int sessionChecks = 0;

  Future<http.Response> defaultReply(http.Request request) async {
    final operation = request.url.path.endsWith('/media/upload')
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
          }),
          200);
    }
    return http.Response(
        jsonEncode(operation == 'list'
            ? [_data()]
            : _data(id: operation == 'create' ? 'server-created' : _photoId)),
        200);
  }

  Future<List<Map<String, dynamic>>> seedFor(String operation) async {
    if (operation != 'create') {
      await DriftPhotoRepository(db).createPhoto(_petId, _photo(name: 'Local'));
    }
    return rows();
  }

  Future<List<Map<String, dynamic>>> rows() async =>
      (await db.select(db.photoRows).get()).map((row) => row.toJson()).toList();

  Future<Object?> operate(String operation) => _operate(repository, operation);

  Future<void> expectResult(String operation, Object? result,
      {required bool remote}) async {
    final cached = await DriftPhotoRepository(db).listPhotos(_petId);
    switch (operation) {
      case 'delete':
        expect(result, isNull);
        expect(cached, isEmpty);
      case 'upload':
        final upload = result! as Map<String, dynamic>;
        expect(
            upload['url'],
            remote
                ? '/uploads/account-a/$_petId/photo.jpg'
                : 'local://$_petId/photo.jpg');
        expect(upload['size_bytes'], 3);
        expect(cached.single.name, 'Local');
        expect(hooks.calls, remote ? isEmpty : ['upload']);
      case 'list':
        final listed = result! as List<PetPhoto>;
        expect(listed.single.name, remote ? 'Remote' : 'Local');
        expect(cached.single.name, listed.single.name);
      case 'create':
      case 'update':
        final photo = result! as PetPhoto;
        expect(photo.name, remote ? 'Remote' : 'Draft');
        expect(photo.id,
            remote && operation == 'create' ? 'server-created' : _photoId);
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
      apiBaseUrlProvider.overrideWithValue('http://test.local/api/v1'),
      databaseProvider.overrideWith((ref) {
        final owner = ref.watch(sessionProvider.select((s) => s.accountUserId));
        return owner == 'account-b' ? other : db;
      }),
      accountApiClientProvider.overrideWith((ref) {
        final token = ref.watch(sessionProvider.select((s) => s.token));
        return ApiClient(
          baseUrl: 'http://test.local/api/v1',
          httpClient: transport,
          tokenProvider: () async => token,
        );
      }),
    ]);
  }

  Future<void> close() async {
    transport.close();
    await db.close();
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

  @override
  Future<Map<String, dynamic>> uploadMedia(String petId,
          {required String filename, required List<int> bytes}) =>
      hooks.run('upload',
          () => super.uploadMedia(petId, filename: filename, bytes: bytes));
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
