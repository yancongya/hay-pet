import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/screens/auth/account_auth_screen.dart';

void main() {
  testWidgets('account auth screen switches between login and registration',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(428, 882));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: AccountAuthScreen()),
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
