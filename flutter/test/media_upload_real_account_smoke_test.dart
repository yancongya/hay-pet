import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/photo.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/models/sync_change.dart';
import 'package:haypet_mobile/models/event_record.dart';
import 'package:haypet_mobile/models/weight_record.dart';
import 'package:haypet_mobile/models/saved_record_creation.dart';
import 'package:haypet_mobile/models/storage_stats.dart';
import 'package:haypet_mobile/repositories/api_photo_repository.dart';
import 'package:haypet_mobile/repositories/api_event_repository.dart';
import 'package:haypet_mobile/repositories/api_weight_repository.dart';
import 'package:haypet_mobile/repositories/drift_pet_repository.dart';
import 'package:haypet_mobile/repositories/drift_photo_repository.dart';
import 'package:haypet_mobile/repositories/drift_event_repository.dart';
import 'package:haypet_mobile/repositories/drift_weight_repository.dart';
import 'package:haypet_mobile/repositories/syncing_photo_repository.dart';
import 'package:haypet_mobile/repositories/syncing_event_repository.dart';
import 'package:haypet_mobile/repositories/syncing_weight_repository.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/drift_sync_change_store.dart';
import 'package:haypet_mobile/services/drift_account_settings_store.dart';
import 'package:haypet_mobile/services/native_media_store.dart';
import 'package:haypet_mobile/services/native_media_references.dart';
import 'package:haypet_mobile/services/media_use.dart';
import 'package:haypet_mobile/services/sync_change_builder.dart';
import 'package:haypet_mobile/services/sync_engine.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('storage accounting matches real uploaded bytes across two logins',
      () async {
    final base = Platform.environment['HAYPET_NATIVE_RECORD_API_BASE'];
    if (base == null || base.isEmpty) {
      markTestSkipped(
          'Requires an owned isolated backend, not developer data.');
      return;
    }
    final root = await Directory.systemTemp.createTemp('haypet-storage-real-');
    final transport = http.Client();
    AppDatabase? db;
    addTearDown(() async {
      await db?.close();
      transport.close();
      await root.delete(recursive: true);
    });
    final anonymous = ApiClient(
        baseUrl: base, httpClient: transport, tokenProvider: () async => null);
    final name = 'storage_${DateTime.now().microsecondsSinceEpoch}';
    const password = 'disposable-storage-only';
    final registration = await anonymous.post('/auth/register', body: {
      'username': name,
      'email': '$name@haypet.invalid',
      'password': password,
    });
    final login = await anonymous.post('/auth/login', body: {
      'username': name,
      'password': password,
    });
    final userId = registration['user']['id'] as String;
    ApiClient client(String token) => ApiClient(
        baseUrl: base, httpClient: transport, tokenProvider: () async => token);
    final writer = client(registration['access_token'] as String);
    final reader = client(login['access_token'] as String);
    expect((await writer.get('/auth/me'))['id'], userId);
    expect((await reader.get('/auth/me'))['id'], userId);
    final pet = await writer
        .post('/pets', body: {'name': 'Storage proof', 'type': 'parrot'});
    final petId = pet['id'] as String;
    final scope = AccountStorageScope.account(backendUrl: base, userId: userId);
    db = AppDatabase.open(scope: scope, directory: root);
    SharedPreferences.setMockInitialValues({});
    final queue = DriftSyncChangeStore(db, scope: scope);
    await queue.listPending();
    await DriftAccountSettingsStore(db, scope: scope, changeStore: queue)
        .read();
    await db.into(db.petRows).insert(PetRowsCompanion.insert(
        id: petId,
        name: 'Storage proof',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now()));
    final media = NativeMediaStore(db, scope: scope, directory: root);
    final bytes = _wave(16044);
    final draft = await media.beginUse(MediaUseKind.draft);
    addTearDown(draft.close);
    final input = await draft
        .run(() => media.stage(petId, filename: 'storage.wav', bytes: bytes));
    expect((await media.scanForCleanup()).count, 0);
    expect((await media.measureStorage()).pendingMediaBytes, bytes.length);
    final receipt =
        await media.upload(input['url'] as String, ApiPhotoRepository(writer));
    final unbound = await readNativeMediaReferences(db, scope: scope);
    expect(unbound.complete, isTrue);
    expect(unbound.mediaIds, isEmpty,
        reason: 'An upload receipt is not a live business reference.');
    for (var index = 0; index < 2; index++) {
      await ApiPhotoRepository(writer).createPhoto(
          petId,
          PetPhoto(
            id: '',
            petId: petId,
            name: 'Shared audio $index',
            url: receipt['url'] as String,
            type: 'audio',
            source: 'course',
            category: 'course_audio',
            mimeType: receipt['mime_type'] as String,
            sizeBytes: receipt['size_bytes'] as int,
            storageKey: receipt['storage_key'] as String,
            createdAt: DateTime.now(),
          ));
    }
    final remotePhotos = await ApiPhotoRepository(reader).listPhotos(petId);
    expect(remotePhotos, hasLength(2));
    for (final photo in remotePhotos) {
      await DriftPhotoRepository(db).upsertPhoto(photo);
    }
    await draft.close();
    expect((await media.scanForCleanup()).count, 0);
    final mediaId = (await db.select(db.nativeMediaRows).getSingle()).id;
    final references = await readNativeMediaReferences(db, scope: scope);
    expect(references.issues, isEmpty);
    expect(references.mediaIds, {mediaId});
    await db.close();
    db = AppDatabase.open(scope: scope, directory: root);
    final reopened = await readNativeMediaReferences(db, scope: scope);
    expect(reopened.issues, isEmpty);
    expect(reopened.mediaIds, references.mediaIds);
    final reopenedMedia = NativeMediaStore(db, scope: scope, directory: root);
    expect(await reopenedMedia.readLocalBytes(input['url'] as String), bytes);
    final accountJson = await reader.get('/storage/me') as Map<String, dynamic>;
    final account = AccountStorageStats.fromJson(accountJson);
    expect(account.userId, userId);
    expect(account.mediaBytes, bytes.length);
    expect(accountJson['schema_version'], 2);
    expect(accountJson['media_count'], 2);
    expect(accountJson['media_file_count'], 1);
    expect(accountJson['measurement_complete'], isTrue);
    expect(account.totalBytes, accountJson['structured_bytes'] + bytes.length);
    final petJson = await reader.get('/storage/pets/$petId');
    expect(petJson['media_bytes'], bytes.length);
    final local = await reopenedMedia.measureStorage();
    expect(local.mediaBytes, bytes.length);
    expect(local.pendingMediaBytes, 0);
    final download = await transport.get(
        Uri.parse(base).resolve(receipt['url'] as String),
        headers: {'Authorization': 'Bearer ${login['access_token']}'});
    expect(download.bodyBytes, bytes);

    // Local eviction does not delete cloud media or its remote business rows.
    final playback = await reopenedMedia
        .beginUse(MediaUseKind.playback, sources: [input['url'] as String]);
    addTearDown(playback.close);
    final localUrl = await playback
        .run(() => reopenedMedia.readLocalUrl(input['url'] as String));
    final localFile = File.fromUri(Uri.parse(localUrl!));
    await db.delete(db.photoRows).go();
    expect((await reopenedMedia.scanForCleanup()).count, 0);
    await playback.close();
    final scan = await reopenedMedia.scanForCleanup();
    expect(scan.count, 1);
    expect(await reopenedMedia.collectMedia(scan.files), 1);
    expect(await localFile.exists(), isFalse);
    expect((await reopenedMedia.measureStorage()).mediaBytes, 0);
    expect(await ApiPhotoRepository(reader).listPhotos(petId), hasLength(2));
    final cloudAfter = await transport.get(
        Uri.parse(base).resolve(receipt['url'] as String),
        headers: {'Authorization': 'Bearer ${login['access_token']}'});
    expect(cloudAfter.bodyBytes, bytes);

    await writer.delete('/pets/$petId');
    final retained = await reader.get('/storage/me');
    expect(retained['pet_count'], 0);
    expect(retained['media_bytes'], bytes.length);
    expect(retained['unassigned_media_bytes'], bytes.length);
    final control = await anonymous.post('/auth/register', body: {
      'username': '${name}_other',
      'email': '${name}_other@haypet.invalid',
      'password': password,
    });
    final other = client(control['access_token'] as String);
    expect((await other.get('/storage/me'))['media_bytes'], 0);
    await expectLater(
        other.get('/storage/pets/$petId'),
        throwsA(
            isA<ApiException>().having((e) => e.statusCode, 'status', 404)));
    final evidence = {
      'backend_origin': base,
      'user_id': userId,
      'pet_id': petId,
      'account_class':
          'isolated real API account, two logins and native file index',
      'media_bytes': bytes.length,
      'media_sha256': sha256.convert(bytes).toString(),
      'duplicate_metadata_count': 2,
      'unique_media_file_count': 1,
      'native_pending_before_upload': bytes.length,
      'native_pending_after_upload': 0,
      'upload_receipt_is_not_business_reference': true,
      'duplicate_business_references_protect_one_input': true,
      'file_reopen_preserves_reference_snapshot': true,
      'draft_and_playback_claims_protect_input': true,
      'local_collection_releases_bytes': true,
      'local_collection_preserves_cloud_rows_and_bytes': true,
      'same_account_storage_matches': true,
      'retained_deleted_pet_bytes': bytes.length,
      'control_account_isolated': true,
      'not_verified': ['web_ui', 'native_ui', 'physical_devices'],
    };
    final output = Platform.environment['HAYPET_NATIVE_RECORD_EVIDENCE_DIR'];
    if (output != null && output.isNotEmpty) {
      await Directory(output).create(recursive: true);
      await File('$output/storage-accounting.json')
          .writeAsString(jsonEncode(evidence));
    }
    stdout.writeln(jsonEncode(evidence));
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('inactive media response-loss injection leaves business HTTP intact',
      () async {
    final raw = MockClient((_) async => http.Response('{}', 200));
    addTearDown(raw.close);
    final loss = _CommittedReplyLoss(raw);
    Future<http.StreamedResponse> send(String path) => loss.send(
        http.Request('POST', Uri.parse('http://test.local/api/v1/$path')));
    expect((await send('auth/me')).statusCode, 200);
    loss.begin('complete');
    expect((await send('sync/push')).statusCode, 200);
    await expectLater(
        send('media/complete'), throwsA(isA<http.ClientException>()));
    expect(loss.dropped, 1);
    expect((await send('auth/me')).statusCode, 200);
    expect((await send('sync/push')).statusCode, 200);
    expect(loss.dropped, 1);
  });
  test(
      'native media index resumes persisted input after real committed response loss',
      () async {
    final base = Platform.environment['HAYPET_NATIVE_RECORD_API_BASE'];
    if (base == null || base.isEmpty) {
      markTestSkipped(
          'Requires an owned isolated backend, not developer data.');
      return;
    }
    final directory =
        await Directory.systemTemp.createTemp('haypet-native-media-real-');
    final transport = http.Client();
    AppDatabase? db;
    addTearDown(() async {
      await db?.close();
      transport.close();
      await directory.delete(recursive: true);
    });
    final anonymous = ApiClient(
        baseUrl: base, httpClient: transport, tokenProvider: () async => null);
    final name = 'native_media_${DateTime.now().microsecondsSinceEpoch}';
    const password = 'disposable-native-media-only';
    final registration = await anonymous.post('/auth/register', body: {
      'username': name,
      'email': '$name@haypet.invalid',
      'password': password,
    });
    final login = await anonymous
        .post('/auth/login', body: {'username': name, 'password': password});
    final token = registration['access_token'] as String;
    final userId = registration['user']['id'] as String;
    final api = ApiClient(
        baseUrl: base, httpClient: transport, tokenProvider: () async => token);
    final reader = ApiClient(
        baseUrl: base,
        httpClient: transport,
        tokenProvider: () async => login['access_token'] as String);
    expect((await api.get('/auth/me'))['id'], userId);
    expect((await reader.get('/auth/me'))['id'], userId);
    final pet = await api
        .post('/pets', body: {'name': 'Durable input', 'type': 'parrot'});
    final petId = pet['id'] as String;
    final scope = AccountStorageScope.account(backendUrl: base, userId: userId);
    db = AppDatabase.open(scope: scope, directory: directory);
    await db.into(db.petRows).insert(PetRowsCompanion.insert(
        id: petId,
        name: 'Durable input',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now()));
    NativeMediaStore store() =>
        NativeMediaStore(db!, scope: scope, directory: directory);
    Future<void> reopen() async {
      await db!.close();
      db = AppDatabase.open(scope: scope, directory: directory);
    }

    final content = _wave(9 * 1024 * 1024);
    final loss = _CommittedReplyLoss(transport);
    ApiPhotoRepository uploader() => ApiPhotoRepository(ApiClient(
        baseUrl: base, httpClient: loss, tokenProvider: () async => token));
    final results = <Map<String, dynamic>>[];
    for (final phase in ['create', 'chunk', 'complete']) {
      final staged =
          await store().stage(petId, filename: '$phase.wav', bytes: content);
      final source = staged['url'] as String;
      await reopen();
      expect(await store().readLocalBytes(source), content);
      loss.begin(phase);
      await expectLater(store().upload(source, uploader()),
          throwsA(isA<http.ClientException>()));
      expect(loss.dropped, 1);
      await reopen();
      final receipt = await store().upload(source, uploader());
      expect(loss.keys.toSet(), hasLength(1));
      expect(loss.sessionIds, hasLength(1));
      expect(loss.chunks, [0, 1]);
      final download = await transport.get(
          Uri.parse(base).resolve(receipt['url'] as String),
          headers: {'Authorization': 'Bearer ${login['access_token']}'});
      expect(download.statusCode, 200);
      final binary = download.bodyBytes;
      expect(binary, content);
      expect(receipt['stored_sha256'], sha256.convert(binary).toString());
      await reopen();
      final requests = loss.keys.length;
      expect(await store().upload(source, uploader()), receipt);
      expect(loss.keys, hasLength(requests + 1));
      expect(loss.chunks, [0, 1]);
      expect(await store().readLocalBytes(receipt['url'] as String), content);
      final otherScope = AccountStorageScope.account(
          backendUrl: base, userId: 'different-account');
      await expectLater(
          NativeMediaStore(db!, scope: otherScope, directory: directory)
              .readLocalBytes(source),
          throwsA(anything));
      results.add({
        'loss_stage': phase,
        'input_size': content.length,
        'stored_size': receipt['size_bytes'],
        'input_sha256': receipt['input_sha256'],
        'stored_sha256': receipt['stored_sha256'],
        'stable_task_key': true,
        'completed_receipt_reopened': true,
        'other_account_denied': true
      });
    }
    final evidence = {
      'backend_origin': base,
      'user_id': userId,
      'account_class':
          'isolated API account, two logins and native file-backed index',
      'results': results,
      'not_verified': [
        'automatic_outbox_upload',
        'business_url_remapping',
        'web_ui',
        'native_ui',
        'physical_devices'
      ]
    };
    final output = Platform.environment['HAYPET_NATIVE_RECORD_EVIDENCE_DIR'];
    if (output != null && output.isNotEmpty) {
      await Directory(output).create(recursive: true);
      await File('$output/native-media-index.json')
          .writeAsString(jsonEncode(evidence));
    }
    stdout.writeln(jsonEncode(evidence));
  }, timeout: const Timeout(Duration(minutes: 4)));

  test('real media session survives committed HTTP response loss', () async {
    final base = Platform.environment['HAYPET_NATIVE_RECORD_API_BASE'];
    if (base == null || base.isEmpty) {
      markTestSkipped(
          'Requires an owned isolated backend, not developer data.');
      return;
    }
    final httpClient = http.Client();
    addTearDown(httpClient.close);
    final anonymous = ApiClient(
        baseUrl: base, httpClient: httpClient, tokenProvider: () async => null);
    final username = 'media_retry_${DateTime.now().microsecondsSinceEpoch}';
    const password = 'disposable-media-retry-only';
    final account = await anonymous.post('/auth/register', body: {
      'username': username,
      'email': '$username@haypet.invalid',
      'password': password,
    });
    final login = await anonymous.post('/auth/login', body: {
      'username': username,
      'password': password,
    });
    final token = account['access_token'] as String;
    final secondToken = login['access_token'] as String;
    final userId = account['user']['id'] as String;
    final api = ApiClient(
        baseUrl: base,
        httpClient: httpClient,
        tokenProvider: () async => token);
    final second = ApiClient(
        baseUrl: base,
        httpClient: httpClient,
        tokenProvider: () async => secondToken);
    expect((await api.get('/auth/me'))['id'], userId);
    expect((await second.get('/auth/me'))['id'], userId);
    final pet = await api.post('/pets', body: {
      'name': 'Media retry test',
      'type': 'parrot',
    });
    final petId = pet['id'] as String;
    final bytes = _wave(9 * 1024 * 1024);
    final inputHash = sha256.convert(bytes).toString();
    final observations = <Map<String, dynamic>>[];
    final transfer = _CommittedReplyLoss(httpClient);

    ApiPhotoRepository uploader() => ApiPhotoRepository(ApiClient(
        baseUrl: base, httpClient: transfer, tokenProvider: () async => token));

    for (final phase in ['create', 'chunk', 'complete']) {
      transfer.begin(phase);
      final filename = '$phase.wav';
      final taskKey = sha256.convert(utf8.encode('$userId:$phase')).toString();
      await expectLater(
          uploader().uploadMedia(petId,
              filename: filename, bytes: bytes, uploadKey: taskKey),
          throwsA(isA<http.ClientException>()));
      expect(transfer.dropped, 1);
      // Only the caller's task key survives; the new repository has no cache.
      final result = await uploader().uploadMedia(petId,
          filename: filename, bytes: bytes, uploadKey: taskKey);
      expect(result['input_sha256'], inputHash);
      expect(result['stored_sha256'], inputHash);
      expect(result['size_bytes'], bytes.length);
      expect(transfer.sessionIds, hasLength(1));
      expect(transfer.keys.toSet(), hasLength(1));
      expect(transfer.chunks, [0, 1]);
      final count = transfer.chunks.length;
      final repeated = await uploader().uploadMedia(petId,
          filename: filename, bytes: bytes, uploadKey: taskKey);
      expect(repeated, result);
      expect(transfer.chunks.length, count);
      expect(transfer.completions, 1);
      final session = await api.get(
          '/pets/$petId/media/upload-sessions/${transfer.sessionIds.single}');
      expect(session['id'], transfer.sessionIds.single);
      expect(session['state'], 'completed');
      expect(session['upload_key'], transfer.keys.last);
      expect(session['result'], result);

      final url = Uri.parse(base).resolve(result['url'] as String);
      final downloaded = await httpClient
          .get(url, headers: {'Authorization': 'Bearer $secondToken'});
      expect(downloaded.statusCode, 200);
      expect(sha256.convert(downloaded.bodyBytes).toString(), inputHash);
      expect(downloaded.bodyBytes, bytes);
      expect((await httpClient.get(url)).statusCode, 401);

      final saved = await ApiPhotoRepository(api).createPhoto(
          petId,
          PetPhoto(
              id: '',
              petId: petId,
              name: filename,
              url: result['url'] as String,
              type: 'audio',
              source: 'course',
              category: 'course_audio',
              mimeType: result['mime_type'] as String,
              sizeBytes: result['size_bytes'] as int,
              storageKey: result['storage_key'] as String,
              createdAt: DateTime.now()));
      final fromOther = (await ApiPhotoRepository(second).listPhotos(petId))
          .singleWhere((item) => item.id == saved.id);
      expect(fromOther.url, result['url']);
      expect(fromOther.sizeBytes, bytes.length);
      observations.add({
        'phase': phase,
        'photo_id': saved.id,
        'session_id': transfer.sessionIds.single,
        'bytes': bytes.length,
        'input_sha256': inputHash,
        'completed_exact_retry': true,
        'owner_session_lookup_matches': true,
        'only_missing_chunks_sent': true,
        'second_login_bytes_and_metadata_match': true,
      });
    }

    final jpg = await File('assets/images/cat-avatar.jpg').readAsBytes();
    final imageTaskKey =
        sha256.convert(utf8.encode('$userId:image')).toString();
    final image = await ApiPhotoRepository(api).uploadInChunks(petId,
        filename: 'processed.jpg', bytes: jpg, uploadKey: imageTaskKey);
    expect(image['input_sha256'], sha256.convert(jpg).toString());
    final stored = await httpClient.get(
        Uri.parse(base).resolve(image['url'] as String),
        headers: {'Authorization': 'Bearer $secondToken'});
    expect(stored.statusCode, 200);
    expect(sha256.convert(stored.bodyBytes).toString(), image['stored_sha256']);
    expect(stored.bodyBytes.length, image['size_bytes']);
    expect(
        await ApiPhotoRepository(api).uploadInChunks(petId,
            filename: 'processed.jpg', bytes: jpg, uploadKey: imageTaskKey),
        image);

    final ordinaryUploader = ApiPhotoRepository(api);
    final newUpload = await ordinaryUploader.uploadInChunks(petId,
        filename: 'new-intent.jpg', bytes: jpg);
    final nextUpload = await ordinaryUploader.uploadInChunks(petId,
        filename: 'new-intent.jpg', bytes: jpg);
    expect(newUpload['storage_key'], isNot(nextUpload['storage_key']));

    final controlRegistration = await anonymous.post('/auth/register', body: {
      'username': '${username}_control',
      'email': '${username}_control@haypet.invalid',
      'password': password,
    });
    final control = ApiClient(
        baseUrl: base,
        httpClient: httpClient,
        tokenProvider: () async =>
            controlRegistration['access_token'] as String);
    final sessionPath =
        '/pets/$petId/media/upload-sessions/${transfer.sessionIds.single}';
    await expectLater(
        control.get(sessionPath),
        throwsA(
            isA<ApiException>().having((e) => e.statusCode, 'status', 404)));
    await api.delete('/pets/$petId');
    await expectLater(
        api.get(sessionPath),
        throwsA(
            isA<ApiException>().having((e) => e.statusCode, 'status', 404)));
    await expectLater(
        uploader().uploadMedia(petId,
            filename: 'complete.wav',
            bytes: bytes,
            uploadKey:
                sha256.convert(utf8.encode('$userId:complete')).toString()),
        throwsA(
            isA<ApiException>().having((e) => e.statusCode, 'status', 404)));

    final evidence = {
      'backend_origin': base,
      'user_id': userId,
      'account_class': 'isolated real API account, two independent logins',
      'results': observations,
      'processed_image_input_hash': image['input_sha256'],
      'processed_image_stored_hash': image['stored_sha256'],
      'processed_image_size': image['size_bytes'],
      'new_upload_intent_uses_new_identity': true,
      'control_account_denied': true,
      'deleted_pet_replay_denied': true,
      'not_verified': [
        'offline_local_binary_queue',
        'web_ui',
        'native_ui',
        'physical_devices',
      ],
    };
    final output = Platform.environment['HAYPET_NATIVE_RECORD_EVIDENCE_DIR'];
    if (output != null && output.isNotEmpty) {
      await Directory(output).create(recursive: true);
      await File('$output/media-upload-retry.json')
          .writeAsString(jsonEncode(evidence));
    }
    stdout.writeln(jsonEncode(evidence));
  }, timeout: const Timeout(Duration(minutes: 4)));
  test('offline media producers resume through real outbox and second login',
      () async {
    final base = Platform.environment['HAYPET_NATIVE_RECORD_API_BASE'];
    if (base == null || base.isEmpty) {
      markTestSkipped(
          'Requires an owned isolated backend, not developer data.');
      return;
    }
    SharedPreferences.setMockInitialValues({});
    final directory =
        await Directory.systemTemp.createTemp('haypet-media-outbox-');
    final transport = http.Client();
    AppDatabase? database;
    addTearDown(() async {
      await database?.close();
      transport.close();
      await directory.delete(recursive: true);
    });
    final anonymous = ApiClient(
        baseUrl: base, httpClient: transport, tokenProvider: () async => null);
    final name = 'media_outbox_${DateTime.now().microsecondsSinceEpoch}';
    const password = 'disposable-media-outbox-only';
    final registration = await anonymous.post('/auth/register', body: {
      'username': name,
      'email': '$name@haypet.invalid',
      'password': password,
    });
    final login = await anonymous.post('/auth/login', body: {
      'username': name,
      'password': password,
    });
    final userId = registration['user']['id'] as String;
    final controlled = _OutboxTransport(transport);
    final api = ApiClient(
        baseUrl: base,
        httpClient: controlled,
        tokenProvider: () async => registration['access_token'] as String);
    final reader = ApiClient(
        baseUrl: base,
        httpClient: transport,
        tokenProvider: () async => login['access_token'] as String);
    expect((await api.get('/auth/me'))['id'], userId);
    expect((await reader.get('/auth/me'))['id'], userId);
    final scope = AccountStorageScope.account(backendUrl: base, userId: userId);
    database = AppDatabase.open(scope: scope, directory: directory);
    NativeMediaStore media() =>
        NativeMediaStore(database!, scope: scope, directory: directory);
    DriftSyncChangeStore queue() =>
        DriftSyncChangeStore(database!, scope: scope, media: media());
    SyncingPhotoRepository photos() => SyncingPhotoRepository(
          local: DriftPhotoRepository(database!, media: media()),
          database: database,
          remote: ApiPhotoRepository(api),
          hasRemoteSession: () async => true,
          changeStore: queue(),
          media: media(),
        );
    Future<void> reopen() async {
      await database!.close();
      database = AppDatabase.open(scope: scope, directory: directory);
      SharedPreferences.setMockInitialValues({});
    }

    Future<SyncPushSummary> push() =>
        SyncEngine(apiClient: api, store: queue()).pushPending();

    // The parent is genuinely pending, not seeded on the server first.
    final pet = await DriftPetRepository(database!)
        .createPet(const PetDraft(name: 'Offline media', type: 'parrot'));
    await queue().enqueue(petSyncChange(pet: pet, action: 'create'));
    controlled.offline = true;
    final wave = _wave(32044);
    final audioInput =
        await photos().uploadMedia(pet.id, filename: 'lesson.wav', bytes: wave);
    expect(audioInput['url'], startsWith('local-media://'));
    final audio = (await recoverSavedRecord(() => photos().createPhoto(
            pet.id,
            PetPhoto(
              id: '',
              petId: pet.id,
              name: 'Local lesson',
              url: audioInput['url'] as String,
              type: 'audio',
              source: 'course',
              category: 'course_audio',
              mimeType: audioInput['mime_type'] as String?,
              sizeBytes: audioInput['size_bytes'] as int?,
              metadata: const {'origin': 'online_lessons'},
              createdAt: DateTime.now(),
            ))))
        .record;
    final jpeg = await File('assets/images/cat-avatar.jpg').readAsBytes();
    final imageInput =
        await photos().uploadMedia(pet.id, filename: 'record.jpg', bytes: jpeg);
    final weight = (await recoverSavedRecord(() => SyncingWeightRepository(
              local: DriftWeightRepository(database!),
              remote: ApiWeightRepository(api),
              hasRemoteSession: () async => true,
              changeStore: queue(),
            ).createWeight(
                pet.id,
                WeightDraft(
                    weight: 41,
                    unit: 'g',
                    date: DateTime.now().toIso8601String(),
                    images: [imageInput['url'] as String]))))
        .record;
    final event = (await recoverSavedRecord(() => SyncingEventRepository(
              local: DriftEventRepository(database!),
              remote: ApiEventRepository(api),
              hasRemoteSession: () async => true,
              changeStore: queue(),
            ).createEvent(
                pet.id,
                EventDraft(
                    recordType: 'online_lesson',
                    description: 'Offline lesson',
                    date: DateTime.now().toIso8601String(),
                    metadata: {'audio_id': audio.id, 'played_seconds': 60}))))
        .record;
    expect(await queue().countPending(), 4);
    await DriftAccountSettingsStore(database!,
            scope: scope, changeStore: queue())
        .read();
    final inputIds = (await database!.select(database!.nativeMediaRows).get())
        .map((row) => row.id)
        .toSet();
    expect(inputIds, hasLength(2));
    final pendingReferences =
        await readNativeMediaReferences(database!, scope: scope);
    expect(pendingReferences.issues, isEmpty);
    expect(pendingReferences.mediaIds, inputIds);
    await reopen();
    expect(await media().readLocalBytes(audio.url), wave);
    expect(await media().readLocalBytes(imageInput['url'] as String), jpeg);
    controlled.offline = false;
    controlled.begin('complete');
    final first = await push();
    expect(first.accepted, 2,
        reason: 'Parent and independent image record must sync');
    expect(first.results.where((result) => result.isDeferred), hasLength(1));
    expect((await queue().listPending()).map((row) => row.entityId).toSet(),
        {audio.id, event.id});
    await reopen();
    controlled.losePushResponse = true;
    await expectLater(push(), throwsA(isA<http.ClientException>()));
    final canonicalPending = (await queue().listPending())
        .firstWhere((row) => row.entityId == audio.id);
    expect(canonicalPending.data!['url'], startsWith('/uploads/'));
    final uploadedChunks = controlled.chunks.length;
    await reopen();
    final last = await push();
    expect(last.accepted + last.skipped, 2);
    expect(controlled.chunks.length, uploadedChunks,
        reason: 'Lost business ACK must not upload bytes again');
    expect(await queue().listPending(), isEmpty);

    final remoteAudio = (await reader.get('/pets/${pet.id}/photos') as List)
        .cast<Map<String, dynamic>>()
        .singleWhere((item) => item['id'] == audio.id);
    final remoteWeight =
        await reader.get('/pets/${pet.id}/weights/${weight.id}');
    final remoteEvent = await reader.get('/pets/${pet.id}/events/${event.id}');
    expect(remoteAudio['name'], audio.name);
    expect(remoteAudio['source'], 'course');
    expect(remoteAudio['size_bytes'], wave.length);
    expect(remoteEvent['metadata']['audio_id'], audio.id);
    expect(remoteEvent['metadata']['played_seconds'], 60);
    final audioUrl = remoteAudio['url'] as String;
    final imageUrl = (remoteWeight['images'] as List).single as String;
    expect(await media().readLocalBytes(audioUrl), wave);
    expect(await media().readLocalBytes(imageUrl), jpeg);
    final downloaded = await transport.get(Uri.parse(base).resolve(audioUrl),
        headers: {'Authorization': 'Bearer ${login['access_token']}'});
    expect(downloaded.statusCode, 200);
    expect(downloaded.bodyBytes, wave);
    final localPhoto =
        await DriftPhotoRepository(database!).getPhoto(pet.id, audio.id);
    expect(localPhoto!.url, audioUrl);
    expect(localPhoto.sizeBytes, remoteAudio['size_bytes']);
    final localWeight =
        await DriftWeightRepository(database!).getWeight(pet.id, weight.id);
    expect(localWeight!.images, [imageUrl]);
    final canonicalReferences =
        await readNativeMediaReferences(database!, scope: scope);
    expect(canonicalReferences.issues, isEmpty);
    expect(canonicalReferences.mediaIds, inputIds);
    final evidence = {
      'backend_origin': base,
      'user_id': userId,
      'pet_id': pet.id,
      'account_class':
          'isolated real backend, two logins and native file-backed outbox',
      'audio_id': audio.id,
      'weight_id': weight.id,
      'event_id': event.id,
      'offline_producers_persisted': true,
      'pending_parent_first': true,
      'local_files_reopened': true,
      'media_reply_loss_recovered': true,
      'business_reply_loss_recovered': true,
      'no_repeat_binary_upload_after_business_loss': true,
      'business_and_outbox_canonical': true,
      'second_login_fields_and_bytes_match': true,
      'pending_and_canonical_references_protect_same_inputs': true,
      'audio_input_sha256': sha256.convert(wave).toString(),
      'pending_count': 0,
      'not_verified': ['web_ui', 'native_ui', 'physical_devices'],
    };
    final output = Platform.environment['HAYPET_NATIVE_RECORD_EVIDENCE_DIR'];
    if (output != null && output.isNotEmpty) {
      await Directory(output).create(recursive: true);
      await File('$output/native-media-outbox.json')
          .writeAsString(jsonEncode(evidence));
    }
    stdout.writeln(jsonEncode(evidence));
  }, timeout: const Timeout(Duration(minutes: 4)));
}

class _OutboxTransport extends _CommittedReplyLoss {
  _OutboxTransport(super.inner);
  bool offline = false;
  bool losePushResponse = false;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (offline) throw http.ClientException('Controlled offline transport');
    final response = await super.send(request);
    if (losePushResponse &&
        request.url.path.endsWith('/sync/push') &&
        response.statusCode == 200) {
      losePushResponse = false;
      await response.stream.drain<void>();
      throw http.ClientException('Controlled loss after business COMMIT');
    }
    return response;
  }
}

class _CommittedReplyLoss extends http.BaseClient {
  _CommittedReplyLoss(this.inner);
  final http.Client inner;
  String? phase;
  int dropped = 0;
  int completions = 0;
  final sessionIds = <String>{};
  final keys = <String>[];
  final chunks = <int>[];

  void begin(String next) {
    phase = next;
    dropped = 0;
    completions = 0;
    sessionIds.clear();
    keys.clear();
    chunks.clear();
  }

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final path = request.url.path;
    final stage = path.endsWith('/upload-sessions')
        ? 'create'
        : path.contains('/chunks/')
            ? 'chunk'
            : path.endsWith('/complete')
                ? 'complete'
                : null;
    if (stage == 'create' && request is http.Request) {
      keys.add((jsonDecode(request.body) as Map)['upload_key'] as String);
    }
    final response = await inner.send(request);
    final body = await response.stream.toBytes();
    if (response.statusCode == 200) {
      if (stage == 'create') {
        sessionIds.add((jsonDecode(utf8.decode(body)) as Map)['id'] as String);
      } else if (stage == 'chunk') {
        chunks.add(int.parse(request.url.pathSegments.last));
      } else if (stage == 'complete') {
        completions++;
      }
      if (phase != null && stage == phase) {
        phase = null;
        dropped++;
        throw http.ClientException('Controlled loss after server committed');
      }
    }
    return http.StreamedResponse(Stream.value(body), response.statusCode,
        headers: response.headers, request: request);
  }
}

Uint8List _wave(int length) {
  final bytes = Uint8List(length);
  final data = ByteData.sublistView(bytes);
  bytes.setRange(0, 4, ascii.encode('RIFF'));
  bytes.setRange(8, 16, ascii.encode('WAVEfmt '));
  bytes.setRange(36, 40, ascii.encode('data'));
  data.setUint32(4, length - 8, Endian.little);
  data.setUint32(16, 16, Endian.little);
  data.setUint16(20, 1, Endian.little);
  data.setUint16(22, 1, Endian.little);
  data.setUint32(24, 8000, Endian.little);
  data.setUint32(28, 16000, Endian.little);
  data.setUint16(32, 2, Endian.little);
  data.setUint16(34, 16, Endian.little);
  data.setUint32(40, length - 44, Endian.little);
  return bytes;
}
