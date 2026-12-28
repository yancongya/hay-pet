import 'package:haypet_mobile/services/session_credential_store.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/providers/sync_backup_provider.dart';
import 'package:haypet_mobile/providers/account_storage_providers.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/sync_change_store.dart';
import 'package:haypet_mobile/services/cloud_backup_service.dart';
import 'package:haypet_mobile/services/backup_secret_store.dart';
import 'package:haypet_mobile/screens/settings/sync_backup_screen.dart';
import 'package:haypet_mobile/screens/auth/account_auth_screen.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  testWidgets(
      'retired backup source is removed, returns to local without network',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'sync_service_mode': 'backup',
      'backup_service_mode': 'supabase',
      'backup.supabase.url': 'https://old.example.test',
      'backup.supabase.anon_key': 'retired-key',
      'backup.supabase.bucket': 'old',
      'backup.supabase.email': 'old@example.test',
    });
    final prefs = await SharedPreferences.getInstance();
    await const BackupSecretStore()
        .write(prefs, 'backup.supabase.password', 'test-only', binding: 'old');
    final container = ProviderContainer(overrides: [
      syncChangeStoreProvider.overrideWithValue(SyncChangeStore.scoped(
          AccountStorageScope.visitor(
              backendUrl: 'https://offline.example.test/api/v1'))),
    ]);
    addTearDown(container.dispose);
    await container.read(sessionProvider.notifier).load();
    await container.read(syncBackupProvider.notifier).load();
    expect(
        container.read(syncBackupProvider).serviceMode, SyncServiceMode.local);
    expect(container.read(syncBackupProvider).backupServiceMode,
        BackupServiceMode.webdav);
    expect(prefs.getKeys().where((k) => k.contains('supabase')), isEmpty);
    expect(
        await const FlutterSecureStorage()
            .read(key: 'backup.supabase.password'),
        isNull);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: SyncBackupScreen())));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
        of: find.byKey(const ValueKey('cloud-mode-tabs')),
        matching: find.text('备份同步')));
    await tester.pumpAndSettle();
    expect(find.text('Supabase'), findsNothing);
    expect(find.text('WebDAV'), findsOneWidget);
    expect(find.text('S3'), findsOneWidget);
  });
  testWidgets('offline mode opens the full V2 export and restore screen',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final container = ProviderContainer(overrides: [
      syncChangeStoreProvider.overrideWithValue(SyncChangeStore.scoped(
          AccountStorageScope.visitor(
              backendUrl: 'https://offline.example.test/api/v1')))
    ]);
    addTearDown(container.dispose);
    await container.read(sessionProvider.notifier).load();
    await container.read(syncBackupProvider.notifier).load();
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: SyncBackupScreen())));
    await tester.pumpAndSettle();
    await tester.tap(find.text('完整本机备份'));
    await tester.pumpAndSettle();
    expect(find.text('导出完整备份'), findsOneWidget);
    expect(find.text('恢复完整备份'), findsOneWidget);
    expect(find.textContaining('V2 JSON'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('browsing backup and cloud tabs does not activate them',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final container = ProviderContainer(overrides: [
      syncChangeStoreProvider.overrideWithValue(SyncChangeStore.scoped(
          AccountStorageScope.visitor(
              backendUrl: 'https://offline.example.test/api/v1'))),
    ]);
    addTearDown(container.dispose);
    await container.read(sessionProvider.notifier).load();
    await container.read(syncBackupProvider.notifier).load();
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: SyncBackupScreen())));
    await tester.pumpAndSettle();
    expect(
        container.read(syncBackupProvider).serviceMode, SyncServiceMode.local);
    await tester.tap(find.descendant(
        of: find.byKey(const ValueKey('cloud-mode-tabs')),
        matching: find.text('备份同步')));
    await tester.pumpAndSettle();
    expect(
        container.read(syncBackupProvider).serviceMode, SyncServiceMode.local);
    expect(find.text('启用备份同步'), findsOneWidget);
    await tester.tap(find.text('启用备份同步'));
    await tester.pumpAndSettle();
    expect(
        container.read(syncBackupProvider).serviceMode, SyncServiceMode.backup);
    expect(find.text('启用备份同步'), findsNothing);
    expect(find.text('备份同步不是实时协同'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('active backup opens source list and safe download preview',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'sync_service_mode': 'backup',
      'backup_service_mode': 'webdav',
      'backup.webdav.url': 'https://nas.example.test/dav',
      'backup.webdav.username': 'qa',
      'backup.webdav.password': 'test-only',
    });
    const file = 'haypet-backup-20261228-000600.json';
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final container = ProviderContainer(overrides: [
      syncChangeStoreProvider.overrideWithValue(SyncChangeStore.scoped(
          AccountStorageScope.visitor(
              backendUrl: 'https://offline.example.test/api/v1'))),
      cloudBackupServiceProvider
          .overrideWithValue(const _PreviewBackupService(file)),
    ]);
    addTearDown(container.dispose);
    await container.read(sessionProvider.notifier).load();
    await container.read(syncBackupProvider.notifier).load();
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: SyncBackupScreen())));
    await tester.pumpAndSettle();
    final browser = find.byKey(const ValueKey('remote-backup-browser'));
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -450));
    await tester.pumpAndSettle();
    await tester.ensureVisible(browser);
    await tester.pumpAndSettle();
    await tester.tap(browser);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey(file)), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey(file)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('下载完成'), findsOneWidget);
    expect(find.textContaining('仅保存文件，不会替换或写入当前记录。'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('account login belongs to the cloud sync section',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(428, 882));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: SyncBackupScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('当前数据模式'), findsNothing);
    expect(find.byKey(const ValueKey('cloud-account-entry')), findsNothing);

    await tester.tap(find.descendant(
        of: find.byKey(const ValueKey('cloud-mode-tabs')),
        matching: find.text('云端协同')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('cloud-account-entry')), findsOneWidget);
    expect(find.text('登录或注册'), findsNothing);
    expect(find.text('配置服务端后登录'), findsOneWidget);

    final handle = tester.ensureSemantics();
    await tester.pumpAndSettle();
    final loginNode =
        tester.getSemantics(find.byKey(const ValueKey('cloud-account-entry')));
    expect(loginNode.getSemanticsData().label, contains('配置服务端后登录'));
    expect(loginNode.getSemanticsData().label, isNot(contains('自动同步')));
    expect(loginNode.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    for (SemanticsNode? node = loginNode; node != null; node = node.parent) {
      final flags = node.getSemanticsData().flagsCollection;
      expect(flags.isEnabled, isNot(Tristate.isFalse),
          reason: 'Login must not inherit the disabled auto-sync switch');
    }
    handle.dispose();

    await tester.tap(find.byKey(const ValueKey('cloud-account-entry')));
    await tester.pumpAndSettle();

    expect(find.text('自建服务端'), findsWidgets);
    expect(find.byKey(const ValueKey('auth-account')), findsNothing);
  });

  testWidgets('connected cloud account opens account management actions',
      (tester) async {
    SharedPreferences.setMockInitialValues({'access_token': 'real-token'});
    await tester.binding.setSurfaceSize(const Size(428, 882));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          serverConfiguredProvider.overrideWithValue(true),
          accountApiClientProvider.overrideWithValue(ApiClient(
            httpClient: MockClient((_) async => _response({'id': 'same-user'})),
            tokenProvider: () async => 'real-token',
          )),
        ],
        child: const MaterialApp(home: SyncBackupScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.descendant(
        of: find.byKey(const ValueKey('cloud-mode-tabs')),
        matching: find.text('云端协同')));
    await tester.pumpAndSettle();

    expect(find.text('账号已连接'), findsOneWidget);
    expect(find.textContaining('ApiException'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('cloud-account-entry')));
    await tester.pumpAndSettle();

    expect(find.text('账号云同步'), findsOneWidget);
    expect(find.byKey(const ValueKey('cloud-switch-account')), findsOneWidget);
    expect(find.byKey(const ValueKey('cloud-logout-account')), findsOneWidget);
  });

  testWidgets('explicit cloud logout persists local mode and exits cloud view',
      (tester) async {
    final visitorCount = Completer<int>();
    final container = await _pumpCloud(
        tester, (_) async => _response({'id': 'same-user'}),
        visitorStore: _DelayedCountStore(visitorCount.future));
    addTearDown(() {
      if (!visitorCount.isCompleted) visitorCount.complete(0);
    });
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
        of: find.byKey(const ValueKey('cloud-mode-tabs')),
        matching: find.text('云端协同')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('cloud-account-entry')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('cloud-logout-account')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('退出登录').last);
    await tester.pumpAndSettle();
    expect(container.read(sessionProvider).isVisitor, isTrue);
    expect(
        container.read(syncBackupProvider).serviceMode, SyncServiceMode.local);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('sync_service_mode'), 'local');
    expect(find.text('完整本机备份'), findsOneWidget);
    expect(prefs.getString('sync.pending_changes.v1'), _pendingQueue);

    // The visitor store can still be loading when logout and the UI finish.
    // A delayed load may not bring the signed-out session back to cloud mode.
    expect(visitorCount.isCompleted, isFalse);
    visitorCount.complete(0);
    await tester.pumpAndSettle();
    expect(
        container.read(syncBackupProvider).serviceMode, SyncServiceMode.local);
    expect(find.text('完整本机备份'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('late visitor credential reads cannot restore a stale mode',
      (tester) async {
    SharedPreferences.setMockInitialValues({'sync_service_mode': 'local'});
    final started = Completer<void>();
    final release = Completer<void>();
    final container = ProviderContainer(overrides: [
      backupSecretStoreProvider
          .overrideWithValue(_DelayedSecretStore(started, release.future)),
      syncChangeStoreProvider.overrideWithValue(const SyncChangeStore()),
    ]);
    addTearDown(container.dispose);
    addTearDown(() {
      if (!release.isCompleted) release.complete();
    });
    await container.read(sessionProvider.notifier).load();
    final notifier = container.read(syncBackupProvider.notifier);
    final load = notifier.load();
    await started.future;

    await notifier.setServiceMode(SyncServiceMode.backup);
    expect(
        container.read(syncBackupProvider).serviceMode, SyncServiceMode.backup);
    release.complete();
    await load;
    await tester.pump();
    expect(
        container.read(syncBackupProvider).serviceMode, SyncServiceMode.backup);
    expect(
        (await SharedPreferences.getInstance()).getString('sync_service_mode'),
        'backup');
    expect(tester.takeException(), isNull);
  });

  testWidgets('saved token shows checking before verified connection',
      (tester) async {
    final response = Completer<http.Response>();
    await _pumpCloud(tester, (_) => response.future);
    await tester.pump();
    expect(find.text('正在验证账号'), findsOneWidget);
    expect(find.text('账号已连接'), findsNothing);
    response.complete(_response({'id': 'same-user'}));
    await tester.pumpAndSettle();
    expect(find.text('账号已连接'), findsOneWidget);
    expect(find.text('已验证'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('401 relogin uses existing form and restores same account',
      (tester) async {
    var loginCalls = 0;
    final verifiedTokens = <String?>[];
    final container = await _pumpCloud(tester, (request) async {
      if (request.url.path.endsWith('/auth/login')) {
        loginCalls++;
        expect(jsonDecode(request.body)['username'], 'same-user');
        return _response({'access_token': 'renewed-token'});
      }
      expect(request.url.path, endsWith('/auth/me'));
      verifiedTokens.add(request.headers['Authorization']);
      return request.headers['Authorization'] == 'Bearer real-token'
          ? _response({'detail': '登录状态已失效，请重新登录'}, 401)
          : _response({'id': 'same-user'});
    });
    await tester.pumpAndSettle();
    expect(find.text('登录状态已失效'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('cloud-account-entry')),
        matching: find.text('登录状态已失效，请重新登录'),
      ),
      findsOneWidget,
    );
    expect(find.text('需登录'), findsOneWidget);
    expect(find.text('连接中'), findsNothing);
    expect(find.text('重新登录'), findsOneWidget);
    expect(find.text('账号已连接'), findsNothing);
    expect(container.read(sessionProvider).isReal, isTrue);

    final handle = tester.ensureSemantics();
    final node =
        tester.getSemantics(find.byKey(const ValueKey('cloud-account-entry')));
    expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    expect(node.getSemanticsData().label, contains('重新登录'));
    handle.dispose();

    final modes = <SessionMode>[];
    container.listen(sessionProvider, (_, state) => modes.add(state.mode));
    await tester.tap(find.byKey(const ValueKey('cloud-account-entry')));
    await tester.pumpAndSettle();
    expect(find.text('登录账号'), findsOneWidget);
    await _submitLogin(tester);
    await tester.pumpAndSettle();

    expect(loginCalls, 1);
    expect(verifiedTokens, contains('Bearer renewed-token'));
    expect(find.text('账号已连接'), findsOneWidget);
    expect(find.text('已验证'), findsOneWidget);
    expect(find.text('登录状态已失效'), findsNothing);
    expect(modes, everyElement(SessionMode.real));
    expect(container.read(sessionProvider).token, 'renewed-token');
    final prefs = await SharedPreferences.getInstance();
    expect(
        (await SessionCredentialStore()
                .read(container.read(apiBaseUrlProvider)))
            .token,
        'renewed-token');
    expect(prefs.getString('sync.pending_changes.v1'), _pendingQueue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cancelled relogin leaves the invalid account and queue intact',
      (tester) async {
    final container = await _pumpCloud(
        tester, (_) async => _response({'detail': '登录状态已失效，请重新登录'}, 401));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('cloud-account-entry')));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(find.text('登录状态已失效'), findsOneWidget);
    expect(container.read(sessionProvider).token, 'real-token');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('sync.pending_changes.v1'), _pendingQueue);
  });

  testWidgets('403 disabled reason remains Chinese and failed login is safe',
      (tester) async {
    final container = await _pumpCloud(
        tester, (_) async => _response({'detail': '账号已被禁用'}, 403));
    await tester.pumpAndSettle();
    expect(find.text('账号不可用'), findsOneWidget);
    expect(find.text('账号已被禁用'), findsOneWidget);
    expect(find.text('账号已连接'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('cloud-account-entry')));
    await tester.pumpAndSettle();
    await _submitLogin(tester);
    await tester.pumpAndSettle();
    expect(find.text('账号已被禁用'), findsOneWidget);
    expect(find.textContaining('ApiException'), findsNothing);
    expect(container.read(sessionProvider).isReal, isTrue);
    expect(container.read(sessionProvider).token, 'real-token');
    expect(tester.takeException(), isNull);
  });

  testWidgets('network failure keeps session and retry restores connection',
      (tester) async {
    var offline = true;
    final container = await _pumpCloud(tester, (_) async {
      if (offline) throw http.ClientException('offline');
      return _response({'id': 'same-user'});
    });
    await tester.pumpAndSettle();
    expect(find.text('暂时无法验证账号'), findsOneWidget);
    expect(find.text('无法连接服务器，请检查网络后重试'), findsOneWidget);
    expect(find.text('重试'), findsOneWidget);
    expect(find.text('账号已连接'), findsNothing);
    final session = container.read(sessionProvider);
    offline = false;
    await tester.tap(find.byKey(const ValueKey('cloud-account-entry')));
    await tester.pumpAndSettle();
    expect(find.text('账号已连接'), findsOneWidget);
    final verified = container.read(sessionProvider);
    expect(verified.token, session.token);
    expect(verified.authRevision, session.authRevision);
    expect(verified.accountUserId, 'same-user');
    expect(tester.takeException(), isNull);
  });

  testWidgets('late login response cannot replace a newer session',
      (tester) async {
    final loginResponse = Completer<http.Response>();
    final container = await _pumpCloud(tester, (request) async {
      if (request.url.path.endsWith('/auth/login')) return loginResponse.future;
      return request.headers['Authorization'] == 'Bearer real-token'
          ? _response({'detail': '登录状态已失效，请重新登录'}, 401)
          : _response({'id': 'new-user'});
    });
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('cloud-account-entry')));
    await tester.pumpAndSettle();
    await _submitLogin(tester);
    await tester.pump();
    await container.read(sessionProvider.notifier).setToken('new-session');
    loginResponse.complete(_response({'access_token': 'late-token'}));
    await tester.pumpAndSettle();
    expect(container.read(sessionProvider).token, 'new-session');
    expect(find.text('账号状态已变化，请重新操作'), findsOneWidget);
    expect(
        (await SessionCredentialStore()
                .read(container.read(apiBaseUrlProvider)))
            .token,
        'new-session');
    expect(tester.takeException(), isNull);
  });
}

const _pendingQueue =
    '[{"local_id":"pending-1","entity_type":"pet","entity_id":"pet-1","action":"update","data":{"name":"unsynced"},"updated_at":"2026-11-03T00:00:00Z"}]';

Future<ProviderContainer> _pumpCloud(
  WidgetTester tester,
  Future<http.Response> Function(http.Request) handler, {
  SyncChangeStore? visitorStore,
}) async {
  SharedPreferences.setMockInitialValues({
    'access_token': 'real-token',
    'sync_service_mode': 'cloud',
    'sync.pending_changes.v1': _pendingQueue,
  });
  await tester.binding.setSurfaceSize(const Size(390, 844));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final container = ProviderContainer(overrides: [
    if (visitorStore != null)
      syncChangeStoreProvider.overrideWith((ref) =>
          ref.watch(sessionProvider).isVisitor
              ? visitorStore
              : const SyncChangeStore()),
    serverConfiguredProvider.overrideWithValue(true),
    authServerCheckProvider.overrideWithValue((_) async => '连接成功 · API v1'),
    accountApiClientProvider.overrideWith((ref) {
      final token = ref.watch(sessionProvider).token;
      return ApiClient(
        httpClient: MockClient(handler),
        tokenProvider: () async => token,
      );
    }),
  ]);
  addTearDown(container.dispose);
  await container.read(sessionProvider.notifier).load();
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: const MaterialApp(home: SyncBackupScreen()),
  ));
  return container;
}

Future<void> _submitLogin(WidgetTester tester) async {
  await tester.enterText(
      find.byKey(const ValueKey('auth-account')), 'same-user');
  await tester.enterText(
      find.byKey(const ValueKey('auth-password')), 'test-only');
  await tester.ensureVisible(find.byKey(const ValueKey('auth-submit')));
  await tester.tap(find.byKey(const ValueKey('auth-submit')));
}

http.Response _response(Map<String, dynamic> body, [int status = 200]) {
  return http.Response(jsonEncode(body), status,
      headers: {'content-type': 'application/json; charset=utf-8'});
}

class _PreviewBackupService extends CloudBackupService {
  const _PreviewBackupService(this.file);
  final String file;
  @override
  Future<List<RemoteBackupFile>> listBackups(
          {required BackupServiceMode mode,
          required BackupServiceConfig config}) async =>
      [RemoteBackupFile(name: file, size: 2)];
  @override
  Future<Uint8List> downloadBackup(
      {required BackupServiceMode mode,
      required BackupServiceConfig config,
      required String fileName}) async {
    expect(fileName, file);
    return Uint8List.fromList(utf8.encode('{}'));
  }
}

class _DelayedCountStore extends SyncChangeStore {
  const _DelayedCountStore(this.count);
  final Future<int> count;

  @override
  Future<int> countPending() => count;
}

class _DelayedSecretStore extends BackupSecretStore {
  const _DelayedSecretStore(this.started, this.release);
  final Completer<void> started;
  final Future<void> release;

  @override
  Future<String> read(SharedPreferences prefs, String key,
      {String binding = ''}) async {
    if (!started.isCompleted) started.complete();
    await release;
    return '';
  }
}
