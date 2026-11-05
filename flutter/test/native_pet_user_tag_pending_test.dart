import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/models/sync_change.dart';
import 'package:haypet_mobile/models/user_tag.dart';
import 'package:haypet_mobile/models/weight_record.dart';
import 'package:haypet_mobile/repositories/api_pet_repository.dart';
import 'package:haypet_mobile/repositories/api_user_tag_repository.dart';
import 'package:haypet_mobile/repositories/drift_pet_repository.dart';
import 'package:haypet_mobile/repositories/drift_user_tag_repository.dart';
import 'package:haypet_mobile/repositories/drift_weight_repository.dart';
import 'package:haypet_mobile/repositories/syncing_pet_repository.dart';
import 'package:haypet_mobile/repositories/syncing_user_tag_repository.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/drift_sync_change_store.dart';
import 'package:haypet_mobile/services/sync_change_builder.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final type in ['pet', 'user_tag']) {
    group(type, () {
      late _Harness h;
      setUp(() {
        SharedPreferences.setMockInitialValues({});
        h = _Harness(type);
      });
      tearDown(() => h.close());

      for (final versions in ['increasing', 'equal', 'decreasing']) {
        for (final firstCompletesFirst in [true, false]) {
          test(
              'concurrent lists keep newest remote data: $versions, first completes first=$firstCompletesFirst',
              () async {
            await h.seed();
            final firstRead = h.holdReads();
            final first = h.list();
            await firstRead.started.future;
            h.recreateRepositories();
            final secondRead = h.holdReads();
            final second = h.list();
            await secondRead.started.future;
            final firstStamp = versions == 'decreasing'
                ? '2026-11-05T00:00:02.123456Z'
                : '2026-11-05T00:00:01.123456Z';
            final secondStamp = versions == 'equal'
                ? firstStamp
                : versions == 'decreasing'
                    ? '2026-11-05T00:00:01.654321Z'
                    : '2026-11-05T00:00:02.654321Z';
            final firstResponse = h.listResponse([
              h.data(name: 'First request', updatedAt: firstStamp),
            ]);
            final secondResponse = h.listResponse([
              h.data(name: 'Second request', updatedAt: secondStamp),
            ]);
            late List<Map<String, dynamic>> lastResult;
            if (firstCompletesFirst) {
              firstRead.response.complete(firstResponse);
              await first;
              secondRead.response.complete(secondResponse);
              lastResult = await second;
            } else {
              secondRead.response.complete(secondResponse);
              await second;
              firstRead.response.complete(firstResponse);
              lastResult = await first;
            }
            final expected =
                versions == 'decreasing' ? 'First request' : 'Second request';
            expect(lastResult.single['name'], expected);
            expect((await h.rows()).single['name'], expected);
            expect(await h.store.listPending(), isEmpty);
          });
        }
      }

      for (final failure in ['write', 'partial write', 'commit']) {
        test('failed remote list $failure does not advance the tracker',
            () async {
          await h.seed();
          final before = await h.rows();
          final held = h.holdReads();
          final older = h.list();
          await held.started.future;
          h.recreateRepositories();
          h.reply = (_) async {
            if (failure == 'write') {
              h.hooks.failNext = true;
            } else if (failure == 'partial write') {
              h.hooks.failOnWrite = 2;
            } else {
              h.interceptor.failNext = true;
            }
            return h.listResponse([
              h.data(
                  name: 'Rolled back',
                  updatedAt: '2026-11-05T00:00:02.123456Z'),
              if (failure == 'partial write') h.data(id: 'other'),
            ]);
          };
          await expectLater(h.list(), throwsStateError);
          expect(await h.rows(), before);
          held.response.complete(h.listResponse([
            h.data(
                name: 'Accepted after rollback',
                updatedAt: '2026-11-05T00:00:01.654321Z'),
          ]));
          expect((await older).single['name'], 'Accepted after rollback');
          expect((await h.rows()).single['name'], 'Accepted after rollback');
          expect(await h.store.listPending(), isEmpty);
        });
      }

      test('editing an unpushed creation retains the create operation',
          () async {
        h.offline();
        await h.mutate('create', name: 'First');
        await h.mutate('update', name: 'Edited');
        final pending = await h.store.listPending();
        expect(pending, hasLength(1));
        expect(pending.single.action, 'create');
        expect(pending.single.data!['name'], 'Edited');
      });

      for (final action in ['create', 'update', 'delete']) {
        test('list and get preserve pending $action against stale data',
            () async {
          if (action != 'create') await h.seed();
          h.offline();
          await h.mutate(action);
          final before = await h.rows();
          for (final omitted in [true, false]) {
            h.reply = (_) async =>
                h.listResponse(omitted ? [] : [h.data(name: 'Old')]);
            final rows = await h.list();
            expect(rows.map((row) => row['name']),
                action == 'delete' ? isEmpty : ['Edited']);
            expect(await h.rows(), before);
          }
          if (type == 'pet') {
            final requests = h.requests;
            h.reply = (_) async => http.Response('{}', 404);
            expect((await h.pet.getPet(h.id))?.name,
                action == 'delete' ? null : 'Edited');
            expect(h.requests, requests);
          }
          expect((await h.store.listPending()).single.action, action);
        });

        test('pending $action at list start survives acknowledgement',
            () async {
          if (action != 'create') await h.seed();
          h.offline();
          await h.mutate(action);
          final before = await h.rows();
          final read = h.holdReads();
          final listing = h.list();
          await read.started.future;
          await h.acknowledge();
          read.response.complete(h.listResponse([h.data(name: 'Old')]));
          expect((await listing).map((row) => row['name']),
              action == 'delete' ? isEmpty : ['Edited']);
          expect(await h.rows(), before);
          expect(await h.store.listPending(), isEmpty);
        });

        test('in-flight list preserves concurrent $action after queue ack',
            () async {
          if (action != 'create') await h.seed();
          final read = h.holdReads();
          final listing = h.list();
          await read.started.future;
          // Providers can recreate wrappers while the older read is pending.
          h.recreateRepositories();
          await h.mutate(action);
          final before = await h.rows();
          await h.acknowledge();
          read.response.complete(
              h.listResponse(action == 'create' ? [] : [h.data(name: 'Old')]));
          expect((await listing).map((row) => row['name']),
              action == 'delete' ? isEmpty : ['Edited']);
          expect(await h.rows(), before);
        });

        for (final phase in ['before enqueue', 'after enqueue']) {
          test('$action queue failure rolls back local storage ($phase)',
              () async {
            if (action != 'create') await h.seed();
            await h.store.listPending();
            final before = await h.rows();
            h.store.failAt = phase;
            h.offline();
            await expectLater(h.mutate(action), throwsStateError);
            expect(await h.rows(), before);
            expect(await h.store.listPending(), isEmpty);
            expect(h.requests, 0);
            await h.mutate(action);
            expect(await h.store.countPending(), 1);
          });
        }
      }

      test('pending create edits and deletes keep the ID through sync push',
          () async {
        h.offline();
        await h.mutate('create');
        final id = h.id;
        final requests = h.requests;
        await h.mutate('update', name: 'Changed again');
        expect(h.id, id);
        expect((await h.store.listPending()).single.entityId, id);
        expect((await h.store.listPending()).single.data!['name'],
            'Changed again');
        await h.mutate('delete');
        expect(h.requests, requests + 2);
        expect((await h.store.listPending()).single.action, 'delete');
      });

      test('snapshot comparison catches same-timestamp writes outside wrapper',
          () async {
        await h.seed();
        final read = h.holdReads();
        final listing = h.list();
        await read.started.future;
        await h.seed(name: 'Changed without timestamp');
        read.response.complete(h.listResponse([h.data(name: 'Old')]));
        expect((await listing).single['name'], 'Changed without timestamp');
      });

      test('in-flight list also preserves an acknowledged local mutation',
          () async {
        await h.seed();
        final read = h.holdReads(remoteWrites: true);
        final listing = h.list();
        await read.started.future;
        await h.mutate('update');
        expect(await h.store.listPending(), isEmpty);
        read.response.complete(h.listResponse([h.data(name: 'Old')]));
        expect((await listing).single['name'], 'Edited');
      });

      for (final failure in ['write', 'commit']) {
        test('failed $failure does not poison the in-flight read guard',
            () async {
          await h.seed();
          final before = await h.rows();
          final read = h.holdReads(remoteWrites: true);
          final listing = h.list();
          await read.started.future;
          if (failure == 'write') {
            h.hooks.failNext = true;
          } else {
            h.hooks.onWrite = () {
              h.hooks.onWrite = null;
              h.interceptor.failNext = true;
            };
          }
          await expectLater(h.mutate('update'), throwsStateError);
          expect(await h.rows(), before);
          expect(await h.store.listPending(), isEmpty);
          // The failed local transaction prevents a mutation HTTP request.
          expect(h.requests, 1);
          expect(h.hooks.writes, 1);
          read.response.complete(
              h.listResponse([h.data(name: 'Accepted after rollback')]));
          expect((await listing).single['name'], 'Accepted after rollback');
        });
      }

      test('remote list cache failure rolls back the whole merge', () async {
        await h.seed();
        final before = await h.rows();
        h.reply = (_) async => h.listResponse([
              h.data(name: 'First'),
              h.data(id: 'other', name: 'Second'),
            ]);
        h.hooks.failOnWrite = 2;
        await expectLater(h.list(), throwsStateError);
        expect(await h.rows(), before);
        expect(await h.store.listPending(), isEmpty);
        expect(h.requests, 1);
        expect((await h.list()).map((row) => row['name']),
            unorderedEquals(['First', 'Second']));
      });
    });
  }

  group('pet get and children', () {
    late _Harness h;
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      h = _Harness('pet');
    });
    tearDown(() => h.close());

    for (final (firstKind, secondKind) in [
      ('get', 'get'),
      ('get', 'list'),
      ('list', 'get'),
    ]) {
      for (final outcome in ['updated', 'deleted', 'created']) {
        for (final firstCompletesFirst in [true, false]) {
          test(
              '$firstKind/$secondKind share remote ordering for $outcome, first completes first=$firstCompletesFirst',
              () async {
            await h.seed();
            final firstRead = h.holdReads();
            final first = h.read(firstKind);
            await firstRead.started.future;
            h.recreateRepositories();
            final secondRead = h.holdReads();
            final second = h.read(secondKind);
            await secondRead.started.future;
            final firstResponse = h.readResponse(
                firstKind,
                outcome == 'created'
                    ? null
                    : h.data(
                        name: 'Old', updatedAt: '2026-11-05T00:00:01.123456Z'));
            final secondResponse = h.readResponse(
                secondKind,
                outcome == 'deleted'
                    ? null
                    : h.data(
                        name: 'New', updatedAt: '2026-11-05T00:00:02.654321Z'));
            late List<Map<String, dynamic>> lastResult;
            if (firstCompletesFirst) {
              firstRead.response.complete(firstResponse);
              await first;
              secondRead.response.complete(secondResponse);
              lastResult = await second;
            } else {
              secondRead.response.complete(secondResponse);
              await second;
              firstRead.response.complete(firstResponse);
              lastResult = await first;
            }
            final expected = outcome == 'deleted' ? <String>[] : ['New'];
            expect(lastResult.map((row) => row['name']), expected);
            expect((await h.rows()).map((row) => row['name']), expected);
            expect(await h.store.listPending(), isEmpty);
          });
        }
      }
    }

    for (final olderKind in ['get', 'list']) {
      for (final failure in ['write', 'commit']) {
        test('failed get $failure does not block older $olderKind response',
            () async {
          await h.seed();
          final before = await h.rows();
          final held = h.holdReads();
          final older = h.read(olderKind);
          await held.started.future;
          h.recreateRepositories();
          h.reply = (_) async {
            if (failure == 'write') {
              h.hooks.failNext = true;
            } else {
              h.interceptor.failNext = true;
            }
            return h.readResponse(
                'get',
                h.data(
                    name: 'Rolled back',
                    updatedAt: '2026-11-05T00:00:02.123456Z'));
          };
          await expectLater(h.pet.getPet(h.id), throwsStateError);
          expect(await h.rows(), before);
          held.response.complete(h.readResponse(
              olderKind,
              h.data(
                  name: 'Accepted after rollback',
                  updatedAt: '2026-11-05T00:00:01.654321Z')));
          expect((await older).single['name'], 'Accepted after rollback');
          expect((await h.rows()).single['name'], 'Accepted after rollback');
          expect(await h.store.listPending(), isEmpty);
        });
      }
    }

    for (final action in ['update', 'delete']) {
      for (final missing in [true, false]) {
        test(
            'stale get missing=$missing preserves concurrent $action after ack',
            () async {
          await h.seed();
          final read = h.holdReads();
          final getting = h.pet.getPet(h.id);
          await read.started.future;
          await h.mutate(action);
          await h.acknowledge();
          read.response.complete(missing
              ? http.Response('{}', 404)
              : http.Response(jsonEncode(h.data(name: 'Old')), 200));
          expect((await getting)?.name, action == 'delete' ? null : 'Edited');
          expect((await h.petLocal.getPet(h.id))?.name,
              action == 'delete' ? null : 'Edited');
        });
      }
    }

    test(
        'create then delete while list is in flight cannot resurrect absent ID',
        () async {
      final read = h.holdReads();
      final listing = h.list();
      await read.started.future;
      await h.mutate('create');
      final stale = h.data(name: 'Created then deleted');
      await h.mutate('delete');
      await h.acknowledge();
      read.response.complete(h.listResponse([stale]));
      expect(await listing, isEmpty);
      expect(await h.petLocal.getPet(h.id), isNull);
    });

    test('clean list and get remove only absent pets', () async {
      await h.seed();
      h.reply = (_) async => h.listResponse([]);
      expect(await h.list(), isEmpty);
      await h.seed();
      h.reply = (_) async => http.Response('{}', 404);
      expect(await h.pet.getPet(h.id), isNull);
      expect(await h.petLocal.getPet(h.id), isNull);
    });

    for (final included in [true, false]) {
      test('pet refresh never cascades pending children, included=$included',
          () async {
        await h.seed();
        await h.db.customStatement('''
          CREATE TRIGGER test_pet_cascade AFTER DELETE ON pet_rows
          BEGIN DELETE FROM weight_rows WHERE pet_id = OLD.id; END
        ''');
        final weights = DriftWeightRepository(h.db);
        final child = await weights.createWeight(h.id,
            const WeightDraft(weight: 100, unit: 'g', date: '2026-11-05'));
        await h.store
            .enqueue(weightSyncChange(record: child, action: 'create'));
        final read = h.holdReads();
        final listing = h.list();
        await read.started.future;
        await h.acknowledge();
        read.response
            .complete(h.listResponse(included ? [h.data(name: 'Remote')] : []));
        expect((await listing).single['id'], h.id);
        expect((await weights.listWeights(h.id)).single.id, child.id);
        expect(h.petLocal.replacements, 0);
      });
    }

    for (final type in ['weight', 'expense', 'event', 'photo']) {
      test('missing pet is retained for pending $type ownership', () async {
        await h.seed();
        await h.store.enqueue(PendingSyncChange(
          localId: '$type:child',
          entityType: type,
          entityId: 'child',
          action: 'update',
          updatedAt: DateTime.utc(2026, 11, 5),
          data: {'pet_id': h.id},
        ));
        h.reply = (_) async => h.listResponse([]);
        expect((await h.list()).single['id'], h.id);
        h.reply = (_) async => http.Response('{}', 404);
        expect((await h.pet.getPet(h.id))?.id, h.id);
      });
    }

    for (final type in ['weight', 'expense', 'event', 'photo']) {
      for (final mode in ['list', 'get']) {
        test(
            'pet $mode retains $type changed by one microsecond during remote read',
            () async {
          await h.seed();
          final first = DateTime.utc(2026, 11, 5, 12, 0, 0, 123, 456);
          final next = first.add(const Duration(microseconds: 1));
          final db = h.db;
          switch (type) {
            case 'weight':
              await db.into(db.weightRows).insert(WeightRowsCompanion.insert(
                  id: 'child',
                  petId: h.id,
                  weight: 42,
                  date: '2026-11-05',
                  createdAt: first,
                  updatedAt: first));
            case 'expense':
              await db.into(db.expenseRows).insert(ExpenseRowsCompanion.insert(
                  id: 'child',
                  petId: h.id,
                  amount: 42,
                  category: 'food',
                  date: '2026-11-05',
                  createdAt: first,
                  updatedAt: first));
            case 'event':
              await db.into(db.eventRows).insert(EventRowsCompanion.insert(
                  id: 'child',
                  petId: h.id,
                  recordType: 'normal',
                  description: 'Event',
                  date: '2026-11-05',
                  createdAt: first,
                  updatedAt: first));
            case 'photo':
              await db.into(db.photoRows).insert(PhotoRowsCompanion.insert(
                  id: 'child',
                  petId: h.id,
                  name: 'Photo',
                  url: '/photo.png',
                  createdAt: first));
          }
          final read = h.holdReads();
          final reading = mode == 'list' ? h.list() : h.pet.getPet(h.id);
          await read.started.future;
          final column = type == 'photo' ? 'created_at' : 'updated_at';
          await db.customStatement(
              'UPDATE ${type}_rows SET $column = ? WHERE id = ?',
              [next.microsecondsSinceEpoch, 'child']);
          read.response.complete(
              mode == 'list' ? h.listResponse([]) : http.Response('{}', 404));
          await reading;
          expect((await h.petLocal.getPet(h.id))?.id, h.id);
        });
      }
    }

    test('child created and acknowledged during omitted pet list survives',
        () async {
      await h.seed();
      await h.db.customStatement('''
        CREATE TRIGGER test_pet_cascade AFTER DELETE ON pet_rows
        BEGIN DELETE FROM weight_rows WHERE pet_id = OLD.id; END
      ''');
      final read = h.holdReads();
      final listing = h.list();
      await read.started.future;
      final weights = DriftWeightRepository(h.db);
      final child = await weights.createWeight(
          h.id, const WeightDraft(weight: 100, date: '2026-11-05'));
      await h.store.enqueue(weightSyncChange(record: child, action: 'create'));
      await h.acknowledge();
      read.response.complete(h.listResponse([]));
      expect((await listing).single['id'], h.id);
      expect((await weights.listWeights(h.id)).single.id, child.id);
    });
  });

  group('tag scope and soft deletion', () {
    late _Harness h;
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      h = _Harness('user_tag');
    });
    tearDown(() => h.close());

    test('scoped list preserves moved pending fields and ignores other scopes',
        () async {
      await h.seed();
      await h.tagLocal.upsertTag(UserTag.fromJson(
          h.data(id: 'photo', name: 'Untouched', scope: 'photo')));
      final read = h.holdReads();
      final listing = h.tag.listTags(scope: UserTagScope.event);
      await read.started.future;
      await h.tag.updateTag(
          h.id,
          const UserTagDraft(
            scope: UserTagScope.photo,
            name: 'Moved',
            icon: 'heart',
            color: '#123456',
            sort: 17,
            enabled: false,
          ));
      await h.acknowledge();
      read.response.complete(h.listResponse([
        h.data(name: 'Old event'),
        h.data(id: 'photo', name: 'Wrong scope overwrite', scope: 'photo'),
      ]));
      expect(await listing, isEmpty);
      final photos = await h.tagLocal.listTags(scope: UserTagScope.photo);
      expect(photos.map((tag) => tag.name), ['Untouched', 'Moved']);
      final moved = photos.last;
      expect(
          (moved.enabled, moved.sort, moved.icon, moved.color, moved.deletedAt),
          (false, 17, 'heart', '#123456', null));
    });

    test('merged list keeps disabled fields, ordering and explicit tombstones',
        () async {
      await h.seed();
      h.offline();
      await h.tag.updateTag(
          h.id,
          const UserTagDraft(
            scope: UserTagScope.event,
            name: 'Pending',
            sort: 20,
            enabled: false,
          ));
      h.reply = (_) async => h.listResponse([
            h.data(name: 'Old pending', sort: -1),
            h.data(id: 'z', name: 'Zebra', sort: 10),
            h.data(id: 'a', name: 'Alpha', sort: 10, enabled: false),
            h.data(
                id: 'deleted',
                name: 'Deleted',
                sort: 0,
                enabled: false,
                deletedAt: '2026-11-05T01:00:00Z'),
          ]);
      final active = await h.tag.listTags(scope: UserTagScope.event);
      expect(active.map((tag) => tag.name), ['Alpha', 'Zebra', 'Pending']);
      expect(active.first.enabled, isFalse);
      expect(active.first.deletedAt, isNull);
      expect(active.last.enabled, isFalse);
      expect(active.last.sort, 20);
      final all =
          await h.tag.listTags(scope: UserTagScope.event, includeDeleted: true);
      expect(all.first.id, 'deleted');
      expect(all.first.isDeleted, isTrue);
      expect(all.first.enabled, isFalse);
    });

    test(
        'acknowledged tombstone cannot be revived by a later stale list or edit',
        () async {
      await h.seed();
      h.offline();
      await h.mutate('delete');
      await h.acknowledge();
      h.reply = (_) async => h.listResponse([h.data(name: 'Resurrected')]);
      expect(await h.tag.listTags(), isEmpty);
      final deleted = (await h.tag.listTags(includeDeleted: true)).single;
      expect(deleted.isDeleted, isTrue);
      expect(deleted.enabled, isFalse);
      await expectLater(h.mutate('update'), throwsStateError);
      expect(await h.store.listPending(), isEmpty);
    });
  });
}

class _Harness {
  _Harness(this.type) {
    db = AppDatabase(NativeDatabase.memory().interceptWith(interceptor));
    store = _Queue(db,
        scope: AccountStorageScope.account(
            backendUrl: 'https://pending.test/api/v1', userId: 'test-account'));
    petLocal = _PetCache(db, hooks);
    tagLocal = _TagCache(db, hooks);
    transport = MockClient((request) {
      requests++;
      if (request.method != 'GET') {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/v1/sync/push');
      }
      return reply(request);
    });
    api = ApiClient(
        baseUrl: 'https://pending.test/api/v1',
        httpClient: transport,
        tokenProvider: () async => 'test-account');
    recreateRepositories();
  }

  final String type;
  late final _Queue store;
  final hooks = _WriteHooks();
  final interceptor = _CommitInterceptor();
  late final AppDatabase db;
  late final _PetCache petLocal;
  late final _TagCache tagLocal;
  late final MockClient transport;
  late final ApiClient api;
  late SyncingPetRepository pet;
  late SyncingUserTagRepository tag;
  late Future<http.Response> Function(http.Request) reply;
  String id = 'existing';
  int requests = 0;

  void recreateRepositories() {
    pet = SyncingPetRepository(
        local: petLocal,
        database: db,
        remote: ApiPetRepository(api),
        hasRemoteSession: () async => true,
        changeStore: store);
    tag = SyncingUserTagRepository(
        local: tagLocal,
        remote: ApiUserTagRepository(api),
        hasRemoteSession: () async => true,
        changeStore: store);
  }

  Map<String, dynamic> data(
          {String? id,
          String name = 'Local',
          String scope = 'event',
          int sort = 0,
          bool enabled = true,
          String updatedAt = '2026-11-05T00:00:00Z',
          String? deletedAt}) =>
      {
        'id': id ?? this.id,
        'name': name,
        'type': 'parrot',
        'user_id': 'test-account',
        'scope': scope,
        'normalized_name': name.toLowerCase(),
        'sort': sort,
        'enabled': enabled,
        'deleted_at': deletedAt,
        'created_at': '2026-11-05T00:00:00Z',
        'updated_at': updatedAt,
      };

  Future<void> seed({String name = 'Local'}) => type == 'pet'
      ? DriftPetRepository(db).upsertPet(Pet.fromJson(data(name: name)))
      : DriftUserTagRepository(db)
          .upsertTag(UserTag.fromJson(data(name: name)));

  http.Response listResponse(List<Map<String, dynamic>> rows) =>
      http.Response(jsonEncode(rows), 200);

  http.Response readResponse(String operation, Map<String, dynamic>? row) =>
      operation == 'list'
          ? listResponse([if (row != null) row])
          : row == null
              ? http.Response('{}', 404)
              : http.Response(jsonEncode(row), 200);

  Future<List<Map<String, dynamic>>> read(String operation) async {
    if (operation == 'list') return list();
    final row = await pet.getPet(id);
    return [if (row != null) row.toJson()];
  }

  void offline() =>
      reply = (_) async => throw http.ClientException('controlled outage');

  _HeldRead holdReads({bool remoteWrites = false}) {
    final read = _HeldRead();
    reply = (request) {
      if (request.method == 'GET') {
        read.started.complete();
        return read.response.future;
      }
      if (remoteWrites) {
        final changes = (jsonDecode(request.body)
            as Map<String, dynamic>)['changes'] as List<dynamic>;
        return Future.value(http.Response(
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
            200));
      }
      throw http.ClientException('controlled outage');
    };
    return read;
  }

  Future<void> mutate(String action, {String name = 'Edited'}) async {
    if (type == 'pet') {
      final draft = PetDraft(name: name, type: 'parrot');
      switch (action) {
        case 'create':
          id = (await pet.createPet(draft)).id;
        case 'update':
          await pet.updatePet(id, draft);
        case 'delete':
          await pet.deletePet(id);
      }
    } else {
      final draft = UserTagDraft(scope: UserTagScope.event, name: name);
      switch (action) {
        case 'create':
          id = (await tag.createTag(draft)).id;
        case 'update':
          await tag.updateTag(id, draft);
        case 'delete':
          await tag.deleteTag(id);
      }
    }
  }

  Future<List<Map<String, dynamic>>> list() async => type == 'pet'
      ? (await pet.listPets()).map((pet) => pet.toJson()).toList()
      : (await tag.listTags()).map((tag) => tag.toJson()).toList();

  Future<List<Map<String, dynamic>>> rows() async => type == 'pet'
      ? (await db.select(db.petRows).get()).map((row) => row.toJson()).toList()
      : (await db.select(db.userTagRows).get())
          .map((row) => row.toJson())
          .toList();

  Future<void> acknowledge() async {
    final submitted = await store.listPending();
    expect(submitted, isNotEmpty);
    await store.reconcilePush(
        submitted: submitted,
        acknowledgedLocalIds:
            submitted.map((change) => change.localId).toSet());
    expect(await store.listPending(), isEmpty);
  }

  Future<void> close() async {
    transport.close();
    await db.close();
  }
}

class _HeldRead {
  final started = Completer<void>();
  final response = Completer<http.Response>();
}

class _WriteHooks {
  bool failNext = false;
  int? failOnWrite;
  int writes = 0;
  void Function()? onWrite;

  Future<T> write<T>(Future<T> Function() operation) async {
    final result = await operation();
    writes++;
    onWrite?.call();
    if (failNext || writes == failOnWrite) {
      failNext = false;
      throw StateError('Controlled cache write failure');
    }
    return result;
  }
}

class _PetCache extends DriftPetRepository {
  _PetCache(super.database, this.hooks);
  final _WriteHooks hooks;
  int replacements = 0;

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
  Future<void> replaceAll(List<Pet> pets) {
    replacements++;
    throw StateError('A refresh must not replace the whole pet table');
  }
}

class _TagCache extends DriftUserTagRepository {
  _TagCache(super.database, this.hooks);
  final _WriteHooks hooks;

  @override
  Future<void> upsertTag(UserTag tag) =>
      hooks.write(() => super.upsertTag(tag));
}

class _CommitInterceptor extends QueryInterceptor {
  bool failNext = false;

  @override
  Future<void> commitTransaction(TransactionExecutor inner) {
    if (failNext) {
      failNext = false;
      throw StateError('Controlled commit failure');
    }
    return super.commitTransaction(inner);
  }
}

class _Queue extends DriftSyncChangeStore {
  _Queue(super.database, {required super.scope});
  String? failAt;

  @override
  Future<void> enqueue(PendingSyncChange change,
      {bool Function()? isCurrentSession}) async {
    final phase = failAt;
    failAt = null;
    if (phase == 'before enqueue') {
      throw StateError('Controlled failure before enqueue');
    }
    await super.enqueue(change, isCurrentSession: isCurrentSession);
    if (phase == 'after enqueue') {
      throw StateError('Controlled failure after enqueue');
    }
  }
}
