import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/models/event_record.dart';
import 'package:haypet_mobile/providers/account_storage_providers.dart';
import 'package:haypet_mobile/providers/event_providers.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/providers/settings_providers.dart';
import 'package:haypet_mobile/providers/weight_providers.dart';
import 'package:haypet_mobile/repositories/in_memory_event_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_weight_repository.dart';
import 'package:haypet_mobile/services/account_settings_store.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/sync_change_store.dart';
import 'package:haypet_mobile/utils/weight_units.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

const _backend = 'https://settings.example/api/v1';
const _legacy = <String, Object>{
  'weightUnit': 'lb',
  'theme': 'dark',
  'language': 'en',
  'media.maxVideoSize': 80,
};

AccountStorageScope _account(String id) =>
    AccountStorageScope.account(backendUrl: _backend, userId: id);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(_legacy));

  test('startup and unverified identity expose defaults and reject writes',
      () async {
    final h = _Harness();
    addTearDown(h.close);
    final initial = h.container.read(settingsProvider);
    expect(initial.weightUnit, WeightUnit.gram);
    expect(initial.themeMode, HayPetThemeMode.system);
    await h.login('unverified', null);
    final state = await h.ready();
    expect(state.loading, isFalse);
    expect(state.media.maxVideoSize, 50);
    expect(h.scope.isUsable, isFalse);
    expect(h.weightCreations, 0);
    final prefs = await SharedPreferences.getInstance();
    final keys = prefs.getKeys();
    await expectLater(
        h.notifier.setThemeMode(HayPetThemeMode.dark), throwsStateError);
    await expectLater(
        h.notifier.setWeightUnit(WeightUnit.gram), throwsStateError);
    expect(prefs.getKeys(), keys);
    expect(prefs.getString(h.scope.preferenceKey('settings')), isNull);
    expect(h.audits, isEmpty);

    final session = h.container.read(sessionProvider);
    expect(
        await h.container.read(sessionProvider.notifier).bindVerifiedAccount(
              'a',
              expectedSession: session,
              backendUrl: _backend,
            ),
        isTrue);
    expect(
        h.container.read(sessionProvider).authRevision, session.authRevision);
    expect((await h.ready()).themeMode, HayPetThemeMode.system);
    await h.notifier.setThemeMode(HayPetThemeMode.light);
    expect(
        await AccountSettingsStore(_account('a')).read(), {'theme': 'light'});
  });

  test('A/B/visitor settings persist separately and same-user renewal reuses A',
      () async {
    final h = _Harness();
    addTearDown(h.close);
    await h.login('token-a', 'a');
    await h.ready();
    final a = h.scope;
    final old = h.notifier;
    await old.setWeightUnit(WeightUnit.kilogram);
    await old.setThemeMode(HayPetThemeMode.dark);
    await old.setLanguage(HayPetLanguage.en);
    await old.setDateFormat('DD/MM/YYYY');
    await old.setShowSystemLogs(false);
    await old
        .updateMedia(const MediaSettings(maxVideoSize: 100, allowVideo: false));
    expect(h.container.read(weightStateProvider).unit, WeightUnit.kilogram);
    final queued = await SyncChangeStore.scoped(a).listPending();
    expect(queued, hasLength(7));
    expect(queued.last.data, {
      'protocol_version': 2,
      'settings': {
        'media': {'allow_video': false}
      },
    });
    expect(h.audits, everyElement(a.namespace));

    await h.login('token-b', 'b');
    final b = await h.ready();
    expect(b.themeMode, HayPetThemeMode.system);
    expect(b.weightUnit, WeightUnit.gram);
    expect(b.language, HayPetLanguage.zhCN);
    expect(b.media.allowVideo, isTrue);
    await h.notifier.setThemeMode(HayPetThemeMode.light);
    await expectLater(old.setLanguage(HayPetLanguage.zhCN), throwsStateError);

    await h.container.read(sessionProvider.notifier).logout();
    final visitor = await h.ready();
    expect(visitor.themeMode, HayPetThemeMode.system);
    await h.notifier.setDateFormat('MM/DD/YYYY');
    final visitorScope = h.scope;
    expect(await SyncChangeStore.scoped(visitorScope).listPending(), isEmpty);

    await h.login('renewed-token-a', 'a');
    final renewed = await h.ready();
    expect(h.scope.namespace, a.namespace);
    expect(h.notifier, isNot(same(old)));
    expect(renewed.themeMode, HayPetThemeMode.dark);
    expect(renewed.weightUnit, WeightUnit.kilogram);
    expect(renewed.dateFormat, 'DD/MM/YYYY');
    expect(renewed.media.allowVideo, isFalse);
    expect(
        await AccountSettingsStore(_account('b')).read(), {'theme': 'light'});
    expect(await AccountSettingsStore(visitorScope).read(),
        {'date_format': 'MM/DD/YYYY'});
    final prefs = await SharedPreferences.getInstance();
    for (final entry in _legacy.entries) {
      expect(prefs.get(entry.key), entry.value);
    }
  });

  for (final boundary in ['settings', 'pending_changes', 'pending_count']) {
    for (final result in ['success', 'failure']) {
      test('late $result at $boundary cannot update B, enqueue or audit for B',
          () async {
        final platform = _install(_legacy);
        final h = _Harness();
        addTearDown(h.close);
        await h.login('token-a', 'a');
        await h.ready();
        final a = h.scope;
        final old = h.notifier;
        final started = Completer<void>();
        final release = Completer<void>();
        var blocked = false;
        platform.onWrite = (key, value) async {
          if (!blocked && key == 'flutter.${a.preferenceKey(boundary)}') {
            blocked = true;
            started.complete();
            await release.future;
            if (result == 'failure') throw StateError('Late platform failure');
          }
          return true;
        };
        final pending = old.setWeightUnit(WeightUnit.pound);
        final rejected = expectLater(pending, throwsStateError);
        await started.future;
        await h.login('token-b', 'b');
        final bState = await h.ready();
        final b = h.scope;
        expect(bState.weightUnit, WeightUnit.gram);
        release.complete();
        await rejected;
        expect(h.container.read(settingsProvider).weightUnit, WeightUnit.gram);
        expect(h.container.read(weightStateProvider).unit, WeightUnit.gram);
        expect(await AccountSettingsStore(a).read(), isEmpty);
        expect(await AccountSettingsStore(b).read(), isEmpty);
        expect(await SyncChangeStore.scoped(a).listPending(), isEmpty);
        expect(await SyncChangeStore.scoped(b).listPending(), isEmpty);
        expect(h.audits, isEmpty);
        await h.notifier.setLanguage(HayPetLanguage.en);
        expect(h.audits, [b.namespace]);
        expect((await SyncChangeStore.scoped(b).listPending()).single.data, {
          'protocol_version': 2,
          'settings': {'language': 'en'}
        });
        expect((await SharedPreferences.getInstance()).getString('language'),
            'en');
      });
    }
  }

  test('token renewal during save restores old value before new session load',
      () async {
    final scope = _account('a');
    final raw = jsonEncode({'theme': 'light'});
    final platform =
        _install({..._legacy, scope.preferenceKey('settings'): raw});
    final h = _Harness();
    addTearDown(h.close);
    await h.login('token-a', 'a');
    await h.ready();
    final old = h.notifier;
    final started = Completer<void>();
    final release = Completer<void>();
    var blocked = false;
    platform.onWrite = (key, value) async {
      if (!blocked && key == 'flutter.${scope.preferenceKey('settings')}') {
        blocked = true;
        started.complete();
        await release.future;
      }
      return true;
    };
    final rejected =
        expectLater(old.setThemeMode(HayPetThemeMode.dark), throwsStateError);
    await started.future;
    await h.login('refreshed-a', 'a');
    final refreshed = h.ready();
    release.complete();
    await rejected;
    expect((await refreshed).themeMode, HayPetThemeMode.light);
    expect(h.scope.namespace, scope.namespace);
    expect(h.audits, isEmpty);
    expect(await SyncChangeStore.scoped(scope).listPending(), isEmpty);
  });

  test('old load waiting on A storage cannot publish into B state', () async {
    final h = _Harness();
    addTearDown(h.close);
    await h.login('token-a', 'a');
    final started = Completer<void>();
    final release = Completer<void>();
    final saving = AccountSettingsStore(_account('a')).update(
      {'theme': 'dark', 'weight_unit': 'lb'},
      afterPersist: (_) async {
        started.complete();
        await release.future;
      },
    );
    await started.future;
    final old = h.notifier;
    final loading = old.load();
    await h.login('token-b', 'b');
    expect((await h.ready()).themeMode, HayPetThemeMode.system);
    release.complete();
    await saving;
    await loading;
    expect(
        h.container.read(settingsProvider).themeMode, HayPetThemeMode.system);
    expect(h.container.read(weightStateProvider).unit, WeightUnit.gram);
    expect(h.audits, isEmpty);
  });

  test(
      'setter during initial load merges persisted fields without late overwrite',
      () async {
    final h = _Harness();
    addTearDown(h.close);
    await h.login('token-a', 'a');
    final started = Completer<void>();
    final release = Completer<void>();
    final initial = AccountSettingsStore(_account('a')).update(
      {
        'theme': 'dark',
        'media': {'allow_video': false}
      },
      afterPersist: (_) async {
        started.complete();
        await release.future;
      },
    );
    await started.future;
    final notifier = h.notifier;
    final saving = notifier.setDateFormat('DD/MM/YYYY');
    release.complete();
    await initial;
    await saving;
    final state = h.container.read(settingsProvider);
    expect(state.themeMode, HayPetThemeMode.dark);
    expect(state.dateFormat, 'DD/MM/YYYY');
    expect(state.media.allowVideo, isFalse);
    expect((await SyncChangeStore.scoped(h.scope).listPending()).single.data, {
      'protocol_version': 2,
      'settings': {'date_format': 'DD/MM/YYYY'}
    });
  });

  for (final failure in ['settings', 'pending_changes']) {
    test('$failure failure restores visible settings and emits no audit',
        () async {
      final platform = _install(_legacy);
      final h = _Harness();
      addTearDown(h.close);
      await h.login('token-a', 'a');
      await h.ready();
      var failed = false;
      platform.onWrite = (key, value) async {
        if (!failed && key == 'flutter.${h.scope.preferenceKey(failure)}') {
          failed = true;
          return false;
        }
        return true;
      };
      await expectLater(
          h.notifier.setWeightUnit(WeightUnit.pound), throwsStateError);
      expect(h.container.read(settingsProvider).weightUnit, WeightUnit.gram);
      expect(h.container.read(weightStateProvider).unit, WeightUnit.gram);
      expect(await AccountSettingsStore(h.scope).read(), isEmpty);
      expect(await SyncChangeStore.scoped(h.scope).listPending(), isEmpty);
      expect(h.audits, isEmpty);
    });
  }

  test('invalid setter does not change state, persist, enqueue or audit',
      () async {
    final h = _Harness();
    addTearDown(h.close);
    await h.login('token-a', 'a');
    await h.ready();
    await expectLater(h.notifier.refreshRemote(), throwsStateError);
    final state = h.container.read(settingsProvider);
    await expectLater(
        h.notifier.setDateFormat('invalid'), throwsFormatException);
    await expectLater(
        h.notifier.updateMedia(const MediaSettings(maxVideoSize: -1)),
        throwsFormatException);
    expect(h.container.read(settingsProvider), same(state));
    expect(await AccountSettingsStore(h.scope).read(), isEmpty);
    expect(await SyncChangeStore.scoped(h.scope).listPending(), isEmpty);
    expect(h.audits, isEmpty);
  });

  test('corrupt scoped JSON gives defaults without destroying evidence',
      () async {
    final scope = _account('a');
    _install({..._legacy, scope.preferenceKey('settings'): 'not-json'});
    final h = _Harness();
    addTearDown(h.close);
    await h.login('token-a', 'a');
    expect((await h.ready()).themeMode, HayPetThemeMode.system);
    await expectLater(
        h.notifier.setThemeMode(HayPetThemeMode.dark), throwsFormatException);
    expect(
        h.container.read(settingsProvider).themeMode, HayPetThemeMode.system);
    expect(
        (await SharedPreferences.getInstance())
            .getString(scope.preferenceKey('settings')),
        'not-json');
    expect(h.audits, isEmpty);
  });

  test('media compatibility helpers never access legacy global fields',
      () async {
    final prefs = await SharedPreferences.getInstance();
    expect(MediaSettings.fromPrefs(prefs).maxVideoSize, 50);
    await expectLater(
        const MediaSettings(maxVideoSize: 100).save(prefs), throwsStateError);
    final scope = _account('a');
    await const MediaSettings(maxVideoSize: 100).save(prefs, scope: scope);
    expect(MediaSettings.fromPrefs(prefs, scope: scope).maxVideoSize, 100);
    expect(
        MediaSettings.fromPrefs(prefs, scope: _account('b')).maxVideoSize, 50);
    expect(prefs.getInt('media.maxVideoSize'), 80);
  });
}

class _Harness {
  _Harness() {
    container = ProviderContainer(overrides: [
      accountApiClientProvider.overrideWithValue(_OfflineSettingsClient()),
      // These cases inject preference write failures (the Web storage path).
      // Native outbox durability is tested against actual SQLite separately.
      syncChangeStoreProvider.overrideWith((ref) =>
          SyncChangeStore.scoped(ref.watch(accountStorageScopeProvider))),
      accountSettingsStoreProvider.overrideWith((ref) =>
          AccountSettingsStore(ref.watch(accountStorageScopeProvider))),
      apiBaseUrlProvider.overrideWithValue(_backend),
      weightStateProvider.overrideWith((ref) {
        weightCreations++;
        return _WeightNotifier(ref);
      }),
      eventStateProvider.overrideWith((ref) => _AuditNotifier(ref, (_) {
            audits.add(ref.read(accountStorageScopeProvider).namespace);
          })),
    ]);
  }

  late final ProviderContainer container;
  final audits = <String>[];
  int weightCreations = 0;
  SettingsNotifier get notifier => container.read(settingsProvider.notifier);
  AccountStorageScope get scope => container.read(accountStorageScopeProvider);

  Future<void> login(String token, String? user) async {
    expect(
        await container
            .read(sessionProvider.notifier)
            .setToken(token, verifiedUserId: user),
        isTrue);
  }

  Future<SettingsState> ready() {
    final settled = Completer<SettingsState>();
    final subscription = container.listen(settingsProvider, (_, next) {
      if (!next.loading && !settled.isCompleted) settled.complete(next);
    }, fireImmediately: true);
    return settled.future.whenComplete(subscription.close);
  }

  void close() => container.dispose();
}

class _WeightNotifier extends WeightNotifier {
  _WeightNotifier(Ref ref) : super(InMemoryWeightRepository(), ref);
  @override
  Future<void> loadWeights() async {}
}

class _OfflineSettingsClient extends ApiClient {
  _OfflineSettingsClient() : super(baseUrl: _backend);
  @override
  Future<dynamic> get(String path) async => throw StateError('测试离线');
}

class _AuditNotifier extends EventNotifier {
  _AuditNotifier(Ref ref, this.onAudit) : super(InMemoryEventRepository(), ref);
  final void Function(EventDraft) onAudit;
  @override
  Future<void> loadEvents() async {}
  @override
  Future<void> addRecord(EventDraft draft) async => onAudit(draft);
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
  Future<bool> Function(String key, Object? value)? onWrite;
  @override
  Future<bool> setValue(String valueType, String key, Object value) async {
    await super.setValue(valueType, key, value);
    return await onWrite?.call(key, value) ?? true;
  }
}
