import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/drift_account_settings_store.dart';
import 'package:haypet_mobile/services/drift_sync_change_store.dart';
import 'package:haypet_mobile/services/sync_engine.dart';
import 'package:haypet_mobile/services/sync_pull_applier_io.dart';
import 'package:haypet_mobile/services/settings_sync_client.dart';
import 'package:haypet_mobile/utils/api_timestamp.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('native settings reopen and sync between two authenticated file clients',
      () async {
    final baseUrl = Platform.environment['HAYPET_NATIVE_RECORD_API_BASE'];
    if (baseUrl == null || baseUrl.isEmpty) {
      markTestSkipped(
          'Set HAYPET_NATIVE_RECORD_API_BASE to an isolated backend.');
      return;
    }
    SharedPreferences.setMockInitialValues({});
    final client = http.Client();
    addTearDown(client.close);
    final warning = driftRuntimeOptions.dontWarnAboutMultipleDatabases;
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    addTearDown(
        () => driftRuntimeOptions.dontWarnAboutMultipleDatabases = warning);
    final directory =
        await Directory.systemTemp.createTemp('haypet-settings-sync-');
    final opened = <AppDatabase>[];
    addTearDown(() async {
      for (final db in opened) {
        await db.close();
      }
      await directory.delete(recursive: true);
    });
    final anonymous = ApiClient(
        baseUrl: baseUrl, httpClient: client, tokenProvider: () async => null);
    final name = 'native_settings_${DateTime.now().microsecondsSinceEpoch}';
    const password = 'disposable-settings-test';
    final registration = await anonymous.post('/auth/register', body: {
      'username': name,
      'email': '$name@haypet.invalid',
      'password': password,
    });
    final login = await anonymous
        .post('/auth/login', body: {'username': name, 'password': password});
    final userId = registration['user']['id'] as String;
    final apiA = ApiClient(
        baseUrl: baseUrl,
        httpClient: client,
        tokenProvider: () async => registration['access_token'] as String);
    final apiB = ApiClient(
        baseUrl: baseUrl,
        httpClient: client,
        tokenProvider: () async => login['access_token'] as String);
    expect((await apiA.get('/auth/me'))['id'], userId);
    expect((await apiB.get('/auth/me'))['id'], userId);
    final other = await anonymous.post('/auth/register', body: {
      'username': '${name}_control',
      'email': '${name}_control@haypet.invalid',
      'password': password,
    });
    final control = ApiClient(
        baseUrl: baseUrl,
        httpClient: client,
        tokenProvider: () async => other['access_token'] as String);
    final scope =
        AccountStorageScope.account(backendUrl: baseUrl, userId: userId);
    Future<AppDatabase> open(String clientId) async {
      final dir = await Directory('${directory.path}/$clientId')
          .create(recursive: true);
      final db = AppDatabase.open(scope: scope, directory: dir);
      opened.add(db);
      return db;
    }

    var source = await open('source');
    var sourceQueue = DriftSyncChangeStore(source, scope: scope);
    var sourceSettings = DriftAccountSettingsStore(source,
        scope: scope,
        changeStore: sourceQueue,
        now: () => DateTime.now().toUtc().add(const Duration(days: 30)));
    final first = await sourceSettings.update({
      'weight_unit': 'kg',
      'theme': 'dark',
      'date_format': 'DD/MM/YYYY',
      'language': 'en',
      'show_system_logs': false,
      'media': {'max_video_size': 80, 'allow_video': false},
    },
        afterPersist: (snapshot) async => sourceQueue.enqueue(
            await sourceSettings.createSyncChange(
                key: 'settings', data: snapshot)));
    final queued = (await sourceQueue.listPending()).single.toJson();
    await source.close();
    opened.remove(source);
    SharedPreferences.setMockInitialValues({});
    source = await open('source');
    sourceQueue = DriftSyncChangeStore(source, scope: scope);
    sourceSettings = DriftAccountSettingsStore(source,
        scope: scope, changeStore: sourceQueue);
    expect(await sourceSettings.read(), first);
    expect((await sourceQueue.listPending()).single.toJson(), queued);
    expect(
        (await SyncEngine(apiClient: apiA, store: sourceQueue).pushPending())
            .accepted,
        1);
    expect(await sourceQueue.countPending(), 0);
    final firstPull = await apiB.get('/sync/pull?cursor=0');
    final changes = firstPull['changes'] as List;
    expect(
        changes.where((row) => row['entity_type'] == 'settings'), hasLength(1));
    final acceptedAt =
        parseApiTimestamp(changes.single['updated_at'] as String);
    expect(acceptedAt.isBefore(DateTime.parse(queued['updated_at'] as String)),
        isTrue);
    expect(
        (await source.select(source.accountSettingsRows).getSingle())
            .versionMicros,
        acceptedAt.microsecondsSinceEpoch);
    var target = await open('target');
    var targetQueue = DriftSyncChangeStore(target, scope: scope);
    var targetSettings = DriftAccountSettingsStore(target,
        scope: scope, changeStore: targetQueue);
    final targetApplier = SyncPullApplier(
        database: target,
        settingsStore: targetSettings,
        changeStore: targetQueue);
    expect((await targetApplier.applyChanges(changes)).applied, 1);
    expect(await targetSettings.read(), first);
    final second = await targetSettings.update(
        {'weight_unit': 'lb', 'theme': 'light'},
        afterPersist: (snapshot) async => targetQueue.enqueue(
            await targetSettings.createSyncChange(
                key: 'settings', data: snapshot)));
    expect((await targetApplier.applyChanges(changes)).applied, 1);
    expect(await targetSettings.read(), second);
    expect(
        (await SyncEngine(apiClient: apiB, store: targetQueue).pushPending())
            .accepted,
        1);
    final nextPull = await apiA.get('/sync/pull?cursor=${firstPull['cursor']}');
    final sourceApplier = SyncPullApplier(
        database: source,
        settingsStore: sourceSettings,
        changeStore: sourceQueue);
    expect(
        (await sourceApplier.applyChanges(nextPull['changes'] as List)).applied,
        1);
    expect(await sourceSettings.read(), second);
    expect((await sourceApplier.applyChanges(changes)).applied, 1);
    expect(await sourceSettings.read(), second);
    expect((await control.get('/sync/pull?cursor=0'))['changes'], isEmpty);
    await source.close();
    opened.remove(source);
    source = await open('source');
    sourceQueue = DriftSyncChangeStore(source, scope: scope);
    sourceSettings = DriftAccountSettingsStore(source,
        scope: scope, changeStore: sourceQueue);
    expect(await sourceSettings.read(), second);
    expect(await sourceQueue.countPending(), 0);

    Future<void> refreshSource() => SettingsSyncClient(
        client: apiA,
        store: sourceSettings,
        queue: sourceQueue,
        isCurrentSession: () => true).refresh();
    Future<void> refreshTarget() => SettingsSyncClient(
        client: apiB,
        store: targetSettings,
        queue: targetQueue,
        isCurrentSession: () => true).refresh();
    await refreshSource();
    await refreshTarget();
    // Both clients edit their own field while starting from the same snapshot.
    await sourceSettings
        .saveFields({'theme': 'dark'}, changeStore: sourceQueue);
    await targetSettings
        .saveFields({'language': 'zh-CN'}, changeStore: targetQueue);
    final sourceLeaf = (await sourceQueue.listPending()).single;
    final targetLeaf = (await targetQueue.listPending()).single;
    expect(sourceLeaf.data, {
      'protocol_version': 2,
      'settings': {'theme': 'dark'}
    });
    expect(targetLeaf.data, {
      'protocol_version': 2,
      'settings': {'language': 'zh-CN'}
    });
    final sourceReceipt =
        await SyncEngine(apiClient: apiA, store: sourceQueue).pushPending();
    final targetReceipt =
        await SyncEngine(apiClient: apiB, store: targetQueue).pushPending();
    expect(sourceReceipt.accepted, 1);
    expect(targetReceipt.accepted, 1);
    expect(sourceReceipt.results.single.settingsFields, ['theme']);
    expect(targetReceipt.results.single.settingsFields, ['language']);
    expect(sourceReceipt.results.single.settingsRevision, greaterThan(0));
    final effective = await apiA.get('/settings') as Map<String, dynamic>;
    expect(effective['protocol_version'], 2);
    expect(effective['settings']['theme'], 'dark');
    expect(effective['settings']['language'], 'zh-CN');
    expect(effective['field_versions']['theme']['revision'],
        sourceReceipt.results.single.settingsRevision);
    expect(effective['field_versions']['language']['revision'],
        targetReceipt.results.single.settingsRevision);
    await refreshSource();
    await refreshTarget();
    final v2Expected = {...second, 'theme': 'dark', 'language': 'zh-CN'};
    expect(await sourceSettings.read(), v2Expected);
    expect(await targetSettings.read(), v2Expected);
    await source.close();
    opened.remove(source);
    await target.close();
    opened.remove(target);
    source = await open('source');
    target = await open('target');
    sourceQueue = DriftSyncChangeStore(source, scope: scope);
    targetQueue = DriftSyncChangeStore(target, scope: scope);
    sourceSettings = DriftAccountSettingsStore(source,
        scope: scope, changeStore: sourceQueue);
    targetSettings = DriftAccountSettingsStore(target,
        scope: scope, changeStore: targetQueue);
    expect(await sourceSettings.read(), v2Expected);
    expect(await targetSettings.read(), v2Expected);
    expect((await sourceSettings.readFieldVersions())['theme']!.revision,
        sourceReceipt.results.single.settingsRevision);
    expect((await targetSettings.readFieldVersions())['language']!.revision,
        targetReceipt.results.single.settingsRevision);
    expect(await sourceQueue.countPending(), 0);
    expect(await targetQueue.countPending(), 0);
    expect((await control.get('/settings'))['field_versions'], isEmpty);
    final evidenceDir =
        Platform.environment['HAYPET_NATIVE_RECORD_EVIDENCE_DIR'];
    if (evidenceDir != null) {
      await Directory(evidenceDir).create(recursive: true);
      await File('$evidenceDir/native-settings-sync.json')
          .writeAsString(jsonEncode({
        'backend_origin': baseUrl,
        'user_id': userId,
        'account_class':
            'disposable real API account, two authenticated logins',
        'source_before_sync': first,
        'source_after_round_trip': second,
        'file_reopen_verified': true,
        'pending_remote_protection': true,
        'acknowledged_stale_pull_ignored': true,
        'fast_clock_corrected_to_server_version': true,
        'control_account_isolated': true,
        'v2_after_round_trip': v2Expected,
        'v2_effective_get_verified': true,
        'v2_independent_field_edits_and_reopen': true,
        'v2_field_versions': effective['field_versions'],
        'scope':
            'native file-backed settings/outbox with real push/pull; not Vue settings UI',
        'not_verified': ['native_ui', 'physical_devices', 'web_settings_sync'],
      }));
    }
  });
}
