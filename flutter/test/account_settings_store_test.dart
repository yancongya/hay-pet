import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/services/account_settings_store.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/sync_change_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

const _backend = 'https://settings.example/api/v1';
const _legacy = <String, Object>{
  'weightUnit': 'lb',
  'weight_unit': 'lb',
  'dateFormat': 'MM/DD/YYYY',
  'theme': 'dark',
  'language': 'en',
  'showSystemLogs': false,
  'media.maxVideoSize': 80,
  'auth_token': 'preserve-auth',
  'access_token': 'preserve-access',
};

AccountStorageScope _account(String user, [String backend = _backend]) =>
    AccountStorageScope.account(backendUrl: backend, userId: user);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(_legacy));

  test('A/B, visitor and backend use independent single JSON documents',
      () async {
    final scopes = [
      _account('a'),
      _account('b'),
      AccountStorageScope.visitor(backendUrl: _backend),
      _account('a', 'https://other.example/api/v1'),
    ];
    for (var index = 0; index < scopes.length; index++) {
      final store = AccountSettingsStore(scopes[index]);
      expect(await store.read(), isEmpty);
      await store.update({
        'media': {'max_avatar_size': index + 1},
      });
    }
    final prefs = await SharedPreferences.getInstance();
    for (var index = 0; index < scopes.length; index++) {
      final expected = {
        'media': {'max_avatar_size': index + 1},
      };
      expect(await AccountSettingsStore(scopes[index]).read(), expected);
      expect(
          jsonDecode(prefs.getString(scopes[index].preferenceKey('settings'))!),
          expected);
    }
    expect(prefs.getKeys(), {
      ..._legacy.keys,
      for (final scope in scopes) scope.preferenceKey('settings'),
    });
    for (final entry in _legacy.entries) {
      expect(prefs.get(entry.key), entry.value);
    }
  });

  test(
      'incoming aliases normalize to snake case; nested media merges partially',
      () async {
    final store = AccountSettingsStore(_account('a'));
    await store.update({
      'weightUnit': 'kg',
      'dateFormat': 'DD/MM/YYYY',
      'themeMode': 'dark',
      'language': 'en',
      'showSystemLogs': false,
      'mediaSettings': {
        'maxAvatarSize': 3,
        'maxCoverSize': 5,
        'maxRecordPhotoSize': 10,
        'maxAlbumSize': 10,
        'maxVideoSize': 80,
        'allowVideo': false,
      },
    });
    await store.update({
      'settings': {
        'media.maxVideoSize': 100,
        'media_settings': {'max_cover_size': 3},
      },
    });
    expect(await store.read(), {
      'weight_unit': 'kg',
      'date_format': 'DD/MM/YYYY',
      'theme': 'dark',
      'language': 'en',
      'show_system_logs': false,
      'media': {
        'max_avatar_size': 3,
        'max_cover_size': 3,
        'max_record_photo_size': 10,
        'max_album_size': 10,
        'max_video_size': 100,
        'allow_video': false,
      },
    });
  });

  test('unknown and malicious keys never become preferences or stored fields',
      () async {
    final platform = _install(_legacy);
    final store = AccountSettingsStore(_account('a'));
    expect(
        await store.update({
          'auth_token': 'attack',
          'access_token': 'attack',
          'settings': {'refresh_token': 'attack'},
          _account('b').preferenceKey('settings'): '{"theme":"dark"}',
        }),
        isEmpty);
    expect(platform.writes, isEmpty);
    await store.update({
      'theme': 'light',
      'settings': {'auth_token': 'attack'},
      'media': {'allow_video': true, 'access_token': 'attack'},
    });
    expect(await store.read(), {
      'theme': 'light',
      'media': {'allow_video': true},
    });
    expect(platform.writes, ['flutter.${store.preferenceKey}']);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('auth_token'), 'preserve-auth');
    expect(prefs.getString('access_token'), 'preserve-access');
  });

  final invalidPatches = <Map<String, dynamic>>[
    {'weight_unit': 'oz'},
    {'weightUnit': null},
    {'date_format': 'invalid'},
    {'theme': 1},
    {'language': 'unknown'},
    {'show_system_logs': 'false'},
    {'media': null},
    {'media': []},
    {
      'media': {'max_avatar_size': 0}
    },
    {
      'media': {'max_cover_size': 11}
    },
    {
      'media': {'max_record_photo_size': 1.5}
    },
    {
      'media': {'max_album_size': -1}
    },
    {
      'media': {'max_video_size': 101}
    },
    {
      'media': {'max_video_size': '50'}
    },
    {
      'media': {'allow_video': 1}
    },
    {'settings': []},
    {'weightUnit': 'g', 'weight_unit': 'kg'},
    {
      'theme': 'light',
      'settings': {'themeMode': 'dark'}
    },
    {
      'media.maxVideoSize': 80,
      'media': {'max_video_size': 50}
    },
  ];
  for (var index = 0; index < invalidPatches.length; index++) {
    test('invalid known patch $index rejects whole document before writing',
        () async {
      final store = AccountSettingsStore(_account('a'));
      final raw = jsonEncode({'theme': 'system'});
      final platform = _install({..._legacy, store.preferenceKey: raw});
      await expectLater(
          store.update({
            'date_format': 'DD/MM/YYYY',
            ...invalidPatches[index],
          }),
          throwsFormatException);
      expect(platform.writes, isEmpty);
      expect(
          (await SharedPreferences.getInstance())
              .getString(store.preferenceKey),
          raw);
    });
  }

  test('unverified reads defaults but rejects all writes; visitor cannot pull',
      () async {
    final platform = _install(_legacy);
    final unknown = AccountSettingsStore(
        AccountStorageScope.unverified(backendUrl: _backend));
    expect(await unknown.read(), isEmpty);
    await expectLater(unknown.update({'theme': 'dark'}), throwsStateError);
    await expectLater(unknown.update({}), throwsStateError);
    final visitorScope = AccountStorageScope.visitor(backendUrl: _backend);
    final visitor = AccountSettingsStore(visitorScope);
    await expectLater(
        visitor.applyRemote({'theme': 'dark'},
            changeStore: SyncChangeStore.scoped(visitorScope)),
        throwsStateError);
    expect(platform.writes, isEmpty);
    await visitor.update({'theme': 'light'});
    expect(await visitor.read(), {'theme': 'light'});
  });

  test('corrupt scoped storage is not silently overwritten by a patch',
      () async {
    final store = AccountSettingsStore(_account('a'));
    final platform = _install({store.preferenceKey: 'not-json'});
    await expectLater(store.read(), throwsFormatException);
    await expectLater(store.update({'theme': 'dark'}), throwsFormatException);
    expect(platform.writes, isEmpty);
  });

  for (final failure in ['false', 'throw']) {
    for (final prior in <String?>[null, '{ "theme": "light" }']) {
      test('$failure persistence restores exact previous JSON $prior',
          () async {
        final store = AccountSettingsStore(_account('a'));
        final initial = {
          ..._legacy,
          if (prior != null) store.preferenceKey: prior
        };
        final platform = _install(initial);
        var failed = false;
        platform.onWrite = (key, value) async {
          if (!failed && key == 'flutter.${store.preferenceKey}') {
            failed = true;
            if (failure == 'throw') throw StateError('Storage unavailable');
            return false;
          }
          return true;
        };
        var afterPersistCalled = false;
        await expectLater(
            store.update({'theme': 'dark'}, afterPersist: (_) async {
              afterPersistCalled = true;
            }),
            throwsStateError);
        expect(afterPersistCalled, isFalse);
        expect(
            (await SharedPreferences.getInstance())
                .getString(store.preferenceKey),
            prior);
        expect(await platform.getAll(), _prefixed(initial));
        await store.update({'theme': 'system'});
        expect(await store.read(), {'theme': 'system'});
      });
    }
  }

  test('stale write restores A before queued same-scope work; B is independent',
      () async {
    final a = AccountSettingsStore(_account('a'));
    final b = AccountSettingsStore(_account('b'));
    final platform = _install({a.preferenceKey: '{ "theme": "light" }'});
    final started = Completer<void>();
    final release = Completer<void>();
    var blocked = false;
    var current = true;
    platform.onWrite = (key, value) async {
      if (!blocked && key == 'flutter.${a.preferenceKey}') {
        blocked = true;
        started.complete();
        await release.future;
      }
      return true;
    };
    final first = a.update({'theme': 'dark'}, isCurrentSession: () => current);
    final rejected = expectLater(first, throwsStateError);
    await started.future;
    final queued =
        AccountSettingsStore(_account('a')).update({'language': 'en'});
    final staleRead = a.read(isCurrentSession: () => current);
    final readRejected = expectLater(staleRead, throwsStateError);
    current = false;
    await b.update({'theme': 'system'});
    release.complete();
    await rejected;
    expect(await queued, {'theme': 'light', 'language': 'en'});
    await readRejected;
    expect(await a.read(), {'theme': 'light', 'language': 'en'});
    expect(await b.read(), {'theme': 'system'});
  });

  test('already stale update performs no writes or completion callback',
      () async {
    final platform = _install(_legacy);
    var callback = false;
    await expectLater(
        AccountSettingsStore(_account('a')).update(
          {'theme': 'dark'},
          isCurrentSession: () => false,
          afterPersist: (_) async {
            callback = true;
          },
        ),
        throwsStateError);
    expect(platform.writes, isEmpty);
    expect(callback, isFalse);
  });

  test('same-scope partial writes serialize including their completion hooks',
      () async {
    final store = AccountSettingsStore(_account('a'));
    final started = Completer<void>();
    final release = Completer<void>();
    final snapshots = <Map<String, dynamic>>[];
    final first =
        store.update({'theme': 'dark'}, afterPersist: (snapshot) async {
      snapshots.add(snapshot);
      started.complete();
      await release.future;
    });
    await started.future;
    final second = AccountSettingsStore(_account('a')).update(
        {'language': 'en'},
        afterPersist: (snapshot) async => snapshots.add(snapshot));
    release.complete();
    await Future.wait([first, second]);
    expect(snapshots, [
      {'theme': 'dark'},
      {'theme': 'dark', 'language': 'en'},
    ]);
  });

  for (var zone = 0; zone < 2; zone++) {
    test('completed settings gate does not retain a prior test zone $zone',
        () async {
      final store = AccountSettingsStore(_account('shared-zone-key'));
      await store.update({'theme': 'dark'});
      expect(await store.read(), {'theme': 'dark'});
    });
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
