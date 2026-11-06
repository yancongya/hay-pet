import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/drift_sync_change_store.dart';
import 'package:haypet_mobile/services/drift_account_settings_store.dart';
import 'package:haypet_mobile/services/media_access_service.dart';
import 'package:haypet_mobile/services/native_media_store.dart';
import 'package:haypet_mobile/utils/media_cleanup.dart';
import 'package:haypet_mobile/utils/media_cleanup_stub.dart' as web_cleanup;
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final scope = AccountStorageScope.account(
      backendUrl: 'https://storage.test/api/v1', userId: 'account-a');
  late Directory root;
  late AppDatabase db;
  late NativeMediaStore media;
  Directory files() =>
      Directory(p.join(root.path, 'haypet_media', scope.namespace));
  Future<Map<String, dynamic>> stage(String pet, int size) =>
      media.stage(pet, filename: 'audio.wav', bytes: List.filled(size, 1));
  Future<File> localFile(String source) async =>
      File.fromUri(Uri.parse((await media.readLocalUrl(source))!));
  Future<DriftSyncChangeStore> prepareReferenceScan() async {
    SharedPreferences.setMockInitialValues({});
    final queue = DriftSyncChangeStore(db, scope: scope);
    await queue.listPending();
    await DriftAccountSettingsStore(db, scope: scope, changeStore: queue)
        .read();
    return queue;
  }

  setUp(() async {
    root = await Directory.systemTemp.createTemp('haypet-storage-measure-');
    db = AppDatabase.open(scope: scope, directory: root);
    media = NativeMediaStore(db, scope: scope, directory: root);
    for (final id in ['pet-a', 'pet-b']) {
      await db.into(db.petRows).insert(PetRowsCompanion.insert(
          id: id,
          name: id,
          type: const Value('bird'),
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026)));
    }
  });
  tearDown(() async {
    await db.close();
    await root.delete(recursive: true);
  });

  test('measures rows as UTF-8, not a per-record estimate or database blocks',
      () async {
    final first = await media.measureStorage();
    var expected = 0;
    for (final table in db.allTables) {
      for (final row in await db
          .customSelect('SELECT * FROM "${table.actualTableName}"')
          .get()) {
        expected += utf8.encode(jsonEncode(row.data)).length;
      }
    }
    expect(first.structuredBytes, expected);
    expect(first.mediaBytes, 0);
    expect(first.measurementComplete, isTrue);
    expect(await files().exists(), isFalse);
    await (db.update(db.petRows)..where((row) => row.id.equals('pet-a')))
        .write(const PetRowsCompanion(name: Value('小绿')));
    final second = await media.measureStorage();
    expect(second.structuredBytes - first.structuredBytes,
        utf8.encode('小绿').length - utf8.encode('pet-a').length);
  });

  test('includes pending unsaved inputs for every pet and survives reopening',
      () async {
    final first = await stage('pet-a', 17);
    await stage('pet-b', 29);
    final stats = await media.measureStorage();
    expect(stats.namespace, scope.namespace);
    expect(stats.indexedMediaBytes, 46);
    expect(stats.pendingMediaBytes, 46);
    expect(stats.fileCount, 2);
    expect(stats.petMediaBytes, {'pet-a': 17, 'pet-b': 29});
    expect(stats.totalBytes, stats.structuredBytes + 46);
    expect(stats.measurementComplete, isTrue);
    expect(await db.select(db.photoRows).get(), isEmpty);
    await db.close();
    db = AppDatabase.open(scope: scope, directory: root);
    media = NativeMediaStore(db, scope: scope, directory: root);
    expect((await media.measureStorage()).mediaBytes, 46);
    expect(
        await media.readLocalBytes(first['url'] as String), List.filled(17, 1));
  });

  test('does not traverse another account or legacy shared documents',
      () async {
    await stage('pet-a', 7);
    final other = AccountStorageScope.account(
        backendUrl: scope.backendUrl, userId: 'account-b');
    final otherDirectory =
        Directory(p.join(root.path, 'haypet_media', other.namespace));
    await otherDirectory.create(recursive: true);
    await File(p.join(otherDirectory.path, 'other.wav'))
        .writeAsBytes(List.filled(1000, 2));
    await File(p.join(root.path, 'legacy.png'))
        .writeAsBytes(List.filled(2000, 3));
    final stats = await media.measureStorage();
    expect(stats.mediaBytes, 7);
    expect(stats.unindexedFileCount, 0);
    expect(stats.fileCount, 1);
  });

  test('counts unindexed and partial files without calling them reclaimable',
      () async {
    await stage('pet-a', 7);
    await File(p.join(files().path, 'draft.wav.part'))
        .writeAsBytes(List.filled(11, 2));
    await File(p.join(files().path, 'uncommitted.mp3'))
        .writeAsBytes(List.filled(19, 3));
    final before = await files().list().length;
    final stats = await media.measureStorage();
    expect(stats.unindexedMediaBytes, 30);
    expect(stats.unindexedFileCount, 2);
    expect(stats.mediaBytes, 37);
    expect(stats.pendingMediaBytes, 7);
    expect(await files().list().length, before);
    expect((await scanOrphanMediaFiles({})).available, isFalse);
    expect(await files().list().length, before);
  });

  test('missing and modified files never fall back to metadata sizes',
      () async {
    final missing = await stage('pet-a', 11);
    final modified = await stage('pet-b', 13);
    final missingFile = await localFile(missing['url'] as String);
    final modifiedFile = await localFile(modified['url'] as String);
    await missingFile.delete();
    await modifiedFile.writeAsBytes([1, 2, 3]);
    final stats = await media.measureStorage();
    expect(stats.mediaBytes, 3);
    expect(stats.pendingMediaBytes, 3);
    expect(stats.missingFileCount, 1);
    expect(stats.changedFileCount, 1);
    expect(stats.measurementComplete, isFalse);
    expect(stats.petMediaBytes, {'pet-b': 3});
  });

  test('skips links and unexpected directories without counting their targets',
      () async {
    await stage('pet-a', 7);
    final outside = File(p.join(root.path, 'outside.wav'));
    await outside.writeAsBytes(List.filled(1000, 9));
    await Link(p.join(files().path, 'alias.wav')).create(outside.path);
    final nested = Directory(p.join(files().path, 'unexpected'));
    await nested.create();
    await File(p.join(nested.path, 'hidden.wav'))
        .writeAsBytes(List.filled(2000, 9));
    final stats = await media.measureStorage();
    expect(stats.mediaBytes, 7);
    expect(stats.unsafeEntryCount, 2);
    expect(stats.measurementComplete, isFalse);
  });

  test('account media directory cannot be replaced by a link', () async {
    await stage('pet-a', 7);
    final original = files();
    final moved = await original.rename('${original.path}.saved');
    await Link(original.path).create(moved.path);
    await expectLater(
        media.measureStorage(), throwsA(isA<MediaAccessException>()));
  });

  test('foreign namespace and malformed index cannot expose file metadata',
      () async {
    await stage('pet-a', 7);
    final other = AccountStorageScope.account(
        backendUrl: scope.backendUrl, userId: 'account-b');
    await expectLater(
        NativeMediaStore(db, scope: other, directory: root).measureStorage(),
        throwsA(isA<MediaAccessException>()));
    await db.customStatement(
        "UPDATE native_media_rows SET extension = '../outside'");
    await expectLater(
        media.measureStorage(), throwsA(isA<MediaAccessException>()));
  });

  test('stale session is rejected at start and during measurement', () async {
    await stage('pet-a', 7);
    for (final validChecks in [0, 3]) {
      var checks = 0;
      final old = NativeMediaStore(db,
          scope: scope,
          directory: root,
          isCurrentSession: () => ++checks <= validChecks);
      await expectLater(
          old.measureStorage(),
          throwsA(isA<MediaAccessException>().having(
              (error) => error.kind, 'kind', MediaAccessFailure.staleSession)));
    }
  });

  test(
      'path-only deletion is rejected and leaves indexed and unknown bytes intact',
      () async {
    final saved = await stage('pet-a', 7);
    final file = await localFile(saved['url'] as String);
    final unrelated = File(p.join(root.path, 'account-b.png'));
    await unrelated.writeAsBytes([9, 8, 7]);
    for (final target in [file, unrelated]) {
      await expectLater(
          deleteOrphanMediaFiles([
            OrphanMediaFile(path: target.path, sizeBytes: await target.length())
          ]),
          throwsStateError);
      expect(await target.exists(), isTrue);
    }
    expect((await scanOrphanMediaFiles({})).files, isEmpty);
    expect(
        await media.readLocalBytes(saved['url'] as String), List.filled(7, 1));
  });

  test('unsupported platform cannot report a fictional successful deletion',
      () async {
    await expectLater(
        web_cleanup.deleteOrphanMediaFiles([]), throwsUnsupportedError);
  });

  test('cleanup reads account references without enabling path-only deletion',
      () async {
    final queue = await prepareReferenceScan();
    final saved = await stage('pet-b', 11);
    await db.into(db.photoRows).insert(PhotoRowsCompanion.insert(
        id: 'unseen-photo',
        petId: 'pet-b',
        name: 'Audio',
        url: saved['url'] as String,
        type: const Value('audio'),
        createdAt: DateTime.utc(2026)));
    final scan = await scanOrphanMediaFiles({}, changeStore: queue);
    expect(scan.available, isTrue);
    expect(scan.files, isEmpty);
    expect(scan.protectedCount, 1);
    expect(scan.reason, contains('已保留'));
    expect(
        await media.readLocalBytes(saved['url'] as String), List.filled(11, 1));
    expect(await db.select(db.photoRows).get(), hasLength(1));
  });

  test('cleanup reports incomplete references and preserves damaged rows',
      () async {
    final queue = await prepareReferenceScan();
    final saved = await stage('pet-b', 11);
    await db.into(db.photoRows).insert(PhotoRowsCompanion.insert(
        id: 'damaged-photo',
        petId: 'pet-b',
        name: 'Audio',
        url: saved['url'] as String,
        metadataJson: const Value('{unfinished'),
        createdAt: DateTime.utc(2026)));
    final scan = await scanOrphanMediaFiles({}, changeStore: queue);
    expect(scan.available, isFalse);
    expect(scan.files, isEmpty);
    expect(scan.reason, contains('引用核对未完成'));
    expect((await db.select(db.photoRows).getSingle()).metadataJson,
        '{unfinished');
    expect(
        await media.readLocalBytes(saved['url'] as String), List.filled(11, 1));
  });
}
