import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/sync_change.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/drift_account_settings_store.dart';
import 'package:haypet_mobile/services/drift_sync_change_store.dart';
import 'package:haypet_mobile/services/media_access_service.dart';
import 'package:haypet_mobile/services/media_use.dart';
import 'package:haypet_mobile/services/native_media_store.dart';
import 'package:haypet_mobile/utils/media_cleanup.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart' as sql;

final _scope = AccountStorageScope.account(
    backendUrl: 'https://lifecycle.test/api/v1', userId: 'account-a');
final _bytes = List<int>.generate(2048, (index) => index % 251);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Harness h;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    h = _Harness(await Directory.systemTemp.createTemp('haypet-media-life-'));
    await h.open();
    await h.queue.listPending();
    await DriftAccountSettingsStore(h.db, scope: _scope, changeStore: h.queue)
        .read();
    await h.db.into(h.db.petRows).insert(PetRowsCompanion.insert(
        id: 'pet',
        name: 'Pet',
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026)));
  });
  tearDown(() => h.dispose());

  test('draft release proves producer completion and enables real collection',
      () async {
    final draft = await h.use(MediaUseKind.draft);
    final source = await draft.run(h.stage);
    final before = await h.media.scanForCleanup();
    expect(before.available, isTrue);
    expect(before.files, isEmpty);
    expect(before.protectedCount, 1);
    await draft.close();
    final scan = await h.media.scanForCleanup();
    expect(scan.count, 1);
    expect(scan.totalBytes, _bytes.length);
    expect(await deleteOrphanMediaFiles(scan.files, changeStore: h.queue), 1);
    expect(await h.file(source).exists(), isFalse);
    expect(await h.db.select(h.db.nativeMediaRows).get(), isEmpty);
    expect(
        (await h.db.select(h.db.nativeMediaRetirementRows).getSingle()).phase,
        'done');
    expect(await h.db.select(h.db.nativeMediaUseRows).get(), isEmpty);
    expect((await h.media.scanForCleanup()).count, 0);
  });

  test('legacy inputs and unindexed files are not inferred to be disposable',
      () async {
    final source = await h.stage();
    final unknown =
        File(p.join(h.file(source).parent.path, 'unknown.wav.part'));
    await unknown.writeAsBytes([9, 8, 7]);
    final scan = await h.media.scanForCleanup();
    expect(scan.count, 0);
    expect(scan.protectedCount, 1);
    expect(await h.file(source).readAsBytes(), _bytes);
    expect(await unknown.readAsBytes(), [9, 8, 7]);
  });

  test('saved references protect a closed producer until the record is removed',
      () async {
    final source = await h.closedInput();
    await h.photo(source);
    expect((await h.media.scanForCleanup()).count, 0);
    await h.db.delete(h.db.photoRows).go();
    final scan = await h.media.scanForCleanup();
    expect(scan.count, 1);
    expect(await h.media.collectMedia(scan.files), 1);
  });

  test('playback URL retains its file until the native consumer is released',
      () async {
    final source = await h.closedInput();
    await expectLater(h.media.readLocalUrl(source), throwsStateError);
    final playback = await h.use(MediaUseKind.playback, sources: [source]);
    final url = await playback.run(() => h.media.readLocalUrl(source));
    expect(await File.fromUri(Uri.parse(url!)).readAsBytes(), _bytes);
    expect((await h.media.scanForCleanup()).count, 0);
    await playback.close();
    expect((await h.media.scanForCleanup()).count, 1);
  });

  test(
      'editing an existing input protects it even after concurrent row deletion',
      () async {
    final source = await h.closedInput();
    await h.photo(source);
    final edit = await h.use(MediaUseKind.draft, sources: [source]);
    await h.db.delete(h.db.photoRows).go();
    expect((await h.media.scanForCleanup()).count, 0);
    await edit.close();
    expect((await h.media.scanForCleanup()).count, 1);
  });

  test('automatic byte readers release their short-lived claims', () async {
    final source = await h.closedInput();
    for (var index = 0; index < 3; index++) {
      expect(await h.media.readLocalBytes(source), _bytes);
    }
    expect(await h.db.select(h.db.nativeMediaUseReferences).get(), isEmpty);
    expect(await h.db.select(h.db.nativeMediaUseRows).get(), hasLength(1));
    expect((await h.media.scanForCleanup()).count, 1);
  });

  test('closing a draft waits for its in-flight stage before marking it ended',
      () async {
    final draft = await h.use(MediaUseKind.draft);
    final start = Completer<void>();
    final release = Completer<void>();
    final task = draft.run(() async {
      start.complete();
      await release.future;
      return h.stage();
    });
    await start.future;
    var closed = false;
    final closing = draft.close().then((_) => closed = true);
    await Future<void>.delayed(Duration.zero);
    expect(closed, isFalse);
    await expectLater(draft.run(() async {}), throwsStateError);
    release.complete();
    final source = await task;
    await closing;
    expect(await h.file(source).readAsBytes(), _bytes);
    expect((await h.media.scanForCleanup()).count, 1);
  });

  test('a crashed use protects only its input, not another completed draft',
      () async {
    final held = await h.use(MediaUseKind.draft);
    final first = await held.run(h.stage);
    final second = await h.closedInput();
    await h.reopen();
    // The old connection is gone: release cannot edit a replacement connection.
    await held.close();
    final scan = await h.media.scanForCleanup();
    expect(scan.protectedCount, 1);
    expect(scan.count, 1);
    expect(scan.files.single.path, await h.file(second).resolveSymbolicLinks());
    expect(await h.media.collectMedia(scan.files), 1);
    expect(await h.file(first).readAsBytes(), _bytes);
    expect(await h.file(second).exists(), isFalse);
  });

  test('stale and foreign sessions cannot collect or reuse another account use',
      () async {
    final draft = await h.use(MediaUseKind.draft);
    final source = await draft.run(h.stage);
    final foreignScope = AccountStorageScope.account(
        backendUrl: _scope.backendUrl, userId: 'account-b');
    final foreign =
        NativeMediaStore(h.db, scope: foreignScope, directory: h.root);
    await expectLater(
        draft.run(
            () => foreign.stage('pet', filename: 'other.wav', bytes: _bytes)),
        throwsA(anything));
    await draft.close();
    final files = (await h.media.scanForCleanup()).files;
    h.active = false;
    await expectLater(h.media.collectMedia(files), throwsA(anything));
    h.active = true;
    await expectLater(foreign.collectMedia(files), throwsA(anything));
    expect(await h.file(source).readAsBytes(), _bytes);
  });

  test('forged path, stale size and mixed selections delete no files',
      () async {
    final source = await h.closedInput();
    final file = (await h.media.scanForCleanup()).files.single;
    for (final forged in [
      OrphanMediaFile(
          path: '${h.root.path}/outside.wav',
          sizeBytes: file.sizeBytes,
          mediaId: file.mediaId,
          namespace: file.namespace,
          fingerprint: file.fingerprint),
      OrphanMediaFile(
          path: file.path,
          sizeBytes: 1,
          mediaId: file.mediaId,
          namespace: file.namespace,
          fingerprint: file.fingerprint),
      OrphanMediaFile(path: file.path, sizeBytes: file.sizeBytes),
    ]) {
      await expectLater(h.media.collectMedia([forged]), throwsStateError);
      expect(await h.file(source).readAsBytes(), _bytes);
    }
    await expectLater(h.media.collectMedia([file, file]), throwsStateError);
    expect(await h.file(source).readAsBytes(), _bytes);
  });

  test('new business reference or reader after scan invalidates selection',
      () async {
    final source = await h.closedInput();
    final files = (await h.media.scanForCleanup()).files;
    await h.photo(source);
    await expectLater(h.media.collectMedia(files), throwsStateError);
    await h.db.delete(h.db.photoRows).go();
    final read = await h.use(MediaUseKind.playback, sources: [source]);
    await expectLater(h.media.collectMedia(files), throwsStateError);
    await read.close();
    expect(await h.file(source).readAsBytes(), _bytes);
  });

  for (final damage in ['bytes', 'link', 'directory']) {
    test('file $damage after scan is preserved and never offered as disposable',
        () async {
      final source = await h.closedInput();
      final files = (await h.media.scanForCleanup()).files;
      final file = h.file(source);
      if (damage == 'bytes') {
        await file.writeAsBytes(List.filled(_bytes.length, 9));
      } else {
        await file.delete();
        if (damage == 'link') {
          final outside = File('${h.root.path}/outside.wav');
          await outside.writeAsBytes(_bytes);
          await Link(file.path).create(outside.path);
        } else {
          await Directory(file.path).create();
        }
      }
      await expectLater(h.media.collectMedia(files), throwsA(anything));
      expect((await h.media.scanForCleanup()).count, 0);
      expect(await FileSystemEntity.type(file.path, followLinks: false),
          isNot(FileSystemEntityType.notFound));
    });
  }

  for (final fault in [
    'prepared-insert',
    'prepared-before-commit',
    'prepared-after-commit',
    'committed-update',
    'committed-before-commit',
    'committed-after-commit',
    'unlink-delete',
    'done-before-commit',
    'done-after-commit',
  ]) {
    test('recoverable collection survives $fault and file database reopening',
        () async {
      final source = await h.closedInput();
      final files = (await h.media.scanForCleanup()).files;
      h.fault.mode = fault;
      await expectLater(h.media.collectMedia(files), throwsStateError);
      expect(h.fault.mode, isNull,
          reason: 'The intended boundary must execute.');
      await h.reopen();
      await h.media.recoverRetirements();
      final completed = const {
        'committed-after-commit',
        'unlink-delete',
        'done-before-commit',
        'done-after-commit'
      }.contains(fault);
      if (completed) {
        expect(await h.file(source).exists(), isFalse);
        expect(await h.db.select(h.db.nativeMediaRows).get(), isEmpty);
        expect(
            (await h.db.select(h.db.nativeMediaRetirementRows).getSingle())
                .phase,
            'done');
      } else {
        expect(await h.file(source).readAsBytes(), _bytes);
        expect(
            await h.db.select(h.db.nativeMediaRetirementRows).get(), isEmpty);
        expect((await h.media.scanForCleanup()).count, 1);
      }
      await h.media.recoverRetirements();
      expect(await h.quarantine(source).exists(), isFalse);
    });
  }

  for (final phase in ['prepared', 'committed']) {
    for (final changed in [false, true]) {
      test('v17 $phase journal recovers after v19 upgrade, changed=$changed',
          () async {
        final source = await h.closedInput();
        h.fault.mode = '$phase-after-commit';
        await expectLater(
            h.media.collectMedia((await h.media.scanForCleanup()).files),
            throwsStateError);
        final journal =
            await h.db.select(h.db.nativeMediaRetirementRows).getSingle();
        final snapshot = (jsonDecode(journal.snapshotJson) as Map)
            .cast<String, dynamic>()
          ..remove('cachedSource');
        if (changed) snapshot['originalName'] = 'changed.wav';
        await h.db.close();
        // Reconstruct the pre-cache schema and v17 journal on disk, preserving
        // actual interrupted collection files and all original lifetime rows.
        final raw = sql.sqlite3.open(h.databaseFile.path);
        try {
          raw.execute('DROP INDEX native_media_cache_source');
          raw.execute(
              'ALTER TABLE native_media_rows DROP COLUMN cached_source');
          raw.execute(
              'UPDATE native_media_retirement_rows SET snapshot_json = ?',
              [jsonEncode(snapshot)]);
          // Reconstruct v17, including columns added by later v19.
          raw.execute('ALTER TABLE pet_rows DROP COLUMN acquisition_price');
          raw.execute(
              'ALTER TABLE pet_rows DROP COLUMN profile_field_order_json');
          raw.execute(
              'ALTER TABLE pet_rows DROP COLUMN hidden_profile_fields_json');
          raw.execute(
              'ALTER TABLE pet_rows DROP COLUMN custom_profile_fields_json');
          raw.execute('PRAGMA user_version = 17');
        } finally {
          raw.close();
        }
        await h.open();
        if (changed) {
          await expectLater(h.media.readLocalBytes(source), throwsStateError);
          expect(await h.db.select(h.db.nativeMediaRetirementRows).get(),
              hasLength(1));
          expect(
              await (phase == 'prepared'
                      ? h.file(source)
                      : h.quarantine(source))
                  .readAsBytes(),
              _bytes);
        } else if (phase == 'prepared') {
          expect(await h.media.readLocalBytes(source), _bytes);
          expect(
              await h.db.select(h.db.nativeMediaRetirementRows).get(), isEmpty);
        } else {
          await expectLater(
              h.media.readLocalBytes(source),
              throwsA(isA<MediaAccessException>().having(
                  (error) => error.kind, 'kind', MediaAccessFailure.notFound)));
          final next = await h.use(MediaUseKind.draft);
          await next.close();
          expect(
              (await h.db.select(h.db.nativeMediaRetirementRows).getSingle())
                  .phase,
              'done');
          expect(await h.quarantine(source).exists(), isFalse);
        }
      });
    }
  }

  test(
      'new reference before recovery restores committed quarantine instead of unlinking',
      () async {
    final source = await h.closedInput();
    final files = (await h.media.scanForCleanup()).files;
    h.fault.mode = 'committed-after-commit';
    await expectLater(h.media.collectMedia(files), throwsStateError);
    expect(await h.quarantine(source).exists(), isTrue);
    await h.reopen();
    await h.photo(source);
    await h.media.recoverRetirements();
    expect(await h.file(source).readAsBytes(), _bytes);
    expect(await h.db.select(h.db.nativeMediaRetirementRows).get(), isEmpty);
    expect((await h.media.scanForCleanup()).count, 0);
  });

  test('ambiguous recovery files are never overwritten or discarded', () async {
    final source = await h.closedInput();
    h.fault.mode = 'committed-update';
    await expectLater(
        h.media.collectMedia((await h.media.scanForCleanup()).files),
        throwsStateError);
    await h.file(source).writeAsBytes([7, 7, 7]);
    await expectLater(h.media.recoverRetirements(), throwsStateError);
    expect(await h.file(source).readAsBytes(), [7, 7, 7]);
    expect(await h.quarantine(source).readAsBytes(), _bytes);
  });

  test('retirement tombstones atomically reject stale saved forms and imports',
      () async {
    final source = await h.closedInput();
    await h.media.collectMedia((await h.media.scanForCleanup()).files);
    final change = PendingSyncChange(
        localId: 'late',
        entityType: 'photo',
        entityId: 'late',
        action: 'create',
        updatedAt: DateTime.now(),
        data: {'pet_id': 'pet', 'url': source});
    await expectLater(h.db.transaction(() async {
      await h.photo(source);
      await h.queue.enqueue(change);
    }), throwsStateError);
    expect(await h.db.select(h.db.photoRows).get(), isEmpty);
    expect(await h.queue.listPending(), isEmpty);
    await expectLater(h.queue.replaceAll([change]), throwsStateError);
    expect(await h.queue.listPending(), isEmpty);
  });

  test('another connection can acquire a reader between intent and quarantine',
      () async {
    final source = await h.closedInput();
    final files = (await h.media.scanForCleanup()).files;
    final reached = Completer<void>();
    final proceed = Completer<void>();
    h.fault.afterPrepared = () async {
      reached.complete();
      await proceed.future;
    };
    final collecting =
        expectLater(h.media.collectMedia(files), throwsStateError);
    await reached.future;
    final other = AppDatabase(NativeDatabase(h.databaseFile));
    final media = NativeMediaStore(other, scope: _scope, directory: h.root);
    MediaUse? playback;
    try {
      playback = await media.beginUse(MediaUseKind.playback, sources: [source]);
      proceed.complete();
      await collecting;
      expect(await h.file(source).readAsBytes(), _bytes);
      expect((await h.media.scanForCleanup()).count, 0);
    } finally {
      if (!proceed.isCompleted) proceed.complete();
      await playback?.close();
      await other.close();
    }
  });

  for (final replace in [false, true]) {
    for (final timing in ['after-call', 'after-validation']) {
      test('outbox captures nested payload before awaits: $replace / $timing',
          () async {
        final retired = await h.closedInput();
        await h.media.collectMedia((await h.media.scanForCleanup()).files);
        final source = await h.closedInput();
        final nested = <String, dynamic>{'label': 'original'};
        final payload = <String, dynamic>{
          'pet_id': 'pet',
          'url': source,
          'metadata': [nested],
        };
        final change = PendingSyncChange(
            localId: 'snapshot',
            entityType: 'photo',
            entityId: 'snapshot',
            action: 'create',
            updatedAt: DateTime.utc(2026),
            data: payload);
        void mutate() {
          payload['url'] = retired;
          nested['label'] = 'changed';
        }

        if (timing == 'after-validation') {
          h.fault.afterOutboxDelete = mutate;
        }
        final saving =
            replace ? h.queue.replaceAll([change]) : h.queue.enqueue(change);
        if (timing == 'after-call') mutate();
        await saving;
        final saved = (await h.queue.listPending()).single;
        expect(saved.data!['url'], source);
        expect(saved.data!['metadata'], [
          {'label': 'original'},
        ]);
        expect(await h.file(source).readAsBytes(), _bytes);
        expect(await h.file(retired).exists(), isFalse);
      });
    }
  }
}

class _Harness {
  _Harness(this.root);
  final Directory root;
  final fault = _Fault();
  final handles = <MediaUse>[];
  late AppDatabase db;
  bool active = true;
  File get databaseFile => File(p.join(root.path, _scope.databaseFileName));
  NativeMediaStore get media => NativeMediaStore(db,
      scope: _scope, directory: root, isCurrentSession: () => active);
  DriftSyncChangeStore get queue =>
      DriftSyncChangeStore(db, scope: _scope, media: media);
  Future<void> open() async {
    db = AppDatabase(NativeDatabase(databaseFile).interceptWith(fault));
    await db.customSelect('SELECT 1').get();
  }

  Future<void> reopen() async {
    await db.close();
    await open();
  }

  Future<MediaUse> use(MediaUseKind kind,
      {Iterable<String> sources = const []}) async {
    final use = await media.beginUse(kind, sources: sources);
    handles.add(use);
    return use;
  }

  Future<String> stage() async =>
      (await media.stage('pet', filename: 'audio.wav', bytes: _bytes))['url']
          as String;
  Future<String> closedInput() async {
    final draft = await use(MediaUseKind.draft);
    final source = await draft.run(stage);
    await draft.close();
    return source;
  }

  File file(String source) => File(p.join(root.path, 'haypet_media',
      _scope.namespace, Uri.parse(source).pathSegments.single));
  File quarantine(String source) => File(p.join(file(source).parent.path,
      '.retiring-${file(source).uri.pathSegments.last}'));
  Future<void> photo(String source) => db
      .into(db.photoRows)
      .insert(PhotoRowsCompanion.insert(
          id: 'photo',
          petId: 'pet',
          name: 'Photo',
          url: source,
          createdAt: DateTime.utc(2026)))
      .then((_) {});
  Future<void> dispose() async {
    for (final use in handles) {
      await use.close();
    }
    await db.close();
    await root.delete(recursive: true);
  }
}

class _Fault extends QueryInterceptor {
  String? mode;
  String? phase;
  Future<void> Function()? afterPrepared;
  void Function()? afterOutboxDelete;
  @override
  Future<int> runInsert(
      QueryExecutor executor, String statement, List<Object?> args) async {
    final result = await super.runInsert(executor, statement, args);
    if (statement.contains('"native_media_retirement_rows"')) {
      phase = 'prepared';
      if (mode == 'prepared-insert') {
        mode = null;
        throw StateError('after journal insert');
      }
    }
    return result;
  }

  @override
  Future<int> runUpdate(
      QueryExecutor executor, String statement, List<Object?> args) async {
    final result = await super.runUpdate(executor, statement, args);
    if (statement.contains('"native_media_retirement_rows"')) {
      phase = args.contains('done') ? 'done' : 'committed';
      if (mode == 'committed-update' && phase == 'committed') {
        mode = null;
        throw StateError('after quarantine rename');
      }
    }
    return result;
  }

  @override
  Future<int> runDelete(
      QueryExecutor executor, String statement, List<Object?> args) async {
    final result = await super.runDelete(executor, statement, args);
    if (statement.contains('"sync_outbox_rows"')) {
      final action = afterOutboxDelete;
      afterOutboxDelete = null;
      action?.call();
    }
    if (mode == 'unlink-delete' && statement.contains('"native_media_rows"')) {
      mode = null;
      throw StateError('after unlink before index commit');
    }
    return result;
  }

  @override
  Future<void> commitTransaction(TransactionExecutor inner) async {
    final current = phase;
    phase = null;
    if (mode == '$current-before-commit') {
      mode = null;
      throw StateError('before commit');
    }
    await super.commitTransaction(inner);
    if (mode == '$current-after-commit') {
      mode = null;
      throw StateError('after commit');
    }
    if (current == 'prepared' && afterPrepared != null) {
      final action = afterPrepared!;
      afterPrepared = null;
      await action();
    }
  }
}
