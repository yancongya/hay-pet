import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/providers/pet_providers.dart';
import 'package:haypet_mobile/repositories/in_memory_pet_repository.dart';
import 'package:haypet_mobile/screens/details_screen.dart';
import 'package:haypet_mobile/theme/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final dark in [false, true]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('details 320 dp $dark $scale filters and calendar', (
        tester,
      ) async {
        SharedPreferences.setMockInitialValues({});
        tester.view.physicalSize = const Size(320, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final repo = InMemoryPetRepository();
        await repo.createPet(const PetDraft(name: 'Details QA', type: 'cat'));
        await tester.pumpWidget(
          ProviderScope(
            overrides: [petRepositoryProvider.overrideWithValue(repo)],
            child: MaterialApp(
              theme: dark ? HayPetTheme.dark : HayPetTheme.light,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: Scaffold(body: DetailsScreen(onAddWeight: () {})),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final toolbar = find.byKey(const ValueKey('details-filter-toolbar'));
        expect(toolbar, findsOneWidget);
        expect(
          tester.getSize(toolbar).height,
          lessThanOrEqualTo(scale == 1 ? 112 : 150),
        );
        for (final name in ['all', 'weight', 'expense', 'event']) {
          final filter = find.byKey(ValueKey('details-filter-$name'));
          expect(filter.hitTestable(), findsOneWidget);
          expect(tester.getSize(filter).height, greaterThanOrEqualTo(48));
        }
        final next = find.byTooltip('下一个周期');
        expect(next.hitTestable(), findsOneWidget);
        await tester.tap(find.byTooltip('选择时间范围'));
        await tester.pumpAndSettle();
        await tester.tap(find.ancestor(
            of: find.text('全部时间'),
            matching:
                find.byWidgetPredicate((widget) => widget is PopupMenuItem)));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<IconButton>(
                find.widgetWithIcon(IconButton, Icons.chevron_right),
              )
              .onPressed,
          isNull,
        );
        expect(tester.takeException(), isNull);
        final search = find.byTooltip('搜索记录');
        expect(tester.getSize(search).height, greaterThanOrEqualTo(48));
        await tester.tap(search);
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'QA');
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.tap(search);
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('更多筛选'));
        await tester.pumpAndSettle();
        final calendar = find.ancestor(
            of: find.text('日历'),
            matching: find
                .byWidgetPredicate((widget) => widget is CheckedPopupMenuItem));
        expect(calendar, findsOneWidget);
        await tester.tap(calendar);
        await tester.pumpAndSettle();
        expect(find.text('当天记录'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
