import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/models/sync_change.dart';
import 'package:haypet_mobile/services/account_settings_store.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/sync_change_store.dart';
// Import the Web implementation directly, even when the runner uses the VM.
import 'package:haypet_mobile/services/sync_pull_applier_stub.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

const _backend = 'https://settings.example/api/v1';
const _legacy = <String, Object>{
  'auth_token': 'untouched-auth',
  'access_token': 'untouched-access',
  'weightUnit': 'lb',
  'dateFormat': 'MM/DD/YYYY',
  'theme': 'light',
  'language': 'zh-CN',
  'showSystemLogs': true,
  'media.maxVideoSize': 80,
  'sync.last_cursor': 7,
};

AccountStorageScope _account(String id, [String backend = _backend]) =>
    AccountStorageScope.account(backendUrl: backend, userId: id);
var _revision = 0;

Map<String, dynamic> _change(Object? data,
        {String id = 'snapshot', String action = 'update'}) =>
    {
      'entity_type': 'settings',
      'entity_id': id,
      'action': action,
      'change_id': ++_revision,
      'updated_at': '2026-11-05T08:00:00Z',
      'data': data,
    };

PendingSyncChange _pending(
        {String type = 'settings', String id = 'language'}) =>
    PendingSyncChange(
      localId: '$type-$id-local',
      entityType: type,
      entityId: id,
      action: 'update',
      data: const {'language': 'en'},
      updatedAt: DateTime.utc(2026, 11, 5),
    );

void main() {
  late AccountStorageScope scope;
  late AccountSettingsStore store;
  late SyncChangeStore queue;

  setUp(() {
    SharedPreferences.setMockInitialValues(_legacy);
    scope = _account('a');
    store = AccountSettingsStore(scope);
    queue = SyncChangeStore.scoped(scope);
  });

  SyncPullApplier applier({
    bool Function()? current,
    SyncChangeStore? changeStore,
    AccountSettingsStore? settingsStore,
  }) =>
      SyncPullApplier(
        settingsStore: settingsStore ?? store,
        changeStore: changeStore ?? queue,
        isCurrentSession: current,
      );

  test('create/update normalize every allowed field and merge media in A only',
      () async {
    final platform = _install(_legacy);
    final result = await applier().applyChanges([
      _change({
        'settings': {
          'weightUnit': 'kg',
          'dateFormat': 'DD/MM/YYYY',
          'themeMode': 'dark',
          'language': 'en',
          'showSystemLogs': false,
          'mediaSettings': {
            'maxAvatarSize': 3,
            'maxCoverSize': 4,
            'maxRecordPhotoSize': 6,
            'maxAlbumSize': 8,
            'maxVideoSize': 100,
            'allowVideo': false,
          },
        },
      }, action: 'create'),
      _change({
        'theme_mode': 'system',
        'media.max_cover_size': 5,
        'future_setting': {'enabled': true},
      }),
    ]);
    expect(result.applied, 2);
    expect(result.skipped, 0);
    expect(await AccountSettingsStore(scope).read(), {
      'weight_unit': 'kg',
      'date_format': 'DD/MM/YYYY',
      'theme': 'system',
      'language': 'en',
      'show_system_logs': false,
      'media': {
        'max_avatar_size': 3,
        'max_cover_size': 5,
        'max_record_photo_size': 6,
        'max_album_size': 8,
        'max_video_size': 100,
        'allow_video': false,
      },
    });
    expect(platform.writes, List.filled(2, 'flutter.${store.preferenceKey}'));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), {..._legacy.keys, store.preferenceKey});
    _expectLegacy(prefs);
    expect(await AccountSettingsStore(_account('b')).read(), isEmpty);
    expect(await queue.listPending(), isEmpty);
  });

  for (final invalidId in [null, '', ' ', 1]) {
    test('invalid settings identity $invalidId cannot acknowledge a page',
        () async {
      await expectLater(
          applier().applyChanges([
            {
              ..._change({'theme': 'dark'}),
              'entity_id': invalidId
            },
          ]),
          throwsFormatException);
      expect(await store.read(), isEmpty);
      expect(await queue.listPending(), isEmpty);
    });
  }

  final unknownPatches = <Map<String, dynamic>>[
    {},
    {'future_setting': true},
    {
      'settings': {'future_setting': null}
    },
    {
      'media': {'future_limit': 200}
    },
    {'media.future_limit': 200},
    {
      'settings': {'mediaSettings': <String, dynamic>{}}
    },
  ];
  for (var index = 0; index < unknownPatches.length; index++) {
    test('unknown-only patch $index is a repeatable skip without queue access',
        () async {
      final platform = _install(_legacy);
      final unavailableQueue = _UnavailableQueue(scope);
      for (var attempt = 0; attempt < 2; attempt++) {
        final result = await applier(changeStore: unavailableQueue)
            .applyChanges([_change(unknownPatches[index])]);
        expect(result.applied, 0);
        expect(result.skipped, 1);
      }
      expect(unavailableQueue.reads, 0);
      expect(platform.writes, isEmpty);
      expect(await platform.getAll(), _prefixed(_legacy));
    });
  }

  for (final includeKnown in [false, true]) {
    test(
        'malicious keys never target global/B preferences, known=$includeKnown',
        () async {
      final b = AccountSettingsStore(_account('b'));
      final initial = {
        ..._legacy,
        b.preferenceKey: jsonEncode({'theme': 'dark'}),
      };
      final platform = _install(initial);
      final result = await applier().applyChanges([
        _change({
          'auth_token': 'attack',
          'access_token': 'attack',
          'sync.last_cursor': 999,
          'sync.pending_changes.v1': '[]',
          scope.preferenceKey('pending_changes'): '[]',
          b.preferenceKey: '{"theme":"light"}',
          '__proto__': {'theme': 'light'},
          'settings': {
            'refresh_token': 'attack',
            b.preferenceKey: '{"theme":"light"}',
          },
          'media': {
            'auth_token': 'attack',
            'access_token': 'attack',
            if (includeKnown) 'allow_video': false,
          },
          if (includeKnown) 'theme': 'system',
        }, id: b.preferenceKey),
      ]);
      expect(result.applied, includeKnown ? 1 : 0);
      expect(result.skipped, includeKnown ? 0 : 1);
      final expected = <String, dynamic>{
        if (includeKnown) 'theme': 'system',
        if (includeKnown) 'media': {'allow_video': false},
      };
      expect(await store.read(), expected);
      expect(await b.read(), {'theme': 'dark'});
      expect(platform.writes,
          includeKnown ? ['flutter.${store.preferenceKey}'] : isEmpty);
      expect(
          await platform.getAll(),
          _prefixed({
            ...initial,
            if (includeKnown)
              store.preferenceKey: (await SharedPreferences.getInstance())
                  .getString(store.preferenceKey)!,
          }));
      _expectLegacy(await SharedPreferences.getInstance());
      expect(await queue.listPending(), isEmpty);
    });
  }

  final malformed = <Object?>[
    [],
    'not-an-object',
    {'weight_unit': 'stone'},
    {'dateFormat': 'invalid'},
    {'showSystemLogs': 'false'},
    {'mediaSettings': []},
    {
      'media': {'max_video_size': 101}
    },
    {'media.allowVideo': 'false'},
    {'settings': []},
    {
      'theme': 'light',
      'settings': {'themeMode': 'dark'}
    },
  ];
  for (var index = 0; index < malformed.length; index++) {
    test('malformed data/known field $index rejects without partial writes',
        () async {
      const prior = '{ "theme": "system" }';
      final initial = {..._legacy, store.preferenceKey: prior};
      final platform = _install(initial);
      final data = malformed[index];
      await expectLater(
        applier().applyChanges([
          _change(data is Map<String, dynamic>
              ? {'weightUnit': 'kg', ...data}
              : data),
        ]),
        throwsFormatException,
      );
      expect(platform.writes, isEmpty);
      expect(await platform.getAll(), _prefixed(initial));
      expect(
          (await SharedPreferences.getInstance())
              .getString(store.preferenceKey),
          prior);
    });
  }

  test('unrelated pending leaf does not block a settings page', () async {
    await store.update({'theme': 'dark', 'language': 'en'});
    final local = _pending();
    await queue.enqueue(local);
    final changes = [
      _change({'future_setting': true}),
      _change({'theme': 'light'}, id: 'theme'),
    ];
    // This models the applier's completion contract, not the provider cursor.
    var cursor = 7;
    Future<void> applyPage() async {
      final result = await applier().applyChanges(changes);
      expect(result.applied, 1);
      expect(result.skipped, 1);
      cursor = 9;
    }

    await applyPage();
    expect(cursor, 9);
    expect(await store.read(), {'theme': 'light', 'language': 'en'});
    expect((await queue.listPending()).single.toJson(), local.toJson());

    await queue.reconcilePush(
      submitted: [local],
      acknowledgedLocalIds: {local.localId},
    );
    await applyPage();
    expect(cursor, 9);
    expect(await store.read(), {'theme': 'light', 'language': 'en'});
    expect(await queue.listPending(), isEmpty);
    _expectLegacy(await SharedPreferences.getInstance());
  });

  test('pull waits for local persistence and its pending enqueue', () async {
    final started = Completer<void>();
    final release = Completer<void>();
    final saving = store.update({'theme': 'dark'}, afterPersist: (_) async {
      started.complete();
      await release.future;
      await queue.enqueue(_pending());
    });
    await started.future;
    final pulling = applier().applyChanges([
      _change({'theme': 'light'})
    ]);
    final completed = expectLater(pulling, completes);
    release.complete();
    await saving;
    await completed;
    expect(await store.read(), {'theme': 'light'});
    expect((await queue.listPending()).single.toJson(), _pending().toJson());
  });

  test('A ignores pending records and B settings; B keeps its pending snapshot',
      () async {
    final b = AccountSettingsStore(_account('b'));
    final queueB = SyncChangeStore.scoped(b.scope);
    await store.update({'theme': 'dark'});
    await b.update({'theme': 'system'});
    final record = _pending(type: 'event', id: 'event-a');
    final localB = _pending();
    await queue.enqueue(record);
    await queueB.enqueue(localB);
    final result = await applier().applyChanges([
      _change({'weight_unit': 'kg'}),
    ]);
    expect(result.applied, 1);
    expect(result.skipped, 0);
    await expectLater(
      applier(settingsStore: b, changeStore: queueB).applyChanges([
        _change({'theme': 'light'})
      ]),
      completes,
    );
    expect(await store.read(), {'theme': 'dark', 'weight_unit': 'kg'});
    expect(await b.read(), {'theme': 'light'});
    expect((await queue.listPending()).single.toJson(), record.toJson());
    expect((await queueB.listPending()).single.toJson(), localB.toJson());
    _expectLegacy(await SharedPreferences.getInstance());
  });

  test('new appliers reload only their account and backend settings', () async {
    final scopes = [
      scope,
      _account('b'),
      _account('a', 'https://other.example')
    ];
    for (var index = 0; index < scopes.length; index++) {
      final currentStore = AccountSettingsStore(scopes[index]);
      final currentQueue = SyncChangeStore.scoped(scopes[index]);
      final result = await applier(
        settingsStore: currentStore,
        changeStore: currentQueue,
      ).applyChanges([
        _change({
          'media': {'max_avatar_size': index + 1}
        }),
      ]);
      expect(result.applied, 1);
    }
    for (var index = 0; index < scopes.length; index++) {
      expect(await AccountSettingsStore(scopes[index]).read(), {
        'media': {'max_avatar_size': index + 1},
      });
    }
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), {
      ..._legacy.keys,
      for (final selected in scopes) selected.preferenceKey('settings'),
    });
    _expectLegacy(prefs);
  });

  final stalePages = <List<dynamic>>[
    [],
    [
      _change({'theme': 'light'})
    ],
    [
      _change({'future_setting': true})
    ],
    [
      {'entity_type': 'event'}
    ],
  ];
  for (var index = 0; index < stalePages.length; index++) {
    test('already stale session rejects page $index, including empty/skips',
        () async {
      final platform = _install(_legacy);
      await expectLater(
        applier(current: () => false).applyChanges(stalePages[index]),
        throwsStateError,
      );
      expect(platform.writes, isEmpty);
      expect(await platform.getAll(), _prefixed(_legacy));
    });
  }

  for (final succeeds in [false, true]) {
    test('session switch while queue read waits rejects, success=$succeeds',
        () async {
      final platform = _install(_legacy);
      final pausedQueue = _PausedQueue(scope);
      var current = true;
      final pulling = applier(
        current: () => current,
        changeStore: pausedQueue,
      ).applyChanges([
        _change({'theme': 'light'})
      ]);
      final rejected = expectLater(pulling, throwsStateError);
      await pausedQueue.started.future;
      current = false;
      if (succeeds) {
        pausedQueue.response.complete([]);
      } else {
        pausedQueue.response.completeError(StateError('Queue unavailable'));
      }
      await rejected;
      expect(platform.writes, isEmpty);
      expect(await platform.getAll(), _prefixed(_legacy));
    });
  }

  for (final outcome in ['success', 'false', 'throw']) {
    for (final prior in <String?>[null, '{ "theme": "system" }']) {
      test('late preference $outcome restores A ($prior) without touching B',
          () async {
        final initial = {
          ..._legacy,
          if (prior != null) store.preferenceKey: prior,
        };
        final platform = _install(initial);
        final started = Completer<void>();
        final release = Completer<void>();
        var current = true;
        var blocked = false;
        platform.onWrite = (key, value) async {
          if (!blocked && key == 'flutter.${store.preferenceKey}') {
            blocked = true;
            started.complete();
            await release.future;
            if (outcome == 'throw') throw StateError('Platform unavailable');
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
        final resultB = await applier(
          settingsStore: b,
          changeStore: SyncChangeStore.scoped(b.scope),
        ).applyChanges([
          _change({'theme': 'dark'})
        ]);
        final bBefore = (await SharedPreferences.getInstance()).getString(b.preferenceKey)!;
        release.complete();
        await rejected;
        expect(resultB.applied, 1);
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString(store.preferenceKey), prior);
        expect(await b.read(), {'theme': 'dark'});
        expect(
            await platform.getAll(),
            _prefixed({
              ...initial,
              b.preferenceKey: bBefore,
            }));
        _expectLegacy(prefs);
        expect(await queue.listPending(), isEmpty);
      });
    }
  }

  test('session is rechecked after store completion before reporting success',
      () async {
    var current = true;
    final switchingStore =
        _SwitchingSettingsStore(scope, () => current = false);
    await expectLater(
      applier(current: () => current, settingsStore: switchingStore)
          .applyChanges([
        _change({'theme': 'dark'}),
        _change({'language': 'en'}),
      ]),
      throwsStateError,
    );
    expect(await store.read(), {'theme': 'dark'});
    expect(await AccountSettingsStore(_account('b')).read(), isEmpty);
    _expectLegacy(await SharedPreferences.getInstance());
  });

  test('preference failure propagates with current session and restores A',
      () async {
    const prior = '{ "theme": "system" }';
    final initial = {..._legacy, store.preferenceKey: prior};
    final platform = _install(initial);
    var failed = false;
    platform.onWrite = (key, value) async {
      if (!failed && key == 'flutter.${store.preferenceKey}') {
        failed = true;
        return false;
      }
      return true;
    };
    await expectLater(
      applier(current: () => true).applyChanges([
        _change({'theme': 'light'})
      ]),
      throwsStateError,
    );
    expect(await platform.getAll(), _prefixed(initial));
    expect(
        (await SharedPreferences.getInstance()).getString(store.preferenceKey),
        prior);
  });

  test('unsupported changes skip; known settings require account injection',
      () async {
    final platform = _install(_legacy);
    const isolated = SyncPullApplier();
    final changes = <dynamic>[
      null,
      {'entity_type': 'event', 'action': 'update'},
      _change({'theme': 'dark'}, action: 'delete'),
      _change({'future_setting': true}),
    ];
    final result = await isolated.applyChanges(changes);
    expect(result.applied, 0);
    expect(result.skipped, changes.length);
    await expectLater(
      isolated.applyChanges([
        _change({'theme': 'light'})
      ]),
      throwsStateError,
    );
    for (final selected in [
      AccountStorageScope.visitor(backendUrl: _backend),
      AccountStorageScope.unverified(backendUrl: _backend),
    ]) {
      await expectLater(
        applier(
          settingsStore: AccountSettingsStore(selected),
          changeStore: SyncChangeStore.scoped(selected),
        ).applyChanges([
          _change({'theme': 'light'})
        ]),
        throwsStateError,
      );
    }
    expect(platform.writes, isEmpty);
    expect(await platform.getAll(), _prefixed(_legacy));
  });
}

void _expectLegacy(SharedPreferences prefs) {
  for (final entry in _legacy.entries) {
    expect(prefs.get(entry.key), entry.value, reason: entry.key);
  }
}

class _UnavailableQueue extends SyncChangeStore {
  _UnavailableQueue(super.scope) : super.scoped();
  var reads = 0;

  @override
  Future<List<PendingSyncChange>> listPending() async {
    reads++;
    throw StateError('Queue must not be read for unknown-only settings');
  }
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

class _SwitchingSettingsStore extends AccountSettingsStore {
  _SwitchingSettingsStore(super.scope, this.afterApply);
  final void Function() afterApply;

  @override
  Future<bool> applySettingsChange(
    Map<String, dynamic> change, {
    required SyncChangeStore changeStore,
    bool Function()? isCurrentSession,
  }) async {
    final result = await super.applySettingsChange(change,
        changeStore: changeStore, isCurrentSession: isCurrentSession);
    afterApply();
    return result;
  }
}

Map<String, Object> _prefixed(Map<String, Object> data) => {
      for (final entry in data.entries) 'flutter.${entry.key}': entry.value,
    };

_ControlledPreferences _install(Map<String, Object> data) {
  final platform = _ControlledPreferences(_prefixed(data));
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

  @override
  Future<bool> remove(String key) async {
    writes.add(key);
    await super.remove(key);
    return await onWrite?.call(key, null) ?? true;
  }
}
