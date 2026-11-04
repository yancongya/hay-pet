import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/models/user_tag.dart';
import 'package:haypet_mobile/providers/database_providers.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/repositories/api_pet_repository.dart';
import 'package:haypet_mobile/repositories/api_user_tag_repository.dart';
import 'package:haypet_mobile/repositories/drift_pet_repository.dart';
import 'package:haypet_mobile/repositories/drift_user_tag_repository.dart';
import 'package:haypet_mobile/repositories/pet_repository.dart';
import 'package:haypet_mobile/repositories/pet_repository_provider_io.dart'
    as pet_io;
import 'package:haypet_mobile/repositories/record_sync_coordinator.dart';
import 'package:haypet_mobile/repositories/syncing_pet_repository.dart';
import 'package:haypet_mobile/repositories/syncing_user_tag_repository.dart';
import 'package:haypet_mobile/repositories/user_tag_repository.dart';
import 'package:haypet_mobile/repositories/user_tag_repository_provider_io.dart'
    as tag_io;
import 'package:haypet_mobile/services/sync_change_store.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
// Exercise the real store's asynchronous persistence boundary.
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

void main() {
  for (final type in ['pet', 'user_tag']) {
    group(type, () {
      late _Harness h;
      setUp(() {
        SharedPreferences.setMockInitialValues({});
        h = _Harness(type);
      });
      tearDown(() => h.close());

      final operations = [
        'list',
        if (type == 'pet') 'get',
        'create',
        'update',
        'delete'
      ];
      for (final operation in operations) {
        for (final available in [true, false]) {
          test(
              '$operation rejects invalidation at availability=$available completion',
              () async {
            final before = await h.seedFor(operation);
            h.sessionCheck = () {
              final result = Future<bool>.value(available);
              unawaited(result.then((_) {
                // Invalidate before the awaiting repository resumes. A nested
                // microtask can run after it has already returned/dispatched.
                h.active = false;
              }));
              return result;
            };
            await expectLater(h.operate(operation), throwsStateError);
            await h.expectUnchanged(before);
            expect(h.requests, 0);
          });
        }

        for (final status in [401, 403, 409, 422, 500]) {
          test('$operation propagates HTTP $status without local writes',
              () async {
            final before = await h.seedFor(operation);
            h.reply =
                (_) async => http.Response('{"detail":"rejected"}', status);
            await expectLater(
                h.operate(operation),
                throwsA(isA<ApiException>()
                    .having((error) => error.statusCode, 'status', status)));
            await h.expectUnchanged(before);
            expect(h.requests, 1);
            expect(h.hooks.writes, 0);
          });
        }

        test('$operation propagates malformed JSON without local writes',
            () async {
          final before = await h.seedFor(operation);
          h.reply = (_) async => http.Response('not-json', 200);
          await expectLater(h.operate(operation), throwsFormatException);
          await h.expectUnchanged(before);
          expect(h.hooks.writes, 0);
        });

        for (final failure in <Object?>[
          null,
          http.ClientException('closed old request'),
          const SocketException('old socket closed'),
          TimeoutException('old request expired'),
          ApiException(statusCode: 401, message: 'expired old account'),
          const FormatException('old response malformed'),
        ]) {
          test('stale $operation rejects ${failure?.runtimeType ?? 'success'}',
              () async {
            final before = await h.seedFor(operation);
            final started = Completer<void>();
            final response = Completer<http.Response>();
            h.reply = (_) {
              started.complete();
              return response.future;
            };
            final pending = h.operate(operation);
            final rejected = expectLater(pending, throwsStateError);
            await started.future;
            h.active = false;
            if (failure == null) {
              response.complete(h.response(operation));
            } else {
              response.completeError(failure);
            }
            await rejected;
            await h.expectUnchanged(before);
            expect(h.hooks.writes, 0);
          });
        }

        for (final failure in <Object>[
          http.ClientException('offline'),
          const SocketException('offline'),
          TimeoutException('offline'),
        ]) {
          test('$operation allows ${failure.runtimeType} offline fallback',
              () async {
            final before = await h.seedFor(operation);
            h.reply = (_) async => throw failure;
            await h.operate(operation);
            final queued = await h.store.listPending();
            if (operation == 'list' || operation == 'get') {
              expect(await h.rows(), before);
              expect(queued, isEmpty);
            } else {
              expect(queued, hasLength(1));
              expect(queued.single.entityType, type);
              expect(queued.single.action, operation);
              final rows = await h.rows();
              if (operation == 'delete') {
                expect(
                    type == 'pet'
                        ? rows.isEmpty
                        : rows.single['deletedAt'] != null,
                    isTrue);
              } else {
                expect(rows.single['name'], 'New');
                expect(queued.single.entityId, rows.single['id']);
              }
            }
            expect(h.requests, 1);
          });
        }

        test('stale $operation waits for the shared database gate then rejects',
            () async {
          final before = await h.seedFor(operation);
          final started = Completer<void>();
          final release = Completer<void>();
          final held = guardRecordCache(h.db, () async {
            started.complete();
            await release.future;
          });
          await started.future;
          final pending = h.operate(operation);
          final rejected = expectLater(pending, throwsStateError);
          h.active = false;
          release.complete();
          await held;
          await rejected;
          await h.expectUnchanged(before);
        });

        test('session change inside $operation cache write rolls back',
            () async {
          final before = await h.seedFor(operation);
          final started = Completer<void>();
          final release = Completer<void>();
          h.hooks.onWrite = () async {
            started.complete();
            await release.future;
          };
          final pending = h.operate(operation);
          final rejected = expectLater(pending, throwsStateError);
          await started.future;
          h.active = false;
          release.complete();
          await rejected;
          await h.expectUnchanged(before);
          expect(h.hooks.writes, 1);
        });

        for (final error in <Object>[
          StateError('local storage failed'),
          http.ClientException('local dependency failure'),
        ]) {
          test(
              '$operation cache failure ${error.runtimeType} never retries offline',
              () async {
            final before = await h.seedFor(operation);
            h.hooks.writeError = error;
            await expectLater(h.operate(operation), throwsA(same(error)));
            await h.expectUnchanged(before);
            expect(h.requests, 1);
            expect(h.hooks.writes, 1);
          });
        }

        test('$operation transaction commit failure is not offline fallback',
            () async {
          final before = await h.seedFor(operation);
          h.reply = (_) async {
            h.interceptor.failCommit = true;
            return h.response(operation);
          };
          await expectLater(h.operate(operation), throwsStateError);
          h.interceptor.failCommit = false;
          await h.expectUnchanged(before);
          expect(h.requests, 1);
        });
      }

      for (final operation in ['create', 'update', 'delete']) {
        test('stale offline $operation rolls back before enqueue', () async {
          final before = await h.seedFor(operation);
          h.reply = (_) async => throw http.ClientException('offline');
          h.hooks.onWrite = () async => h.active = false;
          await expectLater(h.operate(operation), throwsStateError);
          await h.expectUnchanged(before);
        });

        for (final key in ['sync.pending_changes.v1', 'sync.pending_count']) {
          test(
              'session change during $operation $key write rolls back row and queue',
              () async {
            final before = await h.seedFor(operation);
            final backend = _ControlledPreferences();
            SharedPreferencesStorePlatform.instance = backend;
            final started = Completer<void>();
            final release = Completer<void>();
            var blocked = false;
            backend.onWrite = (writtenKey) async {
              if (!blocked && writtenKey == 'flutter.$key') {
                blocked = true;
                started.complete();
                await release.future;
              }
            };
            h.reply = (_) async => throw http.ClientException('offline');
            final pending = h.operate(operation);
            final rejected = expectLater(pending, throwsStateError);
            await started.future;
            h.active = false;
            release.complete();
            await rejected;
            await h.expectUnchanged(before);
            expect(await backend.getAll(), isEmpty);
          });
        }
      }

      for (final available in [true, false]) {
        test(
            'session change during availability=$available rejects local and remote paths',
            () async {
          final session = Completer<bool>();
          h.sessionCheck = () => session.future;
          final pending = h.operate('create');
          final rejected = expectLater(pending, throwsStateError);
          h.active = false;
          session.complete(available);
          await rejected;
          await h.expectUnchanged([]);
          expect(h.requests, 0);
        });
      }

      test('availability errors propagate without local writes', () async {
        final error = StateError('session lookup failed');
        h.sessionCheck = () async => throw error;
        await expectLater(h.operate('create'), throwsA(same(error)));
        await h.expectUnchanged([]);
        expect(h.requests, 0);
      });

      for (final action in ['switch', 'logout', 'dispose']) {
        for (final offline in [false, true]) {
          test(
              'native provider binds account client and rejects $action offline=$offline',
              () async {
            final before = await h.seedFor('update');
            final container = ProviderContainer(overrides: [
              databaseProvider.overrideWithValue(h.db),
              accountApiClientProvider.overrideWith((ref) {
                final token =
                    ref.watch(sessionProvider.select((state) => state.token));
                return ApiClient(
                    httpClient: h.transport, tokenProvider: () async => token);
              }),
            ]);
            var disposed = false;
            addTearDown(() {
              if (!disposed) container.dispose();
            });
            await container
                .read(sessionProvider.notifier)
                .setToken('account-a', verifiedUserId: 'account-a');
            final started = Completer<void>();
            final response = Completer<http.Response>();
            h.reply = (request) {
              expect(request.headers['Authorization'], 'Bearer account-a');
              started.complete();
              return response.future;
            };
            final Future<void> Function() mutate;
            if (type == 'pet') {
              final provider =
                  Provider<PetRepository>(pet_io.createPetRepository);
              final repository = container.read(provider);
              mutate = () async {
                await repository.updatePet(h.id, _petDraft);
              };
            } else {
              final provider =
                  Provider<UserTagRepository>(tag_io.createUserTagRepository);
              final repository = container.read(provider);
              mutate = () async {
                await repository.updateTag(h.id, _tagDraft);
              };
            }
            final pending = mutate();
            final rejected = expectLater(pending, throwsStateError);
            await started.future;
            switch (action) {
              case 'switch':
                await container
                    .read(sessionProvider.notifier)
                    .setToken('account-b');
              case 'logout':
                await container.read(sessionProvider.notifier).logout();
              case 'dispose':
                container.dispose();
                disposed = true;
            }
            if (offline) {
              response.completeError(http.ClientException('closed'));
            } else {
              response.complete(h.response('update'));
            }
            await rejected;
            await expectLater(mutate(), throwsStateError);
            await h.expectUnchanged(before);
            expect(h.requests, 1);
          });
        }
      }
    });
  }
}

const _petDraft = PetDraft(name: 'New', type: 'parrot');
const _tagDraft = UserTagDraft(scope: UserTagScope.event, name: 'New');

class _Harness {
  _Harness(this.type) {
    db = AppDatabase(NativeDatabase.memory().interceptWith(interceptor));
    transport = MockClient((request) {
      requests++;
      return reply(request);
    });
    final api = ApiClient(
        httpClient: transport, tokenProvider: () async => 'account-a');
    pet = SyncingPetRepository(
      local: _PetCache(db, hooks),
      database: db,
      remote: ApiPetRepository(api),
      hasRemoteSession: () => sessionCheck(),
      isCurrentSession: () => active,
      changeStore: store,
    );
    tag = SyncingUserTagRepository(
      local: _TagCache(db, hooks),
      remote: ApiUserTagRepository(api),
      hasRemoteSession: () => sessionCheck(),
      isCurrentSession: () => active,
      changeStore: store,
    );
    reply = (request) async => response(request.method == 'GET' &&
            (request.url.path.endsWith('/pets') ||
                request.url.path.endsWith('/tags'))
        ? 'list'
        : 'update');
  }

  final String type;
  final id = 'existing';
  final store = const SyncChangeStore();
  final hooks = _CacheHooks();
  final interceptor = _CommitInterceptor();
  late final AppDatabase db;
  late final MockClient transport;
  late final SyncingPetRepository pet;
  late final SyncingUserTagRepository tag;
  late Future<http.Response> Function(http.Request) reply;
  Future<bool> Function() sessionCheck = () async => true;
  bool active = true;
  int requests = 0;

  Map<String, dynamic> data({String name = 'Remote'}) => {
        'id': id,
        'name': name,
        'type': 'parrot',
        'user_id': 'account-a',
        'scope': 'event',
        'normalized_name': name.toLowerCase(),
        'created_at': '2026-11-05T00:00:00Z',
        'updated_at': '2026-11-05T00:00:00Z',
      };

  http.Response response(String operation) =>
      http.Response(jsonEncode(operation == 'list' ? [data()] : data()), 200);

  Future<List<Map<String, dynamic>>> seedFor(String operation) async {
    if (operation != 'create') {
      if (type == 'pet') {
        await DriftPetRepository(db)
            .upsertPet(Pet.fromJson(data(name: 'Local')));
      } else {
        await DriftUserTagRepository(db)
            .upsertTag(UserTag.fromJson(data(name: 'Local')));
      }
    }
    return rows();
  }

  Future<List<Map<String, dynamic>>> rows() async => type == 'pet'
      ? (await db.select(db.petRows).get()).map((row) => row.toJson()).toList()
      : (await db.select(db.userTagRows).get())
          .map((row) => row.toJson())
          .toList();

  Future<void> expectUnchanged(List<Map<String, dynamic>> before) async {
    expect(await rows(), before);
    expect(await store.listPending(), isEmpty);
  }

  Future<void> operate(String operation) async {
    if (type == 'pet') {
      switch (operation) {
        case 'list':
          await pet.listPets();
        case 'get':
          await pet.getPet(id);
        case 'create':
          await pet.createPet(_petDraft);
        case 'update':
          await pet.updatePet(id, _petDraft);
        case 'delete':
          await pet.deletePet(id);
      }
    } else {
      switch (operation) {
        case 'list':
          await tag.listTags(scope: UserTagScope.event);
        case 'create':
          await tag.createTag(_tagDraft);
        case 'update':
          await tag.updateTag(id, _tagDraft);
        case 'delete':
          await tag.deleteTag(id);
      }
    }
  }

  Future<void> close() async {
    transport.close();
    await db.close();
  }
}

class _CacheHooks {
  int writes = 0;
  Object? writeError;
  Future<void> Function()? onWrite;

  Future<T> write<T>(Future<T> Function() operation) async {
    final result = await operation();
    writes++;
    await onWrite?.call();
    final error = writeError;
    if (error != null) throw error;
    return result;
  }
}

class _PetCache extends DriftPetRepository {
  _PetCache(super.database, this.hooks);
  final _CacheHooks hooks;

  @override
  Future<Pet> createPet(PetDraft draft) =>
      hooks.write(() => super.createPet(draft));
  @override
  Future<Pet> updatePet(String id, PetDraft draft) =>
      hooks.write(() => super.updatePet(id, draft));
  @override
  Future<void> deletePet(String id) => hooks.write(() => super.deletePet(id));
  @override
  Future<void> upsertPet(Pet pet) => hooks.write(() => super.upsertPet(pet));
  @override
  Future<void> replaceAll(List<Pet> pets) =>
      hooks.write(() => super.replaceAll(pets));
}

class _TagCache extends DriftUserTagRepository {
  _TagCache(super.database, this.hooks);
  final _CacheHooks hooks;

  @override
  Future<void> upsertTag(UserTag tag) =>
      hooks.write(() => super.upsertTag(tag));
  @override
  Future<void> deleteTag(String id) => hooks.write(() => super.deleteTag(id));
}

class _CommitInterceptor extends QueryInterceptor {
  bool failCommit = false;

  @override
  Future<void> commitTransaction(TransactionExecutor inner) {
    if (failCommit) throw StateError('Local commit failed');
    return super.commitTransaction(inner);
  }
}

class _ControlledPreferences extends InMemorySharedPreferencesStore {
  _ControlledPreferences() : super.withData({});
  Future<void> Function(String)? onWrite;

  @override
  Future<bool> setValue(String valueType, String key, Object value) async {
    await super.setValue(valueType, key, value);
    await onWrite?.call(key);
    return true;
  }
}
