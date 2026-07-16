import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/l10n/app_localizations.dart';
import 'package:haypet_mobile/providers/pet_providers.dart';
import 'package:haypet_mobile/repositories/in_memory_pet_repository.dart';
import 'package:haypet_mobile/screens/home/home_screen.dart';
import 'package:haypet_mobile/widgets/auth/demo_mode_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('app opens on home and add pet enters the real profile form',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(428, 882));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          petRepositoryProvider.overrideWithValue(InMemoryPetRepository()),
        ],
        child: const MaterialApp(
          locale: Locale('zh'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: HomeScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('还没有添加宠物'), findsOneWidget);
    expect(find.byKey(const ValueKey('bottom-tab-0')), findsOneWidget);

    await tester.tap(find.text('添加宠物'));
    await tester.pumpAndSettle();

    expect(find.text('宠物档案'), findsOneWidget);
    expect(find.text('还没有宠物档案'), findsOneWidget);
    expect(find.textContaining('待接入'), findsNothing);
  });

  testWidgets('entering demo mode completes dialog transition safely',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(428, 882));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          locale: Locale('zh'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Scaffold(body: DemoModeButton()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('游客体验'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '自动化验收');
    await tester.tap(find.text('进入体验'));
    await tester.pump(const Duration(seconds: 1));

    expect(find.textContaining('已进入游客模式'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
