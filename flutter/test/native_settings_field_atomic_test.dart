import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/sync_change.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/drift_account_settings_store.dart';
import 'package:haypet_mobile/services/drift_sync_change_store.dart';
import 'package:haypet_mobile/services/settings_field_protocol.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _backend = 'https://settings-field-atomic.test/api/v1';
AccountStorageScope _scope() =>
    AccountStorageScope.account(backendUrl: _backend, userId: 'a');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  late File file;
  late AppDatabase db;
  late DriftSyncChangeStore queue;
  late DriftAccountSettingsStore store;
  void connect() {
    db = AppDatabase(NativeDatabase(file));
    queue = DriftSyncChangeStore(db, scope: _scope());
    store = DriftAccountSettingsStore(db, scope: _scope(), changeStore: queue);
  }

  Future<void> reopen() async {
    await db.close();
    connect();
  }

  Future<Map<String, dynamic>> durable() async => {
        'settings':
            (await db.select(db.accountSettingsRows).getSingle()).toJson(),
        'queue': (await queue.listPending()).map((e) => e.toJson()).toList(),
        'marker': (await db.select(db.syncOutboxStates).getSingle()).toJson(),
      };
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    directory = await Directory.systemTemp.createTemp('haypet-field-settings-');
    file = File('${directory.path}/settings.sqlite');
    connect();
    await store.read();
  });
  tearDown(() async {
    await db.close();
    await directory.delete(recursive: true);
  });

  test('multi-media save and queue rollback on second real INSERT failure',
      () async {
    await store.saveFields({'theme': 'dark'}, changeStore: queue);
    final before = await durable();
    await db.customStatement(
        '''CREATE TRIGGER fail_second_leaf BEFORE INSERT ON sync_outbox_rows
      WHEN NEW.entity_id = 'media.allow_video'
      BEGIN SELECT RAISE(ABORT, 'controlled outbox failure'); END''');
    await expectLater(
        store.saveFields({
          'media': {'max_video_size': 80, 'allow_video': false}
        }, changeStore: queue),
        throwsA(isA<SqliteException>()));
    expect(await durable(), before);
    await reopen();
    expect(await durable(), before);
  });

  test('ack metadata and dequeue roll back together on real DELETE failure',
      () async {
    await store.saveFields({'theme': 'dark'}, changeStore: queue);
    final item = (await queue.listPending()).single;
    final before = await durable();
    await db.customStatement(
        '''CREATE TRIGGER fail_ack BEFORE DELETE ON sync_outbox_rows
      BEGIN SELECT RAISE(ABORT, 'controlled ack failure'); END''');
    await expectLater(
        queue.reconcileSettingsPush(submitted: [
          item
        ], receipts: {
          item.localId: SettingsFieldReceipt(
              SettingsFieldVersion(5, DateTime.utc(2026, 11, 5)), {'theme'})
        }, acknowledgedLocalIds: {
          item.localId
        }, acknowledgedVersions: {
          item.localId: DateTime.utc(2026, 11, 5)
        }, retryErrors: {}),
        throwsA(isA<SqliteException>()));
    expect(await durable(), before);
    await reopen();
    expect(await durable(), before);
  });

  test('observed server clock while pending survives file reopen', () async {
    await store.saveFields({'theme': 'dark'}, changeStore: queue);
    final observed = DateTime.now().toUtc().add(const Duration(seconds: 5));
    await store.applyFieldSnapshot({
      'protocol_version': 2,
      'settings': settingsPatch({...settingsDefaults, 'theme': 'light'}),
      'field_versions': {
        'theme': {'revision': 20, 'updated_at': observed.toIso8601String()}
      }
    }, changeStore: queue);
    await reopen();
    expect((await store.read())['theme'], 'dark');
    await store.saveFields({'theme': 'system'}, changeStore: queue);
    expect(
        (await queue.listPending()).single.updatedAt.isAfter(observed), isTrue);
  });

  test(
      'v14 upgrade adds nullable metadata and preserves rows, raw import and outbox',
      () async {
    const raw = '{ "theme": "dark", "media": {"allowed_formats": ["png"]} }';
    await (db.update(db.accountSettingsRows)..where((r) => r.id.equals(1)))
        .write(const AccountSettingsRowsCompanion(
            snapshotJson: Value('{"theme":"dark"}'),
            legacyJson: Value(raw),
            versionMicros: Value(1234567)));
    final item = PendingSyncChange(
        localId: 'old',
        entityType: 'settings',
        entityId: 'snapshot',
        action: 'update',
        updatedAt: DateTime.utc(2026, 11, 1),
        data: jsonDecode(raw) as Map<String, dynamic>);
    await queue.enqueue(item);
    await db.into(db.petRows).insert(PetRowsCompanion.insert(
        id: 'pet',
        name: '保留档案',
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026)));
    final pet = (await db.select(db.petRows).getSingle()).toJson();
    await db.customStatement(
        'ALTER TABLE account_settings_rows DROP COLUMN field_versions_json');
    await db.customStatement('DROP TABLE native_media_rows');
    await db.customStatement('DROP TABLE native_media_states');
    await db.customStatement('ALTER TABLE pet_rows DROP COLUMN acquisition_price');
    await db.customStatement('ALTER TABLE pet_rows DROP COLUMN profile_field_order_json');
    await db.customStatement('ALTER TABLE pet_rows DROP COLUMN hidden_profile_fields_json');
    await db.customStatement('ALTER TABLE pet_rows DROP COLUMN custom_profile_fields_json');
    await db.customStatement('PRAGMA user_version = 14');
    await reopen();
    final row = await db.select(db.accountSettingsRows).getSingle();
    expect(row.fieldVersionsJson, isNull);
    expect(row.legacyJson, raw);
    expect(row.versionMicros, 1234567);
    expect(await store.read(), {'theme': 'dark'});
    expect((await queue.listPending()).single.toJson(), item.toJson());
    expect((await db.select(db.petRows).getSingle()).toJson(), pet);
    expect(
        (await db.customSelect('PRAGMA user_version').getSingle())
            .read<int>('user_version'),
        19);
    await reopen();
    expect((await queue.listPending()).single.toJson(), item.toJson());
  });

  test('legacy timestamp survives reopen and protects only preexisting leaves',
      () async {
    final stamp = DateTime.now().toUtc().add(const Duration(days: 1));
    await (db.update(db.accountSettingsRows)..where((r) => r.id.equals(1)))
        .write(AccountSettingsRowsCompanion(
            snapshotJson: const Value('{"theme":"dark"}'),
            versionMicros: Value(stamp.microsecondsSinceEpoch),
            fieldVersionsJson: const Value(null)));
    await reopen();
    final old = stamp.subtract(const Duration(microseconds: 1));
    await store.applyFieldSnapshot({
      'protocol_version': 2,
      'settings': settingsPatch({...settingsDefaults, 'theme': 'light'}),
      'field_versions': {
        'theme': {'revision': 1, 'updated_at': old.toIso8601String()}
      }
    }, changeStore: queue);
    expect((await store.read())['theme'], 'dark');
    expect(await store.readFieldVersions(), isEmpty,
        reason: 'A timestamp-only legacy row is not a server revision');
    await store.saveFields({'weight_unit': 'kg'}, changeStore: queue);
    expect(
        (await queue.listPending()).single.updatedAt.isBefore(stamp), isTrue);
    await reopen();
    await store.saveFields({'theme': 'system'}, changeStore: queue);
    expect(
        (await queue.listPending())
            .singleWhere((item) => item.entityId == 'theme')
            .updatedAt
            .isAfter(stamp),
        isTrue);
  });

  test('committed per-field revisions survive reopen and reject stale pulls',
      () async {
    await store.applySettingsChange(_pull('theme', 'dark', 9),
        changeStore: queue);
    await store.saveFields({'language': 'en'}, changeStore: queue);
    final before = await durable();
    await reopen();
    expect(await durable(), before);
    await store.applySettingsChange(_pull('theme', 'light', 8),
        changeStore: queue);
    expect((await store.read())['theme'], 'dark');
    expect((await queue.listPending()).single.entityId, 'language');
  });

  test('session cancellation after first media enqueue rolls back all leaves',
      () async {
    var current = true;
    final controlled = _CheckpointQueue(db, _scope(), () async {
      current = false;
    });
    final settings =
        DriftAccountSettingsStore(db, scope: _scope(), changeStore: controlled);
    final before = await durable();
    await expectLater(
        settings.saveFields({
          'media': {'max_video_size': 80, 'allow_video': false}
        }, changeStore: controlled, isCurrentSession: () => current),
        throwsStateError);
    expect(await durable(), before);
    await reopen();
    expect(await durable(), before);
  });

  for (final afterCommit in [false, true]) {
    test(
        'abrupt isolate termination retains complete transaction, committed=$afterCommit',
        () async {
      final before = await durable();
      await db.close();
      final signal = ReceivePort();
      final exited = ReceivePort();
      final exitFuture = exited.first;
      final worker = await Isolate.spawn(_saveWorker,
          (path: file.path, afterCommit: afterCommit, signal: signal.sendPort),
          onExit: exited.sendPort, onError: signal.sendPort);
      try {
        expect(await signal.first.timeout(const Duration(seconds: 10)),
            'checkpoint');
      } finally {
        worker.kill(priority: Isolate.immediate);
        await exitFuture.timeout(const Duration(seconds: 10));
        signal.close();
        exited.close();
        connect();
      }
      if (afterCommit) {
        expect(await store.read(), {
          'media': {'max_video_size': 80, 'allow_video': false}
        });
        expect((await queue.listPending()).map((e) => e.entityId),
            ['media.max_video_size', 'media.allow_video']);
      } else {
        expect(await durable(), before);
      }
    });
  }
}

Map<String, dynamic> _pull(String leaf, dynamic value, int revision) => {
      'entity_type': 'settings',
      'entity_id': leaf,
      'action': 'update',
      'change_id': revision,
      'updated_at': '2026-11-05T08:00:00Z',
      'data': {
        'protocol_version': 2,
        'settings': settingsPatch({leaf: value})
      },
    };

class _CheckpointQueue extends DriftSyncChangeStore {
  _CheckpointQueue(super.database, AccountStorageScope scope, this.checkpoint)
      : super(scope: scope);
  final Future<void> Function() checkpoint;
  @override
  Future<void> enqueueSettingsFields(List<PendingSyncChange> changes,
      {bool Function()? isCurrentSession}) async {
    for (var i = 0; i < changes.length; i++) {
      await enqueue(changes[i], isCurrentSession: isCurrentSession);
      if (i == 0) await checkpoint();
    }
  }
}

Future<void> _saveWorker(
    ({String path, bool afterCommit, SendPort signal}) request) async {
  final database = AppDatabase(NativeDatabase(File(request.path)));
  Future<void> pause() async {
    request.signal.send('checkpoint');
    await Completer<void>().future;
  }

  final queue = _CheckpointQueue(database, _scope(), () async {
    if (!request.afterCommit) await pause();
  });
  final store =
      DriftAccountSettingsStore(database, scope: _scope(), changeStore: queue);
  await store.saveFields({
    'media': {'max_video_size': 80, 'allow_video': false}
  }, changeStore: queue);
  if (request.afterCommit) await pause();
}
