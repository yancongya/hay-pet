import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/models/sync_change.dart';
import 'package:haypet_mobile/models/user_tag.dart';
import 'package:haypet_mobile/providers/account_storage_providers.dart';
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
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/drift_sync_change_store.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final type in ['pet', 'user_tag']) {
    group(type, () {
      late _Harness h;
      setUp(() async {
        SharedPreferences.setMockInitialValues({});
        h = _Harness(type);
        await h.store.listPending();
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
        final isRead = operation == 'list' || operation == 'get';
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

        for (final status in [400, 401, 403, 409, 422, 500]) {
          test('$operation HTTP $status respects its persistence phase',
              () async {
            final before = await h.seedFor(operation);
            h.reply =
                (_) async => http.Response('{"detail":"rejected"}', status);
            if (!isRead && status >= 500) {
              await h.operate(operation);
              await h.expectSaved(operation);
            } else {
              await expectLater(
                  h.operate(operation),
                  throwsA(isA<ApiException>()
                      .having((error) => error.statusCode, 'status', status)));
              if (type == 'pet' && operation == 'delete') {
                await h.expectSaved(operation);
                expect(
                    (await h.db.select(h.db.petDeletionRows).getSingle())
                        .snapshotJson,
                    isNotNull);
              } else {
                await h.expectUnchanged(before);
              }
            }
            expect(h.requests, 1);
            if (isRead) expect(h.hooks.writes, 0);
          });
        }

        test('$operation malformed JSON respects its persistence phase',
            () async {
          final before = await h.seedFor(operation);
          h.reply = (_) async => http.Response('not-json', 200);
          if (isRead) {
            await expectLater(h.operate(operation), throwsFormatException);
            await h.expectUnchanged(before);
            expect(h.hooks.writes, 0);
          } else {
            await h.operate(operation);
            await h.expectSaved(operation);
            expect(h.hooks.writes, 1);
          }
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
            final durableRows = await h.rows();
            final durableQueue = await h.pendingJson();
            if (!isRead) await h.expectSaved(operation);
            h.active = false;
            if (failure == null) {
              response.complete(
                  isRead ? h.response(operation) : h.receipt(h.lastRequest!));
            } else {
              response.completeError(failure);
            }
            await rejected;
            if (isRead) {
              await h.expectUnchanged(before);
              expect(h.hooks.writes, 0);
            } else {
              expect(await h.rows(), durableRows);
              expect(await h.pendingJson(), durableQueue);
              expect(h.hooks.writes, 1);
            }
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
            expect(h.requests, isRead ? 1 : 0);
            expect(h.hooks.writes, 1);
          });
        }

        test('$operation transaction commit failure is not offline fallback',
            () async {
          final before = await h.seedFor(operation);
          h.hooks.onWrite = () async {
            h.interceptor.failCommit = true;
          };
          await expectLater(h.operate(operation), throwsStateError);
          h.interceptor.failCommit = false;
          await h.expectUnchanged(before);
          expect(h.requests, isRead ? 1 : 0);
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

        for (final phase in ['before enqueue', 'after enqueue']) {
          test('session change $phase for $operation rolls back row and queue',
              () async {
            final before = await h.seedFor(operation);
            final started = Completer<void>();
            final release = Completer<void>();
            h.store.holdAfterEnqueue = phase == 'after enqueue';
            h.store.onEnqueue = () async {
              started.complete();
              await release.future;
            };
            h.reply = (_) async => throw http.ClientException('offline');
            final pending = h.operate(operation);
            final rejected = expectLater(pending, throwsStateError);
            await started.future;
            h.active = false;
            release.complete();
            await rejected;
            await h.expectUnchanged(before);
            expect(h.requests, 0);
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

      test('visitor factory keeps CRUD local without constructing a queue',
          () async {
        final container = ProviderContainer(overrides: [
          databaseProvider.overrideWithValue(h.db),
          accountApiClientProvider
              .overrideWithValue(ApiClient(httpClient: h.transport)),
          syncChangeStoreProvider.overrideWith((ref) {
            throw StateError('Visitor must not construct a sync queue');
          }),
        ]);
        addTearDown(container.dispose);
        await container.read(sessionProvider.notifier).logout();
        if (type == 'pet') {
          final repository = container
              .read(Provider<PetRepository>(pet_io.createPetRepository));
          expect(repository, isA<DriftPetRepository>());
          final created = await repository.createPet(_petDraft);
          expect((await repository.updatePet(created.id, _petDraft)).id,
              created.id);
          await repository.deletePet(created.id);
          expect(await repository.listPets(), isEmpty);
        } else {
          final repository = container.read(
              Provider<UserTagRepository>(tag_io.createUserTagRepository));
          expect(repository, isA<DriftUserTagRepository>());
          final created = await repository.createTag(_tagDraft);
          expect((await repository.updateTag(created.id, _tagDraft)).id,
              created.id);
          await repository.deleteTag(created.id);
          expect(await repository.listTags(), isEmpty);
        }
        expect(h.requests, 0);
        expect(await h.db.select(h.db.syncOutboxRows).get(), isEmpty);
      });

      for (final action in ['switch', 'logout', 'dispose']) {
        for (final offline in [false, true]) {
          test(
              'native provider binds account client and rejects $action offline=$offline',
              () async {
            final before = await h.seedFor('update');
            final otherDatabase = AppDatabase.memory();
            addTearDown(otherDatabase.close);
            final container = ProviderContainer(overrides: [
              apiBaseUrlProvider.overrideWithValue(h.scope.backendUrl),
              databaseProvider.overrideWith((ref) =>
                  ref.watch(accountStorageScopeProvider).userId == 'account-a'
                      ? h.db
                      : otherDatabase),
              accountApiClientProvider.overrideWith((ref) {
                final token =
                    ref.watch(sessionProvider.select((state) => state.token));
                return ApiClient(
                    baseUrl: h.scope.backendUrl,
                    httpClient: h.transport,
                    tokenProvider: () async => token);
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
            await h.expectSaved('update');
            final durableRows = await h.rows();
            final durableQueue = await h.pendingJson();
            expect(durableRows, isNot(before));
            switch (action) {
              case 'switch':
                await container
                    .read(sessionProvider.notifier)
                    .setToken('account-b', verifiedUserId: 'account-b');
              case 'logout':
                await container.read(sessionProvider.notifier).logout();
              case 'dispose':
                container.dispose();
                disposed = true;
            }
            if (offline) {
              response.completeError(http.ClientException('closed'));
            } else {
              response.complete(h.receipt(h.lastRequest!));
            }
            await rejected;
            await expectLater(mutate(), throwsStateError);
            expect(await h.rows(), durableRows);
            expect(await h.pendingJson(), durableQueue);
            expect(await otherDatabase.select(otherDatabase.petRows).get(),
                isEmpty);
            expect(await otherDatabase.select(otherDatabase.userTagRows).get(),
                isEmpty);
            expect(
                await otherDatabase.select(otherDatabase.syncOutboxRows).get(),
                isEmpty);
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
    store =
        _Queue(db, scope: scope, deletionHooks: type == 'pet' ? hooks : null);
    transport = MockClient((request) {
      requests++;
      lastRequest = request;
      if (request.method != 'GET') {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/v1/sync/push');
      }
      return reply(request);
    });
    final api = ApiClient(
        baseUrl: scope.backendUrl,
        httpClient: transport,
        tokenProvider: () async => 'account-a');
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
    reply = (request) async => request.method == 'GET'
        ? response(request.url.path.endsWith('/pets') ||
                request.url.path.endsWith('/tags')
            ? 'list'
            : 'get')
        : receipt(request);
  }

  final String type;
  final id = 'existing';
  final scope = AccountStorageScope.account(
      backendUrl: 'https://session.test/api/v1', userId: 'account-a');
  late final _Queue store;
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
  http.Request? lastRequest;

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

  http.Response receipt(http.Request request) {
    final changes = (jsonDecode(request.body)
        as Map<String, dynamic>)['changes'] as List<dynamic>;
    return http.Response(
        jsonEncode({
          'results': [
            for (final change in changes)
              {
                'entity_type': change['entity_type'],
                'entity_id': change['entity_id'],
                'status': 'accepted',
                'effective_updated_at': change['updated_at'],
              },
          ],
        }),
        200);
  }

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
    expect(await db.select(db.petDeletionRows).get(), isEmpty);
  }

  Future<List<Map<String, dynamic>>> pendingJson() async =>
      (await store.listPending()).map((change) => change.toJson()).toList();

  Future<void> expectSaved(String operation) async {
    final pending = (await store.listPending()).single;
    final saved = await rows();
    expect(pending.entityType, type);
    expect(pending.action, operation);
    if (operation == 'delete') {
      expect(pending.entityId, id);
      if (type == 'pet') {
        expect(saved, isEmpty);
      } else {
        expect(saved.single['deletedAt'], isNotNull);
        expect(saved.single['enabled'], isFalse);
      }
    } else {
      expect(saved.single['name'], 'New');
      expect(pending.entityId, saved.single['id']);
      expect(pending.data!['name'], 'New');
    }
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

class _Queue extends DriftSyncChangeStore {
  _Queue(super.database, {required super.scope, this.deletionHooks});
  final _CacheHooks? deletionHooks;
  Future<void> Function()? onEnqueue;
  bool holdAfterEnqueue = false;

  @override
  Future<void> enqueue(PendingSyncChange change,
      {bool Function()? isCurrentSession}) async {
    if (!holdAfterEnqueue) await onEnqueue?.call();
    await super.enqueue(change, isCurrentSession: isCurrentSession);
    // Native tree deletion no longer calls the raw parent cache's delete hook.
    // Inject after its complete tree/marker/outbox write, before outer COMMIT.
    if (change.entityType == 'pet' && change.action == 'delete') {
      await deletionHooks?.write(() async {});
    }
    if (holdAfterEnqueue) await onEnqueue?.call();
  }
}
