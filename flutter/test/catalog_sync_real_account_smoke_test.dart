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
import 'package:haypet_mobile/repositories/drift_photo_repository.dart';
import 'package:haypet_mobile/repositories/syncing_photo_repository.dart';
import 'package:haypet_mobile/repositories/syncing_weight_repository.dart';
import 'package:haypet_mobile/repositories/drift_pet_repository.dart';
import 'package:haypet_mobile/repositories/drift_user_tag_repository.dart';
import 'package:haypet_mobile/repositories/syncing_pet_repository.dart';
import 'package:haypet_mobile/repositories/syncing_user_tag_repository.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/drift_sync_change_store.dart';
import 'package:haypet_mobile/services/native_remote_pet_deletion_recovery.dart';
import 'package:haypet_mobile/services/media_access_service.dart';
import 'package:haypet_mobile/services/media_use.dart';
import 'package:haypet_mobile/services/native_media_store.dart';
import 'package:haypet_mobile/services/remote_pet_deletion_recovery.dart';
import 'package:haypet_mobile/services/sync_change_builder.dart';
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
    for (final parentAction in ['create', 'update']) {
      results.add(await _verifySelectedChildDependency(
          source, target, network, remoteApi, parentAction));
    }
    results.add(await _verifyForegroundChildDependency(
        source, target, network, remoteApi));
    results.add(await _verifyRemoteDeletionPreservation(
        source, target, network, remoteApi));
    results.add(await _verifyRemoteDeletionRestoration(
        source, target, network, remoteApi));
    results.add(await _verifyRemoteDeletionRestoration(
        source, target, network, remoteApi,
        svg: true));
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
    for (final result in results.where((row) =>
        row['scenario'] == 'parent_delete_child_receipt_recovery' ||
        row['scenario'] == 'remote_delete_unsent_child_preservation')) {
      expect(
          await controlApi
              .get('/sync/pet-deletions?pet_id=${result['pet_id']}'),
          {'deletions': []});
    }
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
        'deletion_evidence_control_account_isolated': true,
        'not_verified': [
          'native_ui',
          'physical_devices',
          'all_catalog_ui_fields'
        ],
      }));
    }
  });
}

Future<Map<String, dynamic>> _verifyRemoteDeletionRestoration(_Client source,
    _Client target, _ControlledTransport network, ApiClient remoteApi,
    {bool svg = false}) async {
  final petId = await source.create('pet', 'Media recovery source');
  final survivorId = await source.create('pet', 'Media recovery destination');
  final bytes = svg
      ? utf8.encode(
          '<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64">'
          '<circle cx="32" cy="32" r="20" fill="#ff6600"/></svg>')
      : await File('assets/images/cat-avatar.jpg').readAsBytes();
  final uploaded = await ApiPhotoRepository(remoteApi).uploadMedia(petId,
      filename: svg ? 'recover-real.svg' : 'recover-real.jpg', bytes: bytes);
  final media =
      MediaAccessService(client: source.api, isCurrentSession: () => true);
  addTearDown(media.dispose);
  // The upload pipeline may optimize the input; recovery must preserve the
  // canonical stored object, not reproduce its pre-upload encoding.
  final storedBytes = await media.readBytes(uploaded['url'] as String);
  expect(storedBytes, isNotEmpty);
  final stamp = DateTime.now().toUtc().toIso8601String();
  final record = await ApiWeightRepository(remoteApi).createWeight(
      petId,
      WeightDraft(
          weight: 109,
          unit: 'g',
          date: stamp,
          images: [uploaded['url'] as String]));
  final attachment =
      (await ApiPhotoRepository(remoteApi).listPhotos(petId)).single;
  await ApiPhotoRepository(remoteApi).updatePhoto(
      petId,
      attachment.copyWith(
          name: '恢复后的附件名称',
          tags: ['恢复标签'],
          isFavorite: true,
          metadata: {...attachment.metadata, 'caption': '保持原始说明'}));
  await source.pull();
  network.offline = true;
  await source.weights.updateWeight(
      petId,
      record.id,
      WeightDraft(
          weight: 110.25,
          unit: 'g',
          date: stamp,
          images: [uploaded['url'] as String],
          notes: '未上传的最后编辑'));
  network.offline = false;
  await remoteApi.delete('/pets/$petId');
  expect(await source.recovery.prepare(), 1);
  final item =
      (await source.recovery.list()).singleWhere((row) => row.petId == petId);
  Future<String?> snapshot() async =>
      (await (source.database.select(source.database.remotePetDeletionRows)
                ..where((row) => row.petId.equals(petId)))
              .getSingle())
          .snapshotJson;
  final original = await snapshot();
  NativeRemotePetDeletionRecovery recovery() => NativeRemotePetDeletionRecovery(
      store: source.queue,
      apiClient: source.api,
      isCurrentSession: () => true,
      media: media,
      photos: SyncingPhotoRepository(
          local: DriftPhotoRepository(source.database),
          database: source.database,
          media: source.media,
          remote: ApiPhotoRepository(source.api),
          changeStore: source.queue,
          hasRemoteSession: () async => true));
  const destinationName = 'Media recovery destination';
  final destination = RemotePetRecoveryDestination.existing(
      petId: survivorId, name: destinationName);
  final dropped = network.droppedPushes;
  network.dropNextPush = true;
  await expectLater(recovery().restore(item, destination),
      throwsA(isA<http.ClientException>()));
  expect(network.droppedPushes, dropped + 1);
  expect(await snapshot(), original);
  final pending = (await source.queue.listPending()).single;
  expect(pending.entityId, isNot(record.id));
  expect(pending.data!['images'], isNot([uploaded['url']]));
  await source.reopen();
  expect((await source.queue.listPending()).single.toPushJson(),
      pending.toPushJson());
  final result = await recovery().restore(item, destination);
  expect(result.targetPetId, survivorId);
  expect(await snapshot(), isNull);
  final restored =
      (await ApiWeightRepository(remoteApi).listWeights(survivorId)).single;
  expect(restored.id, pending.entityId);
  expect(restored.weight, 110.25);
  expect(restored.notes, '未上传的最后编辑');
  final photo =
      (await ApiPhotoRepository(remoteApi).listPhotos(survivorId)).single;
  expect(photo.id, isNot(attachment.id));
  expect(photo.recordId, restored.id);
  expect(photo.url, restored.images.single);
  expect(photo.storageKey, startsWith('${source.scope.userId}/$survivorId/'));
  expect(photo.tags, ['恢复标签']);
  expect(photo.isFavorite, isTrue);
  expect(photo.metadata['caption'], '保持原始说明');
  expect(await media.readBytes(photo.url), storedBytes);
  final thumbnail = photo.metadata['thumbnail_url'] as String?;
  final thumbnailBytes =
      thumbnail == null ? null : await media.readBytes(thumbnail);
  await source.reopen();
  final offlineMedia = MediaAccessService(
      client: source.api,
      isCurrentSession: () => true,
      localBytesReader: source.media.readLocalBytes,
      localUrlReader: source.media.readLocalUrl,
      localUseFactory: source.media.beginUse,
      downloadClient: MockClient(
          (_) async => throw StateError('Offline cache must not download')));
  network.offline = true;
  try {
    expect(await offlineMedia.readBytes(photo.url), storedBytes);
    if (thumbnail != null) {
      expect(await offlineMedia.readBytes(thumbnail), thumbnailBytes);
    }
    final playback = await offlineMedia
        .beginUse(MediaUseKind.playback, sources: [photo.url]);
    try {
      final fileUrl = await playback.run(() => offlineMedia.readUrl(photo.url));
      expect(await File.fromUri(Uri.parse(fileUrl)).readAsBytes(), storedBytes);
    } finally {
      await playback.close();
    }
  } finally {
    network.offline = false;
    offlineMedia.dispose();
  }
  final anonymous = http.Client();
  addTearDown(anonymous.close);
  final unsigned =
      await anonymous.get(Uri.parse(source.api.baseUrl).resolve(photo.url));
  expect(unsigned.statusCode, 401);
  await target.pull();
  await target.reopen();
  expect(
      (await DriftWeightRepository(target.database)
              .getWeight(survivorId, restored.id))
          ?.weight,
      110.25);
  expect(
      (await DriftPhotoRepository(target.database)
              .getPhoto(survivorId, photo.id))
          ?.url,
      photo.url);
  return {
    'scenario': 'remote_delete_media_restore_exact_retry',
    'format': svg ? 'svg' : 'jpg',
    'pet_id': petId,
    'target_pet_id': survivorId,
    'original_record_id': record.id,
    'restored_record_id': restored.id,
    'restored_attachment_id': photo.id,
    'source_bytes_preserved_until_verified': true,
    'file_reopen_and_exact_retry': true,
    'canonical_attachment_tags_favorite_metadata': true,
    'reuploaded_binary_equal': true,
    'restored_target_cache_readable_offline_after_reopen': true,
    'offline_playback_file_bytes_equal': true,
    'restored_thumbnail_cached_offline': thumbnail != null,
    'source_binary_bytes': storedBytes.length,
    'pre_upload_input_bytes': bytes.length,
    'unsigned_media_denied': true,
    'second_file_client_verified': true,
    'not_verified': ['recovery_ui_on_native_device'],
  };
}

Future<Map<String, dynamic>> _verifyRemoteDeletionPreservation(_Client source,
    _Client target, _ControlledTransport network, ApiClient remoteApi) async {
  final petId = await source.create('pet', 'Remote deletion preservation');
  final survivorId = await source.create('pet', 'Preservation survivor');
  final upload = await ApiPhotoRepository(remoteApi).uploadMedia(petId,
      filename: 'preserved-dependency.jpg',
      bytes: await File('assets/images/cat-avatar.jpg').readAsBytes());
  final stamp = DateTime.now().toUtc().toIso8601String();
  final remoteWeight = await ApiWeightRepository(remoteApi).createWeight(
      petId,
      WeightDraft(
          weight: 106,
          unit: 'g',
          date: stamp,
          images: [upload['url'] as String],
          notes: 'Cached dependency with real uploaded attachment'));
  await source.pull();
  await target.pull();
  expect(await _childCounts(source.database, petId), [1, 0, 0, 1]);

  network.offline = true;
  final unsent = await source.weights.createWeight(
      petId,
      WeightDraft(
          weight: 107.5,
          unit: 'g',
          date: stamp,
          notes: 'Unsent local observation preserved after remote deletion'));
  final survivor = await source.weights.createWeight(survivorId,
      WeightDraft(weight: 80, unit: 'g', date: stamp, notes: 'Still syncable'));
  network.offline = false;
  final originalRows =
      await source.database.select(source.database.syncOutboxRows).get();
  expect(originalRows, hasLength(2));
  final original = originalRows.singleWhere((row) => row.entityId == unsent.id);
  final survivorRequest = (await source.queue.listPending())
      .singleWhere((row) => row.entityId == survivor.id);
  final before = await remoteApi.get('/sync/pull?cursor=0&limit=1000');
  final initialCursor = before['cursor'] as int;
  await remoteApi.delete('/pets/$petId');
  await source.reopen();
  expect(await source.queue.countPending(), 2);

  final first =
      await source.api.get('/sync/pull?cursor=$initialCursor&limit=1');
  expect(first['has_more'], isTrue);
  expect(first['changes'].single['entity_type'], isNot('pet'));
  expect(await source.recovery.prepare(), 1);
  final item = (await source.recovery.list()).single;
  expect(item.petId, petId);
  expect(item.petName, 'Remote deletion preservation');
  expect(item.pendingByType, {'weight': 1});
  expect(item.changeId, greaterThan(first['cursor'] as int));
  expect((await source.queue.listPending()).single.toJson(),
      survivorRequest.toJson());
  final marker =
      await (source.database.select(source.database.remotePetDeletionRows)
            ..where((row) => row.petId.equals(petId)))
          .getSingle();
  final snapshot = jsonDecode(marker.snapshotJson!) as Map;
  expect(snapshot['outbox'].single['snapshotJson'], original.snapshotJson);
  expect(snapshot['weight'], hasLength(2));
  expect((snapshot['weight'] as List).map((row) => row['id']),
      containsAll([unsent.id, remoteWeight.id]));
  expect(snapshot['photo'].single['url'], upload['url']);
  expect(snapshot['photo'].single['sizeBytes'], upload['size_bytes']);
  expect(await _childCounts(source.database, petId), [0, 0, 0, 0]);
  expect(await source.name('pet', petId), isNull);

  // Consume the already-arrived child page only after preservation commits.
  var cursor = initialCursor;
  var page = first;
  var pages = 0;
  while (true) {
    final changes = page['changes'] as List;
    // A full page keeps has_more true; the terminal empty page keeps its cursor.
    if (changes.isEmpty) {
      expect(page['has_more'], isFalse);
      expect(page['cursor'], cursor);
      break;
    }
    expect(pages, lessThan(3));
    expect(await source.recovery.prepare(), 0);
    final applied = await SyncPullApplier(
            database: source.database, changeStore: source.queue)
        .applyChanges(changes);
    expect(applied.skipped, 0);
    expect(page['cursor'] as int, greaterThan(cursor));
    cursor = page['cursor'] as int;
    pages++;
    expect(page['has_more'], isTrue);
    page = await source.api.get('/sync/pull?cursor=$cursor&limit=1');
  }
  expect(pages, 3);
  expect(cursor, item.changeId);
  await source.reopen();
  final reopened =
      await (source.database.select(source.database.remotePetDeletionRows)
            ..where((row) => row.petId.equals(petId)))
          .getSingle();
  expect(reopened.snapshotJson, marker.snapshotJson);
  expect(reopened.proofJson, marker.proofJson);
  expect((await source.recovery.list()).single.pendingCount, 1);
  await expectLater(source.queue.clear(), throwsStateError);
  expect((await source.push()).accepted, 1);
  expect(await source.queue.listPending(), isEmpty);
  await source.refresh('pet');
  await source.pull();
  await target.pull();
  await target.reopen();
  for (final client in [source, target]) {
    expect(await client.name('pet', petId), isNull);
    expect(await _childCounts(client.database, petId), [0, 0, 0, 0]);
    expect(await client.name('pet', survivorId), 'Preservation survivor');
    final localSurvivor = await DriftWeightRepository(client.database)
        .getWeight(survivorId, survivor.id);
    expect(localSurvivor?.notes, 'Still syncable');
  }
  expect(await target.recovery.list(), isEmpty);
  expect((await source.recovery.list()).single.pendingCount, 1);
  final serverSurvivor =
      await remoteApi.get('/pets/$survivorId/weights') as List;
  expect(serverSurvivor.single['id'], survivor.id);
  expect(serverSurvivor.single['weight'], 80);
  return {
    'scenario': 'remote_delete_unsent_child_preservation',
    'pet_id': petId,
    'unsent_child_id': unsent.id,
    'surviving_pet_id': survivorId,
    'surviving_child_id': survivor.id,
    'original_queue_bytes_preserved': true,
    'cached_uploaded_attachment_metadata_preserved': true,
    'preservation_and_proof_identical_after_file_reopen': true,
    'child_first_pages_consumed_after_preservation': pages,
    'terminal_empty_page_kept_cursor': true,
    'ordinary_queue_clear_blocked': true,
    'surviving_pet_synced_to_second_file_client': true,
    'stale_full_pull_did_not_resurrect_deleted_tree': true,
    'not_verified': [
      'recovery_or_discard_ui',
      'binary_media_recovery',
      'native_ui'
    ],
  };
}

Future<Map<String, dynamic>> _verifySelectedChildDependency(
    _Client source,
    _Client target,
    _ControlledTransport network,
    ApiClient remoteApi,
    String parentAction) async {
  expect(await source.queue.listPending(), isEmpty);
  network.offline = parentAction == 'create';
  final originalName = 'Dependency-$parentAction';
  final editedName = '$originalName-edited-offline';
  final petId = await source.create('pet', originalName);
  network.offline = true;
  final unrelatedPetId =
      await source.create('pet', 'Unrelated-pet-$parentAction');
  final unrelatedTagId =
      await source.create('user_tag', 'Unrelated-tag-$parentAction');
  final child = await source.weights.createWeight(
      petId,
      WeightDraft(
          weight: 107.25,
          unit: 'g',
          date: DateTime.now().toUtc().toIso8601String(),
          notes: 'Selected child of pending pet $parentAction'));
  final childPending = (await source.queue.listPending())
      .singleWhere((row) => row.entityId == child.id);
  await source.update('pet', petId, editedName);
  final pending = await source.queue.listPending();
  expect(pending.map((row) => row.entityId),
      [unrelatedPetId, unrelatedTagId, child.id, petId]);
  expect(pending[2].toJson(), childPending.toJson());
  final parent = pending.last;
  // Editing an unacknowledged creation retains create; an already synced pet
  // uses update. Both production mutations move the parent behind its child.
  expect(parent.action, parentAction);
  expect(parent.data?['id'], petId);
  expect(parent.data?['name'], editedName);
  expect(childPending.action, 'create');
  expect(childPending.data?['pet_id'], petId);
  final unrelated = pending.take(2).toList();
  await source.reopen();
  expect((await source.queue.listPending()).map((row) => row.toJson()),
      pending.map((row) => row.toJson()));
  expect(await source.name('pet', petId), editedName);
  final reopenedChild =
      await DriftWeightRepository(source.database).getWeight(petId, child.id);
  expect(reopenedChild?.id, child.id);
  expect(await _remoteName(remoteApi, 'pet', petId),
      parentAction == 'create' ? isNull : originalName);
  expect(
      await ApiWeightRepository(remoteApi).getWeight(petId, child.id), isNull);

  final pushesBefore = network.pushes.length;
  network.offline = false;
  network.pendingBeforePush = source.queue.listPending;
  final SyncPushSummary summary;
  try {
    summary = await source.push(localIds: {childPending.localId});
  } finally {
    network.pendingBeforePush = null;
  }
  final sent = network.pushes.skip(pushesBefore).toList();
  expect(
      sent.map((request) => request.changes),
      [
        [parent.toPushJson()],
        [childPending.toPushJson()],
      ],
      reason: 'Selecting a child must send its exact parent in a separate '
          'HTTP request before sending the unchanged child.');
  expect(sent.first.pending!.map((row) => row.toJson()),
      pending.map((row) => row.toJson()));
  expect(sent.last.pending!.map((row) => row.toJson()),
      [...unrelated, childPending].map((row) => row.toJson()),
      reason: 'The parent must be reconciled before child HTTP; child retries '
          'and unrelated queue snapshots must stay unchanged.');
  expect(summary.rejected, 0);
  expect(
      summary.results.singleWhere((row) => row.entityId == child.id).isAccepted,
      isTrue);
  expect((await source.queue.listPending()).map((row) => row.toJson()),
      unrelated.map((row) => row.toJson()));
  expect(await _remoteName(remoteApi, 'pet', unrelatedPetId), isNull);
  expect(await _remoteName(remoteApi, 'user_tag', unrelatedTagId), isNull);
  await _verifyParentChildReadback(
      source, target, remoteApi, editedName, child);
  expect((await source.queue.listPending()).map((row) => row.toJson()),
      unrelated.map((row) => row.toJson()));
  final cleanup =
      await source.push(localIds: unrelated.map((row) => row.localId).toSet());
  expect(cleanup.rejected, 0);
  expect(await source.queue.listPending(), isEmpty);
  return {
    'scenario': 'selected_child_waits_for_pending_pet',
    'parent_action': parentAction,
    'pet_id': petId,
    'child_id': child.id,
    'selected_local_id': childPending.localId,
    'http_push_entity_ids': sent
        .map((request) =>
            request.changes.map((row) => row['entity_id']).toList())
        .toList(),
    'offline_parent_edit_queued_after_child_and_reopened': true,
    'parent_reconciled_before_child_http': true,
    'child_request_and_retry_metadata_unchanged': true,
    'unrelated_pet_and_tag_not_pushed': true,
    'stable_ids_and_api_fields_verified': true,
    'second_file_client_pulled_and_reopened': true,
  };
}

Future<Map<String, dynamic>> _verifyForegroundChildDependency(_Client source,
    _Client target, _ControlledTransport network, ApiClient remoteApi) async {
  expect(await source.queue.listPending(), isEmpty);
  network.offline = true;
  const name = 'Foreground-child-offline-parent';
  final petId = await source.create('pet', name);
  final parent = (await source.queue.listPending()).single;
  expect(parent.action, 'create');
  await source.reopen();
  expect((await source.queue.listPending()).single.toJson(), parent.toJson());
  expect(await _remoteName(remoteApi, 'pet', petId), isNull);
  expect(
      await DriftWeightRepository(source.database).listWeights(petId), isEmpty);

  final pushesBefore = network.pushes.length;
  network.offline = false;
  network.pendingBeforePush = source.queue.listPending;
  late WeightRecord child;
  try {
    await expectLater(
        source.weights
            .createWeight(
                petId,
                WeightDraft(
                    weight: 108.5,
                    unit: 'g',
                    date: DateTime.now().toUtc().toIso8601String(),
                    notes: 'Created online while its parent is still pending'))
            .then((record) => child = record),
        completes,
        reason: 'Foreground creation must resolve its pending parent, not '
            'reject with pet_not_found and roll back the local child.');
  } finally {
    network.pendingBeforePush = null;
  }
  final sent = network.pushes.skip(pushesBefore).toList();
  expect(sent, hasLength(2));
  final creation =
      sent.first.pending!.singleWhere((row) => row.entityType == 'weight');
  expect(creation.entityId, child.id);
  expect(creation.data?['pet_id'], petId);
  expect(creation.action, 'create');
  expect(creation.retryCount, 0);
  expect(creation.lastError, isNull);
  expect(sent.map((request) => request.changes), [
    [parent.toPushJson()],
    [creation.toPushJson()],
  ]);
  expect(sent.first.pending!.map((row) => row.toJson()),
      [parent.toJson(), creation.toJson()]);
  expect(sent.last.pending!.map((row) => row.toJson()), [creation.toJson()]);
  final localWeights =
      await DriftWeightRepository(source.database).listWeights(petId);
  expect(localWeights.single.id, child.id);
  expect(await source.queue.listPending(), isEmpty);
  await _verifyParentChildReadback(source, target, remoteApi, name, child);
  return {
    'scenario': 'foreground_child_with_offline_pending_pet',
    'pet_id': petId,
    'child_id': child.id,
    'child_local_id': creation.localId,
    'http_push_entity_ids': sent
        .map((request) =>
            request.changes.map((row) => row['entity_id']).toList())
        .toList(),
    'parent_reconciled_before_child_http': true,
    'no_pet_not_found_rollback_or_recreated_child': true,
    'stable_ids_and_api_fields_verified': true,
    'second_file_client_pulled_and_reopened': true,
  };
}

Future<void> _verifyParentChildReadback(_Client source, _Client target,
    ApiClient remoteApi, String petName, WeightRecord child) async {
  final remotePet = await ApiPetRepository(remoteApi).getPet(child.petId);
  expect(remotePet?.id, child.petId);
  expect(remotePet?.name, petName);
  expect(remotePet?.type, 'parrot');
  final remoteWeights =
      await ApiWeightRepository(remoteApi).listWeights(child.petId);
  expect(remoteWeights, hasLength(1));
  final expected = weightSyncChange(record: child, action: 'create').data;
  expect(weightSyncChange(record: remoteWeights.single, action: 'create').data,
      expected);
  await source.pull();
  await target.pull();
  await source.reopen();
  await target.reopen();
  for (final client in [source, target]) {
    final localPet =
        await DriftPetRepository(client.database).getPet(child.petId);
    expect(localPet?.toJson(), remotePet!.toJson());
    final localWeights =
        await DriftWeightRepository(client.database).listWeights(child.petId);
    expect(localWeights, hasLength(1));
    expect(weightSyncChange(record: localWeights.single, action: 'create').data,
        expected);
  }
}

Future<Map<String, dynamic>> _verifyDeletedParentRecovery(
    _Client source,
    _Client target,
    _ControlledTransport network,
    ApiClient remoteApi,
    String deletion) async {
  final petId = await source.create('pet', 'Parent-delete-$deletion');
  final evidencePath = '/sync/pet-deletions?pet_id=$petId&pet_id=$petId';
  expect(await source.api.get(evidencePath), {'deletions': []});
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
  final firstPage = await remoteApi.get('/sync/pull?cursor=$cursor&limit=1');
  expect(firstPage['has_more'], isTrue);
  expect(firstPage['changes'].single['entity_type'], isNot('pet'));
  final pendingBeforeEvidence =
      (await source.queue.listPending()).map((row) => row.toJson()).toList();
  final expectedEvidence = {
    'deletions': [
      {
        'entity_type': 'pet',
        'entity_id': petId,
        'action': 'delete',
        'data': null,
        'change_id': tombstones.last['change_id'],
        'updated_at': tombstones.last['updated_at'],
      }
    ],
  };
  for (final api in [source.api, target.api]) {
    expect(await api.get(evidencePath), expectedEvidence);
  }
  expect(tombstones.last['change_id'], greaterThan(firstPage['cursor']));
  expect((await source.queue.listPending()).map((row) => row.toJson()),
      pendingBeforeEvidence);
  expect(await remoteApi.get('/sync/pull?cursor=$cursor&limit=1'), firstPage);
  expect(await remoteApi.get('/sync/pull?cursor=$cursor&limit=1000'), after);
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
    'deletion_evidence_two_logins_equal': true,
    'deletion_evidence_available_before_parent_page': true,
    'deletion_evidence_preserved_pending_and_pull': true,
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
  final pushes = <({
    List<Map<String, dynamic>> changes,
    List<PendingSyncChange>? pending,
  })>[];
  Future<List<PendingSyncChange>> Function()? pendingBeforePush;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (offline) throw http.ClientException('controlled offline');
    if (request.method == 'POST' &&
        request.url.path.endsWith('/sync/push') &&
        request is http.Request &&
        request.body.isNotEmpty) {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      final changes = (body['changes'] as List)
          .map((row) => Map<String, dynamic>.from(row as Map))
          .toList();
      pushes.add((
        changes: changes,
        pending: await pendingBeforePush?.call(),
      ));
    }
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
  late NativeMediaStore media;
  late DriftSyncChangeStore queue;
  late SyncingPetRepository pets;
  late SyncingUserTagRepository tags;
  late SyncingWeightRepository weights;
  NativeRemotePetDeletionRecovery get recovery =>
      NativeRemotePetDeletionRecovery(
          store: queue, apiClient: api, isCurrentSession: () => true);
  void _open() {
    database = AppDatabase.open(scope: scope, directory: directory);
    media = NativeMediaStore(database, scope: scope, directory: directory);
    queue = DriftSyncChangeStore(database, scope: scope, media: media);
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
    weights = SyncingWeightRepository(
        local: DriftWeightRepository(database),
        remote: ApiWeightRepository(api),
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
  Future<SyncPushSummary> push({Set<String>? localIds}) =>
      SyncEngine(apiClient: api, store: queue).pushPending(localIds: localIds);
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
