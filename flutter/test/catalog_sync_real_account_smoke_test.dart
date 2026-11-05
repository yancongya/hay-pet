import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/models/sync_change.dart';
import 'package:haypet_mobile/models/user_tag.dart';
import 'package:haypet_mobile/models/weight_record.dart';
import 'package:haypet_mobile/repositories/api_pet_repository.dart';
import 'package:haypet_mobile/repositories/api_photo_repository.dart';
import 'package:haypet_mobile/repositories/api_user_tag_repository.dart';
import 'package:haypet_mobile/repositories/api_weight_repository.dart';
import 'package:haypet_mobile/repositories/drift_weight_repository.dart';
import 'package:haypet_mobile/repositories/syncing_weight_repository.dart';
import 'package:haypet_mobile/repositories/drift_pet_repository.dart';
import 'package:haypet_mobile/repositories/drift_user_tag_repository.dart';
import 'package:haypet_mobile/repositories/syncing_pet_repository.dart';
import 'package:haypet_mobile/repositories/syncing_user_tag_repository.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/drift_sync_change_store.dart';
import 'package:haypet_mobile/services/sync_engine.dart';
import 'package:haypet_mobile/services/sync_pull_applier_io.dart';
import 'package:haypet_mobile/utils/uuid.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('catalog response-loss injection requires an accepted receipt',
      () async {
    final network = _ControlledTransport(MockClient((_) async =>
        http.Response('{"results":[{"status":"accepted"}]}', 200)));
    addTearDown(network.inner.close);
    network.dropNextPush = true;
    await expectLater(
      network.post(Uri.parse('http://test.local/api/v1/sync/push')),
      throwsA(isA<http.ClientException>()),
    );
    expect(network.droppedPushes, 1);
  });

  for (final response in [
    http.Response(
        '{"results":[{"status":"rejected",'
        '"reason":"invalid_pet_payload"}]}',
        200),
    http.Response('{"results":[{"status":"skipped"}]}', 200),
    http.Response('{"results":[]}', 200),
    http.Response('not-json', 200),
    http.Response('{"results":[{"status":"accepted"}]}', 500),
  ]) {
    test(
        'catalog failure injection preserves ${response.statusCode} '
        '${response.body}', () async {
      final network = _ControlledTransport(MockClient((_) async => response));
      addTearDown(network.inner.close);
      network.dropNextPush = true;
      final actual =
          await network.post(Uri.parse('http://test.local/api/v1/sync/push'));
      expect(actual.statusCode, response.statusCode);
      expect(actual.body, response.body);
      expect(network.droppedPushes, 0);
    });
  }

  test('native pet and tag mutations reopen and recover against a real account',
      () async {
    final base = Platform.environment['HAYPET_NATIVE_RECORD_API_BASE'];
    if (base == null || base.isEmpty) {
      markTestSkipped(
          'Set HAYPET_NATIVE_RECORD_API_BASE to an isolated backend.');
      return;
    }
    SharedPreferences.setMockInitialValues({});
    final warnings = driftRuntimeOptions.dontWarnAboutMultipleDatabases;
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    addTearDown(
        () => driftRuntimeOptions.dontWarnAboutMultipleDatabases = warnings);
    final httpClient = http.Client();
    addTearDown(httpClient.close);
    final anonymous = ApiClient(
        baseUrl: base, httpClient: httpClient, tokenProvider: () async => null);
    final username = 'catalog_${DateTime.now().microsecondsSinceEpoch}';
    const password = 'disposable-catalog-test';
    final registration = await anonymous.post('/auth/register', body: {
      'username': username,
      'email': '$username@haypet.invalid',
      'password': password,
    });
    final login = await anonymous.post('/auth/login',
        body: {'username': username, 'password': password});
    final userId = registration['user']['id'] as String;
    final network = _ControlledTransport(httpClient);
    final sourceApi = ApiClient(
        baseUrl: base,
        httpClient: network,
        tokenProvider: () async => registration['access_token'] as String);
    final remoteApi = ApiClient(
        baseUrl: base,
        httpClient: httpClient,
        tokenProvider: () async => login['access_token'] as String);
    expect((await sourceApi.get('/auth/me'))['id'], userId);
    expect((await remoteApi.get('/auth/me'))['id'], userId);
    final scope = AccountStorageScope.account(backendUrl: base, userId: userId);
    final directory =
        await Directory.systemTemp.createTemp('haypet-catalog-real-');
    final sourceDirectory =
        await Directory('${directory.path}/source').create();
    final targetDirectory =
        await Directory('${directory.path}/target').create();
    final source = _Client(sourceDirectory, scope, sourceApi);
    final target = _Client(targetDirectory, scope, remoteApi);
    addTearDown(() async {
      await source.close();
      await target.close();
      await directory.delete(recursive: true);
    });
    final results = <Map<String, dynamic>>[];
    for (final type in ['pet', 'user_tag']) {
      final droppedBefore = network.droppedPushes;
      network.dropNextPush = true;
      final id = await source.create(type, 'Created-$type');
      expect(network.droppedPushes, droppedBefore + 1);
      final pending = (await source.queue.listPending()).single;
      expect(pending.entityId, id);
      expect(await _remoteName(remoteApi, type, id), 'Created-$type');
      await source.reopen();
      expect((await source.queue.listPending()).single.toPushJson(),
          pending.toPushJson());
      await _remoteUpdate(remoteApi, type, id, 'Remote-$type');
      final beforeRetry = await remoteApi.get('/sync/pull?cursor=0');
      expect((await source.push()).skipped, 1);
      expect(await source.queue.listPending(), isEmpty);
      expect(await _remoteName(remoteApi, type, id), 'Remote-$type');
      expect(await remoteApi.get('/sync/pull?cursor=0'), beforeRetry);
      await source.refresh(type);
      expect(await source.name(type, id), 'Remote-$type');
      await target.pull();
      expect(await target.name(type, id), 'Remote-$type');

      // An acknowledged-server update with a missing response must never replay
      // over a subsequent deletion by the other authenticated client.
      network.dropNextPush = true;
      await source.update(type, id, 'Edited-$type');
      expect(network.droppedPushes, droppedBefore + 2);
      expect((await source.queue.listPending()).single.entityId, id);
      expect(await _remoteName(remoteApi, type, id), 'Edited-$type');
      await _remoteDelete(remoteApi, type, id);
      await source.reopen();
      final beforeDeletedRetry = await remoteApi.get('/sync/pull?cursor=0');
      expect((await source.push()).skipped, 1);
      expect(await remoteApi.get('/sync/pull?cursor=0'), beforeDeletedRetry);
      await source.refresh(type);
      await target.pull();
      expect(await source.name(type, id), isNull);
      expect(await target.name(type, id), isNull);

      final deleteId = await source.create(type, 'Delete-$type');
      network.dropNextPush = true;
      await source.delete(type, deleteId);
      expect(network.droppedPushes, droppedBefore + 3);
      expect(await source.name(type, deleteId), isNull);
      expect((await source.queue.listPending()).single.action, 'delete');
      await source.reopen();
      expect((await source.push()).skipped, 1);
      expect(await _remoteName(remoteApi, type, deleteId), isNull);

      network.offline = true;
      final offlineId = await source.create(type, 'Offline-$type');
      await source.update(type, offlineId, 'Offline-edited-$type');
      expect((await source.queue.listPending()).single.entityId, offlineId);
      await source.reopen();
      network.offline = false;
      expect((await source.push()).accepted, 1);
      await target.pull();
      expect(await target.name(type, offlineId), 'Offline-edited-$type');
      expect(await _remoteName(remoteApi, type, offlineId),
          'Offline-edited-$type');

      network.offline = true;
      final cancelledId = await source.create(type, 'Cancelled-$type');
      await source.delete(type, cancelledId);
      expect((await source.queue.listPending()).single.action, 'delete');
      await source.reopen();
      network.offline = false;
      expect((await source.push()).accepted, 1);
      await target.pull();
      expect(await target.name(type, cancelledId), isNull);
      expect(await _remoteName(remoteApi, type, cancelledId), isNull);
      expect(await source.queue.listPending(), isEmpty);
      results.add({
        'entity_type': type,
        'created_id': id,
        'delete_id': deleteId,
        'offline_id': offlineId,
        'cancelled_id': cancelledId,
        'lost_create_response_reopened': true,
        'exact_create_retry_preserved_remote_edit': true,
        'exact_update_retry_preserved_remote_delete': true,
        'lost_delete_response_recovered': true,
        'offline_create_update_coalesced': true,
        'offline_create_delete_tombstone_applied': true,
        'second_file_client_verified': true,
        'accepted_responses_dropped': network.droppedPushes - droppedBefore,
      });
    }
    for (final deletion in ['rest', 'sync', 'native']) {
      results.add(await _verifyDeletedParentRecovery(
          source, target, network, remoteApi, deletion));
    }
    final control = await anonymous.post('/auth/register', body: {
      'username': '${username}_control',
      'email': '${username}_control@haypet.invalid',
      'password': password,
    });
    final controlApi = ApiClient(
        baseUrl: base,
        httpClient: httpClient,
        tokenProvider: () async => control['access_token'] as String);
    expect((await controlApi.get('/sync/pull?cursor=0'))['changes'], isEmpty);
    expect(await controlApi.get('/pets'), isEmpty);
    expect(await controlApi.get('/tags?include_deleted=true'), isEmpty);
    final evidence = Platform.environment['HAYPET_NATIVE_RECORD_EVIDENCE_DIR'];
    if (evidence != null) {
      await Directory(evidence).create(recursive: true);
      await File('$evidence/native-catalog-sync.json')
          .writeAsString(jsonEncode({
        'backend_origin': base,
        'user_id': userId,
        'account_class': 'disposable real API account with two logins',
        'results': results,
        'control_account_isolated': true,
        'not_verified': [
          'native_ui',
          'physical_devices',
          'all_catalog_ui_fields'
        ],
      }));
    }
  });
}

Future<Map<String, dynamic>> _verifyDeletedParentRecovery(
    _Client source,
    _Client target,
    _ControlledTransport network,
    ApiClient remoteApi,
    String deletion) async {
  final petId = await source.create('pet', 'Parent-delete-$deletion');
  final upload = await ApiPhotoRepository(remoteApi).uploadMedia(petId,
      filename: 'parent-deletion.jpg',
      bytes: await File('assets/images/cat-avatar.jpg').readAsBytes());
  final now = DateTime.now().toUtc();
  final stamp = now.toIso8601String();
  final payloads = <String, Map<String, dynamic>>{
    'weight': {
      'weight': 105.5,
      'unit': 'g',
      'date': stamp,
      'images': [upload['url']],
    },
    'expense': {'amount': 42.5, 'category': 'food', 'date': stamp},
    'event': {
      'record_type': 'feeding',
      'description': 'Parent deletion receipt verification',
      'date': stamp,
    },
    'photo': {
      'name': 'Parent deletion photo',
      'url': upload['url'],
      'type': 'image',
      'source': 'manual',
      'storage_key': upload['storage_key'],
      'size_bytes': upload['size_bytes'],
      'mime_type': upload['mime_type'],
    },
  };
  final originals = <PendingSyncChange>[];
  for (final entry in payloads.entries) {
    final id = uuidV4();
    final pending = PendingSyncChange(
        localId: '${entry.key}:$id:create:${now.microsecondsSinceEpoch}',
        entityType: entry.key,
        entityId: id,
        action: 'create',
        updatedAt: now,
        data: {
          'id': id,
          'pet_id': petId,
          ...entry.value,
          'created_at': stamp,
          'updated_at': stamp,
        });
    originals.add(pending);
    await source.queue.enqueue(pending);
  }
  final droppedBefore = network.droppedPushes;
  network.dropNextPush = true;
  await expectLater(source.push(), throwsA(isA<http.ClientException>()));
  expect(network.droppedPushes, droppedBefore + 1);
  expect(await source.queue.countPending(), 4);
  await target.pull();
  expect(await _childCounts(target.database, petId), [1, 1, 1, 2]);
  PendingSyncChange? nativeDeletion;
  String? unsentChildId;
  if (deletion == 'native') {
    expect((await source.push()).skipped, 4);
    await source.pull();
    expect(await _childCounts(source.database, petId), [1, 1, 1, 2]);
    network.offline = true;
    final child = await SyncingWeightRepository(
      local: DriftWeightRepository(source.database),
      remote: ApiWeightRepository(source.api),
      hasRemoteSession: () async => true,
      changeStore: source.queue,
    ).createWeight(
        petId,
        WeightDraft(
            weight: 106,
            unit: 'g',
            date: stamp,
            notes: 'Unsent local child must be included in compensation'));
    unsentChildId = child.id;
    final originalChildRequest = (await source.queue.listPending()).single;
    expect(originalChildRequest.entityId, child.id);
    await source.delete('pet', petId);
    nativeDeletion = (await source.queue.listPending()).single;
    expect(nativeDeletion.entityType, 'pet');
    expect(nativeDeletion.action, 'delete');
    expect(await _childCounts(source.database, petId), [0, 0, 0, 0]);
    final marker =
        await (source.database.select(source.database.petDeletionRows)
              ..where((row) => row.petId.equals(petId)))
            .getSingle();
    final compensation = jsonDecode(marker.snapshotJson!) as Map;
    expect(compensation['weight'], hasLength(2));
    expect(compensation['outbox'], hasLength(1));
    expect(compensation['outbox'][0]['entityId'], child.id);
    await source.reopen();
    expect((await source.queue.listPending()).single.toPushJson(),
        nativeDeletion.toPushJson());
    network.offline = false;
    // A later Web/API edit makes this exact deletion terminally stale. Reopen
    // recovery must restore the local child too, before a new user decision.
    await remoteApi
        .put('/pets/$petId', body: {'name': 'Edited after offline deletion'});
    final rejected = await source.push();
    expect(rejected.rejected, 1);
    expect(rejected.results.single.reason, 'older_than_existing');
    expect(await _childCounts(source.database, petId), [2, 1, 1, 2]);
    expect((await source.queue.listPending()).single.toJson(),
        originalChildRequest.toJson());
    expect(
        await (source.database.select(source.database.petDeletionRows)
              ..where((row) => row.petId.equals(petId)))
            .getSingleOrNull(),
        isNull);
    await source.reopen();
    await source.refresh('pet');
    expect(await source.name('pet', petId), 'Edited after offline deletion');
    final rejectedIdentity = nativeDeletion.localId;
    network.offline = true;
    await source.delete('pet', petId);
    nativeDeletion = (await source.queue.listPending()).single;
    expect(nativeDeletion.localId, isNot(rejectedIdentity));
    expect(await _childCounts(source.database, petId), [0, 0, 0, 0]);
    await source.reopen();
    network.offline = false;
  }
  final before = await remoteApi.get('/sync/pull?cursor=0&limit=1000');
  final cursor = before['cursor'];
  if (deletion == 'native') {
    network.dropNextPush = true;
    await expectLater(source.push(), throwsA(isA<http.ClientException>()));
    expect(network.droppedPushes, droppedBefore + 2);
  } else if (deletion == 'rest') {
    await remoteApi.delete('/pets/$petId');
  } else {
    final deleted = await remoteApi.post('/sync/push', body: {
      'changes': [
        {
          'entity_type': 'pet',
          'entity_id': petId,
          'action': 'delete',
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        }
      ]
    });
    expect(deleted['results'].single['status'], 'accepted');
  }
  final after = await remoteApi.get('/sync/pull?cursor=$cursor&limit=1000');
  final tombstones = (after['changes'] as List).cast<Map<String, dynamic>>();
  expect(tombstones, hasLength(6));
  expect(tombstones.map((row) => row['action']), everyElement('delete'));
  expect(tombstones.last['entity_type'], 'pet');
  expect(tombstones.last['entity_id'], petId);
  expect(tombstones.take(5).map((row) => row['data']['pet_id']),
      everyElement(petId));
  for (final route in ['weights', 'expenses', 'events', 'photos']) {
    await expectLater(
        remoteApi.get('/pets/$petId/$route'),
        throwsA(isA<ApiException>()
            .having((error) => error.statusCode, 'status', 404)));
  }
  await source.reopen();
  expect(
      (await source.queue.listPending()).map((row) => row.toPushJson()),
      (nativeDeletion == null ? originals : [nativeDeletion])
          .map((row) => row.toPushJson()));
  final recovered = await source.push();
  expect((recovered.accepted, recovered.rejected, recovered.skipped),
      (0, 0, nativeDeletion == null ? 4 : 1));
  if (nativeDeletion != null) {
    final marker =
        await (source.database.select(source.database.petDeletionRows)
              ..where((row) => row.petId.equals(petId)))
            .getSingle();
    expect(marker.confirmed, isTrue);
    expect(marker.snapshotJson, isNull);
    expect(jsonDecode(marker.childIdsJson)['weight'], contains(unsentChildId));
  }
  expect(await source.queue.listPending(), isEmpty);
  expect(await remoteApi.get('/sync/pull?cursor=$cursor&limit=1000'), after);
  // Fresh requests cannot reuse a receipt belonging to a deleted parent.
  final fresh = await remoteApi.post('/sync/push', body: {
    'changes': originals
        .map((row) => {
              ...row.toPushJson(),
              'updated_at': DateTime.now().toUtc().toIso8601String(),
            })
        .toList(),
  });
  expect((fresh['results'] as List).map((row) => row['status']),
      everyElement('rejected'));
  expect(await remoteApi.get('/sync/pull?cursor=$cursor&limit=1000'), after);
  await source.pull();
  await target.pull();
  await source.reopen();
  await target.reopen();
  for (final client in [source, target]) {
    expect(await client.name('pet', petId), isNull);
    expect(await _childCounts(client.database, petId), [0, 0, 0, 0]);
  }
  return {
    'scenario': 'parent_delete_child_receipt_recovery',
    'delete_entrypoint': deletion,
    'pet_id': petId,
    'child_ids': originals.map((row) => row.entityId).toList(),
    'child_tombstones': tombstones.length - 1,
    'parent_tombstone_last': true,
    'accepted_response_lost_and_file_reopened': true,
    'exact_child_retries_acknowledged_without_new_changes':
        nativeDeletion == null,
    if (nativeDeletion != null)
      'native_tree_removed_with_unsent_child': unsentChildId,
    if (nativeDeletion != null)
      'native_compensation_reopened_and_cleared_on_exact_receipt': true,
    if (nativeDeletion != null)
      'real_version_rejection_restored_tree_and_original_child_outbox': true,
    'fresh_child_requests_rejected': true,
    'second_file_client_tombstones_replayed_and_reopened': true,
    'not_verified': ['unsent_child_conflict_resolution', 'native_delete_ui'],
  };
}

Future<List<int>> _childCounts(AppDatabase database, String petId) async => [
      (await (database.select(database.weightRows)
                ..where((row) => row.petId.equals(petId)))
              .get())
          .length,
      (await (database.select(database.expenseRows)
                ..where((row) => row.petId.equals(petId)))
              .get())
          .length,
      (await (database.select(database.eventRows)
                ..where((row) => row.petId.equals(petId)))
              .get())
          .length,
      (await (database.select(database.photoRows)
                ..where((row) => row.petId.equals(petId)))
              .get())
          .length,
    ];

class _ControlledTransport extends http.BaseClient {
  _ControlledTransport(this.inner);
  final http.Client inner;
  bool dropNextPush = false;
  bool offline = false;
  int droppedPushes = 0;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (offline) throw http.ClientException('controlled offline');
    final response = await inner.send(request);
    if (dropNextPush && request.url.path.endsWith('/sync/push')) {
      dropNextPush = false;
      final bytes = await response.stream.toBytes();
      Object? body;
      try {
        body = jsonDecode(utf8.decode(bytes));
      } on FormatException {
        // Preserve malformed responses so the production client diagnoses them.
      }
      final results = body is Map ? body['results'] : null;
      if (response.statusCode == 200 &&
          results is List &&
          results.isNotEmpty &&
          results.every((row) => row is Map && row['status'] == 'accepted')) {
        droppedPushes++;
        throw http.ClientException('response dropped after backend commit');
      }
      return http.StreamedResponse(
        Stream.value(bytes),
        response.statusCode,
        headers: response.headers,
        request: response.request,
        reasonPhrase: response.reasonPhrase,
        isRedirect: response.isRedirect,
        persistentConnection: response.persistentConnection,
      );
    }
    return response;
  }
}

class _Client {
  _Client(this.directory, this.scope, this.api) {
    _open();
  }
  final Directory directory;
  final AccountStorageScope scope;
  final ApiClient api;
  late AppDatabase database;
  late DriftSyncChangeStore queue;
  late SyncingPetRepository pets;
  late SyncingUserTagRepository tags;
  void _open() {
    database = AppDatabase.open(scope: scope, directory: directory);
    queue = DriftSyncChangeStore(database, scope: scope);
    pets = SyncingPetRepository(
        local: DriftPetRepository(database),
        remote: ApiPetRepository(api),
        changeStore: queue,
        hasRemoteSession: () async => true);
    tags = SyncingUserTagRepository(
        local: DriftUserTagRepository(database),
        remote: ApiUserTagRepository(api),
        changeStore: queue,
        hasRemoteSession: () async => true);
  }

  Future<void> close() => database.close();
  Future<void> reopen() async {
    await close();
    _open();
  }

  Future<String> create(String type, String name) async => type == 'pet'
      ? (await pets.createPet(PetDraft(name: name, type: 'parrot'))).id
      : (await tags.createTag(UserTagDraft(
              scope: UserTagScope.event,
              name: name,
              icon: 'Star',
              color: '#336699',
              sort: 20)))
          .id;
  Future<void> update(String type, String id, String name) async {
    if (type == 'pet') {
      await pets.updatePet(id, PetDraft(name: name, type: 'parrot'));
    } else {
      await tags.updateTag(
          id, UserTagDraft(scope: UserTagScope.event, name: name));
    }
  }

  Future<void> delete(String type, String id) =>
      type == 'pet' ? pets.deletePet(id) : tags.deleteTag(id);
  Future<SyncPushSummary> push() =>
      SyncEngine(apiClient: api, store: queue).pushPending();
  Future<void> refresh(String type) async {
    if (type == 'pet') {
      await pets.listPets();
    } else {
      await tags.listTags();
    }
  }

  Future<String?> name(String type, String id) async {
    if (type == 'pet') {
      return (await DriftPetRepository(database).getPet(id))?.name;
    }
    final tag = await DriftUserTagRepository(database).getTag(id);
    return tag?.isDeleted == false ? tag!.name : null;
  }

  Future<void> pull() async {
    final page = await api.get('/sync/pull?cursor=0&limit=1000');
    final result = await SyncPullApplier(database: database, changeStore: queue)
        .applyChanges(page['changes'] as List);
    expect(result.skipped, 0);
  }
}

Future<void> _remoteUpdate(
    ApiClient api, String type, String id, String name) async {
  await api
      .put(type == 'pet' ? '/pets/$id' : '/tags/$id', body: {'name': name});
}

Future<void> _remoteDelete(ApiClient api, String type, String id) =>
    api.delete(type == 'pet' ? '/pets/$id' : '/tags/$id');
Future<String?> _remoteName(ApiClient api, String type, String id) async {
  if (type == 'pet') {
    try {
      return (await api.get('/pets/$id'))['name'] as String;
    } on ApiException catch (error) {
      if (error.statusCode == 404) return null;
      rethrow;
    }
  }
  final rows = await api.get('/tags?include_deleted=true') as List;
  final row = rows.where((row) => row['id'] == id).firstOrNull;
  return row == null || row['deleted_at'] != null
      ? null
      : row['name'] as String;
}
