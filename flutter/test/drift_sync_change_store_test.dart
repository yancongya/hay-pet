import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/sync_change.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/drift_sync_change_store.dart';
import 'package:haypet_mobile/services/sync_change_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _backend = 'https://outbox.test/api/v1';
const _globalQueueKey = 'sync.pending_changes.v1';
const _globalCountKey = 'sync.pending_count';
const _deadline = Duration(seconds: 5);
const _operations = [
  'listPending',
  'countPending',
  'enqueue',
  'replaceAll',
  'reconcilePush',
  'clear',
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _DatabaseFiles files;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    files = _DatabaseFiles(
      await Directory.systemTemp.createTemp('haypet-drift-outbox-'),
    );
  });
  tearDown(() => files.dispose());

  group('file-backed durability', () {
    test('empty first use persists a scoped marker without writing preferences',
        () async {
      final scope = _scope('a');
      final database = files.open(scope);
      final SyncChangeStore store =
          DriftSyncChangeStore(database, scope: scope);

      expect(database.schemaVersion, 9);
      expect(await store.listPending(), isEmpty);
      expect(await store.countPending(), 0);
      await _expectMarker(database, scope);
      expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
      await files.close(database);
      expect(await files.file(scope).exists(), isTrue);

      final reopened = files.open(scope);
      expect(await DriftSyncChangeStore(reopened, scope: scope).listPending(),
          isEmpty);
      await _expectMarker(reopened, scope);
    });

    test('restart preserves queue order, microseconds and complete snapshots',
        () async {
      final scope = _scope('a');
      final database = files.open(scope);
      final store = DriftSyncChangeStore(database, scope: scope);
      final changes = [
        _change('created',
            action: 'create', retryCount: 3, lastError: 'offline'),
        _change('edited', version: 2, retryCount: 7, lastError: 'HTTP 503'),
        _change('deleted', action: 'delete', version: 3),
      ];
      await store.replaceAll(changes);
      final rows = await _orderedRows(database);
      expect(rows.map((row) => row.localId),
          changes.map((change) => change.localId));
      expect(rows.map((row) => jsonDecode(row.snapshotJson)),
          changes.map((change) => change.toJson()));
      expect(rows.map((row) => row.sequence).toSet(), hasLength(3));
      await files.close(database);

      final reopened = files.open(scope);
      final restarted = DriftSyncChangeStore(reopened, scope: scope);
      final pending = await restarted.listPending();
      expect(pending.map((change) => change.toJson()),
          changes.map((change) => change.toJson()));
      for (var index = 0; index < pending.length; index++) {
        expect(pending[index].updatedAt.microsecondsSinceEpoch,
            changes[index].updatedAt.microsecondsSinceEpoch);
        expect(pending[index].updatedAt.microsecond, isNonZero);
      }
      expect(pending.last.data, isNull);
      expect(await restarted.countPending(), 3);
      expect((await _orderedRows(reopened)).map((row) => row.sequence),
          rows.map((row) => row.sequence));
      expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
    });

    test('v8 file upgrade adds outbox tables without changing business rows',
        () async {
      final scope = _scope('a');
      final database = files.open(scope);
      final timestamp = DateTime.utc(2026, 11, 4, 12);
      await database.into(database.petRows).insert(PetRowsCompanion.insert(
            id: 'v8-pet',
            name: 'Before upgrade',
            notes: const Value('Keep this business row'),
            personalityTagsJson: const Value('["curious","quiet"]'),
            neutered: const Value(false),
            allergies: const Value('none'),
            createdAt: timestamp,
            updatedAt: timestamp,
          ));
      final before = await database.select(database.petRows).getSingle();
      // Keep the actual v8 business schema; only v9 introduced these tables.
      await database.customStatement('DROP TABLE sync_outbox_rows');
      await database.customStatement('DROP TABLE sync_outbox_states');
      await database.customStatement('PRAGMA user_version = 8');
      expect(
          (await database.customSelect('PRAGMA user_version').getSingle())
              .read<int>('user_version'),
          8);
      await files.close(database);

      final legacy = _change('v8-pending', action: 'create');
      final raw = _legacyJson([legacy]);
      SharedPreferences.setMockInitialValues(_legacyValues(scope, raw, 1));
      final upgraded = files.open(scope);
      expect((await upgraded.select(upgraded.petRows).getSingle()).toJson(),
          before.toJson());
      expect(
          (await upgraded.customSelect('PRAGMA user_version').getSingle())
              .read<int>('user_version'),
          9);
      await _expectUnmigrated(upgraded);
      await _expectPending(
          DriftSyncChangeStore(upgraded, scope: scope), [legacy]);
      await _expectMarker(upgraded, scope, raw: raw, count: 1);
      await files.close(upgraded);

      final restarted = files.open(scope);
      expect((await restarted.select(restarted.petRows).getSingle()).toJson(),
          before.toJson());
      await _expectPending(
          DriftSyncChangeStore(restarted, scope: scope), [legacy]);
    });

    test('coalescing moves an entity to the tail without merging entity types',
        () async {
      final scope = _scope('a');
      final store = DriftSyncChangeStore(files.open(scope), scope: scope);
      final first = _change('shared', action: 'create');
      final otherType = _change('shared', entityType: 'weight');
      final unrelated = _change('unrelated');
      final replacement = _change('shared', version: 2);
      await store.replaceAll([first, otherType, unrelated]);
      await store.enqueue(replacement);
      await _expectPending(store, [otherType, unrelated, replacement]);
    });

    test('duplicate localId enqueue rolls back removal of the target entity',
        () async {
      final scope = _scope('a');
      final database = files.open(scope);
      final store = DriftSyncChangeStore(database, scope: scope);
      final first = _change('first');
      final second = _change('second');
      await store.replaceAll([first, second]);
      await expectLater(
        store.enqueue(second.copyWith(localId: first.localId, data: {'v': 2})),
        throwsA(isA<Exception>()),
      );
      await _expectPending(store, [first, second]);
      await files.close(database);
      await _expectPending(
          DriftSyncChangeStore(files.open(scope), scope: scope),
          [first, second]);
    });

    for (final duplicate in ['localId', 'entity']) {
      test('replaceAll rejects duplicate $duplicate without losing the queue',
          () async {
        final scope = _scope('a');
        final store = DriftSyncChangeStore(files.open(scope), scope: scope);
        final original = _change('original');
        final first = _change('first');
        final second = duplicate == 'localId'
            ? _change('second', localId: first.localId)
            : _change('first', version: 2);
        await store.enqueue(original);
        await expectLater(
            store.replaceAll([first, second]), throwsFormatException);
        await _expectPending(store, [original]);
      });
    }

    test('failed serialization rolls back replacement and allows later writes',
        () async {
      final scope = _scope('a');
      final store = DriftSyncChangeStore(files.open(scope), scope: scope);
      final original = _change('original');
      final invalid = _change('invalid').copyWith(data: {'bad': Object()});
      await store.enqueue(original);
      await expectLater(store.replaceAll([_change('partial'), invalid]),
          throwsA(isA<JsonUnsupportedObjectError>()));
      await _expectPending(store, [original]);
      final next = _change('next');
      await store.enqueue(next);
      await _expectPending(store, [original, next]);
    });

    test('different stores on one database retain concurrent enqueues',
        () async {
      final scope = _scope('a');
      final database = files.open(scope);
      final changes = List.generate(12, (index) => _change('entity-$index'));
      await Future.wait([
        for (final change in changes)
          DriftSyncChangeStore(database, scope: scope).enqueue(change),
      ]);
      final pending =
          await DriftSyncChangeStore(database, scope: scope).listPending();
      expect(pending.map((change) => change.toJson()),
          unorderedEquals(changes.map((change) => change.toJson())));
      await _expectMarker(database, scope);
    });
  });

  group('legacy migration', () {
    test('imports scoped bytes once and retains the original count verbatim',
        () async {
      final scope = _scope('a');
      final changes = [
        _change('one', retryCount: 4, lastError: 'keep retry'),
        _change('two', action: 'delete'),
      ];
      final raw = _legacyJson(changes);
      SharedPreferences.setMockInitialValues(_legacyValues(scope, raw, 91));
      final database = files.open(scope);
      final store = DriftSyncChangeStore(database, scope: scope);
      await _expectPending(store, changes);
      await _expectMarker(database, scope, raw: raw, count: 91);
      await _expectLegacy(scope, raw, 91);
      await store.reconcilePush(
          submitted: [changes.first],
          acknowledgedLocalIds: {changes.first.localId});
      await store.clear();
      await files.close(database);

      final reopened = files.open(scope);
      await _expectPending(DriftSyncChangeStore(reopened, scope: scope), []);
      await _expectMarker(reopened, scope, raw: raw, count: 91);
      await _expectLegacy(scope, raw, 91);
    });

    test('marker prevents replay even if retained preferences later change',
        () async {
      final scope = _scope('a');
      final original = _change('original');
      final raw = _legacyJson([original]);
      SharedPreferences.setMockInitialValues(_legacyValues(scope, raw, 1));
      final database = files.open(scope);
      final store = DriftSyncChangeStore(database, scope: scope);
      await store.listPending();
      await store.clear();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(scope.preferenceKey('pending_changes'), '[{broken');
      await prefs.setInt(scope.preferenceKey('pending_count'), 800);
      await files.close(database);

      final reopened = files.open(scope);
      final restarted = DriftSyncChangeStore(reopened, scope: scope);
      await _expectPending(restarted, []);
      final next = _change('next');
      await restarted.enqueue(next);
      await _expectPending(restarted, [next]);
      await _expectMarker(reopened, scope, raw: raw, count: 1);
      await _expectLegacy(scope, '[{broken', 800);
    });

    test('empty-scope marker prevents a late legacy queue from being imported',
        () async {
      final scope = _scope('a');
      final database = files.open(scope);
      await DriftSyncChangeStore(database, scope: scope).countPending();
      final raw = _legacyJson([_change('too-late')]);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(scope.preferenceKey('pending_changes'), raw);
      await prefs.setInt(scope.preferenceKey('pending_count'), 1);
      await files.close(database);

      final reopened = files.open(scope);
      await _expectPending(DriftSyncChangeStore(reopened, scope: scope), []);
      await _expectMarker(reopened, scope);
      await _expectLegacy(scope, raw, 1);
    });

    for (final entry in {
      'valid': _legacyJson([_change('global')]),
      'corrupt': '[{broken',
    }.entries) {
      test('${entry.key} global queue is neither read nor modified', () async {
        final scope = _scope('a');
        final raw = entry.value;
        SharedPreferences.setMockInitialValues({
          _globalQueueKey: raw,
          _globalCountKey: 77,
        });
        final database = files.open(scope);
        final store = DriftSyncChangeStore(database, scope: scope);
        await _expectPending(store, []);
        final next = _change('scoped');
        await store.enqueue(next);
        await store.reconcilePush(
            submitted: [next], acknowledgedLocalIds: {next.localId});
        await store.clear();
        await _expectMarker(database, scope);
        await files.close(database);
        await _expectPending(
            DriftSyncChangeStore(files.open(scope), scope: scope), []);
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString(_globalQueueKey), raw);
        expect(prefs.getInt(_globalCountKey), 77);
        expect(prefs.getKeys(), {_globalQueueKey, _globalCountKey});
      });
    }

    for (final entry in _corruptLegacyCases().entries) {
      test('rejects ${entry.key} without a marker or partial import', () async {
        final scope = _scope('a');
        SharedPreferences.setMockInitialValues(
            _legacyValues(scope, entry.value, 17));
        final database = files.open(scope);
        final store = DriftSyncChangeStore(database, scope: scope);
        for (final operation in _operations) {
          await expectLater(
            _invoke(operation, store, _change('replacement')),
            throwsFormatException,
            reason: '$operation must not overwrite an unreadable legacy queue',
          );
          await _expectUnmigrated(database);
          await _expectLegacy(scope, entry.value, 17);
        }
        await files.close(database);
        final reopened = files.open(scope);
        await _expectUnmigrated(reopened);
        await expectLater(
            DriftSyncChangeStore(reopened, scope: scope).listPending(),
            throwsFormatException);
        await _expectLegacy(scope, entry.value, 17);
      });
    }

    test('same entity ID in different entity types is a valid legacy queue',
        () async {
      final scope = _scope('a');
      final changes = [_change('same'), _change('same', entityType: 'weight')];
      final raw = _legacyJson(changes);
      SharedPreferences.setMockInitialValues(_legacyValues(scope, raw, 2));
      final database = files.open(scope);
      await _expectPending(
          DriftSyncChangeStore(database, scope: scope), changes);
      await _expectMarker(database, scope, raw: raw, count: 2);
    });

    for (final fault in ['after insert', 'before commit']) {
      for (final restart in [false, true]) {
        test('$fault interruption rolls back and retries (restart: $restart)',
            () async {
          final scope = _scope('a');
          final changes = [_change('one'), _change('two')];
          final raw = _legacyJson(changes);
          SharedPreferences.setMockInitialValues(_legacyValues(scope, raw, 12));
          final interceptor = _FailureInterceptor();
          var database = files.open(scope, interceptor: interceptor);
          var store = DriftSyncChangeStore(database, scope: scope);
          await _expectUnmigrated(database);
          interceptor.failAfterInsert = fault == 'after insert';
          interceptor.failCommit = fault == 'before commit';
          await expectLater(store.listPending(), throwsA(isA<_Interrupted>()));
          expect(interceptor.failures, 1);
          await _expectUnmigrated(database);
          await _expectLegacy(scope, raw, 12);
          if (restart) {
            await files.close(database);
            database = files.open(scope);
            store = DriftSyncChangeStore(database, scope: scope);
            await _expectUnmigrated(database);
          }
          await _expectPending(store, changes);
          await _expectMarker(database, scope, raw: raw, count: 12);
          await _expectLegacy(scope, raw, 12);
        });
      }
    }

    for (final operation in _operations) {
      test('$operation first-use migration joins the caller transaction',
          () async {
        final scope = _scope('a');
        final legacy = _change('legacy');
        final raw = _legacyJson([legacy]);
        SharedPreferences.setMockInitialValues(_legacyValues(scope, raw, 1));
        final database = files.open(scope);
        final store = DriftSyncChangeStore(database, scope: scope);
        await _expectUnmigrated(database);
        await expectLater(
          database.transaction(() async {
            await _invoke(operation, store, legacy);
            await _expectMarker(database, scope, raw: raw, count: 1);
            throw const _Interrupted();
          }),
          throwsA(isA<_Interrupted>()),
        );
        await _expectUnmigrated(database);
        await _expectLegacy(scope, raw, 1);
        // Reuse the same object to catch an in-memory migrated flag surviving
        // the surrounding transaction's rollback.
        await _expectPending(store, [legacy]);
        await _expectMarker(database, scope, raw: raw, count: 1);
      });
    }
  });

  group('account and backend isolation', () {
    test(
        'A, B, another backend and visitor retain independent files and queues',
        () async {
      final scopes = [
        _scope('a'),
        _scope('b'),
        _scope('a', backend: 'https://other.test/api/v1'),
        _scope('a', backend: '$_backend/other'),
        AccountStorageScope.visitor(backendUrl: _backend),
      ];
      final changes = [
        for (var index = 0; index < scopes.length; index++)
          _change('same', localId: 'shared-local-id', version: index + 1),
      ];
      final global = _legacyJson([_change('global')]);
      SharedPreferences.setMockInitialValues({
        _globalQueueKey: global,
        _globalCountKey: 42,
        for (var index = 0; index < scopes.length; index++)
          ..._legacyValues(scopes[index], _legacyJson([changes[index]]), 1),
      });
      expect(scopes.map((scope) => scope.databaseFileName).toSet(),
          hasLength(scopes.length));
      for (var index = 0; index < scopes.length; index++) {
        final database = files.open(scopes[index]);
        await _expectPending(
            DriftSyncChangeStore(database, scope: scopes[index]),
            [changes[index]]);
        await _expectMarker(database, scopes[index],
            raw: _legacyJson([changes[index]]), count: 1);
        await files.close(database);
      }
      final aDatabase = files.open(scopes.first);
      final aStore = DriftSyncChangeStore(aDatabase, scope: scopes.first);
      await aStore.reconcilePush(
          submitted: [changes.first],
          acknowledgedLocalIds: {changes.first.localId});
      await aStore.clear();
      await files.close(aDatabase);

      for (var index = scopes.length - 1; index >= 0; index--) {
        final database = files.open(scopes[index]);
        await _expectPending(
            DriftSyncChangeStore(database, scope: scopes[index]),
            index == 0 ? [] : [changes[index]]);
        await _expectLegacy(scopes[index], _legacyJson([changes[index]]), 1);
        await files.close(database);
      }
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(_globalQueueKey), global);
      expect(prefs.getInt(_globalCountKey), 42);
    });

    test('every API rejects a different namespace on an already bound database',
        () async {
      final owner = _scope('a');
      final database = files.open(owner);
      final original = _change('original');
      final store = DriftSyncChangeStore(database, scope: owner);
      await store.enqueue(original);
      for (final scope in [
        _scope('b'),
        _scope('a', backend: 'https://other.test/api/v1'),
        AccountStorageScope.visitor(backendUrl: _backend),
      ]) {
        for (final operation in _operations) {
          await expectLater(
            Future<void>.sync(() => _invoke(operation,
                DriftSyncChangeStore(database, scope: scope), original)),
            throwsStateError,
          );
          await _expectPending(store, [original]);
          await _expectMarker(database, owner);
        }
      }
      await files.close(database);
      final reopened = files.open(owner);
      await expectLater(
          DriftSyncChangeStore(reopened, scope: _scope('b')).listPending(),
          throwsStateError);
      await _expectPending(
          DriftSyncChangeStore(reopened, scope: owner), [original]);
    });

    test('unverified scope rejects every API without creating a marker',
        () async {
      final scope = AccountStorageScope.unverified(backendUrl: _backend);
      final database = files.open(scope);
      for (final operation in _operations) {
        await expectLater(
          Future<void>.sync(() => _invoke(
              operation,
              DriftSyncChangeStore(database, scope: scope),
              _change('blocked'))),
          throwsStateError,
        );
      }
      await _expectUnmigrated(database);
      expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
    });
  });

  group('snapshot reconciliation', () {
    for (final mutation in ['microsecond', 'payload', 'delete', 'retry']) {
      for (final result in ['acknowledged', 'retry']) {
        test('v1 $result does not overwrite same-localId v2 $mutation',
            () async {
          final scope = _scope('a');
          final database = files.open(scope);
          final store = DriftSyncChangeStore(database, scope: scope);
          final first = _change('same', retryCount: 2, lastError: 'v1 failure');
          await store.enqueue(first);
          final submitted = await store.listPending();
          final newer = switch (mutation) {
            'microsecond' => first.copyWith(
                updatedAt: first.updatedAt.add(const Duration(microseconds: 1)),
                lastError: first.lastError,
              ),
            'payload' => first.copyWith(
                data: {
                  ...first.data!,
                  'metadata': {
                    'nested': [null, false, 7, 'edited while pushing'],
                  },
                },
                lastError: first.lastError,
              ),
            'delete' => _change('same',
                localId: first.localId, action: 'delete', version: 2),
            _ => first.copyWith(retryCount: 9, lastError: 'newer failure'),
          };
          expect(newer.localId, first.localId);
          // A second store completes the edit after v1 was submitted and
          // before its delayed receipt is reconciled.
          await DriftSyncChangeStore(database, scope: scope).enqueue(newer);
          final unrelated = _change('unrelated');
          await store.enqueue(unrelated);
          await store.reconcilePush(
            submitted: submitted,
            acknowledgedLocalIds:
                result == 'acknowledged' ? {first.localId} : {},
            retryErrors:
                result == 'retry' ? {first.localId: 'stale error'} : {},
          );
          await _expectPending(store, [newer, unrelated]);
          await files.close(database);
          await _expectPending(
              DriftSyncChangeStore(files.open(scope), scope: scope),
              [newer, unrelated]);
        });
      }
    }

    test('only submitted unchanged snapshots receive explicit results',
        () async {
      final scope = _scope('a');
      final database = files.open(scope);
      final store = DriftSyncChangeStore(database, scope: scope);
      final acknowledged = _change('acknowledged');
      final retried = _change('retried', retryCount: 3, lastError: 'old');
      final unmentioned = _change('unmentioned', retryCount: 4);
      final unrelated = _change('unrelated');
      await store.replaceAll([acknowledged, retried, unmentioned, unrelated]);
      await store.reconcilePush(
        submitted: [acknowledged, retried, unmentioned],
        acknowledgedLocalIds: {acknowledged.localId, unrelated.localId},
        retryErrors: {
          retried.localId: 'HTTP 503',
          unrelated.localId: 'not submitted',
        },
      );
      final expected = [
        retried.copyWith(retryCount: 4, lastError: 'HTTP 503'),
        unmentioned,
        unrelated,
      ];
      await _expectPending(store, expected);
      await store.reconcilePush(
        submitted: [retried],
        acknowledgedLocalIds: {retried.localId},
        retryErrors: {retried.localId: 'stale failure'},
      );
      await _expectPending(store, expected);
      await files.close(database);
      await _expectPending(
          DriftSyncChangeStore(files.open(scope), scope: scope), expected);
    });

    test('clear during a push cannot be undone by a delayed retry', () async {
      final scope = _scope('a');
      final store = DriftSyncChangeStore(files.open(scope), scope: scope);
      final original = _change('original');
      await store.enqueue(original);
      final submitted = await store.listPending();
      await store.clear();
      await store.reconcilePush(
          submitted: submitted,
          retryErrors: {original.localId: 'late failure'});
      await _expectPending(store, []);
    });
  });

  group('transaction boundaries', () {
    for (final operation in [
      'enqueue',
      'replaceAll',
      'reconcilePush',
      'clear'
    ]) {
      test('$operation is rolled back with its caller transaction', () async {
        final scope = _scope('a');
        final database = files.open(scope);
        final store = DriftSyncChangeStore(database, scope: scope);
        final initial = _change('initial');
        await store.enqueue(initial);
        await expectLater(
          database.transaction(() async {
            await _invoke(operation, store,
                operation == 'reconcilePush' ? initial : _change('new'));
            throw const _Interrupted();
          }),
          throwsA(isA<_Interrupted>()),
        );
        await _expectPending(store, [initial]);
        await files.close(database);
        await _expectPending(
            DriftSyncChangeStore(files.open(scope), scope: scope), [initial]);
      });
    }

    for (final rollback in [false, true]) {
      test('independent reader cannot see an uncommitted entry ($rollback)',
          () async {
        final scope = _scope('a');
        final database = files.open(scope);
        final store = DriftSyncChangeStore(database, scope: scope);
        final initial = _change('initial');
        final pending = _change('uncommitted');
        await store.enqueue(initial);
        final observer = files.open(scope);
        final observerStore = DriftSyncChangeStore(observer, scope: scope);
        await _expectPending(observerStore, [initial]);
        final entered = Completer<void>();
        final release = Completer<void>();
        final transaction = database.transaction(() async {
          await store.enqueue(pending);
          await _expectPending(store, [initial, pending]);
          entered.complete();
          await release.future;
          if (rollback) throw const _Interrupted();
        });
        final completion = rollback
            ? expectLater(transaction, throwsA(isA<_Interrupted>()))
            : transaction;
        try {
          await entered.future.timeout(_deadline);
          final visible = await _orderedRows(observer).timeout(_deadline);
          expect(visible.map((row) => jsonDecode(row.snapshotJson)),
              [initial.toJson()]);
          // Store reads start a write-locked transaction in Drift. Inspect
          // committed state with a real independent read-only query instead.
          expect(await observer.select(observer.syncOutboxStates).get(),
              hasLength(1));
        } finally {
          release.complete();
          await completion.timeout(_deadline);
        }
        final expected = rollback ? [initial] : [initial, pending];
        await _expectPending(observerStore, expected);
        await files.close(observer);
        await files.close(database);
        await _expectPending(
            DriftSyncChangeStore(files.open(scope), scope: scope), expected);
      });
    }

    for (final operation in ['enqueue', 'reconcilePush']) {
      test('$operation rejects a stale session without changing storage',
          () async {
        final scope = _scope('a');
        final database = files.open(scope);
        final initial = _change('initial');
        final store = DriftSyncChangeStore(database, scope: scope);
        await store.enqueue(initial);
        final action = operation == 'enqueue'
            ? store.enqueue(_change('new'), isCurrentSession: () => false)
            : store.reconcilePush(
                submitted: [initial],
                acknowledgedLocalIds: {initial.localId},
                isCurrentSession: () => false,
              );
        await expectLater(action, throwsStateError);
        await _expectPending(store, [initial]);
        await _expectMarker(database, scope);
      });
    }
  });
}

AccountStorageScope _scope(String user, {String backend = _backend}) =>
    AccountStorageScope.account(backendUrl: backend, userId: user);

PendingSyncChange _change(
  String id, {
  String? localId,
  String entityType = 'event',
  String action = 'update',
  int version = 1,
  int retryCount = 0,
  String? lastError,
}) =>
    PendingSyncChange(
      localId: localId ?? '$entityType:$id:$action:$version',
      entityType: entityType,
      entityId: id,
      action: action,
      deviceId: 'device-native-a',
      updatedAt: DateTime.utc(2026, 11, 5, 12, 34, 56, 123, 456 + version),
      retryCount: retryCount,
      lastError: lastError,
      data: action == 'delete'
          ? null
          : {
              'id': id,
              'pet_id': 'pet-a',
              'description': '$id version $version \u5b8c\u6574\u5feb\u7167',
              'notes': '',
              'record_type': 'task',
              'images': ['storage/original.jpg', 'storage/second.png'],
              'tag_ids': ['tag-a', 'tag-b'],
              'metadata': {
                'number': 1.23456789,
                'integer': 9007199254740991,
                'enabled': false,
                'cleared': null,
                'nested': [
                  {'text': 'quotes " and newline\n', 'empty': <String>[]},
                  true,
                  null,
                ],
              },
              'recurrence_type': 'weekly',
              'recurrence_interval': 2,
              'reminder_time': '08:15',
              'total_checkins': 9,
              'missed_count': 2,
              'streak': 4,
              'last_checkin_date': '2026-11-04',
              'parent_task_id': null,
              'checkin_date': '2026-11-05',
            },
    );

String _legacyJson(List<PendingSyncChange> changes) {
  final encoded = const JsonEncoder.withIndent('  ')
      .convert(changes.map((change) => change.toJson()).toList());
  return ' \n$encoded\n ';
}

Map<String, Object> _legacyValues(
        AccountStorageScope scope, String raw, int count) =>
    {
      scope.preferenceKey('pending_changes'): raw,
      scope.preferenceKey('pending_count'): count,
    };

Map<String, String> _corruptLegacyCases() {
  final first = _change('one').toJson();
  return {
    'truncated JSON': '[{',
    'empty text': '',
    'non-list root': '{}',
    'non-object entry': '[42]',
    'missing identity': jsonEncode([
      {...first}..remove('entity_id')
    ]),
    'blank localId': jsonEncode([
      {...first, 'local_id': '  '}
    ]),
    'unknown action': jsonEncode([
      {...first, 'action': 'merge'}
    ]),
    'invalid timestamp': jsonEncode([
      {...first, 'updated_at': 'invalid'}
    ]),
    'invalid payload': jsonEncode([
      {
        ...first,
        'data': ['not a map']
      }
    ]),
    'negative retry count': jsonEncode([
      {...first, 'retry_count': -1}
    ]),
    'fractional retry count': jsonEncode([
      {...first, 'retry_count': 1.5}
    ]),
    'mixed valid and invalid entries': jsonEncode([first, {}]),
    'duplicate localId': jsonEncode([
      first,
      {..._change('two').toJson(), 'local_id': first['local_id']},
    ]),
    'duplicate entity':
        jsonEncode([first, _change('one', version: 2).toJson()]),
  };
}

Future<void> _invoke(
    String operation, SyncChangeStore store, PendingSyncChange change) async {
  switch (operation) {
    case 'listPending':
      await store.listPending();
    case 'countPending':
      await store.countPending();
    case 'enqueue':
      await store.enqueue(change);
    case 'replaceAll':
      await store.replaceAll([change]);
    case 'reconcilePush':
      await store.reconcilePush(
          submitted: [change], acknowledgedLocalIds: {change.localId});
    case 'clear':
      await store.clear();
    default:
      throw ArgumentError.value(operation, 'operation');
  }
}

Future<void> _expectPending(
    SyncChangeStore store, List<PendingSyncChange> expected) async {
  expect((await store.listPending()).map((change) => change.toJson()),
      expected.map((change) => change.toJson()));
  expect(await store.countPending(), expected.length);
}

Future<List<SyncOutboxRow>> _orderedRows(AppDatabase database) =>
    (database.select(database.syncOutboxRows)
          ..orderBy([(row) => OrderingTerm.asc(row.sequence)]))
        .get();

Future<void> _expectUnmigrated(AppDatabase database) async {
  expect(await database.select(database.syncOutboxRows).get(), isEmpty);
  expect(await database.select(database.syncOutboxStates).get(), isEmpty);
}

Future<void> _expectMarker(
  AppDatabase database,
  AccountStorageScope scope, {
  String? raw,
  int? count,
}) async {
  final states = await database.select(database.syncOutboxStates).get();
  expect(states, hasLength(1));
  expect(states.single.id, 1);
  expect(states.single.namespace, scope.namespace);
  expect(states.single.legacyQueueJson, raw);
  expect(states.single.legacyCount, count);
}

Future<void> _expectLegacy(
    AccountStorageScope scope, String raw, int count) async {
  final prefs = await SharedPreferences.getInstance();
  expect(prefs.getString(scope.preferenceKey('pending_changes')), raw);
  expect(prefs.getInt(scope.preferenceKey('pending_count')), count);
}

class _DatabaseFiles {
  _DatabaseFiles(this.directory);

  final Directory directory;
  final Set<AppDatabase> _open = {};

  File file(AccountStorageScope scope) =>
      File('${directory.path}/${scope.databaseFileName}');

  AppDatabase open(AccountStorageScope scope, {QueryInterceptor? interceptor}) {
    final executor = NativeDatabase(file(scope));
    final database = AppDatabase(
        interceptor == null ? executor : executor.interceptWith(interceptor));
    _open.add(database);
    return database;
  }

  Future<void> close(AppDatabase database) async {
    if (_open.remove(database)) await database.close();
  }

  Future<void> dispose() async {
    for (final database in _open.toList()) {
      await close(database);
    }
    await directory.delete(recursive: true);
  }
}

class _Interrupted implements Exception {
  const _Interrupted();
}

class _FailureInterceptor extends QueryInterceptor {
  bool failAfterInsert = false;
  bool failCommit = false;
  int failures = 0;

  @override
  Future<int> runInsert(
      QueryExecutor executor, String statement, List<Object?> args) async {
    final result = await super.runInsert(executor, statement, args);
    if (failAfterInsert) {
      failAfterInsert = false;
      failures++;
      throw const _Interrupted();
    }
    return result;
  }

  @override
  Future<void> commitTransaction(TransactionExecutor inner) {
    if (failCommit) {
      failCommit = false;
      failures++;
      throw const _Interrupted();
    }
    return super.commitTransaction(inner);
  }
}
