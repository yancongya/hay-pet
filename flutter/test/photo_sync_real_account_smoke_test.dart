import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/models/photo.dart';
import 'package:haypet_mobile/models/saved_record_creation.dart';
import 'package:haypet_mobile/repositories/api_photo_repository.dart';
import 'package:haypet_mobile/repositories/drift_photo_repository.dart';
import 'package:haypet_mobile/repositories/drift_pet_repository.dart';
import 'package:haypet_mobile/repositories/syncing_photo_repository.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/drift_sync_change_store.dart';
import 'package:haypet_mobile/services/native_media_store.dart';
import 'package:haypet_mobile/services/sync_engine.dart';
import 'package:haypet_mobile/services/sync_pull_applier_io.dart';
import 'package:haypet_mobile/utils/api_timestamp.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('native photo outbox persists and projects through authenticated API',
      () async {
    final baseUrl = Platform.environment['HAYPET_NATIVE_RECORD_API_BASE'];
    if (baseUrl == null || baseUrl.isEmpty) {
      markTestSkipped(
          'Set HAYPET_NATIVE_RECORD_API_BASE to an isolated backend.');
      return;
    }
    SharedPreferences.setMockInitialValues({});
    final client = http.Client();
    addTearDown(client.close);
    final priorWarning = driftRuntimeOptions.dontWarnAboutMultipleDatabases;
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    addTearDown(() =>
        driftRuntimeOptions.dontWarnAboutMultipleDatabases = priorWarning);
    final directory =
        await Directory.systemTemp.createTemp('haypet-photo-sync-');
    addTearDown(() => directory.delete(recursive: true));
    final sourceDir = await Directory('${directory.path}/source').create();
    final targetDir = await Directory('${directory.path}/target').create();
    final anonymous = ApiClient(
        baseUrl: baseUrl, httpClient: client, tokenProvider: () async => null);
    final name = 'native_photos_${DateTime.now().microsecondsSinceEpoch}';
    const password = 'disposable-photo-sync-test';
    final registration = await anonymous.post('/auth/register', body: {
      'username': name,
      'email': '$name@haypet.invalid',
      'password': password,
    });
    final tokenA = registration['access_token'] as String;
    final userId = registration['user']['id'] as String;
    final login = await anonymous
        .post('/auth/login', body: {'username': name, 'password': password});
    final tokenB = login['access_token'] as String;
    final apiA = ApiClient(
        baseUrl: baseUrl,
        httpClient: client,
        tokenProvider: () async => tokenA);
    final apiB = ApiClient(
        baseUrl: baseUrl,
        httpClient: client,
        tokenProvider: () async => tokenB);
    expect((await apiA.get('/auth/me'))['id'], userId);
    expect((await apiB.get('/auth/me'))['id'], userId);
    final other = await anonymous.post('/auth/register', body: {
      'username': '${name}_control',
      'email': '${name}_control@haypet.invalid',
      'password': password,
    });
    final control = ApiClient(
        baseUrl: baseUrl,
        httpClient: client,
        tokenProvider: () async => other['access_token'] as String);
    final pet = await apiA
        .post('/pets', body: {'name': 'Native media sync', 'type': 'parrot'});
    final petId = pet['id'] as String;
    final scope =
        AccountStorageScope.account(backendUrl: baseUrl, userId: userId);
    var source = AppDatabase.open(scope: scope, directory: sourceDir);
    final target = AppDatabase.open(scope: scope, directory: targetDir);
    addTearDown(() => source.close());
    addTearDown(target.close);
    await DriftPetRepository(source).upsertPet(Pet.fromJson(pet));
    var media = NativeMediaStore(source, scope: scope, directory: sourceDir);
    var store = DriftSyncChangeStore(source, scope: scope, media: media);
    final nativeTransport = _PhotoTransport(client);
    final nativeApi = ApiClient(
        baseUrl: baseUrl,
        httpClient: nativeTransport,
        tokenProvider: () async => tokenA);
    late SyncingPhotoRepository repository;
    late SyncEngine engine;
    void bind() {
      repository = SyncingPhotoRepository(
          local: DriftPhotoRepository(source, media: media),
          database: source,
          media: media,
          remote: ApiPhotoRepository(nativeApi),
          hasRemoteSession: () async => true,
          changeStore: store);
      engine = SyncEngine(apiClient: apiA, store: store);
    }

    Future<void> reopen() async {
      await source.close();
      SharedPreferences.setMockInitialValues({});
      source = AppDatabase.open(scope: scope, directory: sourceDir);
      media = NativeMediaStore(source, scope: scope, directory: sourceDir);
      store = DriftSyncChangeStore(source, scope: scope, media: media);
      bind();
    }

    bind();
    final savedPhotos = <PetPhoto>[];
    final results = <Map<String, dynamic>>[];
    for (final sample in [
      (
        name: 'photo.jpg',
        type: 'image',
        bytes: await File('assets/images/cat-avatar.jpg').readAsBytes()
      ),
      (
        name: 'video.webm',
        type: 'video',
        bytes: await File('../scripts/fixtures/playback.webm').readAsBytes()
      ),
      (name: 'lesson.wav', type: 'audio', bytes: _silentWave()),
    ]) {
      nativeTransport.offline = false;
      final previousIds = (await source.select(source.nativeMediaRows).get())
          .map((row) => row.id)
          .toSet();
      var checkedStaging = false;
      nativeTransport.beforeMediaSend = () async {
        final row = (await source.select(source.nativeMediaRows).get())
            .singleWhere((row) => !previousIds.contains(row.id));
        expect(row.petId, petId);
        expect(row.originalName, sample.name);
        expect(row.mediaType, sample.type);
        expect(row.receiptJson, isNull);
        await _expectIndexedInput(media, row, sample.bytes);
        checkedStaging = true;
      };
      final upload = await repository.uploadMedia(petId,
          filename: sample.name, bytes: sample.bytes);
      nativeTransport.beforeMediaSend = null;
      expect(checkedStaging, isTrue);
      final mediaRow = (await source.select(source.nativeMediaRows).get())
          .singleWhere((row) => !previousIds.contains(row.id));
      expect(mediaRow.remoteUrl, upload['url']);
      expect(jsonDecode(mediaRow.receiptJson!), upload);
      await _expectIndexedInput(media, mediaRow, sample.bytes);
      expect(await media.readLocalBytes(upload['url'] as String), sample.bytes);
      nativeTransport.offline = true;
      final draft = PetPhoto(
          id: '',
          petId: petId,
          name: sample.name,
          url: upload['url'] as String,
          type: sample.type,
          source: sample.type == 'audio' ? 'course' : 'manual',
          category: sample.type == 'audio' ? 'course_audio' : null,
          mimeType: upload['mime_type'] as String?,
          sizeBytes: upload['size_bytes'] as int?,
          storageKey: upload['storage_key'] as String?,
          tags: const ['native-tag'],
          metadata: const {'origin': 'native-photo-account-test'},
          createdAt: DateTime.now());
      final saved =
          await recoverSavedRecord(() => repository.createPhoto(petId, draft));
      expect(saved.warning, isNotNull);
      expect(saved.record.id, isNotEmpty);
      savedPhotos.add(saved.record);
    }
    expect(savedPhotos.map((photo) => photo.id).toSet(), hasLength(3));
    expect(await apiB.get('/pets/$petId/photos'), isEmpty);
    final edited = await repository.updatePhoto(
        petId,
        savedPhotos.first.copyWith(
            name: 'Edited before first push',
            isFavorite: true,
            tags: [],
            metadata: {'edition': 2}));
    final queued =
        (await store.listPending()).map((item) => item.toJson()).toList();
    await reopen();
    expect((await store.listPending()).map((item) => item.toJson()).toList(),
        queued);
    nativeTransport.offline = false;
    expect(
        (await repository.listPhotos(petId)).map((photo) => photo.id).toSet(),
        savedPhotos.map((photo) => photo.id).toSet());
    final push = await engine.pushPending();
    expect((push.accepted, push.rejected), (3, 0));
    expect(await store.countPending(), 0);
    final remote = (await apiB.get('/pets/$petId/photos') as List)
        .cast<Map<String, dynamic>>();
    expect(remote, hasLength(3));
    for (final photo in [edited, ...savedPhotos.skip(1)]) {
      final row = remote.singleWhere((row) => row['id'] == photo.id);
      expect(row['pet_id'], petId);
      expect(PetPhoto.fromJson(row).toApiJson(), photo.toApiJson());
      expect(row['name'], photo.name);
      expect(row['type'], photo.type);
      expect(row['source'], photo.source);
      expect(row['is_favorite'], photo.isFavorite);
      expect(row['tags'] ?? [], photo.tags);
      expect(row['metadata'], photo.metadata);
      expect(parseApiTimestamp(row['created_at'] as String),
          photo.createdAt.toUtc());
      final url = Uri.parse(baseUrl).resolve(photo.url);
      final downloadA =
          await client.get(url, headers: {'Authorization': 'Bearer $tokenA'});
      final downloadB =
          await client.get(url, headers: {'Authorization': 'Bearer $tokenB'});
      expect(downloadA.statusCode, 200);
      expect(downloadB.statusCode, 200);
      expect(downloadB.bodyBytes, downloadA.bodyBytes);
      expect(downloadB.bodyBytes.length, photo.sizeBytes);
      results.add({
        'id': photo.id,
        'type': photo.type,
        'bytes': downloadB.bodyBytes.length,
        'persisted_after_reopen': true,
        'rest_projection_matches': true
      });
    }
    await expectLater(
        control.get('/pets/$petId/photos'),
        throwsA(isA<ApiException>()
            .having((error) => error.statusCode, 'status', 404)));
    final targetStore = DriftSyncChangeStore(target, scope: scope);
    final applier = SyncPullApplier(database: target, changeStore: targetStore);
    var cursor = 0;
    Future<void> pull() async {
      while (true) {
        final page = await apiB.get('/sync/pull?cursor=$cursor&limit=500');
        final applied = await applier.applyChanges(
            (page['changes'] as List).cast<Map<String, dynamic>>());
        expect(applied.skipped, 0);
        cursor = page['cursor'] as int;
        if (page['has_more'] != true) break;
      }
    }

    await pull();
    for (final expected in [edited, ...savedPhotos.skip(1)]) {
      final actual = (await DriftPhotoRepository(target).listPhotos(petId))
          .singleWhere((photo) => photo.id == expected.id);
      expect(actual.toApiJson(), expected.toApiJson());
      expect(actual.createdAt.toUtc(), expected.createdAt.toUtc());
    }
    expect(
        (await DriftPhotoRepository(target).listPhotos(petId))
            .map((photo) => photo.id)
            .toSet(),
        savedPhotos.map((photo) => photo.id).toSet());
    nativeTransport.offline = true;
    final reread = (await ApiPhotoRepository(apiB).listPhotos(petId))
        .singleWhere((photo) => photo.id == edited.id);
    expect(reread.createdAt.toUtc(), edited.createdAt.toUtc());
    await repository.updatePhoto(petId,
        reread.copyWith(name: 'Offline second edit', tags: ['replacement']));
    await repository.deletePhoto(petId, savedPhotos[1].id);
    await reopen();
    nativeTransport.offline = false;
    expect((await engine.pushPending()).rejected, 0);
    await pull();
    final targetPhotos = await DriftPhotoRepository(target).listPhotos(petId);
    expect(targetPhotos, hasLength(2));
    expect(targetPhotos.singleWhere((photo) => photo.id == edited.id).tags,
        ['replacement']);
    expect(await apiB.get('/pets/$petId/photos/${edited.id}'),
        containsPair('name', 'Offline second edit'));
    await expectLater(apiB.get('/pets/$petId/photos/${savedPhotos[1].id}'),
        throwsA(isA<ApiException>()));

    // Lose a response after the real backend committed. Replaying the exact
    // request after another client edits/deletes must never restore old data.
    for (final deleted in [false, true]) {
      nativeTransport.dropNextPushResponse = true;
      final saved = await recoverSavedRecord(() => repository.createPhoto(
          petId,
          savedPhotos.first.copyWith(
              id: 'lost-${DateTime.now().microsecondsSinceEpoch}',
              name: 'Lost response',
              createdAt: DateTime.now())));
      expect(nativeTransport.droppedResponses, deleted ? 2 : 1);
      expect(saved.warning, isNotNull);
      final original = (await store.listPending()).single;
      final path = '/pets/$petId/photos/${saved.record.id}';
      expect((await apiB.get(path))['id'], saved.record.id);
      if (deleted) {
        await apiB.delete(path);
      } else {
        await apiB.put(path, body: {'name': 'Remote wins'});
      }
      await reopen();
      final retry = await engine.pushPending();
      expect((retry.accepted, retry.rejected, retry.skipped), (0, 0, 1));
      expect(await store.countPending(), 0);
      final again = await apiB.post('/sync/push', body: {
        'changes': [original.toPushJson()]
      });
      expect(again['results'][0]['status'], 'skipped');
      if (deleted) {
        await expectLater(apiB.get(path), throwsA(isA<ApiException>()));
      } else {
        expect((await apiB.get(path))['name'], 'Remote wins');
      }
      final refreshed = await repository.listPhotos(petId);
      await pull();
      final pulled = await DriftPhotoRepository(target).listPhotos(petId);
      for (final photos in [refreshed, pulled]) {
        if (deleted) {
          expect(photos.where((photo) => photo.id == saved.record.id), isEmpty);
        } else {
          expect(
              photos.singleWhere((photo) => photo.id == saved.record.id).name,
              'Remote wins');
        }
      }
      results.add({
        'id': saved.record.id,
        'committed_response_lost': true,
        'remote_action': deleted ? 'delete' : 'edit',
        'exact_retry_no_replay': true
      });
    }
    // A transport failure returns only a reference backed by this account's
    // indexed original bytes. Staging itself never creates a private outbox.
    nativeTransport.offline = true;
    final before = await store.countPending();
    final beforeMedia = (await source.select(source.nativeMediaRows).get())
        .map((row) => row.id)
        .toSet();
    final offlineBytes = _silentWave();
    final offline = await repository.uploadMedia(petId,
        filename: 'offline.wav', bytes: offlineBytes);
    final retained = (await source.select(source.nativeMediaRows).get())
        .singleWhere((row) => !beforeMedia.contains(row.id));
    expect(offline['url'],
        await _expectIndexedInput(media, retained, offlineBytes));
    expect(offline['url'], startsWith('local-media://${scope.namespace}/'));
    expect(offline['mime_type'], 'audio/wav');
    expect(offline['size_bytes'], offlineBytes.length);
    expect(offline['storage_key'], isNull);
    expect(retained.receiptJson, isNull);
    expect(retained.remoteUrl, isNull);
    expect(await store.countPending(), before);
    await reopen();
    final reopened = (await source.select(source.nativeMediaRows).get())
        .singleWhere((row) => row.id == retained.id);
    expect(reopened.toJson(), retained.toJson());
    expect(await _expectIndexedInput(media, reopened, offlineBytes),
        offline['url']);
    expect(await store.countPending(), before);
    final evidence = {
      'backend_origin': baseUrl,
      'user_id': userId,
      'account_class': 'disposable real API account, two authenticated logins',
      'results': results,
      'second_drift_client_verified': true,
      'control_account_denied': true,
      'binary_upload_failure_not_faked': true,
      'indexed_input_before_upload_verified': true,
      'offline_binary_storage_and_reopen_verified': true,
      'not_verified': [
        'native_ui',
        'physical_devices',
      ]
    };
    final output = Platform.environment['HAYPET_NATIVE_RECORD_EVIDENCE_DIR'];
    if (output != null && output.isNotEmpty) {
      await Directory(output).create(recursive: true);
      await File('$output/native-photo-sync.json')
          .writeAsString(jsonEncode(evidence));
    }
    stdout.writeln(jsonEncode(evidence));
  }, timeout: const Timeout(Duration(minutes: 3)));
}

class _PhotoTransport extends http.BaseClient {
  _PhotoTransport(this.inner);
  final http.Client inner;
  bool offline = false;
  bool dropNextPushResponse = false;
  int droppedResponses = 0;
  Future<void> Function()? beforeMediaSend;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (request.url.path.contains('/media/upload-sessions')) {
      await beforeMediaSend?.call();
    }
    if (offline) {
      throw http.ClientException('Controlled native offline transport');
    }
    final response = await inner.send(request);
    if (dropNextPushResponse &&
        request.url.path.endsWith('/sync/push') &&
        response.statusCode == 200) {
      dropNextPushResponse = false;
      await response.stream.drain<void>();
      droppedResponses++;
      throw http.ClientException('Controlled loss after backend commit');
    }
    return response;
  }
}

Future<String> _expectIndexedInput(
    NativeMediaStore media, NativeMediaRow row, List<int> bytes) async {
  expect(row.namespace, media.scope.namespace);
  expect(row.sizeBytes, bytes.length);
  expect(row.inputSha256, sha256.convert(bytes).toString());
  expect(row.uploadKey, matches(RegExp(r'^[a-f0-9]{64}$')));
  final reference = 'local-media://${row.namespace}/${row.id}.${row.extension}';
  expect(await media.readLocalBytes(reference), bytes);
  final fileUrl = await media.readLocalUrl(reference);
  expect(await File.fromUri(Uri.parse(fileUrl!)).readAsBytes(), bytes);
  return reference;
}

Uint8List _silentWave() {
  // A 0.1-second mono 8 kHz / 16-bit PCM fixture, not user media.
  final bytes = Uint8List(44 + 1600);
  final data = ByteData.sublistView(bytes);
  bytes.setRange(0, 4, ascii.encode('RIFF'));
  bytes.setRange(8, 16, ascii.encode('WAVEfmt '));
  bytes.setRange(36, 40, ascii.encode('data'));
  data.setUint32(4, bytes.length - 8, Endian.little);
  data.setUint32(16, 16, Endian.little);
  data.setUint16(20, 1, Endian.little);
  data.setUint16(22, 1, Endian.little);
  data.setUint32(24, 8000, Endian.little);
  data.setUint32(28, 16000, Endian.little);
  data.setUint16(32, 2, Endian.little);
  data.setUint16(34, 16, Endian.little);
  data.setUint32(40, 1600, Endian.little);
  return bytes;
}
