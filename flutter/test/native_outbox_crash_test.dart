import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/sync_change.dart';
import 'package:haypet_mobile/models/weight_record.dart';
import 'package:haypet_mobile/repositories/api_weight_repository.dart';
import 'package:haypet_mobile/repositories/drift_weight_repository.dart';
import 'package:haypet_mobile/repositories/syncing_weight_repository.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/drift_sync_change_store.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _petId = 'pet';
const _oldDraft = WeightDraft(weight: 41, date: '2026-11-05', notes: 'Before');
const _newDraft = WeightDraft(weight: 42, date: '2026-11-05', notes: 'After');

AccountStorageScope _scope() => AccountStorageScope.account(
    backendUrl: 'https://crash.test/api/v1', userId: 'account');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final action in ['create', 'update', 'delete']) {
    for (final boundary in ['record', 'outbox', 'commit', 'committed']) {
      test('$action survives abrupt database isolate termination at $boundary',
          () async {
        SharedPreferences.setMockInitialValues({});
        final dir = await Directory.systemTemp.createTemp('haypet-crash-');
        addTearDown(() => dir.delete(recursive: true));
        final path = '${dir.path}/account.sqlite';
        final before = AppDatabase(NativeDatabase(File(path)));
        await DriftSyncChangeStore(before, scope: _scope()).listPending();
        final id = action == 'create'
            ? ''
            : (await DriftWeightRepository(before)
                    .createWeight(_petId, _oldDraft))
                .id;
        await before.close();

        final signal = ReceivePort();
        final exited = ReceivePort();
        final exitFuture = exited.first;
        final worker = await Isolate.spawn(
          _worker,
          (
            path: path,
            id: id,
            action: action,
            boundary: boundary,
            signal: signal.sendPort
          ),
          onExit: exited.sendPort,
          onError: signal.sendPort,
        );
        try {
          expect(await signal.first.timeout(const Duration(seconds: 10)),
              'at-boundary');
        } finally {
          // No exception handling or database.close runs in the writer isolate.
          worker.kill(priority: Isolate.immediate);
          await exitFuture.timeout(const Duration(seconds: 10));
          signal.close();
          exited.close();
        }

        final after = AppDatabase(NativeDatabase(File(path)));
        addTearDown(after.close);
        final rows = await DriftWeightRepository(after).listWeights(_petId);
        final queue =
            await DriftSyncChangeStore(after, scope: _scope()).listPending();
        final committed = boundary == 'committed';
        expect(queue, committed ? hasLength(1) : isEmpty);
        expect(
            rows,
            (committed ? action == 'delete' : action == 'create')
                ? isEmpty
                : hasLength(1));
        if (rows.isNotEmpty) {
          expect(rows.single.notes, committed ? 'After' : 'Before');
          expect(rows.single.weight, committed ? 42 : 41);
        }
        if (committed) {
          expect(queue.single.action, action);
          if (rows.isNotEmpty) expect(queue.single.entityId, rows.single.id);
          if (action == 'delete') expect(queue.single.entityId, id);
        }
      });
    }
  }
}

typedef _Request = ({
  String path,
  String id,
  String action,
  String boundary,
  SendPort signal
});

Future<void> _worker(_Request request) async {
  Future<void> stopAtBoundary() async {
    request.signal.send('at-boundary');
    await Completer<void>().future;
  }

  final interceptor = _CommitBoundary(stopAtBoundary);
  final database = AppDatabase(
      NativeDatabase(File(request.path)).interceptWith(interceptor));
  final local = _RecordBoundary(database, () async {
    if (request.boundary == 'record') await stopAtBoundary();
  });
  final store = _OutboxBoundary(database, () async {
    if (request.boundary == 'outbox') await stopAtBoundary();
    interceptor.armed = request.boundary == 'commit';
  });
  final repository = SyncingWeightRepository(
    local: local,
    remote: ApiWeightRepository(ApiClient(
      tokenProvider: () async => 'isolated-test',
      httpClient:
          MockClient((_) async => throw http.ClientException('offline')),
    )),
    hasRemoteSession: () async => true,
    changeStore: store,
  );
  switch (request.action) {
    case 'create':
      await repository.createWeight(_petId, _newDraft);
    case 'update':
      await repository.updateWeight(_petId, request.id, _newDraft);
    case 'delete':
      await repository.deleteWeight(_petId, request.id);
  }
  await stopAtBoundary();
}

class _CommitBoundary extends QueryInterceptor {
  _CommitBoundary(this.stop);
  final Future<void> Function() stop;
  bool armed = false;

  @override
  Future<void> commitTransaction(TransactionExecutor inner) async {
    if (armed) await stop();
    await super.commitTransaction(inner);
  }
}

class _RecordBoundary extends DriftWeightRepository {
  _RecordBoundary(super.database, this.afterWrite);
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
}

class _OutboxBoundary extends DriftSyncChangeStore {
  _OutboxBoundary(super.database, this.afterWrite) : super(scope: _scope());
  final Future<void> Function() afterWrite;

  @override
  Future<void> enqueue(PendingSyncChange change,
      {bool Function()? isCurrentSession}) async {
    await super.enqueue(change, isCurrentSession: isCurrentSession);
    await afterWrite();
  }
}
