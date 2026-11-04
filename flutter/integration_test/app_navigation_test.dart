import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:haypet_mobile/main.dart' as app;

// Run on a fresh emulator installation. This checks the real app bootstrap,
// platform plugins and visitor navigation, not authenticated sync or audio.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('native startup and account entry have no rendering errors',
      (tester) async {
    await app.main();
    await tester.pumpAndSettle(const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate, const Duration(seconds: 30));
    expect(find.byKey(const ValueKey('bottom-tab-0')), findsOneWidget);
    expect(tester.takeException(), isNull);

    final login = find.text('登录或注册');
    expect(login, findsOneWidget,
        reason: 'Use a fresh test emulator with no existing account session');
    await tester.tap(login);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('auth-account')), findsOneWidget);
    await tester.tap(find.text('注册'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('auth-email')), findsOneWidget);
    expect(find.byKey(const ValueKey('auth-confirm-password')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
