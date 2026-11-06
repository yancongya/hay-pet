import 'dart:convert';
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/event_record.dart';
import 'package:haypet_mobile/models/expense_record.dart';
import 'package:haypet_mobile/models/sync_change.dart';
import 'package:haypet_mobile/models/weight_record.dart';
import 'package:haypet_mobile/models/saved_record_creation.dart';
import 'package:haypet_mobile/repositories/api_event_repository.dart';
import 'package:haypet_mobile/repositories/api_expense_repository.dart';
import 'package:haypet_mobile/repositories/api_weight_repository.dart';
import 'package:haypet_mobile/repositories/drift_event_repository.dart';
import 'package:haypet_mobile/repositories/drift_expense_repository.dart';
import 'package:haypet_mobile/repositories/drift_weight_repository.dart';
import 'package:haypet_mobile/repositories/syncing_event_repository.dart';
import 'package:haypet_mobile/repositories/syncing_expense_repository.dart';
import 'package:haypet_mobile/repositories/syncing_weight_repository.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/drift_sync_change_store.dart';
import 'package:haypet_mobile/services/sync_change_builder.dart';
import 'package:haypet_mobile/services/sync_engine.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final type in ['weight', 'expense', 'event']) {
    group(type, () {
      late _Harness h;
      setUp(() async {
        SharedPreferences.setMockInitialValues({});
        h = _Harness(
            type, await Directory.systemTemp.createTemp('create-retry-'));
        h.bind();
      });
      tearDown(() => h.close());

      test('$type response loss and file reopen retain the committed identity',
          () async {
        h.loseResponse = true;
        final created = await h.create();
        expect(h.serverRows.keys, [created.entityId]);
        expect((await h.store.listPending()).single.entityId, created.entityId);
        final original = (await h.store.listPending()).single.toJson();
        await h.reopen();
        expect((await h.store.listPending()).single.toJson(), original);
        final pushed = await h.engine.pushPending();
        expect((pushed.accepted, pushed.skipped, pushed.rejected), (0, 1, 0));
        expect(await h.store.countPending(), 0);
        expect(h.serverRows.keys, [created.entityId]);
        expect((await h.localRows()).single.entityId, created.entityId);
        expect(h.legacyCreates, 0);
      });

      test('$type commits the row and outbox before sending HTTP', () async {
        h.beforeSend = () async {
          final rows = await h.localRows();
          final pending = await h.store.listPending();
          expect(rows, hasLength(1));
          expect(pending, hasLength(1));
          expect(rows.single.entityId, pending.single.entityId);
        };
        final created = await h.create();
        expect(h.serverRows.keys, [created.entityId]);
        expect(await h.store.countPending(), 0);
      });

      test('$type creation does not upload another pending record', () async {
        final unrelated = PendingSyncChange(
            localId: 'unrelated',
            entityType: type,
            entityId: 'another-record',
            action: 'create',
            updatedAt: DateTime.now(),
            data: const {'pet_id': 'another-pet'});
        await h.store.enqueue(unrelated);
        final created = await h.create();
        expect(h.serverRows.keys, [created.entityId]);
        expect(
            (await h.store.listPending()).single.toJson(), unrelated.toJson());
      });

      test('$type reserves the push gate before exposing its creation',
          () async {
        final started = Completer<void>();
        final release = Completer<void>();
        final background = h.engine.withPushLock((push) async {
          started.complete();
          await release.future;
          expect(await h.localRows(), isEmpty);
          expect((await push()).results, isEmpty);
        });
        await started.future;
        h.status = 401;
        final creating = h.create();
        final failed = expectLater(creating, throwsA(isA<ApiException>()));
        release.complete();
        await background;
        await failed;
        expect(h.serverRows, isEmpty);
        expect(await h.localRows(), isEmpty);
        expect(await h.store.listPending(), isEmpty);
      });

      for (final failure in ['ack', 'retry-error', 'post-ack-read']) {
        test(
            '$type $failure keeps a saved outcome instead of a new-create failure',
            () async {
          h.loseResponse = failure == 'retry-error';
          h.store.failReconciliation = failure != 'post-ack-read';
          h.store.failPostAckRead = failure == 'post-ack-read';
          SavedRecordCreation? saved;
          try {
            await h.create();
            fail('Expected a saved-record warning');
          } on SavedRecordCreation catch (error) {
            saved = error;
          }
          expect(saved.cause, isA<StateError>());
          final record = h.snapshot(saved.record);
          expect(h.serverRows.keys, [record.entityId]);
          expect((await h.localRows()).single.entityId, record.entityId);
          await h.reopen();
          final retried = await h.engine.pushPending();
          expect(retried.rejected, 0);
          expect(retried.accepted, 0);
          expect(retried.skipped, failure == 'post-ack-read' ? 0 : 1);
          expect(await h.store.countPending(), 0);
          expect(h.serverRows.keys, [record.entityId]);
          expect(h.legacyCreates, 0);
        });
      }

      for (final status in [401, 403, 422]) {
        test('$type definitive HTTP $status rolls back only the new creation',
            () async {
          h.status = status;
          await expectLater(
              h.create(),
              throwsA(isA<ApiException>()
                  .having((error) => error.statusCode, 'status', status)));
          expect(await h.localRows(), isEmpty);
          expect(await h.store.listPending(), isEmpty);
          expect(h.serverRows, isEmpty);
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
              '$type pending pet $parentAction $failure preserves an '
              'unsubmitted creation across reopen', () async {
            final parent = PendingSyncChange(
                localId: 'pet:pet:$parentAction:1',
                entityType: 'pet',
                entityId: 'pet',
                action: parentAction,
                updatedAt: DateTime.utc(2026, 11, 5),
                data: const {
                  'id': 'pet',
                  'name': 'Pending pet',
                  'species': ''
                });
            await h.store.enqueue(parent);
            final rowsBeforeSend = <PendingSyncChange>[];
            final pendingBeforeSend = <PendingSyncChange>[];
            h.beforeSend = () async {
              rowsBeforeSend.addAll(await h.localRows());
              pendingBeforeSend.addAll(await h.store.listPending());
            };
            h.status = switch (failure) {
              'http-401' => 401,
              'http-403' => 403,
              'http-422' => 422,
              'http-503' => 503,
              _ => 200,
            };
            h.loseResponse = failure == 'lost-response';
            h.malformedReceipt = failure == 'malformed-receipt';
            PendingSyncChange? created;
            Object? creationError;
            try {
              created = await h.create();
            } on SavedRecordCreation catch (saved) {
              created = h.snapshot(saved.record);
            } catch (error) {
              creationError = error;
            }

            expect(h.requests, hasLength(1));
            final request = h.requests.single;
            expect(request.method, 'POST');
            expect(request.url.path, '/api/v1/sync/push');
            expect(jsonDecode(request.body)['changes'], [parent.toPushJson()]);
            expect(rowsBeforeSend, hasLength(1));
            expect(pendingBeforeSend, hasLength(2));
            final attempted = pendingBeforeSend
                .where((change) => change.entityType == type)
                .single;
            expect(attempted.action, 'create');
            expect(attempted.entityId, rowsBeforeSend.single.entityId);
            expect(attempted.data, rowsBeforeSend.single.data);
            expect(attempted.retryCount, 0);
            expect(attempted.lastError, isNull);

            final rowsAfter = await h.localRows();
            final pendingAfter = await h.store.listPending();
            await h.reopen();
            final reopenedRows = await h.localRows();
            final reopenedPending = await h.store.listPending();
            final expectedRows =
                rowsBeforeSend.map((row) => row.toJson()).toList();
            expect(rowsAfter.map((row) => row.toJson()), expectedRows);
            expect(reopenedRows.map((row) => row.toJson()), expectedRows);
            expect(reopenedPending.map((change) => change.toJson()),
                pendingAfter.map((change) => change.toJson()).toList());
            for (final queue in [pendingAfter, reopenedPending]) {
              expect(queue, hasLength(2));
              final child =
                  queue.where((change) => change.entityType == type).single;
              expect(child.toJson(), attempted.toJson());
              expect(child.retryCount, 0);
              expect(child.lastError, attempted.lastError);
            }
            expect(creationError, isNull);
            expect(created?.entityId, attempted.entityId);
            expect(h.requests, hasLength(1));
            expect(h.legacyCreates, 0);
            expect(h.serverRows.keys,
                h.status == 200 ? [parent.entityId] : isEmpty);
          });
        }
      }

      for (final failure in ['server-error', 'unreadable-receipt']) {
        test('$type $failure keeps one recoverable local creation', () async {
          h.status = failure == 'server-error' ? 500 : 200;
          h.badReceipt = failure == 'unreadable-receipt';
          final created = await h.create();
          expect((await h.localRows()).single.entityId, created.entityId);
          expect(
              (await h.store.listPending()).single.entityId, created.entityId);
          h.status = 200;
          h.badReceipt = false;
          await h.reopen();
          await h.engine.pushPending();
          expect(h.serverRows.keys, [created.entityId]);
          expect(await h.store.countPending(), 0);
        });
      }

      for (final action in ['edit', 'delete']) {
        test('$type $action after lost response never creates a second record',
            () async {
          h.loseResponse = true;
          final created = await h.create();
          h.id = created.entityId;
          if (action == 'edit') {
            await h.edit();
          } else {
            await h.delete();
          }
          await h.reopen();
          await h.engine.pushPending();
          expect(h.serverRows.keys,
              action == 'delete' ? isEmpty : [created.entityId]);
          if (action == 'edit') {
            expect(h.serverRows[created.entityId]!['notes'], 'Edited');
          }
          expect(await h.store.countPending(), 0);
        });
      }
    });
  }
}

class _Harness {
  _Harness(this.type, this.directory) {
    transport = MockClient(_send);
    api = ApiClient(
        baseUrl: 'https://creation.test/api/v1',
        httpClient: transport,
        tokenProvider: () async => 'isolated-token');
  }
  final String type;
  final Directory directory;
  final scope = AccountStorageScope.account(
      backendUrl: 'https://creation.test/api/v1', userId: 'a');
  late AppDatabase database;
  late _CreationStore store;
  late MockClient transport;
  late ApiClient api;
  late Future<PendingSyncChange> Function() create;
  late Future<void> Function() edit;
  late Future<void> Function() delete;
  late Future<List<PendingSyncChange>> Function() localRows;
  final serverRows = <String, Map<String, dynamic>>{};
  final receipts = <String>{};
  final requests = <http.Request>[];
  bool loseResponse = false, badReceipt = false, malformedReceipt = false;
  int status = 200, legacyCreates = 0;
  String id = '';
  Future<void> Function()? beforeSend;
  SyncEngine get engine => SyncEngine(apiClient: api, store: store);

  void bind() {
    database = AppDatabase.open(scope: scope, directory: directory);
    store = _CreationStore(database, scope: scope);
    switch (type) {
      case 'weight':
        final local = DriftWeightRepository(database);
        final repo = SyncingWeightRepository(
            local: local,
            remote: ApiWeightRepository(api),
            hasRemoteSession: () async => true,
            changeStore: store);
        create = () async => weightSyncChange(
            record: await repo.createWeight(
                'pet',
                const WeightDraft(
                    weight: 42,
                    unit: 'g',
                    date: '2026-11-05',
                    notes: 'Original')),
            action: 'create');
        edit = () async {
          await repo.updateWeight(
              'pet',
              id,
              const WeightDraft(
                  weight: 43, unit: 'g', date: '2026-11-05', notes: 'Edited'));
        };
        delete = () => repo.deleteWeight('pet', id);
        localRows = () async => (await local.listWeights('pet'))
            .map((r) => weightSyncChange(record: r, action: 'update'))
            .toList();
      case 'expense':
        final local = DriftExpenseRepository(database);
        final repo = SyncingExpenseRepository(
            local: local,
            remote: ApiExpenseRepository(api),
            hasRemoteSession: () async => true,
            changeStore: store);
        create = () async => expenseSyncChange(
            record: await repo.createExpense(
                'pet',
                const ExpenseDraft(
                    amount: 42,
                    category: 'food',
                    date: '2026-11-05',
                    notes: 'Original')),
            action: 'create');
        edit = () async {
          await repo.updateExpense(
              'pet',
              id,
              const ExpenseDraft(
                  amount: 43,
                  category: 'food',
                  date: '2026-11-05',
                  notes: 'Edited'));
        };
        delete = () => repo.deleteExpense('pet', id);
        localRows = () async => (await local.listExpenses('pet'))
            .map((r) => expenseSyncChange(record: r, action: 'update'))
            .toList();
      default:
        final local = DriftEventRepository(database);
        final repo = SyncingEventRepository(
            local: local,
            remote: ApiEventRepository(api),
            hasRemoteSession: () async => true,
            changeStore: store);
        create = () async => eventSyncChange(
            record: await repo.createEvent(
                'pet',
                const EventDraft(
                    recordType: 'lesson',
                    description: 'Lesson',
                    date: '2026-11-05',
                    notes: 'Original')),
            action: 'create');
        edit = () async {
          await repo.updateEvent(
              'pet',
              id,
              const EventDraft(
                  recordType: 'lesson',
                  description: 'Lesson',
                  date: '2026-11-05',
                  notes: 'Edited'));
        };
        delete = () => repo.deleteEvent('pet', id);
        localRows = () async => (await local.listEvents('pet'))
            .map((r) => eventSyncChange(record: r, action: 'update'))
            .toList();
    }
  }

  PendingSyncChange snapshot(Object record) => switch (type) {
        'weight' =>
          weightSyncChange(record: record as WeightRecord, action: 'create'),
        'expense' =>
          expenseSyncChange(record: record as ExpenseRecord, action: 'create'),
        _ => eventSyncChange(record: record as EventRecord, action: 'create'),
      };

  Future<http.Response> _send(http.Request request) async {
    requests.add(request);
    final callback = beforeSend;
    beforeSend = null;
    await callback?.call();
    if (status != 200) return http.Response('{"detail":"rejected"}', status);
    if (badReceipt) return http.Response('not-json', 200);
    if (request.method == 'GET') {
      final row = serverRows[request.url.pathSegments.last];
      return http.Response(
          jsonEncode(row ?? {'detail': 'not found'}), row == null ? 404 : 200);
    }
    final body = jsonDecode(request.body) as Map<String, dynamic>;
    Object response;
    if (request.url.path.endsWith('/sync/push')) {
      response = {
        'results': (body['changes'] as List).map((raw) {
          final change = raw as Map<String, dynamic>;
          final repeated = !receipts.add(jsonEncode(change));
          if (!repeated) {
            if (change['action'] == 'delete') {
              serverRows.remove(change['entity_id']);
            } else {
              serverRows[change['entity_id'] as String] =
                  Map<String, dynamic>.from(change['data'] as Map);
            }
          }
          return {
            'entity_type': change['entity_type'],
            'entity_id': change['entity_id'],
            'status': repeated ? 'skipped' : 'accepted',
            if (repeated) 'reason': 'idempotent'
          };
        }).toList()
      };
    } else {
      final id = 'server-generated-${++legacyCreates}';
      response = serverRows[id] = {
        ...body,
        'id': id,
        'pet_id': 'pet',
        'created_at': DateTime.now().toUtc().toIso8601String(),
        'updated_at': DateTime.now().toUtc().toIso8601String()
      };
    }
    if (loseResponse) {
      loseResponse = false;
      throw http.ClientException('response lost after commit');
    }
    return http.Response(
        malformedReceipt ? '{"results":[true]}' : jsonEncode(response), 200);
  }

  Future<void> reopen() async {
    await database.close();
    SharedPreferences.setMockInitialValues({});
    bind();
  }

  Future<void> close() async {
    transport.close();
    await database.close();
    await directory.delete(recursive: true);
  }
}

class _CreationStore extends DriftSyncChangeStore {
  _CreationStore(super.database, {required super.scope});
  bool failReconciliation = false;
  bool failPostAckRead = false;
  bool _postAckReadArmed = false;

  @override
  Future<List<PendingSyncChange>> listPending() {
    if (_postAckReadArmed) {
      _postAckReadArmed = false;
      throw StateError('Post-ack read failed');
    }
    return super.listPending();
  }

  @override
  Future<void> reconcilePush({
    required List<PendingSyncChange> submitted,
    Set<String> acknowledgedLocalIds = const {},
    Map<String, DateTime> acknowledgedVersions = const {},
    Map<String, String> retryErrors = const {},
    bool Function()? isCurrentSession,
  }) async {
    if (failReconciliation) throw StateError('Receipt persistence failed');
    await super.reconcilePush(
        submitted: submitted,
        acknowledgedLocalIds: acknowledgedLocalIds,
        acknowledgedVersions: acknowledgedVersions,
        retryErrors: retryErrors,
        isCurrentSession: isCurrentSession);
    if (failPostAckRead && acknowledgedLocalIds.isNotEmpty) {
      _postAckReadArmed = true;
    }
  }
}
