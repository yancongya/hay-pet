import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/l10n/app_localizations.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/providers/pet_providers.dart';
import 'package:haypet_mobile/providers/unified_records_provider.dart';
import 'package:haypet_mobile/utils/record_projection.dart';
import 'package:haypet_mobile/repositories/in_memory_pet_repository.dart';
import 'package:haypet_mobile/screens/home/home_screen.dart';
import 'package:haypet_mobile/theme/theme.dart';
import 'package:haypet_mobile/widgets/dashboard_page.dart';
import 'package:haypet_mobile/widgets/hay_pet_bottom_bar.dart';
import 'package:haypet_mobile/widgets/stat_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final width in [320.0, 390.0, 768.0, 1280.0]) {
    for (final dark in [false, true]) {
      for (final language in ['zh', 'en']) {
        for (final scale in [1.0, 2.0]) {
          testWidgets('navigation ${width.toInt()} $dark $language $scale',
              (tester) async {
            tester.view.physicalSize = Size(width, 844);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            var index = 0;
            var addCount = 0;
            await tester.pumpWidget(MaterialApp(
              theme: dark ? HayPetTheme.dark : HayPetTheme.light,
              locale: Locale(language),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: StatefulBuilder(
                  builder: (context, setState) => Scaffold(
                        body: const SizedBox.expand(key: ValueKey('body')),
                        bottomNavigationBar: HayPetBottomBar(
                          currentIndex: index,
                          onTabTap: (i) => setState(() => index = i),
                          onCenterTap: () => addCount++,
                        ),
                      )),
            ));
            final nav = find.byType(HayPetBottomBar);
            expect(tester.getRect(find.byKey(const ValueKey('body'))).bottom,
                lessThanOrEqualTo(tester.getRect(nav).top));
            expect(find.byKey(const ValueKey('bottom-tab-3')), findsNothing);
            final add = find.byKey(const ValueKey('bottom-add-record'));
            expect(tester.getCenter(add).dx, closeTo(width / 2, 0.5));
            for (final i in [0, 1, 2, 4]) {
              final tab = find.byKey(ValueKey('bottom-tab-$i'));
              expect(tester.getSize(tab).width, greaterThanOrEqualTo(48));
              expect(tester.getSize(tab).height, greaterThanOrEqualTo(48));
              await tester.tap(tab);
              await tester.pumpAndSettle();
              expect(index, i);
            }
            await tester.tap(find.byKey(const ValueKey('bottom-add-record')));
            expect(addCount, 1);
            expect(tester.takeException(), isNull);
          });
        }
      }
    }
  }

  for (final dark in [false, true]) {
    testWidgets('narrow large-text dashboard cards and scroll $dark',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(320, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repo = InMemoryPetRepository();
      final pet =
          await repo.createPet(const PetDraft(name: '很长的测试宠物名字', type: 'cat'));
      await tester.pumpWidget(ProviderScope(
        overrides: [petRepositoryProvider.overrideWithValue(repo)],
        child: MaterialApp(
          theme: dark ? HayPetTheme.dark : HayPetTheme.light,
          locale: const Locale('zh'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: Scaffold(
              body: DashboardPage(
                  pet: pet, onCreatePet: () {}, onViewDetails: () {})),
        ),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(find.text('最新体重'), 200);
      expect(find.byType(StatCard), findsWidgets);
      await tester.scrollUntilVisible(find.text('最近记录'), 200);
      expect(find.text('最近记录').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets(
      'actual shell reserves the bottom bar instead of painting beneath it',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(ProviderScope(
      overrides: [
        petRepositoryProvider.overrideWithValue(InMemoryPetRepository())
      ],
      child: MaterialApp(
        theme: HayPetTheme.light,
        locale: const Locale('zh'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const HomeScreen(),
      ),
    ));
    await tester.pumpAndSettle();
    final dashboard = tester.getRect(find.byType(DashboardPage));
    final nav = tester.getRect(find.byType(HayPetBottomBar));
    expect(dashboard.bottom, lessThanOrEqualTo(nav.top));
    expect(tester.takeException(), isNull);
  });
  testWidgets('recent records preserve weight unit and expense amount',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repo = InMemoryPetRepository();
    final pet =
        await repo.createPet(const PetDraft(name: 'Recent QA', type: 'cat'));
    final items = [
      UnifiedRecord(
          id: 'w',
          type: 'weight',
          date: DateTime(2026, 12, 27),
          title: '体重',
          subtitle: 'QA weight',
          trailing: '44.5',
          trailingSuffix: 'g',
          icon: Icons.monitor_weight_outlined,
          iconColor: Colors.green,
          titleColor: Colors.green,
          raw: Object()),
      UnifiedRecord(
          id: 'e',
          type: 'expense',
          date: DateTime(2026, 12, 26),
          title: '食物',
          subtitle: 'QA expense',
          trailing: '￥12.30',
          icon: Icons.payments_outlined,
          iconColor: Colors.purple,
          titleColor: Colors.purple,
          raw: Object()),
    ];
    await tester.pumpWidget(ProviderScope(
      overrides: [
        petRepositoryProvider.overrideWithValue(repo),
        unifiedRecordsProvider.overrideWithValue(items)
      ],
      child: MaterialApp(
          theme: HayPetTheme.light,
          home: Scaffold(
              body: DashboardPage(
                  pet: pet, onCreatePet: () {}, onViewDetails: () {}))),
    ));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('44.5 g'), 200);
    expect(find.text('44.5 g'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('￥12.30'), 200);
    expect(find.text('￥12.30'), findsOneWidget);
    expect(find.text('食物 · QA expense'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
