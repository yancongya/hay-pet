import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:http/http.dart' as http;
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
import 'package:haypet_mobile/services/sync_engine.dart';
import 'package:haypet_mobile/services/sync_pull_applier_io.dart';

void main() {
  test(
      'Drift outbox and second Drift client roundtrip through real account API',
      () async {
    final baseUrl = Platform.environment['HAYPET_NATIVE_RECORD_API_BASE'];
    if (baseUrl == null || baseUrl.isEmpty) {
      markTestSkipped(
          'Set HAYPET_NATIVE_RECORD_API_BASE to an isolated backend.');
      return;
    }
    SharedPreferences.setMockInitialValues({});
    final transport = http.Client();
    addTearDown(transport.close);
    // These independent account files model two clients, not two handles
    // to the same database file. Keep the production warning enabled elsewhere.
    final priorWarning = driftRuntimeOptions.dontWarnAboutMultipleDatabases;
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    addTearDown(() =>
        driftRuntimeOptions.dontWarnAboutMultipleDatabases = priorWarning);
    final directory =
        await Directory.systemTemp.createTemp('haypet-record-sync-');
    addTearDown(() => directory.delete(recursive: true));
    final sourceDir = await Directory('${directory.path}/source').create();
    final targetDir = await Directory('${directory.path}/target').create();
    final username = 'native_records_${DateTime.now().microsecondsSinceEpoch}';
    const password = 'isolated-native-record-test';
    final anonymous = ApiClient(
        baseUrl: baseUrl,
        httpClient: transport,
        tokenProvider: () async => null);
    final registered = await anonymous.post('/auth/register', body: {
      'username': username,
      'email': '$username@haypet.invalid',
      'password': password,
    }) as Map<String, dynamic>;
    final tokenA = registered['access_token'] as String;
    final userId = (registered['user'] as Map<String, dynamic>)['id'] as String;
    final login = await anonymous.post('/auth/login', body: {
      'username': username,
      'password': password,
    }) as Map<String, dynamic>;
    final tokenB = login['access_token'] as String;
    final apiA = ApiClient(
        baseUrl: baseUrl,
        httpClient: transport,
        tokenProvider: () async => tokenA);
    final apiB = ApiClient(
        baseUrl: baseUrl,
        httpClient: transport,
        tokenProvider: () async => tokenB);
    expect((await apiA.get('/auth/me'))['id'], userId);
    expect((await apiB.get('/auth/me'))['id'], userId);
    final scope =
        AccountStorageScope.account(backendUrl: baseUrl, userId: userId);
    var source = AppDatabase.open(scope: scope, directory: sourceDir);
    final target = AppDatabase.open(scope: scope, directory: targetDir);
    addTearDown(() => source.close());
    addTearDown(target.close);
    final pet = await apiA
        .post('/pets', body: {'name': 'Native record sync', 'type': 'parrot'});
    final petId = pet['id'] as String;
    final uploaded = await apiA.uploadBytes('/pets/$petId/media/upload',
        fieldName: 'file',
        filename: 'native-record.jpg',
        bytes: await File('assets/images/cat-avatar.jpg').readAsBytes());
    final images = [uploaded['url'] as String];
    const date = '2026-11-03T10:15:00+08:00';
    const metadata = <String, dynamic>{
      'audio_id': 'lesson-a',
      'played_seconds': 125,
      'loop_count': 3,
      'completed': false,
      'nested': {'mode': 'repeat', 'next': null},
    };
    var store = DriftSyncChangeStore(source, scope: scope);
    final nativeTransport = _ControllableTransport(transport)..offline = true;
    final nativeApi = ApiClient(
        baseUrl: baseUrl,
        httpClient: nativeTransport,
        tokenProvider: () async => tokenA);
    late SyncingWeightRepository weightRepo;
    late SyncingExpenseRepository expenseRepo;
    late SyncingEventRepository eventRepo;
    late SyncEngine engine;
    void bindRepositories() {
      weightRepo = SyncingWeightRepository(
          local: DriftWeightRepository(source),
          remote: ApiWeightRepository(nativeApi),
          hasRemoteSession: () async => true,
          changeStore: store);
      expenseRepo = SyncingExpenseRepository(
          local: DriftExpenseRepository(source),
          remote: ApiExpenseRepository(nativeApi),
          hasRemoteSession: () async => true,
          changeStore: store);
      eventRepo = SyncingEventRepository(
          local: DriftEventRepository(source),
          remote: ApiEventRepository(nativeApi),
          hasRemoteSession: () async => true,
          changeStore: store);
      engine = SyncEngine(apiClient: apiA, store: store);
    }

    Future<void> reopenSource() async {
      await source.close();
      SharedPreferences.setMockInitialValues({});
      source = AppDatabase.open(scope: scope, directory: sourceDir);
      store = DriftSyncChangeStore(source, scope: scope);
      bindRepositories();
    }

    bindRepositories();
    final weight = await weightRepo.createWeight(
        petId,
        WeightDraft(
            weight: 43.75,
            unit: 'g',
            date: date,
            notes: 'Offline weight',
            images: images));
    final expense = await expenseRepo.createExpense(
        petId,
        ExpenseDraft(
            amount: 123.45,
            category: 'food',
            date: date,
            notes: 'Offline expense',
            images: images));
    final event = await eventRepo.createEvent(
        petId,
        EventDraft(
            recordType: 'online_lesson',
            description: 'Offline lesson',
            date: date,
            notes: 'Offline event',
            images: images,
            metadata: metadata,
            tagIds: const ['tag-a'],
            eventCategory: 'checkin_task',
            recurrenceType: 'weekly',
            recurrenceInterval: 2,
            reminderTime: '09:30',
            nextDueDate: '2026-11-10',
            totalCheckins: 7,
            missedCount: 2,
            streak: 3,
            lastCheckinDate: '2026-11-02'));
    final original = [
      weightSyncChange(record: weight, action: 'create'),
      expenseSyncChange(record: expense, action: 'create'),
      eventSyncChange(record: event, action: 'create'),
    ];
    // Coalesce an offline creation/edit into a full update before the first push.
    final editedWeight = await weightRepo.updateWeight(
        petId,
        weight.id,
        WeightDraft(
            weight: 44.25,
            unit: 'g',
            date: date,
            notes: 'Edited offline',
            images: images));
    expect(await store.countPending(), 3);
    final persistedQueue =
        (await store.listPending()).map((c) => c.toJson()).toList();
    await reopenSource();
    expect((await store.listPending()).map((c) => c.toJson()).toList(),
        persistedQueue);
    nativeTransport.offline = false;
    // Successful remote refreshes return empty arrays before the first push.
    // Production wrappers must keep the pending local records visible.
    expect((await weightRepo.listWeights(petId)).single.weight, 44.25);
    expect((await expenseRepo.listExpenses(petId)).single.amount, 123.45);
    expect((await eventRepo.listEvents(petId)).single.totalCheckins, 7);
    expect(await apiB.get('/pets/$petId/weights'), isEmpty);
    final push = await engine.pushPending();
    expect((push.accepted, push.rejected, push.skipped), (3, 0, 0));
    expect(await store.countPending(), 0);
    var cursor = 0;
    final applier = SyncPullApplier(
        database: target,
        changeStore: DriftSyncChangeStore(target, scope: scope));
    final receivedVersions = <String, String>{};

    Future<void> pull() async {
      final response =
          await apiB.get('/sync/pull?cursor=$cursor') as Map<String, dynamic>;
      final result = await applier.applyChanges(response['changes'] as List);
      expect(result.skipped, 0);
      for (final raw in response['changes'] as List) {
        if (raw['action'] != 'delete') {
          receivedVersions['${raw['entity_type']}::${raw['entity_id']}'] =
              raw['updated_at'] as String;
        }
      }
      cursor = response['cursor'] as int;
    }

    Future<void> verify(PendingSyncChange expected) async {
      final path = _path(expected.entityType);
      final json = await apiB.get('/pets/$petId/$path/${expected.entityId}')
          as Map<String, dynamic>;
      final fromApi = _build(expected.entityType, json);
      void verifyField(
          String field, dynamic actual, dynamic value, String label) {
        if (field == 'created_at' || field == 'updated_at') {
          // Record rows still persist seconds. This checks UTC alignment at that
          // precision; subsecond conflict parity remains a separate migration.
          expect(
              DateTime.parse(actual as String).millisecondsSinceEpoch ~/ 1000,
              DateTime.parse(value as String).millisecondsSinceEpoch ~/ 1000,
              reason: '${expected.entityType} $label $field');
        } else {
          expect(actual, value, reason: '${expected.entityType} $label $field');
        }
      }

      expect(json['updated_at'],
          receivedVersions['${expected.entityType}::${expected.entityId}']);
      for (final field in expected.data!.keys) {
        verifyField(field, fromApi.data![field], expected.data![field], 'REST');
      }
      final fromDrift =
          await _stored(target, expected.entityType, petId, expected.entityId);
      for (final field in expected.data!.keys) {
        verifyField(field, fromDrift!.data![field], expected.data![field],
            'second Drift');
      }
    }

    await pull();
    final firstState = [
      weightSyncChange(record: editedWeight, action: 'update'),
      original[1],
      original[2]
    ];
    for (final change in firstState) {
      await verify(change);
    }
    expect(
        (await apiB.get('/pets/$petId/events/${event.id}'))['total_checkins'],
        7);
    expect((await apiB.get('/pets/$petId/photos') as List).length, 3);

    nativeTransport.offline = true;
    final clearedWeight = await weightRepo.updateWeight(petId, weight.id,
        const WeightDraft(weight: 44.25, unit: 'g', date: date, notes: null));
    final clearedExpense = await expenseRepo.updateExpense(
        petId,
        expense.id,
        const ExpenseDraft(
            amount: 123.45, category: 'food', date: date, notes: null));
    final clearedEvent = await eventRepo.updateEvent(
        petId,
        event.id,
        const EventDraft(
            recordType: 'online_lesson',
            description: 'Cleared lesson',
            date: date,
            notes: null,
            reminderTime: null,
            nextDueDate: null,
            eventCategory: 'checkin_task',
            recurrenceType: 'weekly',
            recurrenceInterval: 2,
            totalCheckins: 0,
            missedCount: 0,
            streak: 0,
            lastCheckinDate: null));
    final cleared = [
      weightSyncChange(record: clearedWeight, action: 'update'),
      expenseSyncChange(record: clearedExpense, action: 'update'),
      eventSyncChange(record: clearedEvent, action: 'update'),
    ];
    nativeTransport.offline = false;
    expect((await weightRepo.listWeights(petId)).single.notes, isNull);
    expect((await expenseRepo.listExpenses(petId)).single.images, isEmpty);
    expect((await eventRepo.listEvents(petId)).single.totalCheckins, 0);
    expect((await engine.pushPending()).accepted, 3);
    await pull();
    for (final change in cleared) {
      expect(change.data!['notes'], isNull);
      expect(change.data!['images'], isEmpty);
      await verify(change);
    }
    expect((await apiB.get('/pets/$petId/photos') as List), isEmpty);
    final eventJson = await apiB.get('/pets/$petId/events/${event.id}');
    expect(eventJson['metadata'], isNull);
    expect(eventJson['total_checkins'], 0);

    await store.enqueue(original[0]);
    expect((await engine.pushPending()).rejected, 1);
    expect(await store.countPending(), 1);
    await store.clear();
    nativeTransport.offline = true;
    await weightRepo.deleteWeight(petId, weight.id);
    await expenseRepo.deleteExpense(petId, expense.id);
    await eventRepo.deleteEvent(petId, event.id);
    nativeTransport.offline = false;
    expect(await weightRepo.listWeights(petId), isEmpty);
    expect(await expenseRepo.listExpenses(petId), isEmpty);
    expect(await eventRepo.listEvents(petId), isEmpty);
    expect((await engine.pushPending()).accepted, 3);
    await pull();
    for (final change in cleared) {
      expect(await _stored(target, change.entityType, petId, change.entityId),
          isNull);
      await expectLater(
          apiB.get(
              '/pets/$petId/${_path(change.entityType)}/${change.entityId}'),
          throwsA(isA<ApiException>()
              .having((error) => error.statusCode, 'status', 404)));
    }

    Future<PendingSyncChange> createRecoveryRecord(
            String type, String notes) async =>
        switch (type) {
          'weight' => weightSyncChange(
              record: await weightRepo.createWeight(
                  petId,
                  WeightDraft(
                      weight: 45.5, date: date, notes: notes, images: images)),
              action: 'create'),
          'expense' => expenseSyncChange(
              record: await expenseRepo.createExpense(
                  petId,
                  ExpenseDraft(
                      amount: 45.5,
                      category: 'food',
                      date: date,
                      notes: notes,
                      images: images)),
              action: 'create'),
          _ => eventSyncChange(
              record: await eventRepo.createEvent(
                  petId,
                  EventDraft(
                      recordType: 'online_lesson',
                      description: 'Recovered lesson',
                      date: date,
                      notes: notes,
                      images: images,
                      metadata: metadata)),
              action: 'create'),
        };

    Future<void> editRecoveryRecord(String type, String id) async {
      switch (type) {
        case 'weight':
          await weightRepo.updateWeight(
              petId,
              id,
              WeightDraft(
                  weight: 46.25,
                  date: date,
                  notes: 'Edited after loss',
                  images: images));
        case 'expense':
          await expenseRepo.updateExpense(
              petId,
              id,
              ExpenseDraft(
                  amount: 46.25,
                  category: 'food',
                  date: date,
                  notes: 'Edited after loss',
                  images: images));
        default:
          await eventRepo.updateEvent(
              petId,
              id,
              EventDraft(
                  recordType: 'online_lesson',
                  description: 'Edited lesson',
                  date: date,
                  notes: 'Edited after loss',
                  images: images,
                  metadata: metadata));
      }
    }

    Future<void> deleteRecoveryRecord(String type, String id) => switch (type) {
          'weight' => weightRepo.deleteWeight(petId, id),
          'expense' => expenseRepo.deleteExpense(petId, id),
          _ => eventRepo.deleteEvent(petId, id),
        };

    Future<List<dynamic>> serverChanges() async {
      final response = await apiB.get('/sync/pull?cursor=0&limit=1000');
      expect(response['has_more'], isFalse);
      return response['changes'] as List;
    }

    final creationRecovery = <Map<String, dynamic>>[];
    for (final type in ['weight', 'expense', 'event']) {
      for (final scenario in [
        'retry',
        'edit',
        'delete',
        'remote-edit',
        'remote-delete'
      ]) {
        nativeTransport.dropNextSuccessfulPush = true;
        final created =
            await createRecoveryRecord(type, 'Response loss: $scenario');
        final id = created.entityId;
        final path = '/pets/$petId/${_path(type)}/$id';
        expect(nativeTransport.dropNextSuccessfulPush, isFalse);
        expect(
            nativeTransport.lastDroppedResults!.single['status'], 'accepted');
        final pending = (await store.listPending()).single;
        expect(pending.toPushJson(), created.toPushJson());
        expect(pending.retryCount, 1);
        final beforeReopen = pending.toJson();
        expect((await apiB.get(path))['id'], id);
        expect(
            (await apiB.get('/pets/$petId/${_path(type)}') as List)
                .single['id'],
            id);
        expect((await apiB.get('/pets/$petId/photos') as List), hasLength(1));
        await reopenSource();
        expect((await store.listPending()).single.toJson(), beforeReopen);
        expect((await _stored(source, type, petId, id))!.entityId, id);

        if (scenario == 'edit') await editRecoveryRecord(type, id);
        if (scenario == 'delete') await deleteRecoveryRecord(type, id);
        if (scenario == 'remote-edit') {
          await apiB.put(path, body: {'notes': 'Later from client B'});
        }
        if (scenario == 'remote-delete') await apiB.delete(path);
        final changesBeforeRetry = await serverChanges();
        final photosBeforeRetry = await apiB.get('/pets/$petId/photos');
        await reopenSource();
        final retried = await engine.pushPending();
        final exactRetry = scenario != 'edit' && scenario != 'delete';
        expect((retried.accepted, retried.skipped, retried.rejected),
            exactRetry ? (0, 1, 0) : (1, 0, 0));
        if (exactRetry) {
          expect(retried.results.single.reason, 'idempotent');
          expect(await serverChanges(), changesBeforeRetry);
          expect(await apiB.get('/pets/$petId/photos'), photosBeforeRetry);
        }
        expect(await store.countPending(), 0);
        await pull();
        final deleted = scenario == 'delete' || scenario == 'remote-delete';
        if (deleted) {
          expect(await apiB.get('/pets/$petId/${_path(type)}'), isEmpty);
          expect(await apiB.get('/pets/$petId/photos'), isEmpty);
          expect(await _stored(target, type, petId, id), isNull);
        } else {
          final expectedNotes = scenario == 'edit'
              ? 'Edited after loss'
              : scenario == 'remote-edit'
                  ? 'Later from client B'
                  : 'Response loss: $scenario';
          expect((await apiB.get(path))['notes'], expectedNotes);
          expect((await _stored(target, type, petId, id))!.data!['notes'],
              expectedNotes);
          expect(
              (await apiB.get('/pets/$petId/${_path(type)}') as List)
                  .single['id'],
              id);
          expect((await apiB.get('/pets/$petId/photos') as List), hasLength(1));
          await apiB.delete(path);
        }
        creationRecovery.add({
          'entityType': type,
          'entityId': id,
          'scenario': scenario,
          'committedResponseDropped': true,
          'queueReopened': true,
          'retryStatus': retried.results.single.status,
          'noDuplicateRecordOrMedia': true,
          'secondDriftVerified': true,
        });
      }
    }
    final evidence = {
      'recordedAt': DateTime.now().toUtc().toIso8601String(),
      'backendOrigin': Uri.parse(baseUrl).origin,
      'userId': userId,
      'petId': petId,
      'accountClass': 'ephemeral-real',
      'entities': ['weight', 'expense', 'event'],
      'cursor': cursor,
      'createUpdateDelete': true,
      'queueCompaction': true,
      'metadataAndCheckins': true,
      'nullAndEmptyClears': true,
      'uploadedBytes': uploaded['size_bytes'],
      'secondDriftRoundtrip': true,
      'fileBackedAccountDatabases': true,
      'outboxReopenedBeforePush': true,
      'staleQueueRetained': true,
      'syncingRepositoryWrappers': true,
      'controlledTransportOutage': true,
      'pendingRefreshProtected': true,
      'creationResponseLossRecovery': creationRecovery,
      'notCovered': [
        'native device runtime',
        'session ownership',
        'offline reconnect UI',
        'subsecond Drift timestamps',
      ],
    };
    final evidenceDir =
        Platform.environment['HAYPET_NATIVE_RECORD_EVIDENCE_DIR'];
    if (evidenceDir != null && evidenceDir.isNotEmpty) {
      await Directory(evidenceDir).create(recursive: true);
      await File('$evidenceDir/native-record-sync.json')
          .writeAsString(const JsonEncoder.withIndent('  ').convert(evidence));
    }
    // Only non-secret identities/results are retained; JWTs remain in this process.
    // ignore: avoid_print
    print(jsonEncode(evidence));
  }, timeout: const Timeout(Duration(minutes: 2)));
}

class _ControllableTransport extends http.BaseClient {
  _ControllableTransport(this.delegate);
  final http.Client delegate;
  bool offline = false;
  bool dropNextSuccessfulPush = false;
  List<dynamic>? lastDroppedResults;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (offline) throw http.ClientException('Controlled transport outage');
    final response = await delegate.send(request);
    if (dropNextSuccessfulPush &&
        request.url.path.endsWith('/sync/push') &&
        response.statusCode == 200) {
      final body = jsonDecode(await response.stream.bytesToString())
          as Map<String, dynamic>;
      lastDroppedResults = body['results'] as List;
      dropNextSuccessfulPush = false;
      throw http.ClientException('Response lost after actual backend commit');
    }
    return response;
  }
}

String _path(String type) => switch (type) {
      'weight' => 'weights',
      'expense' => 'expenses',
      _ => 'events',
    };

PendingSyncChange _build(String type, Map<String, dynamic> data) =>
    switch (type) {
      'weight' =>
        weightSyncChange(record: WeightRecord.fromJson(data), action: 'update'),
      'expense' => expenseSyncChange(
          record: ExpenseRecord.fromJson(data), action: 'update'),
      _ =>
        eventSyncChange(record: EventRecord.fromJson(data), action: 'update'),
    };

Future<PendingSyncChange?> _stored(
    AppDatabase database, String type, String petId, String id) async {
  switch (type) {
    case 'weight':
      final record = await DriftWeightRepository(database).getWeight(petId, id);
      return record == null
          ? null
          : weightSyncChange(record: record, action: 'update');
    case 'expense':
      final record =
          await DriftExpenseRepository(database).getExpense(petId, id);
      return record == null
          ? null
          : expenseSyncChange(record: record, action: 'update');
    default:
      final record = await DriftEventRepository(database).getEvent(petId, id);
      return record == null
          ? null
          : eventSyncChange(record: record, action: 'update');
  }
}
