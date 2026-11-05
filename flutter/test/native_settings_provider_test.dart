import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/models/event_record.dart';
import 'package:haypet_mobile/providers/account_storage_providers.dart';
import 'package:haypet_mobile/providers/database_providers.dart';
import 'package:haypet_mobile/providers/event_providers.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/providers/settings_providers.dart';
import 'package:haypet_mobile/providers/weight_providers.dart';
import 'package:haypet_mobile/repositories/in_memory_event_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_weight_repository.dart';
import 'package:haypet_mobile/services/drift_account_settings_store.dart';
import 'package:haypet_mobile/services/drift_sync_change_store.dart';
import 'package:haypet_mobile/utils/weight_units.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
      'production native providers persist account settings and queue across reopen',
      () async {
    SharedPreferences.setMockInitialValues({});
    final oldWarning = driftRuntimeOptions.dontWarnAboutMultipleDatabases;
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    addTearDown(
        () => driftRuntimeOptions.dontWarnAboutMultipleDatabases = oldWarning);
    final directory =
        await Directory.systemTemp.createTemp('haypet-settings-provider-');
    final databases = <AppDatabase>[];
    final containers = <ProviderContainer>[];
    addTearDown(() async {
      for (final container in containers) {
        container.dispose();
      }
      for (final database in databases) {
        await database.close();
      }
      await directory.delete(recursive: true);
    });
    ProviderContainer create() {
      final container = ProviderContainer(overrides: [
        accountApiClientProvider.overrideWithValue(_OfflineSettingsClient()),
        apiBaseUrlProvider
            .overrideWithValue('https://settings-provider.test/api/v1'),
        databaseProvider.overrideWith((ref) {
          final scope = ref.watch(accountStorageScopeProvider);
          final db = AppDatabase.open(scope: scope, directory: directory);
          databases.add(db);
          return db;
        }),
        weightStateProvider.overrideWith((ref) => _WeightNotifier(ref)),
        eventStateProvider.overrideWith((ref) => _AuditNotifier(ref)),
      ]);
      containers.add(container);
      return container;
    }

    Future<SettingsState> login(
        ProviderContainer container, String user) async {
      await container
          .read(sessionProvider.notifier)
          .setToken('token-$user', verifiedUserId: user);
      final settled = Completer<SettingsState>();
      final listener = container.listen(settingsProvider, (_, value) {
        if (!value.loading && !settled.isCompleted) settled.complete(value);
      }, fireImmediately: true);
      try {
        return await settled.future.timeout(const Duration(seconds: 10));
      } finally {
        listener.close();
      }
    }

    var container = create();
    await login(container, 'a');
    expect(container.read(accountSettingsStoreProvider),
        isA<DriftAccountSettingsStore>());
    final aStore = container.read(accountSettingsStoreProvider);
    final aQueue =
        container.read(syncChangeStoreProvider) as DriftSyncChangeStore;
    final oldNotifier = container.read(settingsProvider.notifier);
    await oldNotifier.setWeightUnit(WeightUnit.kilogram);
    await oldNotifier.setThemeMode(HayPetThemeMode.dark);
    expect((await aQueue.listPending()).first.data, {
      'protocol_version': 2,
      'settings': {'weight_unit': 'kg'}
    });
    expect((await aQueue.listPending()).last.data, {
      'protocol_version': 2,
      'settings': {'theme': 'dark'}
    });
    expect(container.read(weightStateProvider).unit, WeightUnit.kilogram);
    expect(await aStore.read(), {'weight_unit': 'kg', 'theme': 'dark'});
    final version = (await aQueue.database
            .select(aQueue.database.accountSettingsRows)
            .getSingle())
        .versionMicros;
    expect(version, isNull);

    final b = await login(container, 'b');
    expect(b.weightUnit, WeightUnit.gram);
    expect(b.themeMode, HayPetThemeMode.system);
    await expectLater(
        oldNotifier.setLanguage(HayPetLanguage.en), throwsStateError);
    await container
        .read(settingsProvider.notifier)
        .setThemeMode(HayPetThemeMode.light);
    expect(await aStore.read(), {'weight_unit': 'kg', 'theme': 'dark'});
    expect(
        (await container.read(syncChangeStoreProvider).listPending())
            .single
            .data,
        {
          'protocol_version': 2,
          'settings': {'theme': 'light'}
        });

    container.dispose();
    containers.remove(container);
    for (final db in databases) {
      await db.close();
    }
    databases.clear();
    SharedPreferences.setMockInitialValues({});
    container = create();
    final reopened = await login(container, 'a');
    expect(reopened.weightUnit, WeightUnit.kilogram);
    expect(reopened.themeMode, HayPetThemeMode.dark);
    expect(await container.read(syncChangeStoreProvider).countPending(), 2);
    expect((await login(container, 'b')).themeMode, HayPetThemeMode.light);
    expect(await container.read(syncChangeStoreProvider).countPending(), 1);
  });
}

class _OfflineSettingsClient extends ApiClient {
  _OfflineSettingsClient()
      : super(baseUrl: 'https://settings-provider.test/api/v1');
  @override
  Future<dynamic> get(String path) async => throw StateError('测试离线');
}

class _WeightNotifier extends WeightNotifier {
  _WeightNotifier(Ref ref) : super(InMemoryWeightRepository(), ref);
  @override
  Future<void> loadWeights() async {}
}

class _AuditNotifier extends EventNotifier {
  _AuditNotifier(Ref ref) : super(InMemoryEventRepository(), ref);
  @override
  Future<void> loadEvents() async {}
  @override
  Future<void> addRecord(EventDraft draft) async {}
}
