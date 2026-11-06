import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/repositories/api_photo_repository.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/drift_account_settings_store.dart';
import 'package:haypet_mobile/services/drift_sync_change_store.dart';
import 'package:haypet_mobile/services/media_access_service.dart';
import 'package:haypet_mobile/services/media_use.dart';
import 'package:haypet_mobile/services/native_media_store.dart';
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _scope = AccountStorageScope.account(
    backendUrl: 'https://cache.test/api/v1', userId: 'account-a');
const _source = '/uploads/account-a/pet/target.wav';
const _bytes = [1, 2, 3, 4];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  late AppDatabase db;
  late NativeMediaStore media;
  var active = true;

  void open() {
    db = AppDatabase.open(scope: _scope, directory: directory);
    media = NativeMediaStore(db,
        scope: _scope, directory: directory, isCurrentSession: () => active);
  }

  Future<void> cache(
      {String source = _source, List<int> bytes = _bytes}) async {
    final use = await media.beginUse(MediaUseKind.draft, sources: [source]);
    try {
      await use.run(() => media.cacheRemoteMedia('pet', source, bytes: bytes));
    } finally {
      await use.close();
    }
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    active = true;
    directory = await Directory.systemTemp.createTemp('haypet-target-cache-');
    open();
    final queue = DriftSyncChangeStore(db, scope: _scope, media: media);
    await queue.listPending();
    await DriftAccountSettingsStore(db, scope: _scope, changeStore: queue)
        .read();
    await db.into(db.petRows).insert(PetRowsCompanion.insert(
        id: 'pet',
        name: 'Pet',
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026)));
  });
  tearDown(() async {
    await db.close();
    await directory.delete(recursive: true);
  });

  test('canonical cache survives reopen without claiming an upload receipt',
      () async {
    await cache();
    final row = await db.select(db.nativeMediaRows).getSingle();
    expect(row.cachedSource, _source);
    expect(row.remoteUrl, isNull);
    expect(row.receiptJson, isNull);
    expect(row.producerUseId, isNotNull);
    expect((await media.measureStorage()).pendingMediaBytes, 0);
    expect(
        (await media.measureStorage()).petMediaBytes, {'pet': _bytes.length});
    await db.close();
    open();
    expect(await media.readLocalBytes(_source), _bytes);
    final play =
        await media.beginUse(MediaUseKind.playback, sources: [_source]);
    try {
      final url = await play.run(() => media.readLocalUrl(_source));
      expect(await File.fromUri(Uri.parse(url!)).readAsBytes(), _bytes);
    } finally {
      await play.close();
    }
  });

  test('repeated and concurrent cache requests keep one canonical input',
      () async {
    await Future.wait([cache(), cache()]);
    await cache();
    expect(await db.select(db.nativeMediaRows).get(), hasLength(1));
    expect((await media.measureStorage()).fileCount, 1);
    expect(await media.readLocalBytes(_source), _bytes);
  });

  test('changed bytes cannot replace the canonical cache', () async {
    await cache();
    await expectLater(
        cache(bytes: [4, 3, 2, 1]), throwsA(isA<MediaAccessException>()));
    expect(await media.readLocalBytes(_source), _bytes);
    expect(await db.select(db.nativeMediaRows).get(), hasLength(1));
  });

  test('server SVG can be cached, referenced and collected after reopening',
      () async {
    const source = '/uploads/account-a/pet/preset.svg';
    final bytes = utf8.encode('<svg xmlns="http://www.w3.org/2000/svg"/>');
    await cache(source: source, bytes: bytes);
    await db.close();
    open();
    expect(await media.readLocalBytes(source), bytes);
    expect((await db.select(db.nativeMediaRows).getSingle()).mimeType,
        'image/svg+xml');
    await db.into(db.photoRows).insert(PhotoRowsCompanion.insert(
        id: 'svg-photo',
        petId: 'pet',
        name: 'SVG',
        url: source,
        createdAt: DateTime.utc(2026)));
    expect((await media.scanForCleanup()).available, isTrue);
    expect((await media.scanForCleanup()).count, 0);
    await db.delete(db.photoRows).go();
    final scan = await media.scanForCleanup();
    expect(scan.count, 1);
    expect(await media.collectMedia(scan.files), 1);
    expect(await media.readLocalBytes(source), isNull);
  });

  test(
      'SVG inputs use the same native staging path as backend-supported images',
      () async {
    final bytes = utf8.encode('<svg xmlns="http://www.w3.org/2000/svg"/>');
    final draft = await media.beginUse(MediaUseKind.draft);
    try {
      final result = await draft
          .run(() => media.stage('pet', filename: 'input.svg', bytes: bytes));
      expect(await media.readLocalBytes(result['url'] as String), bytes);
      expect(result['mime_type'], 'image/svg+xml');
    } finally {
      await draft.close();
    }
  });

  test('cache staging requires a live draft', () async {
    await expectLater(media.cacheRemoteMedia('pet', _source, bytes: _bytes),
        throwsA(isA<MediaAccessException>()));
    expect(await db.select(db.nativeMediaRows).get(), isEmpty);
  });

  for (final source in [
    '/uploads/account-b/pet/target.wav',
    '/uploads/account-a/other/target.wav',
    'https://elsewhere.test/uploads/account-a/pet/target.wav',
    '$_source?access=short-lived',
    '/uploads/account-a/pet/../target.wav',
  ]) {
    test('rejects foreign or noncanonical cache source $source', () async {
      await expectLater(
          cache(source: source), throwsA(isA<MediaAccessException>()));
      expect(await db.select(db.nativeMediaRows).get(), isEmpty);
    });
  }

  test('stale sessions cannot populate another account cache', () async {
    active = false;
    await expectLater(cache(), throwsA(isA<MediaAccessException>()));
    expect(await db.select(db.nativeMediaRows).get(), isEmpty);
  });

  test('download cache cannot masquerade as a pending upload', () async {
    await cache();
    final row = await db.select(db.nativeMediaRows).getSingle();
    final api = ApiClient(
        baseUrl: _scope.backendUrl,
        httpClient:
            MockClient((_) async => throw StateError('No upload allowed')));
    await expectLater(
        media.upload(
            'local-media://${_scope.namespace}/${row.id}.${row.extension}',
            ApiPhotoRepository(api)),
        throwsFormatException);
  });

  test(
      'canonical references and playback protect cache until explicitly collected',
      () async {
    await cache();
    await db.into(db.photoRows).insert(PhotoRowsCompanion.insert(
        id: 'photo',
        petId: 'pet',
        name: 'Photo',
        url: _source,
        createdAt: DateTime.utc(2026)));
    expect((await media.scanForCleanup()).count, 0);
    final playback =
        await media.beginUse(MediaUseKind.playback, sources: [_source]);
    await db.delete(db.photoRows).go();
    expect((await media.scanForCleanup()).count, 0);
    await playback.close();
    final scan = await media.scanForCleanup();
    expect(scan.count, 1);
    expect(await media.collectMedia(scan.files), 1);
    expect(await media.readLocalBytes(_source), isNull);
    expect((await media.measureStorage()).indexedMediaBytes, 0);
  });

  test('failed index commit rolls back the file and can retry', () async {
    await db.customStatement(
        "CREATE TRIGGER fail_cache BEFORE INSERT ON native_media_rows "
        "WHEN NEW.cached_source IS NOT NULL BEGIN SELECT RAISE(ABORT, 'cache failure'); END");
    await expectLater(cache(), throwsA(anything));
    expect(await db.select(db.nativeMediaRows).get(), isEmpty);
    expect((await media.measureStorage()).fileCount, 0);
    await db.customStatement('DROP TRIGGER fail_cache');
    await cache();
    expect(await media.readLocalBytes(_source), _bytes);
  });
}
