import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/photo.dart';
import 'package:haypet_mobile/repositories/api_photo_repository.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/native_media_store.dart';
import 'package:http/http.dart' as http;

void main() {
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
      if (stage == phase) {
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
