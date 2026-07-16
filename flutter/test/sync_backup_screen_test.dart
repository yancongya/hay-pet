import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/screens/settings/sync_backup_screen.dart';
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
      const ProviderScope(
        child: MaterialApp(home: SyncBackupScreen()),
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
}
