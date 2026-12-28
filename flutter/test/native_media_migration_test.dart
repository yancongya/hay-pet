import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:sqlite3/sqlite3.dart' as sql;

import 'support/legacy_database_fixture.dart';
import 'support/migration_executor_user.dart';

void main() {
  for (final failure in [false, true]) {
    test('v15 additive migration is atomic, failure=$failure', () async {
      final directory =
          await Directory.systemTemp.createTemp('haypet-media-v15-');
      addTearDown(() => directory.delete(recursive: true));
      final file = File('${directory.path}/account.sqlite');
      _createV15(file);
      final original = _snapshot(file);
      final interceptor = _MigrationFailure()..fail = failure;
      var db = AppDatabase(NativeDatabase(file).interceptWith(interceptor));
      if (failure) {
        await expectLater(db.customSelect('SELECT 1').get(), throwsStateError);
        await db.close();
        expect(_snapshot(file), original);
        final raw = sql.sqlite3.open(file.path);
        try {
          expect(raw.select('PRAGMA user_version').single['user_version'], 15);
          expect(
              raw.select(
                  "SELECT name FROM sqlite_master WHERE name LIKE 'native_media_%'"),
              isEmpty);
        } finally {
          raw.close();
        }
        db = AppDatabase(NativeDatabase(file));
      }
      expect(await db.select(db.nativeMediaRows).get(), isEmpty);
      expect(await db.select(db.nativeMediaStates).get(), isEmpty);
      await _expectEmptyMediaUseTables(db);
      expect(
          (await db.customSelect('PRAGMA user_version').getSingle())
              .read<int>('user_version'),
          19);
      await db.close();
      expect(_snapshot(file), _upgradedPetFields(original));
      final reopened = AppDatabase(NativeDatabase(file));
      expect(await reopened.select(reopened.nativeMediaRows).get(), isEmpty);
      await _expectEmptyMediaUseTables(reopened);
      expect(
          (await reopened.select(reopened.weightRows).getSingle())
              .createdAt
              .microsecond,
          456);
      await reopened.close();
    });
  }

  for (final checkpoint in [
    null,
    'cached_source',
    'native_media_cache_source',
    'commit',
    'after-commit'
  ]) {
    test(
        'frozen v17 cache migration preserves lifetimes and journal at $checkpoint',
        () async {
      final directory =
          await Directory.systemTemp.createTemp('haypet-media-v17-');
      addTearDown(() => directory.delete(recursive: true));
      final file = File('${directory.path}/account.sqlite');
      _createV17(file);
      final original = _mediaSnapshot(file);
      final rows = _snapshot(file);
      final uses = _useSnapshot(file);
      final interceptor = _MigrationFailure(checkpoint ?? 'unused')
        ..fail = checkpoint != null;
      var db = AppDatabase(NativeDatabase(file).interceptWith(interceptor));
      if (checkpoint != null) {
        await expectLater(db.customSelect('SELECT 1').get(), throwsA(anything));
        expect(interceptor.failed, isTrue);
        await db.close();
        expect(_snapshot(file), checkpoint == 'after-commit' ? _upgradedPetFields(rows) : rows);
        expect(_useSnapshot(file), uses);
        if (checkpoint != 'after-commit') {
          expect(_mediaSnapshot(file), original);
        }
        db = AppDatabase(NativeDatabase(file));
      }
      try {
        expect(
            (await db.customSelect('PRAGMA user_version').getSingle())
                .read<int>('user_version'),
            19);
        for (final row in await db.select(db.nativeMediaRows).get()) {
          expect(row.cachedSource, isNull);
          expect(row.producerUseId, 'retained-use');
        }
      } finally {
        await db.close();
      }
      expect(_useSnapshot(file), uses);
      expect(_snapshot(file), _upgradedPetFields(rows));
      expect(_mediaSnapshot(file), {
        ...original,
        'native_media_rows': [
          for (final row in original['native_media_rows']!)
            {...row, 'cached_source': null}
        ],
      });
    });
  }

  group('frozen v16 to v18', () {
    late Directory directory;
    late File file;
    late Map<String, Object?> original;
    late Map<String, List<Map<String, Object?>>> originalMedia;
    late Map<String, List<Map<String, Object?>>> upgradedMedia;
    late List<Map<String, Object?>> originalSchema;
    final opened = <AppDatabase>[];

    AppDatabase open({_MigrationFailure? interceptor}) {
      final executor = NativeDatabase(file);
      final database = AppDatabase(
          interceptor == null ? executor : executor.interceptWith(interceptor));
      opened.add(database);
      return database;
    }

    Future<void> close(AppDatabase database) async {
      opened.remove(database);
      await database.close();
    }

    setUp(() async {
      directory = await Directory.systemTemp.createTemp('haypet-media-v16-');
      file = File('${directory.path}/account.sqlite');
      _createV16(file);
      original = _snapshot(file);
      originalMedia = _mediaSnapshot(file);
      originalSchema = _schemaSnapshot(file);
      upgradedMedia = {
        ...originalMedia,
        'native_media_rows': [
          for (final row in originalMedia['native_media_rows']!)
            {...row, 'producer_use_id': null, 'cached_source': null},
        ],
      };
    });

    tearDown(() async {
      for (final database in opened.toList()) {
        await close(database);
      }
      await directory.delete(recursive: true);
    });

    void expectStoredBoundary({required bool committed}) {
      expect(_snapshot(file), committed ? _upgradedPetFields(original) : original);
      expect(_mediaSnapshot(file), committed ? upgradedMedia : originalMedia);
      final raw = sql.sqlite3.open(file.path);
      try {
        expect(raw.select('PRAGMA user_version').single['user_version'],
            committed ? 19 : 16);
        final producerColumns = raw
            .select('PRAGMA table_info(native_media_rows)')
            .where((column) => column['name'] == 'producer_use_id');
        expect(producerColumns, committed ? hasLength(1) : isEmpty);
        for (final table in _mediaUseTables) {
          expect(
              raw.select(
                  "SELECT name FROM sqlite_master WHERE type='table' AND name = ?",
                  [table]),
              committed ? hasLength(1) : isEmpty);
          if (committed) {
            expect(raw.select('SELECT * FROM $table'), isEmpty);
          }
        }
      } finally {
        raw.close();
      }
      if (!committed) {
        expect(_schemaSnapshot(file), originalSchema);
      }
    }

    Future<void> expectPreserved(AppDatabase database) async {
      expect(
          (await database.customSelect('PRAGMA user_version').getSingle())
              .read<int>('user_version'),
          19);
      for (final entry in upgradedMedia.entries) {
        final rows = await database
            .customSelect('SELECT * FROM ${entry.key} ORDER BY id')
            .get();
        expect(rows.map((row) => row.data).toList(), entry.value,
            reason: '${entry.key}: preserve every original field verbatim');
      }
      final columns = await database
          .customSelect('PRAGMA table_info(native_media_rows)')
          .get();
      final producerColumn = columns
          .singleWhere((column) => column.data['name'] == 'producer_use_id')
          .data;
      expect(producerColumn['type'], 'TEXT');
      expect(producerColumn['notnull'], 0);
      expect(producerColumn['dflt_value'], isNull);
      final media = await database.select(database.nativeMediaRows).get();
      expect(media, hasLength(originalMedia['native_media_rows']!.length));
      for (final row in media) {
        final before = originalMedia['native_media_rows']!
            .singleWhere((original) => original['id'] == row.id);
        // A legacy receipt is not evidence that the producer safely closed.
        expect(row.producerUseId, isNull);
        expect(row.cachedSource, isNull);
        expect(row.receiptJson, before['receipt_json']);
        expect(row.createdAt.microsecondsSinceEpoch, before['created_at']);
      }
      await _expectEmptyMediaUseTables(database);
      expect(_snapshot(file), _upgradedPetFields(original));
    }

    Future<void> expectReopenPreserved() async {
      final database = open();
      await expectPreserved(database);
      await close(database);
      expectStoredBoundary(committed: true);
      await expectPreserved(open());
    }

    test('preserves all media fields without inventing closed-use proof',
        () async {
      expectStoredBoundary(committed: false);
      await expectReopenPreserved();
    });

    for (final checkpoint in [
      'producer_use_id',
      ..._mediaUseTables,
      'cached_source',
      'native_media_cache_source',
      'version',
      'commit',
      'after-commit',
    ]) {
      test(
          'failure at $checkpoint preserves data and is retry-safe after reopen',
          () async {
        final failure = _MigrationFailure(checkpoint)..fail = true;
        final database = open(interceptor: failure);
        final interruption = isA<StateError>().having((error) => error.message,
            'message', 'Controlled schema write failure: $checkpoint');
        await expectLater(
            database.customSelect('SELECT 1').get(),
            throwsA(checkpoint == 'after-commit'
                ? anyOf(
                    interruption,
                    isA<CouldNotRollBackException>()
                        .having((error) => error.cause, 'cause', interruption))
                : interruption));
        expect(failure.failed, isTrue);
        await close(database);
        expectStoredBoundary(committed: checkpoint == 'after-commit');
        await expectReopenPreserved();
      });

      test('abrupt termination at $checkpoint preserves data after reopen',
          () async {
        final signal = ReceivePort();
        final exited = ReceivePort();
        Future<void>? exitFuture;
        Isolate? worker;
        try {
          worker = await Isolate.spawn(
              _migrationWorker,
              (
                path: file.path,
                checkpoint: checkpoint,
                signal: signal.sendPort
              ),
              onExit: exited.sendPort,
              onError: signal.sendPort);
          exitFuture = exited.first.then<void>((_) {});
          expect(await signal.first.timeout(const Duration(seconds: 10)),
              'at-boundary');
        } finally {
          try {
            if (worker != null) {
              worker.kill(priority: Isolate.immediate);
              await exitFuture?.timeout(const Duration(seconds: 10));
            }
          } finally {
            signal.close();
            exited.close();
          }
        }
        expectStoredBoundary(committed: checkpoint == 'after-commit');
        await expectReopenPreserved();
      });
    }
  });
}

const _mediaUseTables = [
  'native_media_use_rows',
  'native_media_use_references',
  'native_media_retirement_rows',
];

Future<void> _expectEmptyMediaUseTables(AppDatabase db) async {
  expect(await db.select(db.nativeMediaUseRows).get(), isEmpty);
  expect(await db.select(db.nativeMediaUseReferences).get(), isEmpty);
  expect(await db.select(db.nativeMediaRetirementRows).get(), isEmpty);
}

// Frozen v11-v15 additions, layered on the independently frozen v10 fixture.
// Do not derive this fixture from the current generated schema.
void _createV15(File file) {
  createLegacyDatabase(file, 10);
  final db = sql.sqlite3.open(file.path);
  try {
    db.execute('CREATE TABLE account_settings_rows ('
        'id INTEGER NOT NULL DEFAULT 1 PRIMARY KEY, namespace TEXT NOT NULL, '
        'snapshot_json TEXT NOT NULL, legacy_json TEXT, version_micros INTEGER, field_versions_json TEXT)');
    db.execute('CREATE TABLE pet_deletion_rows ('
        'pet_id TEXT NOT NULL PRIMARY KEY, namespace TEXT NOT NULL, request_json TEXT NOT NULL, '
        'snapshot_json TEXT, child_ids_json TEXT NOT NULL, confirmed INTEGER NOT NULL DEFAULT 0 CHECK (confirmed IN (0,1)))');
    db.execute('CREATE TABLE remote_pet_deletion_rows ('
        'pet_id TEXT NOT NULL PRIMARY KEY, namespace TEXT NOT NULL, proof_json TEXT NOT NULL, '
        'snapshot_json TEXT, restoration_json TEXT, child_ids_json TEXT NOT NULL, '
        'discovered_at INTEGER NOT NULL, resolved_at INTEGER)');
    db.execute(
        "INSERT INTO account_settings_rows VALUES (1, 'original-account', '{\"theme\":\"dark\"}', ' { } ', 1234567, '{\"old\":1}')");
    db.execute(
        "INSERT INTO pet_deletion_rows VALUES ('deleted', 'original-account', ' {\"id\":1} ', '{\"keep\":true}', '{}', 0)");
    db.execute(
        "INSERT INTO remote_pet_deletion_rows VALUES ('remote-deleted', 'original-account', '{}', '{\"keep\":1}', '{\"step\":2}', '{}', 1234567, NULL)");
    db.execute('PRAGMA user_version = 15');
  } finally {
    db.close();
  }
}

// Frozen v16 additions from d9d89e2, never built with the current Drift schema.
void _createV16(File file) {
  _createV15(file);
  final db = sql.sqlite3.open(file.path);
  try {
    db.execute('CREATE TABLE native_media_states ('
        'id INTEGER NOT NULL DEFAULT 1 PRIMARY KEY, namespace TEXT NOT NULL)');
    db.execute('CREATE TABLE native_media_rows ('
        'id TEXT NOT NULL PRIMARY KEY, namespace TEXT NOT NULL, '
        'pet_id TEXT NOT NULL, original_name TEXT NOT NULL, '
        'extension TEXT NOT NULL, media_type TEXT NOT NULL, '
        'mime_type TEXT NOT NULL, size_bytes INTEGER NOT NULL, '
        'input_sha256 TEXT NOT NULL, upload_key TEXT NOT NULL UNIQUE, '
        'receipt_json TEXT, remote_url TEXT UNIQUE, created_at INTEGER NOT NULL)');
    db.execute('INSERT INTO native_media_states (id, namespace) VALUES (?, ?)',
        [1, 'original-account']);
    const rows = [
      {
        'id': 'pending-media',
        'namespace': 'original-account',
        'pet_id': 'legacy-pet',
        'original_name': 'Original pending image.png',
        'extension': 'png',
        'media_type': 'image',
        'mime_type': 'image/png',
        'size_bytes': 12345,
        'input_sha256':
            '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
        'upload_key': 'legacy-pending-upload-key',
        'receipt_json': null,
        'remote_url': null,
        'created_at': -1,
      },
      {
        'id': 'uploaded-media',
        'namespace': 'original-account',
        'pet_id': 'legacy-pet',
        'original_name': 'Original uploaded video.mp4',
        'extension': 'mp4',
        'media_type': 'video',
        'mime_type': 'video/mp4',
        'size_bytes': 9876543210,
        'input_sha256':
            'fedcba9876543210fedcba9876543210fedcba9876543210fedcba9876543210',
        'upload_key': 'legacy-completed-upload-key',
        'receipt_json': ' {\n  "url" : "/uploads/original-account/original.mp4", '
            '"size_bytes": 9876543210, "unknown": { "keep" : [1, null, true] }, '
            '"uploaded_at": "2026-11-06T01:02:03.123456Z"\n} ',
        'remote_url': '/uploads/original-account/original.mp4',
        'created_at': 1793926923123456,
      },
    ];
    for (final row in rows) {
      db.execute(
        'INSERT INTO native_media_rows (${row.keys.join(', ')}) '
        'VALUES (${List.filled(row.length, '?').join(', ')})',
        row.values.toList(),
      );
    }
    db.execute('PRAGMA user_version = 16');
  } finally {
    db.close();
  }
}

// Frozen v17 additions from a1b709d; retain active/closed claims and journals.
void _createV17(File file) {
  _createV16(file);
  final db = sql.sqlite3.open(file.path);
  try {
    db.execute('ALTER TABLE native_media_rows ADD COLUMN producer_use_id TEXT');
    db.execute(
        'CREATE TABLE native_media_use_rows (id TEXT NOT NULL PRIMARY KEY, '
        'namespace TEXT NOT NULL, kind TEXT NOT NULL, closed INTEGER NOT NULL DEFAULT 0 '
        'CHECK (closed IN (0,1)), created_at INTEGER NOT NULL)');
    db.execute(
        'CREATE TABLE native_media_use_references (use_id TEXT NOT NULL, media_id TEXT NOT NULL, '
        'PRIMARY KEY (use_id, media_id))');
    db.execute(
        'CREATE TABLE native_media_retirement_rows (media_id TEXT NOT NULL PRIMARY KEY, '
        'namespace TEXT NOT NULL, snapshot_json TEXT NOT NULL, phase TEXT NOT NULL)');
    db.execute(
        "INSERT INTO native_media_use_rows VALUES ('retained-use', 'original-account', 'draft', 0, 1234567)");
    db.execute("UPDATE native_media_rows SET producer_use_id = 'retained-use'");
    db.execute(
        "INSERT INTO native_media_use_references VALUES ('retained-use', 'pending-media')");
    db.execute(
        "INSERT INTO native_media_retirement_rows VALUES ('retained-retirement', 'original-account', ' { } ', 'prepared')");
    db.execute('PRAGMA user_version = 17');
  } finally {
    db.close();
  }
}

Map<String, List<Map<String, Object?>>> _useSnapshot(File file) {
  final db = sql.sqlite3.open(file.path);
  try {
    return {
      for (final table in _mediaUseTables)
        table: db
            .select('SELECT * FROM $table')
            .map((row) => Map<String, Object?>.of(row))
            .toList()
    };
  } finally {
    db.close();
  }
}

Map<String, List<Map<String, Object?>>> _mediaSnapshot(File file) {
  final db = sql.sqlite3.open(file.path);
  try {
    return {
      for (final table in ['native_media_states', 'native_media_rows'])
        table: db
            .select('SELECT * FROM $table ORDER BY id')
            .map((row) => Map<String, Object?>.of(row))
            .toList(),
    };
  } finally {
    db.close();
  }
}

List<Map<String, Object?>> _schemaSnapshot(File file) {
  final db = sql.sqlite3.open(file.path);
  try {
    return db
        .select('SELECT type, name, tbl_name, sql FROM sqlite_master '
            'ORDER BY type, name')
        .map((row) => Map<String, Object?>.of(row))
        .toList();
  } finally {
    db.close();
  }
}

Map<String, Object?> _upgradedPetFields(Map<String, Object?> snapshot) => {
  ...snapshot,
  'pet_rows': [for (final row in snapshot['pet_rows'] as List) {
    ...row as Map<String, Object?>,
    'acquisition_price': null,
    'profile_field_order_json': '[]',
    'hidden_profile_fields_json': '[]',
    'custom_profile_fields_json': '[]',
  }],
};

Map<String, Object?> _snapshot(File file) {
  final db = sql.sqlite3.open(file.path);
  try {
    return {
      for (final row in db.select(
          "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'native_media_%' ORDER BY name"))
        row['name'] as String: db
            .select('SELECT * FROM ${row['name']}')
            .map((row) => Map.of(row))
            .toList()
    };
  } finally {
    db.close();
  }
}

class _MigrationFailure extends QueryInterceptor {
  _MigrationFailure([this.checkpoint = 'native_media_rows', this.pause]);

  final String checkpoint;
  final Future<void> Function()? pause;
  bool fail = false;
  bool failed = false;

  @override
  Future<bool> ensureOpen(QueryExecutor executor, QueryExecutorUser user) =>
      executor.ensureOpen(MigrationExecutorUser(user, this));

  Future<void> interrupt() async {
    fail = false;
    failed = true;
    await pause?.call();
    throw StateError('Controlled schema write failure: $checkpoint');
  }

  @override
  Future<void> runCustom(
      QueryExecutor executor, String statement, List<Object?> args) async {
    await super.runCustom(executor, statement, args);
    if (fail &&
        ((statement.startsWith('CREATE TABLE') &&
                statement.contains('"$checkpoint"')) ||
            (const {'producer_use_id', 'cached_source'}.contains(checkpoint) &&
                statement.startsWith('ALTER TABLE') &&
                statement.contains('"native_media_rows"') &&
                statement.contains('"$checkpoint"')) ||
            (checkpoint == 'native_media_cache_source' &&
                statement.startsWith(
                    'CREATE UNIQUE INDEX native_media_cache_source')) ||
            (checkpoint == 'version' &&
                statement.startsWith('PRAGMA user_version')))) {
      await interrupt();
    }
  }

  @override
  Future<void> commitTransaction(TransactionExecutor inner) async {
    if (fail && checkpoint == 'commit') await interrupt();
    await super.commitTransaction(inner);
    if (fail && checkpoint == 'after-commit') await interrupt();
  }
}

Future<void> _migrationWorker(
    ({String path, String checkpoint, SendPort signal}) request) async {
  final interceptor = _MigrationFailure(request.checkpoint, () async {
    request.signal.send('at-boundary');
    await Completer<void>().future;
  })
    ..fail = true;
  final database = AppDatabase(
      NativeDatabase(File(request.path)).interceptWith(interceptor));
  await database.customSelect('SELECT 1').get();
}
