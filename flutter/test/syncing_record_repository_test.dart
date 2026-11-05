import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/event_record.dart';
import 'package:haypet_mobile/models/expense_record.dart';
import 'package:haypet_mobile/models/sync_change.dart';
import 'package:haypet_mobile/models/weight_record.dart';
import 'package:haypet_mobile/repositories/api_event_repository.dart';
import 'package:haypet_mobile/repositories/api_expense_repository.dart';
import 'package:haypet_mobile/repositories/api_weight_repository.dart';
import 'package:haypet_mobile/repositories/drift_event_repository.dart';
import 'package:haypet_mobile/repositories/drift_expense_repository.dart';
import 'package:haypet_mobile/repositories/drift_weight_repository.dart';
import 'package:haypet_mobile/repositories/syncing_event_repository.dart';
import 'package:haypet_mobile/repositories/syncing_expense_repository.dart';
import 'package:haypet_mobile/repositories/syncing_weight_repository.dart';
import 'package:haypet_mobile/services/sync_change_builder.dart';
import 'package:haypet_mobile/services/drift_sync_change_store.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/sync_pull_applier_io.dart';
import 'package:haypet_mobile/providers/database_providers.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/providers/sync_backup_provider.dart';

const _pet = 'pet-cache';
const _date = '2026-11-03T12:00:00+08:00';

void main() {
  for (final type in ['weight', 'expense', 'event']) {
    group(type, () {
      late _Harness h;
      setUp(() {
        SharedPreferences.setMockInitialValues({});
        h = _Harness(type);
      });
      tearDown(() => h.close());

      for (final action in ['create', 'update', 'delete']) {
        test('refresh and get preserve pending $action', () async {
          await h.seed();
          if (action == 'delete') await h.localDelete();
          await h.store.enqueue(action == 'delete'
              ? tombstoneSyncChange(entityType: type, entityId: h.id)
              : (await h.localGet())!.copyWith(action: action));
          h.reply = (_) async => h.response(notes: 'Remote old');
          final single = await h.get();
          h.reply = (_) async => h.response(list: true, notes: 'Remote old');
          final listed = await h.list();
          expect(single?.data?['notes'], action == 'delete' ? null : 'Local');
          expect(listed.map((r) => r.data?['notes']),
              action == 'delete' ? isEmpty : ['Local']);
          expect((await h.localGet())?.data?['notes'],
              action == 'delete' ? null : 'Local');
          expect(await h.store.countPending(), 1);
        });
        for (final remoteAction in ['update', 'delete']) {
          test(
              'incremental $remoteAction defers pending $action until acknowledgement',
              () async {
            await h.seed();
            final local = await h.localGet();
            if (action == 'delete') await h.localDelete();
            await h.store.enqueue(action == 'delete'
                ? tombstoneSyncChange(entityType: type, entityId: h.id)
                : local!.copyWith(action: action));
            final applier =
                SyncPullApplier(database: h.db, changeStore: h.store);
            final changes = [
              {
                'entity_type': type,
                'entity_id': h.id,
                'action': remoteAction,
                'data': h.data(notes: 'Remote incremental'),
              }
            ];
            final deferred = await applier.applyChanges(changes);
            expect((deferred.applied, deferred.skipped), (0, 1));
            expect((await h.localGet())?.data?['notes'],
                action == 'delete' ? null : 'Local');
            await h.store.clear();
            final replayed = await applier.applyChanges(changes);
            expect((replayed.applied, replayed.skipped), (1, 0));
            expect((await h.localGet())?.data?['notes'],
                remoteAction == 'delete' ? null : 'Remote incremental');
          });
        }
      }

      test('refresh replaces clean rows and removes remote deletions',
          () async {
        await h.seed();
        h.reply = (_) async => h.response(list: true, notes: 'Remote');
        expect((await h.list()).single.data?['notes'], 'Remote');
        h.reply = (_) async => http.Response('[]', 200);
        expect(await h.list(), isEmpty);
        expect(await h.localGet(), isNull);
      });

      test('clean get 404 removes stale cache', () async {
        await h.seed();
        h.reply = (_) async => http.Response('{}', 404);
        expect(await h.get(), isNull);
        expect(await h.localGet(), isNull);
      });

      test('old refresh cannot overwrite an edit or acknowledged queue',
          () async {
        await h.seed();
        final started = Completer<void>();
        final response = Completer<http.Response>();
        h.reply = (request) {
          if (request.method == 'GET') {
            started.complete();
            return response.future;
          }
          throw http.ClientException('offline');
        };
        final listing = h.list();
        await started.future;
        await h.edit('Newer local');
        // Acknowledgement can clear the queue before the old read completes.
        await h.store.clear();
        response.complete(h.response(list: true, notes: 'Remote old'));
        expect((await listing).single.data?['notes'], 'Newer local');
        expect((await h.localGet())?.data?['notes'], 'Newer local');
      });

      test('old get cannot resurrect a locally deleted row', () async {
        await h.seed();
        final started = Completer<void>();
        final response = Completer<http.Response>();
        h.reply = (request) {
          if (request.method == 'GET') {
            started.complete();
            return response.future;
          }
          throw http.ClientException('offline');
        };
        final reading = h.get();
        await started.future;
        await h.delete();
        response.complete(h.response());
        expect(await reading, isNull);
        expect(await h.localGet(), isNull);
        expect((await h.store.listPending()).single.action, 'delete');
        expect((await h.store.listPending()).single.data, {'pet_id': _pet});
      });

      for (final read in ['list', 'get']) {
        for (final newerFirst in [false, true]) {
          test('$read keeps newest server version, newerFirst=$newerFirst',
              () async {
            await h.seed();
            final firstStarted = Completer<void>();
            final secondStarted = Completer<void>();
            final firstResponse = Completer<http.Response>();
            final secondResponse = Completer<http.Response>();
            var requests = 0;
            h.reply = (_) {
              if (++requests == 1) {
                firstStarted.complete();
                return firstResponse.future;
              }
              secondStarted.complete();
              return secondResponse.future;
            };
            final first = h.operate(read);
            await firstStarted.future;
            final second = h.operate(read);
            await secondStarted.future;
            final older = h.response(
                list: read == 'list',
                notes: 'B',
                stamp: '2026-11-01T00:00:00.000001Z');
            final newer = h.response(
                list: read == 'list',
                notes: 'C',
                stamp: '2026-11-01T00:00:00.000002Z');
            if (newerFirst) {
              secondResponse.complete(newer);
              await second;
              firstResponse.complete(older);
              await first;
            } else {
              firstResponse.complete(older);
              await first;
              secondResponse.complete(newer);
              await second;
            }
            expect((await h.localGet())?.data?['notes'], 'C');
          });
        }
      }

      for (final deleted in [false, true]) {
        test('delayed PUT cannot overwrite a newer read, deleted=$deleted',
            () async {
          await h.seed();
          final started = Completer<void>();
          final response = Completer<http.Response>();
          h.reply = (request) {
            if (request.method == 'PUT') {
              started.complete();
              return response.future;
            }
            return Future.value(deleted
                ? http.Response('{}', 404)
                : h.response(notes: 'C', stamp: '2026-11-01T00:00:00.000002Z'));
          };
          final write = h.edit('B');
          await started.future;
          await h.get();
          response.complete(
              h.response(notes: 'B', stamp: '2026-11-01T00:00:00.000001Z'));
          if (deleted) {
            await expectLater(write, throwsStateError);
          } else {
            await write;
          }
          expect((await h.localGet())?.data?['notes'], deleted ? null : 'C');
          expect(await h.store.countPending(), 0);
        });
      }

      test('offline create and edit remain queued when remote is reachable',
          () async {
        h.reply = (_) async => throw http.ClientException('offline');
        final created = await h.create('Offline');
        h.id = created.entityId;
        var requests = 0;
        h.reply = (_) async {
          requests++;
          return http.Response('{}', 404);
        };
        await h.edit('Edited before push');
        expect(requests, 0);
        final queued = (await h.store.listPending()).single;
        expect(queued.entityId, created.entityId);
        expect(queued.data?['notes'], 'Edited before push');
        expect((await h.localGet())?.data?['notes'], 'Edited before push');
      });

      test('offline reads return latest local state without removing queue',
          () async {
        await h.seed();
        h.reply = (_) async => throw TimeoutException('offline');
        await h.edit('Offline edit');
        expect((await h.list()).single.data?['notes'], 'Offline edit');
        expect((await h.get())?.data?['notes'], 'Offline edit');
        expect(await h.store.countPending(), 1);
      });

      for (final status in [401, 403, 409, 422, 500]) {
        for (final operation in ['create', 'edit', 'delete', 'list', 'get']) {
          if (operation == 'create' && status == 500) continue;
          test('$operation propagates HTTP $status without offline writes',
              () async {
            if (operation != 'create') await h.seed();
            h.reply =
                (_) async => http.Response('{"detail":"rejected"}', status);
            await expectLater(
                h.operate(operation),
                throwsA(isA<ApiException>()
                    .having((e) => e.statusCode, 'status', status)));
            expect(await h.store.countPending(), 0);
            expect((await h.localGet())?.data?['notes'],
                operation == 'create' ? null : 'Local');
          });
        }
      }

      for (final failure in ['server-error', 'invalid-response']) {
        test('$failure preserves one creation with its original identity',
            () async {
          h.reply = (_) async => failure == 'server-error'
              ? http.Response('{"detail":"unconfirmed"}', 500)
              : http.Response('not-json', 200);
          final created = await h.create('New');
          final pending = (await h.store.listPending()).single;
          final local = (await h.localList()).single;
          expect(pending.entityId, created.entityId);
          expect(local.entityId, created.entityId);
          expect(pending.action, 'create');
          expect(pending.data?['notes'], 'New');
          expect(local.data?['notes'], 'New');
          expect(pending.retryCount, 1);
        });
      }

      test(
          'production pull provider shares the cache and rejects the old session',
          () async {
        final container = ProviderContainer(overrides: [
          databaseProvider.overrideWithValue(h.db),
        ]);
        addTearDown(container.dispose);
        await container.read(sessionProvider.notifier).setToken('account-a');
        final envelope = {
          'entity_type': type,
          'entity_id': h.id,
          'action': 'update',
          'data': h.data(notes: 'Account A'),
        };
        await expectLater(
            container.read(syncPullApplierProvider).applyChanges([envelope]),
            throwsStateError);
        expect(await h.localGet(), isNull);
        await container
            .read(sessionProvider.notifier)
            .setToken('account-a', verifiedUserId: 'user-a');
        final applier = container.read(syncPullApplierProvider);
        expect((await applier.applyChanges([envelope])).applied, 1);
        expect((await h.localGet())?.data?['notes'], 'Account A');
        await container
            .read(sessionProvider.notifier)
            .setToken('account-b', verifiedUserId: 'user-b');
        expect(
            (await applier.applyChanges([
              {...envelope, 'data': h.data(notes: 'Old response')},
            ]))
                .applied,
            0);
        expect((await h.localGet())?.data?['notes'], 'Account A');
      });

      test('failed pull commit does not advance accepted remote version',
          () async {
        await h.seed();
        h.reply = (_) async =>
            h.response(notes: 'Accepted', stamp: '2026-11-01T00:00:00.000001Z');
        await h.get();
        h.interceptor.failCommit = true;
        await expectLater(
            SyncPullApplier(database: h.db, changeStore: h.store).applyChanges([
              {
                'entity_type': type,
                'entity_id': h.id,
                'action': 'update',
                'updated_at': '2026-11-01T00:00:00.000003Z',
                'data': h.data(notes: 'Failed commit'),
              }
            ]),
            throwsStateError);
        h.interceptor.failCommit = false;
        expect((await h.localGet())?.data?['notes'], 'Accepted');
        h.reply = (_) async => h.response(
            notes: 'Next accepted', stamp: '2026-11-01T00:00:00.000002Z');
        expect((await h.get())?.data?['notes'], 'Next accepted');
        expect((await h.localGet())?.data?['notes'], 'Next accepted');
      });

      test('session change while reading a pulled row rolls back the write',
          () async {
        await h.seed();
        h.interceptor.onSelect = (rows) {
          if (rows.any((row) => row['notes'] == 'Old session pull')) {
            h.active = false;
          }
        };
        await expectLater(
            SyncPullApplier(
                database: h.db,
                changeStore: h.store,
                isCurrentSession: () => h.active).applyChanges([
              {
                'entity_type': type,
                'entity_id': h.id,
                'action': 'update',
                'data': h.data(notes: 'Old session pull'),
              }
            ]),
            throwsStateError);
        expect((await h.localGet())?.data?['notes'], 'Local');
      });

      for (final operation in ['list', 'get', 'create', 'edit', 'delete']) {
        test('session change rejects late $operation results', () async {
          if (operation != 'create') await h.seed();
          final started = Completer<void>();
          final response = Completer<http.Response>();
          h.reply = (_) {
            started.complete();
            return response.future;
          };
          final pending = h.operate(operation);
          await started.future;
          final durableBeforeResponse =
              (await h.store.listPending()).map((c) => c.toJson()).toList();
          h.active = false;
          response.complete(h.response(list: operation == 'list'));
          await expectLater(pending, throwsStateError);
          if (operation == 'create') {
            final queued = (await h.store.listPending()).single;
            final local = (await h.localList()).single;
            expect(local.entityId, queued.entityId);
            expect(local.data?['notes'], 'New');
            expect(
                (await h.store.listPending()).map((c) => c.toJson()).toList(),
                durableBeforeResponse);
          } else {
            expect((await h.localGet())?.data?['notes'], 'Local');
            expect(await h.store.countPending(), 0);
          }
        });
      }

      test('late transport failure preserves only the old durable creation',
          () async {
        final started = Completer<void>();
        final response = Completer<http.Response>();
        h.reply = (_) {
          started.complete();
          return response.future;
        };
        final pending = h.create('Old account');
        await started.future;
        final durableBeforeResponse =
            (await h.store.listPending()).single.toJson();
        h.active = false;
        response.completeError(http.ClientException('old request closed'));
        await expectLater(pending, throwsStateError);
        final queued = (await h.store.listPending()).single;
        expect(queued.toJson(), durableBeforeResponse);
        final local = (await h.localList()).single;
        expect(local.entityId, queued.entityId);
        expect(local.data?['notes'], 'Old account');
      });

      for (final operation in ['create', 'edit', 'delete']) {
        test('session change during local $operation rolls back row and queue',
            () async {
          if (operation != 'create') await h.seed();
          h.localWriteStarted = Completer<void>();
          h.localWriteContinue = Completer<void>();
          h.reply = (_) async => throw http.ClientException('offline');
          final saving = h.operate(operation);
          await h.localWriteStarted!.future;
          h.active = false;
          h.localWriteContinue!.complete();
          await expectLater(saving, throwsStateError);
          expect(await h.store.countPending(), 0);
          expect((await h.localGet())?.data?['notes'],
              operation == 'create' ? null : 'Local');
        });
      }

      test('wrong pet in a response never contaminates the cache', () async {
        await h.seed();
        h.reply = (_) async => http.Response(
            jsonEncode([
              {...h.data(), 'pet_id': 'other-pet'},
            ]),
            200);
        await expectLater(h.list(), throwsFormatException);
        expect((await h.localGet())?.data?['notes'], 'Local');
      });

      for (final operation in ['create', 'edit', 'delete']) {
        for (final boundary in ['record', 'outbox', 'commit', 'success']) {
          test('$operation file restart is atomic at $boundary', () async {
            await h.close();
            final dir = await Directory.systemTemp.createTemp('haypet-atomic-');
            addTearDown(() => dir.delete(recursive: true));
            final file = File('${dir.path}/account.sqlite');
            final disk = _Harness(type, file: file);
            addTearDown(disk.close);
            if (operation != 'create') await disk.seed();
            await disk.store.listPending();
            disk.reply = (_) async => throw http.ClientException('offline');
            disk.failAfterLocalWrite = boundary == 'record';
            disk.interceptor.failAfterOutboxWrite = boundary == 'outbox';
            disk.store.afterEnqueue = boundary == 'commit'
                ? () => disk.interceptor.failCommit = true
                : null;
            if (boundary == 'success') {
              await disk.operate(operation);
            } else {
              await expectLater(disk.operate(operation), throwsStateError);
            }
            await disk.close();
            final reopened = _Harness(type, file: file);
            addTearDown(reopened.close);
            final rows = await reopened.localList();
            final pending = await reopened.store.listPending();
            if (boundary == 'success') {
              expect(pending, hasLength(1));
              expect(pending.single.action,
                  operation == 'edit' ? 'update' : operation);
              expect(rows, operation == 'delete' ? isEmpty : hasLength(1));
              if (rows.isNotEmpty) {
                expect(rows.single.entityId, pending.single.entityId);
                expect(rows.single.data?['notes'], 'New');
                expect(pending.single.data?['notes'], 'New');
              }
            } else {
              expect(pending, isEmpty);
              expect(rows, operation == 'create' ? isEmpty : hasLength(1));
              if (rows.isNotEmpty) expect(rows.single.data?['notes'], 'Local');
            }
            await reopened.close();
          });
        }
      }

      test('local creation write failure prevents HTTP dispatch', () async {
        h.failAfterLocalWrite = true;
        var requests = 0;
        h.reply = (_) async {
          requests++;
          return h.response();
        };
        await expectLater(h.create('New'), throwsStateError);
        expect(requests, 0);
        expect(await h.store.countPending(), 0);
        expect(await h.localList(), isEmpty);
      });
    });
  }
}

class _Harness {
  _Harness(this.type, {this.file}) {
    transport = MockClient((request) => reply(request));
    final client = ApiClient(
        httpClient: transport, tokenProvider: () async => 'test-account');
    weight = SyncingWeightRepository(
        local: _FailingWeightCache(db, () => failCacheWrite, afterLocalWrite),
        remote: ApiWeightRepository(client),
        hasRemoteSession: () async => true,
        changeStore: store,
        isCurrentSession: () => active);
    expense = SyncingExpenseRepository(
        local: _FailingExpenseCache(db, () => failCacheWrite, afterLocalWrite),
        remote: ApiExpenseRepository(client),
        hasRemoteSession: () async => true,
        changeStore: store,
        isCurrentSession: () => active);
    event = SyncingEventRepository(
        local: _FailingEventCache(db, () => failCacheWrite, afterLocalWrite),
        remote: ApiEventRepository(client),
        hasRemoteSession: () async => true,
        changeStore: store,
        isCurrentSession: () => active);
  }
  final String type;
  final File? file;
  final interceptor = _CacheInterceptor();
  late final db = AppDatabase(
      (file == null ? NativeDatabase.memory() : NativeDatabase(file!))
          .interceptWith(interceptor));
  late final store = _OutboxStore(db);
  late final MockClient transport;
  late final SyncingWeightRepository weight;
  late final SyncingExpenseRepository expense;
  late final SyncingEventRepository event;
  late Future<http.Response> Function(http.Request) reply;
  String id = 'record';
  bool active = true;
  bool failCacheWrite = false;
  bool failAfterLocalWrite = false;
  bool databaseClosed = false;
  Completer<void>? localWriteStarted;
  Completer<void>? localWriteContinue;

  Future<void> afterLocalWrite() async {
    if (failAfterLocalWrite) throw StateError('Failure after record SQL');
    localWriteStarted?.complete();
    final continuation = localWriteContinue;
    if (continuation != null) await continuation.future;
  }

  Map<String, dynamic> data({String notes = 'Local'}) => {
        'id': id,
        'pet_id': _pet,
        'weight': 42.5,
        'unit': 'g',
        'amount': 123.45,
        'category': 'food',
        'record_type': 'lesson',
        'description': 'Lesson',
        'date': _date,
        'notes': notes,
        'created_at': '2026-11-01T00:00:00Z',
        'updated_at': '2026-11-01T00:00:00Z',
      };
  http.Response response(
      {bool list = false, String notes = 'Remote', String? stamp}) {
    final payload = {
      ...data(notes: notes),
      if (stamp != null) 'updated_at': stamp
    };
    return http.Response(jsonEncode(list ? [payload] : payload), 200);
  }

  Future<void> seed() async {
    switch (type) {
      case 'weight':
        await DriftWeightRepository(db)
            .upsertWeight(WeightRecord.fromJson(data()));
      case 'expense':
        await DriftExpenseRepository(db)
            .upsertExpense(ExpenseRecord.fromJson(data()));
      case 'event':
        await DriftEventRepository(db)
            .upsertEvent(EventRecord.fromJson(data()));
    }
  }

  Future<List<PendingSyncChange>> localList() async => switch (type) {
        'weight' => (await DriftWeightRepository(db).listWeights(_pet))
            .map((r) => weightSyncChange(record: r, action: 'update'))
            .toList(),
        'expense' => (await DriftExpenseRepository(db).listExpenses(_pet))
            .map((r) => expenseSyncChange(record: r, action: 'update'))
            .toList(),
        _ => (await DriftEventRepository(db).listEvents(_pet))
            .map((r) => eventSyncChange(record: r, action: 'update'))
            .toList(),
      };
  Future<PendingSyncChange?> localGet() async =>
      (await localList()).where((r) => r.entityId == id).firstOrNull;
  Future<void> localDelete() async {
    switch (type) {
      case 'weight':
        await DriftWeightRepository(db).deleteWeight(_pet, id);
      case 'expense':
        await DriftExpenseRepository(db).deleteExpense(_pet, id);
      case 'event':
        await DriftEventRepository(db).deleteEvent(_pet, id);
    }
  }

  Future<List<PendingSyncChange>> list() async => switch (type) {
        'weight' => (await weight.listWeights(_pet))
            .map((r) => weightSyncChange(record: r, action: 'update'))
            .toList(),
        'expense' => (await expense.listExpenses(_pet))
            .map((r) => expenseSyncChange(record: r, action: 'update'))
            .toList(),
        _ => (await event.listEvents(_pet))
            .map((r) => eventSyncChange(record: r, action: 'update'))
            .toList(),
      };
  Future<PendingSyncChange?> get() async {
    switch (type) {
      case 'weight':
        final r = await weight.getWeight(_pet, id);
        return r == null ? null : weightSyncChange(record: r, action: 'update');
      case 'expense':
        final r = await expense.getExpense(_pet, id);
        return r == null
            ? null
            : expenseSyncChange(record: r, action: 'update');
      default:
        final r = await event.getEvent(_pet, id);
        return r == null ? null : eventSyncChange(record: r, action: 'update');
    }
  }

  Future<PendingSyncChange> create(String notes) async => switch (type) {
        'weight' => weightSyncChange(
            record: await weight.createWeight(
                _pet, WeightDraft(weight: 43.5, date: _date, notes: notes)),
            action: 'create'),
        'expense' => expenseSyncChange(
            record: await expense.createExpense(
                _pet,
                ExpenseDraft(
                    amount: 150, category: 'food', date: _date, notes: notes)),
            action: 'create'),
        _ => eventSyncChange(
            record: await event.createEvent(_pet,
                EventDraft(recordType: 'lesson', date: _date, notes: notes)),
            action: 'create'),
      };
  Future<void> edit(String notes) async {
    switch (type) {
      case 'weight':
        await weight.updateWeight(
            _pet, id, WeightDraft(weight: 43.5, date: _date, notes: notes));
      case 'expense':
        await expense.updateExpense(
            _pet,
            id,
            ExpenseDraft(
                amount: 150, category: 'food', date: _date, notes: notes));
      case 'event':
        await event.updateEvent(_pet, id,
            EventDraft(recordType: 'lesson', date: _date, notes: notes));
    }
  }

  Future<void> delete() async {
    switch (type) {
      case 'weight':
        await weight.deleteWeight(_pet, id);
      case 'expense':
        await expense.deleteExpense(_pet, id);
      case 'event':
        await event.deleteEvent(_pet, id);
    }
  }

  Future<void> operate(String operation) async {
    switch (operation) {
      case 'create':
        await create('New');
      case 'edit':
        await edit('New');
      case 'delete':
        await delete();
      case 'list':
        await list();
      default:
        await get();
    }
  }

  Future<void> closeDatabase() async {
    if (databaseClosed) return;
    databaseClosed = true;
    await db.close();
  }

  Future<void> close() async {
    transport.close();
    await closeDatabase();
  }
}

class _CacheInterceptor extends QueryInterceptor {
  bool failCommit = false;
  bool failAfterOutboxWrite = false;
  void Function(List<Map<String, Object?>>)? onSelect;

  @override
  Future<int> runInsert(
      QueryExecutor executor, String statement, List<Object?> args) async {
    final result = await super.runInsert(executor, statement, args);
    if (failAfterOutboxWrite && statement.contains('"sync_outbox_rows"')) {
      throw StateError('Failure after outbox SQL');
    }
    return result;
  }

  @override
  Future<void> commitTransaction(TransactionExecutor inner) {
    if (failCommit) throw StateError('Simulated commit failure');
    return super.commitTransaction(inner);
  }

  @override
  Future<List<Map<String, Object?>>> runSelect(
      QueryExecutor executor, String statement, List<Object?> args) async {
    final rows = await super.runSelect(executor, statement, args);
    onSelect?.call(rows);
    return rows;
  }
}

class _OutboxStore extends DriftSyncChangeStore {
  _OutboxStore(super.database)
      : super(
            scope: AccountStorageScope.account(
                backendUrl: 'https://test.local/api/v1', userId: 'user-a'));
  void Function()? afterEnqueue;

  @override
  Future<void> enqueue(PendingSyncChange change,
      {bool Function()? isCurrentSession}) async {
    await super.enqueue(change, isCurrentSession: isCurrentSession);
    afterEnqueue?.call();
  }
}

class _FailingWeightCache extends DriftWeightRepository {
  _FailingWeightCache(super.database, this.fails, this.afterWrite);
  final bool Function() fails;
  final Future<void> Function() afterWrite;

  @override
  Future<WeightRecord> createWeight(String petId, WeightDraft draft) async {
    final result = await super.createWeight(petId, draft);
    await afterWrite();
    return result;
  }

  @override
  Future<WeightRecord> updateWeight(
      String petId, String id, WeightDraft draft) async {
    final result = await super.updateWeight(petId, id, draft);
    await afterWrite();
    return result;
  }

  @override
  Future<void> deleteWeight(String petId, String id) async {
    await super.deleteWeight(petId, id);
    await afterWrite();
  }

  @override
  Future<void> upsertWeight(WeightRecord record) {
    if (fails()) throw StateError('Local write failed');
    return super.upsertWeight(record);
  }
}

class _FailingExpenseCache extends DriftExpenseRepository {
  _FailingExpenseCache(super.database, this.fails, this.afterWrite);
  final bool Function() fails;
  final Future<void> Function() afterWrite;

  @override
  Future<ExpenseRecord> createExpense(String petId, ExpenseDraft draft) async {
    final result = await super.createExpense(petId, draft);
    await afterWrite();
    return result;
  }

  @override
  Future<ExpenseRecord> updateExpense(
      String petId, String id, ExpenseDraft draft) async {
    final result = await super.updateExpense(petId, id, draft);
    await afterWrite();
    return result;
  }

  @override
  Future<void> deleteExpense(String petId, String id) async {
    await super.deleteExpense(petId, id);
    await afterWrite();
  }

  @override
  Future<void> upsertExpense(ExpenseRecord record) {
    if (fails()) throw StateError('Local write failed');
    return super.upsertExpense(record);
  }
}

class _FailingEventCache extends DriftEventRepository {
  _FailingEventCache(super.database, this.fails, this.afterWrite);
  final bool Function() fails;
  final Future<void> Function() afterWrite;

  @override
  Future<EventRecord> createEvent(String petId, EventDraft draft) async {
    final result = await super.createEvent(petId, draft);
    await afterWrite();
    return result;
  }

  @override
  Future<EventRecord> updateEvent(
      String petId, String id, EventDraft draft) async {
    final result = await super.updateEvent(petId, id, draft);
    await afterWrite();
    return result;
  }

  @override
  Future<void> deleteEvent(String petId, String id) async {
    await super.deleteEvent(petId, id);
    await afterWrite();
  }

  @override
  Future<void> upsertEvent(EventRecord record) {
    if (fails()) throw StateError('Local write failed');
    return super.upsertEvent(record);
  }
}
