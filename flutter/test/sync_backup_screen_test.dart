import 'dart:async';
import 'dart:convert';
import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/screens/settings/sync_backup_screen.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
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

    await tester.tap(find.text('云同步'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('cloud-account-entry')), findsOneWidget);
    expect(find.text('登录或注册'), findsOneWidget);

    final handle = tester.ensureSemantics();
    await tester.pumpAndSettle();
    final loginNode =
        tester.getSemantics(find.byKey(const ValueKey('cloud-account-entry')));
    expect(loginNode.getSemanticsData().label, contains('登录或注册'));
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

    expect(find.text('登录账号'), findsOneWidget);
    expect(find.text('登录同一账号，在 Web 与 Flutter 间同步宠物数据'), findsOneWidget);
  });

  testWidgets('connected cloud account opens account management actions',
      (tester) async {
    SharedPreferences.setMockInitialValues({'access_token': 'real-token'});
    await tester.binding.setSurfaceSize(const Size(428, 882));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          accountApiClientProvider.overrideWithValue(ApiClient(
            httpClient: MockClient((_) async => _response({'id': 'same-user'})),
            tokenProvider: () async => 'real-token',
          )),
        ],
        child: const MaterialApp(home: SyncBackupScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('云同步'));
    await tester.pumpAndSettle();

    expect(find.text('账号已连接'), findsOneWidget);
    expect(find.textContaining('ApiException'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('cloud-account-entry')));
    await tester.pumpAndSettle();

    expect(find.text('账号云同步'), findsOneWidget);
    expect(find.byKey(const ValueKey('cloud-switch-account')), findsOneWidget);
    expect(find.byKey(const ValueKey('cloud-logout-account')), findsOneWidget);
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
    expect(prefs.getString('access_token'), 'renewed-token');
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
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('access_token'), 'new-session');
    expect(tester.takeException(), isNull);
  });
}

const _pendingQueue =
    '[{"local_id":"pending-1","entity_type":"pet","entity_id":"pet-1","action":"update","data":{"name":"unsynced"},"updated_at":"2026-11-03T00:00:00Z"}]';

Future<ProviderContainer> _pumpCloud(
  WidgetTester tester,
  Future<http.Response> Function(http.Request) handler,
) async {
  SharedPreferences.setMockInitialValues({
    'access_token': 'real-token',
    'sync_service_mode': 'cloud',
    'sync.pending_changes.v1': _pendingQueue,
  });
  await tester.binding.setSurfaceSize(const Size(390, 844));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final container = ProviderContainer(overrides: [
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
