import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/repositories/api_photo_repository.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/media_access_service.dart';
import 'package:haypet_mobile/services/native_media_store.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _base = 'https://native-media.test/api/v1';
final _scope =
    AccountStorageScope.account(backendUrl: _base, userId: 'account-a');
final _bytes = Uint8List.fromList([1, 2, 3, 4, 5]);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Harness h;
  setUp(() async {
    h = _Harness(await Directory.systemTemp.createTemp('haypet-native-media-'));
    await h.open();
    await h.pet();
  });
  tearDown(() => h.dispose());

  test('real input bytes, index and unique task keys survive close/reopen',
      () async {
    final first = await h.stage();
    final second = await h.stage();
    expect(first['url'], isNot(second['url']));
    expect(first, containsPair('size_bytes', _bytes.length));
    expect(first['storage_key'], isNull);
    final rows = await h.db.select(h.db.nativeMediaRows).get();
    expect(rows.map((row) => row.uploadKey).toSet(), hasLength(2));
    expect(rows.map((row) => row.inputSha256).toSet(),
        {sha256.convert(_bytes).toString()});
    expect(await h.files(), hasLength(2));
    expect(await h.db.select(h.db.syncOutboxRows).get(), isEmpty);
    await h.reopen();
    expect(await h.store.readLocalBytes(first['url'] as String), _bytes);
    final url = await h.store.readLocalUrl(first['url'] as String);
    expect(Uri.parse(url!).scheme, 'file');
    expect(await File.fromUri(Uri.parse(url)).readAsBytes(), _bytes);
    expect(await h.db.select(h.db.nativeMediaRows).get(), rows);
  });

  test('picker buffer changes cannot alter staged bytes', () async {
    final content = Uint8List.fromList(_bytes);
    final pending = h.store.stage('pet', filename: 'clip.wav', bytes: content);
    content.fillRange(0, content.length, 9);
    final saved = await pending;
    expect(await h.store.readLocalBytes(saved['url'] as String), _bytes);
  });

  for (final entry in {
    'png': 'image/png',
    'mov': 'video/quicktime',
    'm4a': 'audio/mp4',
    'wav': 'audio/wav'
  }.entries) {
    test('preserves $entry type and extension for readers', () async {
      final saved = await h.stage(filename: 'sample.${entry.key}');
      expect(saved['url'], endsWith('.${entry.key}'));
      expect(saved['type'], entry.value.split('/').first);
      expect(saved['mime_type'], entry.value);
    });
  }

  for (final filename in [
    '',
    'no-extension',
    '../clip.wav',
    '/tmp/clip.wav',
    r'C:\clip.wav',
    'a\u0000.wav',
    'clip.exe'
  ]) {
    test('rejects invalid filename ${jsonEncode(filename)} without files',
        () async {
      await expectLater(h.stage(filename: filename), throwsFormatException);
      expect(await h.files(), isEmpty);
      expect(await h.db.select(h.db.nativeMediaRows).get(), isEmpty);
    });
  }

  test('rejects empty bytes and absent pet without fictional references',
      () async {
    await expectLater(h.store.stage('pet', filename: 'a.wav', bytes: []),
        throwsFormatException);
    await expectLater(
        h.store.stage('unknown', filename: 'a.wav', bytes: _bytes),
        throwsStateError);
    expect(await h.files(), isEmpty);
  });

  test('wrong account/backend/visitor cannot share one media index', () async {
    final saved = await h.stage();
    for (final scope in [
      AccountStorageScope.account(backendUrl: _base, userId: 'account-b'),
      AccountStorageScope.account(
          backendUrl: 'https://other.test/api/v1', userId: 'account-a'),
      AccountStorageScope.visitor(backendUrl: _base),
      AccountStorageScope.unverified(backendUrl: _base),
    ]) {
      final store =
          NativeMediaStore(h.db, scope: scope, directory: h.directory);
      await expectLater(
          store.readLocalBytes(saved['url'] as String), throwsA(anything));
      await expectLater(store.stage('pet', filename: 'b.wav', bytes: _bytes),
          throwsA(anything));
    }
    expect(await h.files(), hasLength(1));
    expect(await h.store.readLocalBytes(saved['url'] as String), _bytes);
  });

  test('existing outbox namespace prevents binding media to wrong database',
      () async {
    await h.db
        .into(h.db.syncOutboxStates)
        .insert(SyncOutboxStatesCompanion.insert(namespace: 'wrong'));
    await expectLater(h.stage(), throwsA(isA<MediaAccessException>()));
    expect(await h.db.select(h.db.nativeMediaStates).get(), isEmpty);
    expect(await h.files(), isEmpty);
  });

  test('unindexed canonical paths fall through, never create files', () async {
    for (final source in [
      '/uploads/account-a/pet/missing.wav',
      '$_base/unused',
      'https://other.test/uploads/account-a/pet/missing.wav',
      '/defaults/parrot.png'
    ]) {
      expect(await h.store.readLocalBytes(source), isNull);
      expect(await h.store.readLocalUrl(source), isNull);
    }
    expect(await h.files(), isEmpty);
  });

  test(
      'managed references reject malformed, traversal, wrong suffix and missing index',
      () async {
    final saved = await h.stage();
    final source = saved['url'] as String;
    for (final invalid in [
      source.replaceAll('.wav', '.png'),
      '$source?x=1',
      '$source#x',
      source.replaceFirst('local-media:', 'LOCAL-MEDIA:'),
      ' $source',
      source.replaceAll('/pet/', '/../'),
      'local-media://${_scope.namespace}/${List.filled(32, '0').join()}.wav',
      'local-media://${_scope.namespace}/../escape.wav',
      'local-media://${_scope.namespace}/%2e%2e/escape.wav'
    ]) {
      if (invalid == source) continue;
      await expectLater(h.store.readLocalBytes(invalid),
          throwsA(isA<MediaAccessException>()));
    }
  });

  for (final damage in ['missing', 'length', 'hash', 'link', 'directory']) {
    test('$damage file fails closed and preserves the index', () async {
      final saved = await h.stage();
      final source = saved['url'] as String;
      final file =
          File.fromUri(Uri.parse((await h.store.readLocalUrl(source))!));
      if (damage == 'missing') await file.delete();
      if (damage == 'length') await file.writeAsBytes([0]);
      if (damage == 'hash') {
        await file.writeAsBytes(List.filled(_bytes.length, 0));
      }
      if (damage == 'link' || damage == 'directory') {
        await file.delete();
        if (damage == 'link') {
          final target = File('${h.directory.path}/foreign.wav');
          await target.writeAsBytes(_bytes);
          await Link(file.path).create(target.path);
        } else {
          await Directory(file.path).create();
        }
      }
      await expectLater(
          h.store.readLocalBytes(source), throwsA(isA<MediaAccessException>()));
      await expectLater(
          h.store.readLocalUrl(source), throwsA(isA<MediaAccessException>()));
      expect(await h.db.select(h.db.nativeMediaRows).get(), hasLength(1));
    });
  }

  test('symlinked account directory is not read or written', () async {
    final external =
        await Directory.systemTemp.createTemp('haypet-media-external-');
    addTearDown(() => external.delete(recursive: true));
    final root = await Directory('${h.directory.path}/haypet_media').create();
    await Link('${root.path}/${_scope.namespace}').create(external.path);
    await expectLater(h.stage(), throwsA(isA<MediaAccessException>()));
    expect(await external.list().toList(), isEmpty);
  });

  for (final phase in ['insert', 'before-commit', 'after-commit']) {
    test('$phase failure never deletes a possibly committed file', () async {
      h.fault.mode = phase;
      await expectLater(h.stage(),
          throwsA(anyOf(isA<StateError>(), isA<CouldNotRollBackException>())));
      await h.reopen();
      final rows = await h.db.select(h.db.nativeMediaRows).get();
      expect(rows, hasLength(phase == 'after-commit' ? 1 : 0));
      expect(await h.files(), hasLength(rows.length));
      if (rows.isNotEmpty) {
        expect(await h.store.readLocalBytes(h.source(rows.single)), _bytes);
      }
    });
  }

  test('session switch during index write rolls back its files', () async {
    h.fault.onMediaWrite = () => h.active = false;
    await expectLater(h.stage(), throwsA(isA<MediaAccessException>()));
    h.active = true;
    expect(await h.db.select(h.db.nativeMediaRows).get(), isEmpty);
    expect(await h.files(), isEmpty);
  });

  test(
      'preserved deleted pet files remain readable but not writable/uploadable',
      () async {
    final saved = await h.stage();
    await h.db.into(h.db.petDeletionRows).insert(
        PetDeletionRowsCompanion.insert(
            petId: 'pet',
            namespace: _scope.namespace,
            requestJson: '{}',
            childIdsJson: '{}'));
    await h.db.delete(h.db.petRows).go();
    expect(await h.store.readLocalBytes(saved['url'] as String), _bytes);
    await expectLater(h.stage(), throwsStateError);
    await expectLater(
        h.store.upload(saved['url'] as String, h.remote()), throwsStateError);
    expect(h.server.requests, 0);
  });

  test('persisted task key retries after response loss and file reopen',
      () async {
    final saved = await h.stage();
    final source = saved['url'] as String;
    h.server.loseCompletion = true;
    await expectLater(h.store.upload(source, h.remote()),
        throwsA(isA<http.ClientException>()));
    final pending = await h.db.select(h.db.nativeMediaRows).getSingle();
    expect(pending.receiptJson, isNull);
    await h.reopen();
    final receipt = await h.store.upload(source, h.remote());
    expect(h.server.keys.toSet(), {pending.uploadKey});
    expect(h.server.chunks, 1);
    expect(receipt['url'], '/uploads/account-a/pet/stored.wav');
    await h.reopen();
    final count = h.server.requests;
    expect(await h.store.upload(source, h.remote()), receipt);
    expect(h.server.requests, count + 1);
    expect(h.server.chunks, 1);
    expect(await h.store.readLocalBytes(receipt['url'] as String), _bytes);
    expect(
        await h.store
            .readLocalBytes('https://native-media.test${receipt['url']}'),
        _bytes);
    expect(
        await h.store.readLocalBytes('https://foreign.test${receipt['url']}'),
        isNull);
  });

  test('processed metadata does not overwrite original bytes or input size',
      () async {
    h.server.transformed = true;
    final saved = await h.stage();
    final receipt = await h.store.upload(saved['url'] as String, h.remote());
    expect(receipt['size_bytes'], 3);
    final row = await h.db.select(h.db.nativeMediaRows).getSingle();
    expect(row.sizeBytes, _bytes.length);
    expect(row.inputSha256, sha256.convert(_bytes).toString());
    expect(await h.store.readLocalBytes(receipt['url'] as String), _bytes);
  });

  test('reopened receipt retry accepts reordered JSON fields', () async {
    final local = await h.stage();
    final source = local['url'] as String;
    final receipt = await h.store.upload(source, h.remote());
    final row = await h.db.select(h.db.nativeMediaRows).getSingle();
    await h.reopen();
    h.server.result = Map<String, dynamic>.fromEntries(
        h.server.result!.entries.toList().reversed);
    expect(jsonEncode(h.server.result), isNot(row.receiptJson));

    expect(await h.store.upload(source, h.remote()), receipt);
    expect(await h.db.select(h.db.nativeMediaRows).getSingle(), row);
    expect(h.server.keys.toSet(), {row.uploadKey});
    expect(h.server.chunks, 1);
    expect(await h.store.readLocalBytes(receipt['url'] as String), _bytes);
  });

  for (final change in <String, Map<String, dynamic>>{
    'storage identity': {
      'url': '/uploads/account-a/pet/changed.wav',
      'storage_key': 'account-a/pet/changed.wav',
    },
    'stored size': {'size_bytes': _bytes.length + 1},
    'stored hash': {
      'stored_sha256': sha256.convert([9]).toString()
    },
    'media type': {'type': 'video'},
    'MIME type': {'mime_type': 'audio/mpeg'},
    'name': {'name': 'changed.wav'},
  }.entries) {
    test('reopened receipt retry rejects changed ${change.key}', () async {
      final local = await h.stage();
      final source = local['url'] as String;
      final receipt = await h.store.upload(source, h.remote());
      final row = await h.db.select(h.db.nativeMediaRows).getSingle();
      await h.reopen();
      h.server.result = {...h.server.result!, ...change.value};

      await expectLater(
          h.store.upload(source, h.remote()),
          throwsA(isA<MediaAccessException>().having((error) => error.kind,
              'kind', MediaAccessFailure.invalidSource)));
      expect(await h.db.select(h.db.nativeMediaRows).getSingle(), row);
      expect(await h.store.readLocalBytes(receipt['url'] as String), _bytes);
      expect(h.server.chunks, 1);
    });
  }

  test('foreign receipt cannot bind a local file to another account', () async {
    h.server.owner = 'account-b';
    final saved = await h.stage();
    await expectLater(h.store.upload(saved['url'] as String, h.remote()),
        throwsA(isA<MediaAccessException>()));
    expect((await h.db.select(h.db.nativeMediaRows).getSingle()).receiptJson,
        isNull);
    expect(await h.store.readLocalBytes(saved['url'] as String), _bytes);
  });

  test('switch while token loads stops chunk dispatch and retains staged bytes',
      () async {
    final saved = await h.stage();
    var tokens = 0;
    final remote = h.remote(tokenProvider: () async {
      if (++tokens == 2) h.active = false;
      return 'test-token';
    });
    await expectLater(h.store.upload(saved['url'] as String, remote),
        throwsA(isA<MediaAccessException>()));
    expect(h.server.chunks, 0);
    h.active = true;
    expect(await h.store.readLocalBytes(saved['url'] as String), _bytes);
  });

  test('upload rejects wrong backend before any request', () async {
    final saved = await h.stage();
    await expectLater(
        h.store.upload(
            saved['url'] as String, h.remote(base: 'https://other.test')),
        throwsA(isA<MediaAccessException>()));
    expect(h.server.requests, 0);
  });

  test('persisted receipt cannot bypass missing server files', () async {
    final saved = await h.stage();
    final receipt = await h.store.upload(saved['url'] as String, h.remote());
    h.server.gone = true;
    await h.reopen();
    await expectLater(
        h.store.upload(saved['url'] as String, h.remote()),
        throwsA(
            isA<ApiException>().having((e) => e.statusCode, 'status', 409)));
    expect(await h.store.readLocalBytes(receipt['url'] as String), _bytes);
    expect(h.server.chunks, 1);
  });

  test('pet deletion during upload retains receipt without publishing success',
      () async {
    final saved = await h.stage();
    h.server.afterComplete = () async {
      await h.db.into(h.db.petDeletionRows).insert(
          PetDeletionRowsCompanion.insert(
              petId: 'pet',
              namespace: _scope.namespace,
              requestJson: '{}',
              childIdsJson: '{}'));
    };
    await expectLater(
        h.store.upload(saved['url'] as String, h.remote()), throwsStateError);
    expect((await h.db.select(h.db.nativeMediaRows).getSingle()).receiptJson,
        isNotNull);
    expect(await h.store.readLocalBytes(saved['url'] as String), _bytes);
  });

  test('corrupt persisted receipt is not trusted on reads', () async {
    final saved = await h.stage();
    await h.store.upload(saved['url'] as String, h.remote());
    await h.db
        .update(h.db.nativeMediaRows)
        .write(const NativeMediaRowsCompanion(receiptJson: Value('{}')));
    await expectLater(
        h.store.readLocalBytes(saved['url'] as String), throwsFormatException);
  });
}

class _Harness {
  _Harness(this.directory);
  final Directory directory;
  late AppDatabase db;
  bool active = true;
  final fault = _Fault();
  final server = _Server();
  final clients = <http.Client>[];
  NativeMediaStore get store => NativeMediaStore(db,
      scope: _scope, directory: directory, isCurrentSession: () => active);
  Future<void> open() async {
    db = AppDatabase(
        NativeDatabase(File('${directory.path}/${_scope.databaseFileName}'))
            .interceptWith(fault));
    await db.customSelect('SELECT 1').get();
  }

  Future<void> reopen() async {
    await db.close();
    await open();
  }

  Future<void> pet() async {
    await db.into(db.petRows).insert(PetRowsCompanion.insert(
        id: 'pet',
        name: 'Pet',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now()));
  }

  Future<Map<String, dynamic>> stage({String filename = 'clip.wav'}) =>
      store.stage('pet', filename: filename, bytes: _bytes);
  String source(NativeMediaRow row) =>
      'local-media://${_scope.namespace}/${row.id}.${row.extension}';
  Future<List<FileSystemEntity>> files() async {
    final root = Directory('${directory.path}/haypet_media');
    if (!await root.exists()) return [];
    return root
        .list(recursive: true, followLinks: false)
        .where((item) => item is! Directory)
        .toList();
  }

  ApiPhotoRepository remote(
      {String base = _base, Future<String?> Function()? tokenProvider}) {
    final client = MockClient(server.handle);
    clients.add(client);
    return ApiPhotoRepository(ApiClient(
        baseUrl: base,
        httpClient: client,
        tokenProvider: tokenProvider ?? () async => 'test-token'));
  }

  Future<void> dispose() async {
    await db.close();
    for (final client in clients) {
      client.close();
    }
    await directory.delete(recursive: true);
  }
}

class _Fault extends QueryInterceptor {
  String? mode;
  bool wroteMedia = false;
  void Function()? onMediaWrite;
  @override
  Future<int> runInsert(
      QueryExecutor executor, String statement, List<Object?> args) async {
    final result = await super.runInsert(executor, statement, args);
    if (statement.contains('"native_media_rows"')) {
      wroteMedia = true;
      onMediaWrite?.call();
      if (mode == 'insert') {
        mode = null;
        wroteMedia = false;
        throw StateError('Controlled insert failure');
      }
    }
    return result;
  }

  @override
  Future<void> commitTransaction(TransactionExecutor inner) async {
    final fail = wroteMedia ? mode : null;
    wroteMedia = false;
    if (fail != null) mode = null;
    if (fail == 'before-commit') {
      throw StateError('Controlled before-COMMIT failure');
    }
    await super.commitTransaction(inner);
    if (fail == 'after-commit') {
      throw StateError('Controlled after-COMMIT failure');
    }
  }
}

class _Server {
  int requests = 0, chunks = 0;
  final keys = <String>[];
  Map<String, dynamic>? input;
  Map<String, dynamic>? result;
  bool loseCompletion = false, transformed = false, gone = false;
  Future<void> Function()? afterComplete;
  String owner = 'account-a';
  Future<http.Response> handle(http.Request request) async {
    requests++;
    final path = request.url.path;
    Object response = {};
    if (path.endsWith('/upload-sessions')) {
      if (gone) {
        return http.Response('{"detail":"missing published file"}', 409);
      }
      input = jsonDecode(request.body) as Map<String, dynamic>;
      keys.add(input!['upload_key'] as String);
      response = {
        'id': 'session',
        'chunk_size': 100,
        'received': chunks == 0 ? [] : [0],
        'state': result == null ? 'uploading' : 'completed',
        ...input!,
        'result': result
      };
    } else if (path.contains('/chunks/')) {
      chunks++;
      expect(request.bodyBytes, _bytes);
    } else if (path.endsWith('/complete')) {
      result = {
        'url': '/uploads/$owner/pet/stored.wav',
        'storage_key': '$owner/pet/stored.wav',
        'name': 'clip.wav',
        'type': 'audio',
        'mime_type': 'audio/wav',
        'size_bytes': transformed ? 3 : input!['size_bytes'],
        'input_sha256': input!['sha256'],
        'stored_sha256': transformed
            ? sha256.convert([8, 9, 10]).toString()
            : input!['sha256']
      };
      response = result!;
      await afterComplete?.call();
      if (loseCompletion) {
        loseCompletion = false;
        throw http.ClientException('Controlled lost reply');
      }
    } else {
      fail('Unexpected request $path');
    }
    return http.Response(jsonEncode(response), 200,
        headers: {'content-type': 'application/json'});
  }
}
