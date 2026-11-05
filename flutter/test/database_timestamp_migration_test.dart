import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:sqlite3/sqlite3.dart' as sql;

import 'support/legacy_database_fixture.dart';

void main() {
  late Directory directory;
  late File file;
  final opened = <AppDatabase>[];
  AppDatabase open({QueryInterceptor? interceptor}) {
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
    directory = await Directory.systemTemp.createTemp('haypet-timestamps-');
    file = File('${directory.path}/account.sqlite');
  });
  tearDown(() async {
    for (final database in opened.toList()) {
      await close(database);
    }
    await directory.delete(recursive: true);
  });

  for (final timestamp in [
    DateTime.utc(2026, 11, 5, 12, 34, 56, 123, 456),
    DateTime(2026, 11, 5, 12, 34, 56, 789, 123),
    DateTime.parse('2026-11-01T00:00:00.000001+08:00'),
    DateTime.fromMicrosecondsSinceEpoch(-1, isUtc: true),
  ]) {
    test('all typed columns retain microseconds across reopen: $timestamp',
        () async {
      final database = open();
      await _insertTypedRows(database, timestamp);
      final moments = await _readTypedTimestamps(database);
      expect(moments, hasLength(12));
      for (final moment in moments) {
        expect(moment.microsecondsSinceEpoch, timestamp.microsecondsSinceEpoch);
        // Preserve Drift's existing local-time decode for album month grouping.
        expect(moment.isUtc, isFalse);
        expect((
          moment.year,
          moment.month,
          moment.day
        ), (
          timestamp.toLocal().year,
          timestamp.toLocal().month,
          timestamp.toLocal().day
        ));
      }
      await close(database);
      final reopened = open();
      expect(
          (await _readTypedTimestamps(reopened))
              .map((date) => date.microsecondsSinceEpoch),
          List.filled(12, timestamp.microsecondsSinceEpoch));
      await (reopened.update(reopened.userTagRows)
            ..where((row) => row.id.equals('tag')))
          .write(const UserTagRowsCompanion(deletedAt: Value(null)));
      expect(
          (await reopened.select(reopened.userTagRows).getSingle()).deletedAt,
          isNull);
      await close(reopened);
      expect(
          (await open()
                  .customSelect('SELECT deleted_at FROM user_tag_rows')
                  .getSingle())
              .data['deleted_at'],
          isNull);
    });
  }

  test('SQL ordering distinguishes one microsecond within the same millisecond',
      () async {
    final database = open();
    final first = DateTime.utc(2026, 11, 5, 12, 34, 56, 123, 456);
    final second = first.add(const Duration(microseconds: 1));
    for (final entry in {'newer': second, 'older': first}.entries) {
      await database.into(database.photoRows).insert(PhotoRowsCompanion.insert(
            id: entry.key,
            petId: 'pet',
            name: entry.key,
            url: '/same.png',
            createdAt: entry.value,
          ));
    }
    await close(database);
    final reopened = open();
    final rows = await (reopened.select(reopened.photoRows)
          ..orderBy([(row) => OrderingTerm.asc(row.createdAt)]))
        .get();
    expect(rows.map((row) => row.id), ['older', 'newer']);
    expect(
        rows.last.createdAt.difference(rows.first.createdAt).inMicroseconds, 1);
  });

  for (var version = 2; version <= 9; version++) {
    test(
        'real v$version seconds schema migrates once without altering other fields',
        () async {
      createLegacyDatabase(file, version);
      final database = open();
      await _expectUpgraded(database, version);
      await close(database);
      await _expectUpgraded(open(), version);
    });
  }

  test('v10 adds settings without changing microseconds or existing rows',
      () async {
    createLegacyDatabase(file, 10);
    for (var pass = 0; pass < 2; pass++) {
      final database = open();
      for (final entry in legacyRows(10).entries) {
        final actual = (await database
                .customSelect('SELECT * FROM ${entry.key}')
                .getSingle())
            .data;
        for (final field in entry.value.entries) {
          expect(actual[field.key], field.value,
              reason: '${entry.key}.${field.key}');
        }
      }
      expect(
          await database.select(database.accountSettingsRows).get(), isEmpty);
      expect(
          (await database.customSelect('PRAGMA user_version').getSingle())
              .read<int>('user_version'),
          14);
      await close(database);
    }
  });

  for (final version in [6, 9]) {
    test('v$version nullable tombstone remains null', () async {
      createLegacyDatabase(file, version);
      final raw = sql.sqlite3.open(file.path);
      raw.execute('UPDATE user_tag_rows SET deleted_at = NULL');
      raw.close();
      final database = open();
      expect(
          (await database.select(database.userTagRows).getSingle()).deletedAt,
          isNull);
      await close(database);
      final reopened = open();
      expect(
          (await reopened.select(reopened.userTagRows).getSingle()).deletedAt,
          isNull);
    });
  }

  for (final version in [2, 9]) {
    test(
        'v$version stale opening version cannot repeat another connection migration',
        () async {
      createLegacyDatabase(file, version);
      final interceptor = _DelayedMigration(() async {
        final other = open();
        await _expectUpgraded(other, version);
        await close(other);
      });
      await _expectUpgraded(open(interceptor: interceptor), version);
      expect(interceptor.calls, 1);
    });
  }

  for (final version in [2, 8, 9]) {
    for (final checkpoint in [
      'first-update',
      'version',
      'commit',
      'after-commit'
    ]) {
      test('v$version interrupted at $checkpoint is retry-safe after reopen',
          () async {
        createLegacyDatabase(file, version);
        final failure = _MigrationFailure(checkpoint);
        final database = open(interceptor: failure);
        await expectLater(
            database.select(database.petRows).get(), throwsA(isA<Exception>()));
        expect(failure.failed, isTrue);
        await close(database);
        final raw = sql.sqlite3.open(file.path);
        try {
          final committed = checkpoint.endsWith('after-commit');
          expect(raw.select('PRAGMA user_version').single['user_version'],
              committed ? 14 : version);
          expect(
              raw
                  .select('SELECT created_at FROM pet_rows')
                  .single['created_at'],
              committed ? -1000000 : -1);
          if (!committed) {
            final tables = raw
                .select("SELECT name FROM sqlite_master WHERE type='table'")
                .map((row) => row['name']);
            expect(tables.contains('sync_outbox_rows'), version >= 9);
          }
        } finally {
          raw.close();
        }
        await _expectUpgraded(open(), version);
      });
    }
  }

  for (final invalid in ['not a date', 123.5, 8640000000001, -8640000000001]) {
    test(
        'invalid legacy timestamp $invalid aborts without coercion or partial conversion',
        () async {
      createLegacyDatabase(file, 9);
      final raw = sql.sqlite3.open(file.path);
      raw.execute('UPDATE weight_rows SET updated_at = ?', [invalid]);
      raw.close();
      final database = open();
      await expectLater(
          database.select(database.petRows).get(), throwsStateError);
      await close(database);
      final check = sql.sqlite3.open(file.path);
      try {
        expect(check.select('PRAGMA user_version').single['user_version'], 9);
        expect(
            check
                .select('SELECT created_at FROM pet_rows')
                .single['created_at'],
            -1);
        expect(
            check
                .select('SELECT updated_at FROM weight_rows')
                .single['updated_at'],
            invalid);
      } finally {
        check.close();
      }
    });
  }

  for (final version in [2, 9]) {
    for (final checkpoint in [
      'first-update',
      'version',
      'commit',
      'after-commit'
    ]) {
      test(
          'v$version survives abrupt migration isolate termination at $checkpoint',
          () async {
        createLegacyDatabase(file, version);
        final signal = ReceivePort();
        final exited = ReceivePort();
        final exitFuture = exited.first;
        final worker = await Isolate.spawn(_migrationWorker,
            (path: file.path, checkpoint: checkpoint, signal: signal.sendPort),
            onExit: exited.sendPort, onError: signal.sendPort);
        try {
          expect(await signal.first.timeout(const Duration(seconds: 10)),
              'at-boundary');
        } finally {
          worker.kill(priority: Isolate.immediate);
          await exitFuture.timeout(const Duration(seconds: 10));
          signal.close();
          exited.close();
        }
        final raw = sql.sqlite3.open(file.path);
        try {
          expect(raw.select('PRAGMA user_version').single['user_version'],
              checkpoint == 'after-commit' ? 14 : version);
        } finally {
          raw.close();
        }
        await _expectUpgraded(open(), version);
      });
    }
  }
}

Future<void> _expectUpgraded(AppDatabase database, int oldVersion) async {
  expect(
      (await database.customSelect('PRAGMA user_version').getSingle())
          .read<int>('user_version'),
      14);
  for (final entry in legacyRows(oldVersion).entries) {
    final actual =
        (await database.customSelect('SELECT * FROM ${entry.key}').getSingle())
            .data;
    for (final field in entry.value.entries) {
      final isTimestamp =
          legacyTimestampColumns[entry.key]?.contains(field.key) ?? false;
      expect(actual[field.key],
          isTimestamp ? (field.value as int) * 1000000 : field.value,
          reason: 'v$oldVersion ${entry.key}.${field.key}');
    }
  }
  // Generated accessors also exercise columns absent from the historical schema.
  final pet = await database.select(database.petRows).getSingle();
  expect(pet.createdAt.microsecondsSinceEpoch, -1000000);
  expect(pet.personalityTagsJson, oldVersion >= 7 ? '["curious"]' : '[]');
  expect(pet.allergies, oldVersion >= 8 ? 'none' : isNull);
  await database.select(database.weightRows).get();
  await database.select(database.expenseRows).get();
  await database.select(database.eventRows).get();
  await database.select(database.photoRows).get();
  await database.select(database.userTagRows).get();
  await database.select(database.syncOutboxRows).get();
  await database.select(database.syncOutboxStates).get();
  expect(await database.select(database.accountSettingsRows).get(), isEmpty);
}

Future<void> _insertTypedRows(AppDatabase db, DateTime date) async {
  await db.into(db.petRows).insert(PetRowsCompanion.insert(
      id: 'pet', name: 'Pet', createdAt: date, updatedAt: date));
  await db.into(db.weightRows).insert(WeightRowsCompanion.insert(
      id: 'weight',
      petId: 'pet',
      weight: 42,
      date: '2026-11-05',
      createdAt: date,
      updatedAt: date));
  await db.into(db.expenseRows).insert(ExpenseRowsCompanion.insert(
      id: 'expense',
      petId: 'pet',
      amount: 42,
      category: 'food',
      date: '2026-11-05',
      createdAt: date,
      updatedAt: date));
  await db.into(db.eventRows).insert(EventRowsCompanion.insert(
      id: 'event',
      petId: 'pet',
      recordType: 'normal',
      description: 'Event',
      date: '2026-11-05',
      createdAt: date,
      updatedAt: date));
  await db.into(db.photoRows).insert(PhotoRowsCompanion.insert(
      id: 'photo',
      petId: 'pet',
      name: 'Photo',
      url: '/photo.png',
      createdAt: date));
  await db.into(db.userTagRows).insert(UserTagRowsCompanion.insert(
      id: 'tag',
      userId: 'user',
      scope: 'event',
      name: 'Tag',
      normalizedName: 'tag',
      createdAt: date,
      updatedAt: date,
      deletedAt: Value(date)));
}

Future<List<DateTime>> _readTypedTimestamps(AppDatabase db) async {
  final pet = await db.select(db.petRows).getSingle();
  final weight = await db.select(db.weightRows).getSingle();
  final expense = await db.select(db.expenseRows).getSingle();
  final event = await db.select(db.eventRows).getSingle();
  final photo = await db.select(db.photoRows).getSingle();
  final tag = await db.select(db.userTagRows).getSingle();
  return [
    pet.createdAt,
    pet.updatedAt,
    weight.createdAt,
    weight.updatedAt,
    expense.createdAt,
    expense.updatedAt,
    event.createdAt,
    event.updatedAt,
    photo.createdAt,
    tag.createdAt,
    tag.updatedAt,
    tag.deletedAt!
  ];
}

class _MigrationFailure extends QueryInterceptor {
  _MigrationFailure(this.checkpoint, {this.pause});
  final String checkpoint;
  final Future<void> Function()? pause;
  bool failed = false;

  @override
  Future<bool> ensureOpen(QueryExecutor executor, QueryExecutorUser user) =>
      executor.ensureOpen(_InterceptMigration(user, this));

  Future<void> fail() async {
    failed = true;
    await pause?.call();
    throw Exception('Simulated migration interruption: $checkpoint');
  }

  @override
  Future<void> runCustom(
      QueryExecutor executor, String statement, List<Object?> args) async {
    await super.runCustom(executor, statement, args);
    if (!failed &&
        ((checkpoint == 'first-update' && statement.startsWith('UPDATE ')) ||
            (checkpoint == 'version' &&
                statement.startsWith('PRAGMA user_version')))) {
      await fail();
    }
  }

  @override
  Future<void> commitTransaction(TransactionExecutor inner) async {
    if (checkpoint == 'commit' && !failed) await fail();
    await super.commitTransaction(inner);
    if (checkpoint == 'after-commit' && !failed) await fail();
  }
}

// Drift supplies a separate executor to beforeOpen; ordinary query interception
// does not cover migrations. Wrap that executor too so failures really occur.
class _InterceptMigration implements QueryExecutorUser {
  _InterceptMigration(this.user, this.interceptor, {this.beforeMigration});
  final QueryExecutorUser user;
  final QueryInterceptor interceptor;
  final Future<void> Function()? beforeMigration;

  @override
  int get schemaVersion => user.schemaVersion;

  @override
  Future<void> beforeOpen(
      QueryExecutor executor, OpeningDetails details) async {
    await beforeMigration?.call();
    await user.beforeOpen(executor.interceptWith(interceptor), details);
  }
}

class _DelayedMigration extends QueryInterceptor {
  _DelayedMigration(this.finishAnotherMigration);
  final Future<void> Function() finishAnotherMigration;
  int calls = 0;

  @override
  Future<bool> ensureOpen(QueryExecutor executor, QueryExecutorUser user) =>
      executor.ensureOpen(
          _InterceptMigration(user, this, beforeMigration: () async {
        calls++;
        await finishAnotherMigration();
      }));
}

Future<void> _migrationWorker(
    ({String path, String checkpoint, SendPort signal}) request) async {
  final interceptor = _MigrationFailure(request.checkpoint, pause: () async {
    request.signal.send('at-boundary');
    await Completer<void>().future;
  });
  final database = AppDatabase(
      NativeDatabase(File(request.path)).interceptWith(interceptor));
  await database.select(database.petRows).get();
}
