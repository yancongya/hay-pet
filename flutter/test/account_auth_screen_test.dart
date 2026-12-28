import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/screens/auth/account_auth_screen.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:http/testing.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

void main() {
  testWidgets('unverified service does not receive account credentials',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(428, 882));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var requests = 0;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        serverConfiguredProvider.overrideWithValue(true),
        authServerCheckProvider.overrideWithValue((_) async => '服务不可达'),
        accountApiClientProvider.overrideWithValue(ApiClient(
          httpClient: MockClient((request) async {
            requests++;
            return http.Response('{}', 500);
          }),
        )),
      ],
      child: const MaterialApp(home: AccountAuthScreen()),
    ));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('auth-account')), 'qa');
    await tester.enterText(
        find.byKey(const ValueKey('auth-password')), 'test-only');
    await tester.ensureVisible(find.byKey(const ValueKey('auth-submit')));
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pumpAndSettle();
    expect(find.textContaining('服务端尚未通过验证'), findsOneWidget);
    expect(requests, 0);
  });
  testWidgets('unconfigured server never exposes credential fields',
      (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [serverConfiguredProvider.overrideWithValue(false)],
      child: const MaterialApp(home: AccountAuthScreen()),
    ));
    expect(find.byKey(const ValueKey('auth-account')), findsNothing);
    expect(find.byKey(const ValueKey('auth-password')), findsNothing);
    expect(find.byKey(const ValueKey('auth-submit')), findsNothing);
    expect(find.text('继续离线使用'), findsOneWidget);
  });
  testWidgets('account auth screen switches between login and registration',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(428, 882));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [serverConfiguredProvider.overrideWithValue(true)],
        child: const MaterialApp(home: AccountAuthScreen()),
      ),
    );

    expect(find.byKey(const ValueKey('auth-account')), findsOneWidget);
    await tester.tap(find.byTooltip('显示密码'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('隐藏密码'), findsOneWidget);
    await tester.tap(find.byTooltip('隐藏密码'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('auth-email')), findsNothing);
    expect(find.text('登录同一账号，在 Web 与 Flutter 间同步宠物数据'), findsOneWidget);

    await tester.tap(find.text('注册'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('auth-account')), findsNothing);
    expect(find.byKey(const ValueKey('auth-display-name')), findsOneWidget);
    expect(find.byKey(const ValueKey('auth-email')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('auth-confirm-password')),
      findsOneWidget,
    );
    expect(find.text('创建并登录'), findsOneWidget);
  });
}
