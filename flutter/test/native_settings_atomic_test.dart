import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/sync_change.dart';
import 'package:haypet_mobile/services/account_settings_store.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/drift_account_settings_store.dart';
import 'package:haypet_mobile/services/drift_sync_change_store.dart';
import 'package:haypet_mobile/services/sync_change_builder.dart';
import 'package:haypet_mobile/services/sync_change_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _backend = 'https://settings-atomic.test/api/v1';
const _deadline = Duration(seconds: 10);
final _remoteVersion = DateTime.now().toUtc().add(const Duration(days: 1));
const _globalLegacy = <String, Object>{
  'settings': '{ "theme": "dark" }',
  'theme': 'dark',
  'weightUnit': 'lb',
  'media.maxVideoSize': 80,
};
const _initial = <String, dynamic>{
  'theme': 'light',
  'media': {'max_avatar_size': 3, 'allow_video': true},
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final previousWarning = driftRuntimeOptions.dontWarnAboutMultipleDatabases;
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);
  tearDownAll(() =>
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = previousWarning);
  late _DatabaseFiles files;
  late AccountStorageScope scope;
  late AppDatabase database;
  late DriftSyncChangeStore queue;
  late AccountSettingsStore store;

  void connect() {
    database = files.open(scope);
    queue = DriftSyncChangeStore(database, scope: scope);
    store =
        DriftAccountSettingsStore(database, scope: scope, changeStore: queue);
  }

  Future<void> reopen() async {
    await files.close(database);
    connect();
  }

  Future<void> seed() async {
    await store.update(_initial);
    await queue.replaceAll([_unrelated(), _settingsChange(_initial)]);
  }

  Future<PendingSyncChange> saveWithQueue(Map<String, dynamic> patch) async {
    late PendingSyncChange change;
    await store.update(patch, afterPersist: (snapshot) async {
      change = await store.createSyncChange(key: 'snapshot', data: snapshot);
      expect(change.updatedAt.microsecondsSinceEpoch,
          await _settingsVersion(database));
      await queue.enqueue(change);
    });
    return change;
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues(_globalLegacy);
    files = _DatabaseFiles(
        await Directory.systemTemp.createTemp('haypet-settings-atomic-'));
    scope = _scope('a');
    connect();
  });
  tearDown(() => files.dispose());

  test('first access ignores global and other-account preferences', () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _scope('b').preferenceKey('settings'), '{"language":"en"}');
    final before = await _preferences();
    expect(await database.select(database.accountSettingsRows).get(), isEmpty);

    expect(await store.read(), isEmpty);

    await _expectSettingsRow(database, scope, {});
    expect(await queue.listPending(), isEmpty);
    expect(await _preferences(), before);
    await reopen();
    expect(await store.read(), isEmpty);
    await _expectSettingsRow(database, scope, {});
    expect(await _preferences(), before);
  });

  test('scoped legacy import is exact, normalized and never replayed',
      () async {
    const raw = '{ "weightUnit": "kg", "themeMode": "light", '
        '"mediaSettings": {"maxVideoSize": 80, "allowVideo": false}, '
        '"auth_token": "ignored" }';
    final expected = <String, dynamic>{
      'weight_unit': 'kg',
      'theme': 'light',
      'media': {'max_video_size': 80, 'allow_video': false},
    };
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(store.preferenceKey, raw);
    final before = await _preferences();
    expect(await database.select(database.accountSettingsRows).get(), isEmpty);

    expect(await store.read(), expected);
    await _expectSettingsRow(database, scope, expected, legacy: raw);
    expect(await _preferences(), before);
    await reopen();
    expect(await store.read(), expected);

    const stale = '{ "theme": "dark", "language": "en" }';
    await prefs.setString(store.preferenceKey, stale);
    expect(await store.read(), expected);
    await store.update({'language': 'zh-CN'});
    await reopen();
    final updated = {...expected, 'language': 'zh-CN'};
    expect(await store.read(), updated);
    await _expectSettingsRow(database, scope, updated, legacy: raw);
    expect(await _preferences(), {...before, store.preferenceKey: stale});
    expect(await queue.listPending(), isEmpty);
  });

  for (final invalid in {
    'malformed JSON': 'not-json',
    'non-object JSON': '[]',
    'invalid known value': '{ "theme": "invalid" }',
  }.entries) {
    test('${invalid.key} legacy data fails closed without replacing bytes',
        () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(store.preferenceKey, invalid.value);
      final before = await _snapshot(database);
      final preferences = await _preferences();

      await expectLater(() => store.read(), throwsFormatException);
      await expectLater(
          () => store.update({'theme': 'dark'}), throwsFormatException);
      await expectLater(
          () => store.applyRemote({'theme': 'dark'},
              changeStore: queue, updatedAt: _remoteVersion),
          throwsFormatException);

      expect(await _snapshot(database), before);
      expect(await _preferences(), preferences);
      await reopen();
      await expectLater(() => store.read(), throwsFormatException);
      expect(await _snapshot(database), before);
      expect(await _preferences(), preferences);
    });
  }

  for (final rollback in [false, true]) {
    test('settings and outbox share callback transaction, rollback=$rollback',
        () async {
      await seed();
      final reader = files.open(scope);
      final before = await _snapshot(reader);
      final preferences = await _preferences();
      final entered = Completer<void>();
      final release = Completer<void>();
      final error = StateError('Controlled settings callback failure');
      final expected = {
        ..._initial,
        'theme': 'dark',
        'weight_unit': 'kg',
        'media': {
          ...(_initial['media'] as Map<String, dynamic>),
          'max_video_size': 80,
        },
      };
      PendingSyncChange? submitted;
      final writing = store.update({
        'themeMode': 'dark',
        'weightUnit': 'kg',
        'media.maxVideoSize': 80,
        'auth_token': 'ignored',
      }, afterPersist: (snapshot) async {
        expect(snapshot, expected);
        await _expectSettingsRow(database, scope, expected);
        submitted = _settingsChange(snapshot);
        await queue.enqueue(submitted!);
        expect((await queue.listPending()).last.toJson(), submitted!.toJson());
        entered.complete();
        await release.future.timeout(_deadline);
        if (rollback) throw error;
      });
      final checkedWrite = expectLater(
          writing, rollback ? throwsA(same(error)) : completion(expected));
      try {
        await entered.future.timeout(_deadline);
        // Queue reads take a write transaction; raw independent selects show
        // what another connection can actually see before the outer commit.
        expect(await _snapshot(reader).timeout(_deadline), before);
        expect(await _preferences(), preferences);
      } finally {
        release.complete();
        await checkedWrite.timeout(_deadline);
      }

      if (rollback) {
        expect(await _snapshot(database), before);
      } else {
        expect(await store.read(), expected);
        expect((await queue.listPending()).map((item) => item.toJson()),
            [_unrelated().toJson(), submitted!.toJson()]);
      }
      final committed = await _snapshot(database);
      expect(await _snapshot(reader), committed);
      await reopen();
      expect(await _snapshot(database), committed);
      expect(await store.read(), rollback ? _initial : expected);
      expect(await _preferences(), preferences);
    });
  }

  test('real enqueue constraint failure restores settings and prior outbox',
      () async {
    await seed();
    final before = await _snapshot(database);
    final preferences = await _preferences();
    var callbackReached = false;

    await expectLater(
        store.update({'theme': 'dark'}, afterPersist: (snapshot) async {
          callbackReached = true;
          expect(snapshot['theme'], 'dark');
          // Replacing the settings entity removes its old queue row first.
          // A collision with the unrelated entity then fails the real INSERT.
          await queue.enqueue(_settingsChange(snapshot)
              .copyWith(localId: _unrelated().localId));
        }),
        throwsA(isA<Exception>()));

    expect(callbackReached, isTrue);
    expect(await _snapshot(database), before);
    await reopen();
    expect(await _snapshot(database), before);
    expect(await store.read(), _initial);
    expect(await _preferences(), preferences);
  });

  test('invalid patch changes neither settings nor queue and skips callback',
      () async {
    await seed();
    final before = await _snapshot(database);
    var callbackReached = false;

    await expectLater(
        () => store.update({
              'theme': 'dark',
              'media': {'max_video_size': 101},
            }, afterPersist: (_) async {
              callbackReached = true;
            }),
        throwsFormatException);

    expect(callbackReached, isFalse);
    expect(await _snapshot(database), before);
  });

  test('concurrent stores retain distinct fields and queue the merged snapshot',
      () async {
    await seed();
    final otherQueue = DriftSyncChangeStore(database, scope: _scope('a'));
    final other = DriftAccountSettingsStore(database,
        scope: _scope('a'), changeStore: otherQueue);
    final entered = Completer<void>();
    final release = Completer<void>();
    final snapshots = <Map<String, dynamic>>[];
    final first = store.update({
      'theme': 'dark',
      'media': {'allow_video': false},
    }, afterPersist: (snapshot) async {
      snapshots.add(snapshot);
      entered.complete();
      await release.future.timeout(_deadline);
      await queue.enqueue(_settingsChange(snapshot));
    });
    final firstCompleted = expectLater(first, completes);
    Future<void>? secondCompleted;
    try {
      await entered.future.timeout(_deadline);
      secondCompleted = expectLater(
          other.update({
            'language': 'en',
            'mediaSettings': {'maxVideoSize': 80},
          }, afterPersist: (snapshot) async {
            snapshots.add(snapshot);
            await otherQueue.enqueue(_settingsChange(snapshot));
          }),
          completes);
    } finally {
      release.complete();
      await Future.wait([
        firstCompleted,
        if (secondCompleted != null) secondCompleted,
      ]).timeout(_deadline);
    }

    final expected = {
      'theme': 'dark',
      'language': 'en',
      'media': {
        'max_avatar_size': 3,
        'allow_video': false,
        'max_video_size': 80,
      },
    };
    expect(snapshots, hasLength(2));
    expect(snapshots.first.containsKey('language'), isFalse);
    expect(snapshots.last, expected);
    expect(await store.read(), expected);
    expect((await queue.listPending()).last.data, expected);
    final committed = await _snapshot(database);
    await reopen();
    expect(await _snapshot(database), committed);
    expect(await store.read(), expected);
  });

  test(
      'pull waits for local enqueue, defers all fields, then merges when clean',
      () async {
    await store.update(_initial);
    await queue.enqueue(_unrelated());
    final entered = Completer<void>();
    final release = Completer<void>();
    final local = {..._initial, 'theme': 'dark'};
    final remote = <String, dynamic>{
      'theme': 'system',
      'language': 'en',
      'media': {'max_video_size': 50},
    };
    final writing =
        store.update({'theme': 'dark'}, afterPersist: (snapshot) async {
      entered.complete();
      await release.future.timeout(_deadline);
      await queue.enqueue(_settingsChange(snapshot, key: 'theme'));
    });
    final saved = expectLater(writing, completion(local));
    Future<void>? pulled;
    try {
      await entered.future.timeout(_deadline);
      pulled = expectLater(
          store.applyRemote(remote,
              changeStore: queue, updatedAt: _remoteVersion),
          completion(isFalse));
    } finally {
      release.complete();
      await Future.wait([saved, if (pulled != null) pulled]).timeout(_deadline);
    }

    expect(await store.read(), local);
    final pending = await queue.listPending();
    expect(pending.last.entityId, 'theme');
    expect(pending.last.data, local);
    final deferred = await _snapshot(database);
    expect(
        await store.applyRemote(remote,
            changeStore: queue, updatedAt: _remoteVersion),
        isFalse);
    expect(await _snapshot(database), deferred);
    await reopen();
    expect(await _snapshot(database), deferred);

    await queue.reconcilePush(
        submitted: [pending.last],
        acknowledgedLocalIds: {pending.last.localId},
        acknowledgedVersions: {pending.last.localId: pending.last.updatedAt});
    expect(
        await store.applyRemote(remote,
            changeStore: queue, updatedAt: _remoteVersion),
        isTrue);
    final expected = {
      ...local,
      ...remote,
      'media': {
        ...(_initial['media'] as Map<String, dynamic>),
        'max_video_size': 50,
      },
    };
    expect(await store.read(), expected);
    expect((await queue.listPending()).single.toJson(), _unrelated().toJson());
    await reopen();
    expect(await store.read(), expected);
  });

  test('native pull without a version rejects without changing durable state',
      () async {
    await store.update(_initial);
    final before = await _snapshot(database);

    await expectLater(
        () => store.applyRemote({'theme': 'dark'}, changeStore: queue),
        throwsFormatException);

    expect(await _snapshot(database), before);
    await reopen();
    expect(await _snapshot(database), before);
  });

  test('stale pull after local acknowledgement is consumed without overwrite',
      () async {
    // Retain the old response while a newer local save and acknowledgement run.
    final oldResponse = Map<String, dynamic>.from(_initial);
    expect(
        await store.applyRemote(oldResponse,
            changeStore: queue, updatedAt: _remoteVersion),
        isTrue);
    final saved = await saveWithQueue({'theme': 'dark'});
    final version = saved.updatedAt.microsecondsSinceEpoch;
    expect(version, _remoteVersion.microsecondsSinceEpoch + 1);
    expect((await queue.listPending()).single.toJson(), saved.toJson());
    final pendingState = await _snapshot(database);
    expect(
        await store.applyRemote(oldResponse,
            changeStore: queue, updatedAt: _remoteVersion),
        isFalse);
    expect(await _snapshot(database), pendingState);

    await queue.reconcilePush(
        submitted: [saved],
        acknowledgedLocalIds: {saved.localId},
        acknowledgedVersions: {saved.localId: saved.updatedAt});
    expect(await queue.listPending(), isEmpty);
    final acknowledged = await _snapshot(database);
    await reopen();
    expect(await _settingsVersion(database), version);
    expect(await _snapshot(database), acknowledged);

    expect(
        await store.applyRemote(oldResponse,
            changeStore: queue, updatedAt: _remoteVersion),
        isTrue);

    expect(await store.read(), {..._initial, 'theme': 'dark'});
    expect(await _snapshot(database), acknowledged);
    expect(await queue.listPending(), isEmpty);
    await reopen();
    expect(await _snapshot(database), acknowledged);
    expect(await _settingsVersion(database), version);
  });

  test('equal-version replay is unchanged and compatible defaults fill gaps',
      () async {
    final saved = await saveWithQueue(_initial);
    await queue.reconcilePush(
        submitted: [saved],
        acknowledgedLocalIds: {saved.localId},
        acknowledgedVersions: {saved.localId: saved.updatedAt});
    final before = await _snapshot(database);

    expect(
        await store.applyRemote(saved.data!,
            changeStore: queue, updatedAt: saved.updatedAt),
        isTrue);
    expect(await _snapshot(database), before);
    expect(
        await store.applyRemote({
          'themeMode': 'light',
          'mediaSettings': {'allowVideo': true},
        }, changeStore: queue, updatedAt: saved.updatedAt),
        isTrue);
    expect(await _snapshot(database), before);

    expect(
        await store.applyRemote({
          'language': 'zh-CN',
          'media': {'max_video_size': 50},
        }, changeStore: queue, updatedAt: saved.updatedAt),
        isTrue);
    final expected = {
      ..._initial,
      'language': 'zh-CN',
      'media': {
        ...(_initial['media'] as Map<String, dynamic>),
        'max_video_size': 50,
      },
    };
    expect(await store.read(), expected);
    expect(await _settingsVersion(database),
        saved.updatedAt.microsecondsSinceEpoch);
    expect(await queue.listPending(), isEmpty);
    final compatible = await _snapshot(database);
    await reopen();
    expect(await _snapshot(database), compatible);
    expect(await store.read(), expected);
  });

  test(
      'equal-version scalar and nested conflicts preserve settings and version',
      () async {
    final saved = await saveWithQueue(_initial);
    await queue.reconcilePush(
        submitted: [saved],
        acknowledgedLocalIds: {saved.localId},
        acknowledgedVersions: {saved.localId: saved.updatedAt});
    final before = await _snapshot(database);

    for (final patch in <Map<String, dynamic>>[
      {'theme': 'dark'},
      {
        'media': {'allow_video': false},
      },
    ]) {
      await expectLater(
          () => store.applyRemote(patch,
              changeStore: queue, updatedAt: saved.updatedAt),
          throwsStateError);
      expect(await _snapshot(database), before);
    }

    await reopen();
    expect(await _snapshot(database), before);
    expect(await _settingsVersion(database),
        saved.updatedAt.microsecondsSinceEpoch);
  });

  test(
      'local versions exceed persisted and every pending version across reopen',
      () async {
    expect(
        await store.applyRemote(_initial,
            changeStore: queue, updatedAt: _remoteVersion),
        isTrue);
    expect(await _settingsVersion(database),
        _remoteVersion.microsecondsSinceEpoch);
    await reopen();
    expect(await _settingsVersion(database),
        _remoteVersion.microsecondsSinceEpoch);

    final highest = _remoteVersion.add(const Duration(days: 1));
    final highPending = _settingsChange({'theme': 'light'}, key: 'theme')
        .copyWith(updatedAt: highest);
    final lowerPending = _settingsChange({'language': 'en'}, key: 'language')
        .copyWith(updatedAt: _remoteVersion.add(const Duration(hours: 1)));
    // Highest is deliberately not last; the entire settings queue matters.
    await queue.replaceAll([highPending, lowerPending]);
    final first = await saveWithQueue({'theme': 'dark'});
    final firstVersion = highest.microsecondsSinceEpoch + 1;
    expect(first.updatedAt.microsecondsSinceEpoch, firstVersion);
    expect(await _settingsVersion(database), firstVersion);
    await reopen();
    expect(await _settingsVersion(database), firstVersion);

    final second = await saveWithQueue({'language': 'en'});
    expect(second.updatedAt.microsecondsSinceEpoch, firstVersion + 1);
    expect(await _settingsVersion(database), firstVersion + 1);
    expect((await queue.listPending()).map((change) => change.toJson()),
        [highPending.toJson(), lowerPending.toJson(), second.toJson()]);
    final committed = await _snapshot(database);
    await reopen();
    expect(await _snapshot(database), committed);
    expect(await _settingsVersion(database), firstVersion + 1);
  });

  test('acknowledgement corrects a fast clock and later remote edits apply',
      () async {
    final fastClock = DateTime.now().toUtc().add(const Duration(days: 30));
    store = DriftAccountSettingsStore(database,
        scope: scope, changeStore: queue, now: () => fastClock);
    final saved = await saveWithQueue({'theme': 'dark'});
    expect(saved.updatedAt, fastClock);
    final accepted = DateTime.now().toUtc();
    await queue.reconcilePush(
        submitted: [saved],
        acknowledgedLocalIds: {saved.localId},
        acknowledgedVersions: {saved.localId: accepted});
    expect(await queue.listPending(), isEmpty);
    await reopen();
    expect(await _settingsVersion(database), accepted.microsecondsSinceEpoch);
    expect(await store.read(), {'theme': 'dark'});
    expect(
        await store.applyRemote({'theme': 'light'},
            changeStore: queue,
            updatedAt: accepted.add(const Duration(microseconds: 1))),
        isTrue);
    expect(await store.read(), {'theme': 'light'});
  });

  test('old acknowledgement cannot lower the version of a newer local save',
      () async {
    final old = await saveWithQueue({'theme': 'dark'});
    final current = await saveWithQueue({'theme': 'light'});
    final before = await _snapshot(database);
    await queue.reconcilePush(submitted: [
      old
    ], acknowledgedLocalIds: {
      old.localId
    }, acknowledgedVersions: {
      old.localId: old.updatedAt.subtract(const Duration(days: 1))
    });
    expect(await _snapshot(database), before);
    expect((await queue.listPending()).single.localId, current.localId);
  });

  test(
      'settings receipt missing a server version preserves the document and outbox',
      () async {
    final saved = await saveWithQueue({'theme': 'dark'});
    final before = await _snapshot(database);
    await expectLater(
        queue.reconcilePush(
            submitted: [saved], acknowledgedLocalIds: {saved.localId}),
        throwsFormatException);
    expect(await _snapshot(database), before);
    await reopen();
    expect(await _snapshot(database), before);
  });

  test('dequeue failure rolls back the server version correction', () async {
    final saved = await saveWithQueue({'theme': 'dark'});
    final before = await _snapshot(database);
    await database.customStatement('''
      CREATE TRIGGER reject_settings_ack BEFORE DELETE ON sync_outbox_rows
      BEGIN SELECT RAISE(ABORT, 'controlled dequeue failure'); END
    ''');
    await expectLater(
        queue.reconcilePush(submitted: [
          saved
        ], acknowledgedLocalIds: {
          saved.localId
        }, acknowledgedVersions: {
          saved.localId: saved.updatedAt.subtract(const Duration(hours: 1))
        }),
        throwsA(isA<SqliteException>()));
    expect(await _snapshot(database), before);
    await reopen();
    expect(await _snapshot(database), before);
  });

  for (final mismatch in ['scope', 'database']) {
    test('constructor queue with wrong $mismatch rejects without mutation',
        () async {
      await seed();
      final otherConnection = files.open(scope);
      final before = await _snapshot(database);
      final wrongQueue = DriftSyncChangeStore(
          mismatch == 'database' ? otherConnection : database,
          scope: mismatch == 'scope' ? _scope('b') : scope);

      await expectLater(() async {
        final invalid = DriftAccountSettingsStore(database,
            scope: scope, changeStore: wrongQueue);
        await invalid.update({'theme': 'dark'});
      }, throwsStateError);

      expect(await _snapshot(database), before);
      expect(await _snapshot(otherConnection), before);
    });
  }

  test('pull rejects preference, wrong-scope and other-connection queues',
      () async {
    await store.update(_initial);
    final before = await _snapshot(database);
    final otherConnection = files.open(scope);
    final preferences = await _preferences();
    final wrongQueues = <SyncChangeStore>[
      SyncChangeStore.scoped(scope),
      DriftSyncChangeStore(database, scope: _scope('b')),
      DriftSyncChangeStore(otherConnection, scope: scope),
    ];
    for (final wrong in wrongQueues) {
      await expectLater(
          () => store.applyRemote({'theme': 'dark'},
              changeStore: wrong, updatedAt: _remoteVersion),
          throwsStateError);
      expect(await _snapshot(database), before);
    }
    expect(await _preferences(), preferences);
  });

  test('persisted settings namespace rejects reassignment with empty queue',
      () async {
    await store.update(_initial);
    // Isolate the settings marker guard from the outbox marker guard.
    await database.delete(database.syncOutboxStates).go();
    final before = await _snapshot(database);
    final otherScope = _scope('b');
    final otherQueue = DriftSyncChangeStore(database, scope: otherScope);
    final other = DriftAccountSettingsStore(database,
        scope: otherScope, changeStore: otherQueue);

    await expectLater(() => other.read(), throwsStateError);
    await expectLater(() => other.update({'theme': 'dark'}), throwsStateError);
    await expectLater(
        () => other.applyRemote({'theme': 'dark'},
            changeStore: otherQueue, updatedAt: _remoteVersion),
        throwsStateError);

    expect(await _snapshot(database), before);
    await reopen();
    expect(await _snapshot(database), before);
    expect(await store.read(), _initial);
  });

  test('foreign outbox namespace prevents first settings import', () async {
    await DriftSyncChangeStore(database, scope: _scope('b')).listPending();
    final before = await _snapshot(database);

    await expectLater(() => store.read(), throwsStateError);
    await expectLater(() => store.update({'theme': 'dark'}), throwsStateError);

    expect(await _snapshot(database), before);
    expect(await database.select(database.accountSettingsRows).get(), isEmpty);
  });

  test('session switch after enqueue rolls back A and leaves B unchanged',
      () async {
    await seed();
    final otherScope = _scope('b');
    final otherDatabase = files.open(otherScope);
    final otherQueue = DriftSyncChangeStore(otherDatabase, scope: otherScope);
    final other = DriftAccountSettingsStore(otherDatabase,
        scope: otherScope, changeStore: otherQueue);
    await other.update({'language': 'zh-CN'}, afterPersist: (snapshot) async {
      await otherQueue.enqueue(_settingsChange(snapshot));
    });
    final before = await _snapshot(database);
    final beforeB = await _snapshot(otherDatabase);
    final preferences = await _preferences();
    var current = true;

    await expectLater(
        store.update({'theme': 'dark'},
            isCurrentSession: () => current,
            afterPersist: (snapshot) async {
              await queue.enqueue(_settingsChange(snapshot));
              current = false;
            }),
        throwsStateError);

    expect(await _snapshot(database), before);
    expect(await _snapshot(otherDatabase), beforeB);
    var callbackReached = false;
    await expectLater(
        store.update({'language': 'en'},
            isCurrentSession: () => current,
            afterPersist: (_) async {
              callbackReached = true;
            }),
        throwsStateError);
    expect(callbackReached, isFalse);
    await expectLater(
        () => store.read(isCurrentSession: () => current), throwsStateError);
    await expectLater(
        () => store.applyRemote({'theme': 'dark'},
            changeStore: queue,
            updatedAt: _remoteVersion,
            isCurrentSession: () => current),
        throwsStateError);
    await reopen();
    expect(await _snapshot(database), before);
    await files.close(otherDatabase);
    expect(await _snapshot(files.open(otherScope)), beforeB);
    expect(await _preferences(), preferences);
  });
}

AccountStorageScope _scope(String user) =>
    AccountStorageScope.account(backendUrl: _backend, userId: user);

PendingSyncChange _settingsChange(Map<String, dynamic> snapshot,
        {String key = 'snapshot'}) =>
    settingsSyncChange(key: key, data: snapshot, deviceId: 'native-a');

PendingSyncChange _unrelated() => PendingSyncChange(
      localId: 'unrelated-local',
      entityType: 'event',
      entityId: 'unrelated-event',
      action: 'update',
      data: const {'description': 'Keep pending'},
      updatedAt: DateTime.utc(2026, 11, 5, 1, 2, 3, 456, 789),
      retryCount: 2,
      lastError: 'offline',
    );

Future<void> _expectSettingsRow(AppDatabase database, AccountStorageScope scope,
    Map<String, dynamic> expected,
    {String? legacy}) async {
  final rows = await database.select(database.accountSettingsRows).get();
  expect(rows, hasLength(1));
  expect(rows.single.id, 1);
  expect(rows.single.namespace, scope.namespace);
  expect(jsonDecode(rows.single.snapshotJson), expected);
  expect(rows.single.legacyJson, legacy);
}

Future<int> _settingsVersion(AppDatabase database) async =>
    (await database.select(database.accountSettingsRows).getSingle())
        .versionMicros!;

Future<Map<String, Object>> _snapshot(AppDatabase database) async => {
      'settings': [
        for (final row
            in await database.select(database.accountSettingsRows).get())
          row.toJson(),
      ],
      'outbox': [
        for (final row in await (database.select(database.syncOutboxRows)
              ..orderBy([(row) => OrderingTerm.asc(row.sequence)]))
            .get())
          row.toJson(),
      ],
      'markers': [
        for (final row
            in await database.select(database.syncOutboxStates).get())
          row.toJson(),
      ],
    };

Future<Map<String, Object?>> _preferences() async {
  final prefs = await SharedPreferences.getInstance();
  return {for (final key in prefs.getKeys()) key: prefs.get(key)};
}

class _DatabaseFiles {
  _DatabaseFiles(this.directory);
  final Directory directory;
  final Set<AppDatabase> _open = {};

  AppDatabase open(AccountStorageScope scope) {
    final database = AppDatabase(
        NativeDatabase(File('${directory.path}/${scope.databaseFileName}')));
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
