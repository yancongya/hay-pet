import 'dart:io';

import 'package:drift/drift.dart';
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
      expect(
          (await db.customSelect('PRAGMA user_version').getSingle())
              .read<int>('user_version'),
          16);
      await db.close();
      expect(_snapshot(file), original);
      final reopened = AppDatabase(NativeDatabase(file));
      expect(await reopened.select(reopened.nativeMediaRows).get(), isEmpty);
      expect(
          (await reopened.select(reopened.weightRows).getSingle())
              .createdAt
              .microsecond,
          456);
      await reopened.close();
    });
  }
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
  bool fail = false;
  @override
  Future<bool> ensureOpen(QueryExecutor executor, QueryExecutorUser user) =>
      executor.ensureOpen(MigrationExecutorUser(user, this));
  @override
  Future<void> runCustom(
      QueryExecutor executor, String statement, List<Object?> args) async {
    await super.runCustom(executor, statement, args);
    if (fail &&
        statement.startsWith('CREATE TABLE') &&
        statement.contains('"native_media_rows"')) {
      fail = false;
      throw StateError('Controlled schema write failure');
    }
  }
}
