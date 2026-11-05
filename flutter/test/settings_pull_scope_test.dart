import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/models/sync_change.dart';
import 'package:haypet_mobile/providers/account_storage_providers.dart';
import 'package:haypet_mobile/providers/database_providers.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/providers/sync_pull_applier_factory_io.dart';
import 'package:haypet_mobile/services/account_settings_store.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/sync_change_builder.dart';
import 'package:haypet_mobile/services/sync_change_store.dart';
import 'package:haypet_mobile/services/sync_pull_applier_io.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

const _backend = 'https://settings.example/api/v1';
const _legacy = <String, Object>{
  'auth_token': 'untouched-auth',
  'access_token': 'untouched-access',
  'weightUnit': 'lb',
  'theme': 'dark',
  'media.maxVideoSize': 80,
};
final _applierProvider = Provider<SyncPullApplier>(createSyncPullApplier);
var _revision = 0;

AccountStorageScope _account(String id) =>
    AccountStorageScope.account(backendUrl: _backend, userId: id);

Map<String, dynamic> _change(Map<String, dynamic> data,
        {String key = 'snapshot'}) =>
    {
      'entity_type': 'settings',
      'entity_id': key,
      'action': 'update',
      'change_id': ++_revision,
      'data': data,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };

void main() {
  late AppDatabase database;
  late AccountStorageScope scope;
  late AccountSettingsStore store;
  late SyncChangeStore queue;
  setUp(() {
    SharedPreferences.setMockInitialValues(_legacy);
    database = AppDatabase.memory();
    scope = _account('a');
    store = AccountSettingsStore(scope);
    queue = SyncChangeStore.scoped(scope);
  });
  tearDown(() => database.close());

  SyncPullApplier applier(
          {bool Function()? current, SyncChangeStore? changeStore}) =>
      SyncPullApplier(
          database: database,
          changeStore: changeStore ?? queue,
          settingsStore: store,
          isCurrentSession: current);

  test('pull maps allowlisted aliases and merges media without global writes',
      () async {
    await store.update({
      'date_format': 'DD/MM/YYYY',
      'theme': 'light',
      'media': {'max_avatar_size': 3, 'allow_video': false},
    });
    final result = await applier().applyChanges([
      _change({
        'auth_token': 'attack',
        'access_token': 'attack',
        'settings': {
          'weight_unit': 'kg',
          'showSystemLogs': false,
          'mediaSettings': {'maxVideoSize': 100, 'auth_token': 'attack'},
        },
      }),
      _change({
        'media': {'max_album_size': 5},
        'themeMode': 'system'
      }),
    ]);
    expect(result.applied, 2);
    expect(result.skipped, 0);
    expect(await store.read(), {
      'weight_unit': 'kg',
      'date_format': 'DD/MM/YYYY',
      'theme': 'system',
      'show_system_logs': false,
      'media': {
        'max_avatar_size': 3,
        'allow_video': false,
        'max_video_size': 100,
        'max_album_size': 5,
      },
    });
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), {..._legacy.keys, store.preferenceKey});
    for (final entry in _legacy.entries) {
      expect(prefs.get(entry.key), entry.value);
    }
    expect(await queue.listPending(), isEmpty);
  });

  for (final data in <Map<String, dynamic>>[
    {'weight_unit': 'stone'},
    {
      'media': {'max_video_size': -1}
    },
    {'showSystemLogs': 'false'},
    {'mediaSettings': []},
    {
      'theme': 'light',
      'settings': {'theme': 'dark'}
    },
  ]) {
    test('invalid known pull $data rejects entire settings entry', () async {
      await store.update({'theme': 'system', 'language': 'zh-CN'});
      final prefs = await SharedPreferences.getInstance();
      final prior = prefs.getString(store.preferenceKey);
      await expectLater(
          applier().applyChanges([
            _change({'language': 'en', ...data}),
          ]),
          throwsFormatException);
      expect(prefs.getString(store.preferenceKey), prior);
      expect(await queue.listPending(), isEmpty);
    });
  }

  test(
      'unknown keys and unscoped deletion retain preferences with only a marker',
      () async {
    final result = await applier().applyChanges([
      _change({'auth_token': 'attack', 'access_token': 'attack'}),
      {
        ..._change({'theme': 'light'}),
        'action': 'delete'
      },
    ]);
    expect(result.applied, 0);
    expect(result.skipped, 2);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), {..._legacy.keys, store.preferenceKey});
    for (final entry in _legacy.entries) {
      expect(prefs.get(entry.key), entry.value);
    }
    expect(await store.read(), isEmpty);
    expect(await store.readFieldVersions(), isEmpty);
    final saved = jsonDecode(prefs.getString(store.preferenceKey)!) as Map;
    final metadata = jsonDecode(saved['__field_sync'] as String) as Map;
    expect(metadata['legacy_deletes'], {'$_revision': <String>[]});
  });

  test('pending settings protect only their legacy scope', () async {
    await store.update({'theme': 'dark', 'language': 'en'});
    final local = settingsSyncChange(key: 'language', data: {'language': 'en'});
    await queue.enqueue(local);
    final result = await applier().applyChanges([
      _change({
        'theme': 'light',
        'media': {'allow_video': false}
      }, key: 'theme'),
    ]);
    expect(result.applied, 1);
    expect(result.skipped, 0);
    expect(await store.read(), {'theme': 'light', 'language': 'en'});
    expect((await queue.listPending()).single.toJson(), local.toJson());
  });

  test('pending record or another account settings does not block A settings',
      () async {
    final record = PendingSyncChange(
      localId: 'event-local',
      entityType: 'event',
      entityId: 'event-a',
      action: 'update',
      data: const {},
      updatedAt: DateTime.utc(2026, 11, 5),
    );
    await queue.enqueue(record);
    await SyncChangeStore.scoped(_account('b'))
        .enqueue(settingsSyncChange(key: 'theme', data: {'theme': 'dark'}));
    final result = await applier().applyChanges([
      _change({'theme': 'light'})
    ]);
    expect(result.applied, 1);
    expect(await store.read(), {'theme': 'light'});
    expect((await queue.listPending()).single.localId, record.localId);
    expect(await AccountSettingsStore(_account('b')).read(), isEmpty);
  });

  test('pull waits for local settings persistence and queue completion',
      () async {
    final started = Completer<void>();
    final release = Completer<void>();
    final saving =
        store.update({'theme': 'dark'}, afterPersist: (snapshot) async {
      started.complete();
      await release.future;
      await queue.enqueue(settingsSyncChange(key: 'theme', data: snapshot));
    });
    await started.future;
    final pulling = applier().applyChanges([
      _change({'theme': 'light'})
    ]);
    release.complete();
    await saving;
    final result = await pulling;
    expect(result.applied, 1);
    expect(result.skipped, 0);
    expect(await store.read(), {'theme': 'dark'});
    expect((await queue.listPending()).single.data, {'theme': 'dark'});
  });

  test('stale pull before entry is skipped without storage access', () async {
    final platform = _install(_legacy);
    final result = await applier(current: () => false).applyChanges([
      _change({'theme': 'light'})
    ]);
    expect(result.applied, 0);
    expect(result.skipped, 1);
    expect(platform.writes, isEmpty);
  });

  for (final outcome in ['success', 'failure']) {
    test('late pending read $outcome cannot persist after session switch',
        () async {
      final platform = _install(_legacy);
      final waiting = _PausedQueue(scope);
      var current = true;
      final pulling =
          applier(current: () => current, changeStore: waiting).applyChanges([
        _change({'theme': 'light'})
      ]);
      final rejected = expectLater(pulling, throwsStateError);
      await waiting.started.future;
      current = false;
      if (outcome == 'success') {
        waiting.response.complete([]);
      } else {
        waiting.response.completeError(StateError('Queue unavailable'));
      }
      await rejected;
      expect(platform.writes, isEmpty);
    });
  }

  for (final outcome in ['success', 'false', 'throw']) {
    test('late preference $outcome restores A only and never succeeds for B',
        () async {
      const prior = '{ "theme": "system" }';
      final platform = _install({..._legacy, store.preferenceKey: prior});
      final started = Completer<void>();
      final release = Completer<void>();
      var current = true;
      var blocked = false;
      platform.onWrite = (key, value) async {
        if (!blocked && key == 'flutter.${store.preferenceKey}') {
          blocked = true;
          started.complete();
          await release.future;
          if (outcome == 'throw') throw StateError('Platform failure');
          return outcome != 'false';
        }
        return true;
      };
      final pulling = applier(current: () => current).applyChanges([
        _change({'theme': 'light'})
      ]);
      final rejected = expectLater(pulling, throwsStateError);
      await started.future;
      current = false;
      final b = AccountSettingsStore(_account('b'));
      await b.update({'theme': 'dark'});
      release.complete();
      await rejected;
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(store.preferenceKey), prior);
      expect(
          (await platform.getAll())['flutter.${store.preferenceKey}'], prior);
      expect(await b.read(), {'theme': 'dark'});
      expect(await queue.listPending(), isEmpty);
    });
  }

  test('preference failure stays observable even without a session switch',
      () async {
    final platform = _install(_legacy);
    platform.onWrite = (key, value) async => false;
    await expectLater(
        applier().applyChanges([
          _change({'theme': 'light'})
        ]),
        throwsStateError);
    expect(
        (await SharedPreferences.getInstance()).getString(store.preferenceKey),
        isNull);
    expect(await queue.listPending(), isEmpty);
  });

  test('non-settings compatibility remains; settings without injection rejects',
      () async {
    final isolated = SyncPullApplier(database: database);
    expect((await isolated.applyChanges([])).applied, 0);
    await expectLater(
        isolated.applyChanges([
          _change({'theme': 'light'})
        ]),
        throwsStateError);
    expect(await store.read(), isEmpty);
  });

  test('production factory injects scoped settings and invalidates old session',
      () async {
    final otherDatabase = AppDatabase.memory();
    addTearDown(otherDatabase.close);
    final container = ProviderContainer(overrides: [
      apiBaseUrlProvider.overrideWithValue(_backend),
      databaseProvider.overrideWith((ref) =>
          ref.watch(accountStorageScopeProvider).userId == 'b'
              ? otherDatabase
              : database),
    ]);
    addTearDown(container.dispose);
    await container
        .read(sessionProvider.notifier)
        .setToken('a', verifiedUserId: 'a');
    final old = container.read(_applierProvider);
    final nativeStoreA = container.read(accountSettingsStoreProvider);
    expect(
        (await old.applyChanges([
          _change({'theme': 'light'})
        ]))
            .applied,
        1);
    await container
        .read(sessionProvider.notifier)
        .setToken('b', verifiedUserId: 'b');
    final current = container.read(_applierProvider);
    expect(current, isNot(same(old)));
    expect(
        (await old.applyChanges([
          _change({'theme': 'dark'})
        ]))
            .applied,
        0);
    expect(
        (await current.applyChanges([
          _change({'weightUnit': 'kg'})
        ]))
            .applied,
        1);
    expect(await nativeStoreA.read(), {'theme': 'light'});
    expect(await container.read(accountSettingsStoreProvider).read(),
        {'weight_unit': 'kg'});
    expect(await store.read(), isEmpty);
    expect(await AccountSettingsStore(_account('b')).read(), isEmpty);
  });

  test('factory guard rejects namespace-only changes before rebuilding applier',
      () async {
    final selectedScope = StateProvider((ref) => _account('a'));
    final container = ProviderContainer(overrides: [
      apiBaseUrlProvider.overrideWithValue(_backend),
      databaseProvider.overrideWithValue(database),
      accountStorageScopeProvider
          .overrideWith((ref) => ref.watch(selectedScope)),
    ]);
    addTearDown(container.dispose);
    await container
        .read(sessionProvider.notifier)
        .setToken('a', verifiedUserId: 'a');
    final old = container.read(_applierProvider);
    final capturedSession = container.read(sessionProvider);
    container.read(selectedScope.notifier).state = _account('b');
    expect(container.read(sessionProvider), same(capturedSession));
    expect(
        (await old.applyChanges([
          _change({'theme': 'dark'})
        ]))
            .applied,
        0);
    expect(await store.read(), isEmpty);
    expect(await AccountSettingsStore(_account('b')).read(), isEmpty);
    expect(await database.select(database.accountSettingsRows).get(), isEmpty);
  });
}

class _PausedQueue extends SyncChangeStore {
  _PausedQueue(super.scope) : super.scoped();
  final started = Completer<void>();
  final response = Completer<List<PendingSyncChange>>();
  @override
  Future<List<PendingSyncChange>> listPending() {
    started.complete();
    return response.future;
  }
}

_ControlledPreferences _install(Map<String, Object> data) {
  final platform = _ControlledPreferences({
    for (final entry in data.entries) 'flutter.${entry.key}': entry.value,
  });
  SharedPreferencesStorePlatform.instance = platform;
  return platform;
}

class _ControlledPreferences extends InMemorySharedPreferencesStore {
  _ControlledPreferences(super.data) : super.withData();
  final writes = <String>[];
  Future<bool> Function(String key, Object? value)? onWrite;
  @override
  Future<bool> setValue(String valueType, String key, Object value) async {
    writes.add(key);
    await super.setValue(valueType, key, value);
    return await onWrite?.call(key, value) ?? true;
  }
}
