import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/models/weight_record.dart';
import 'package:haypet_mobile/providers/weight_providers.dart';
import 'package:haypet_mobile/providers/expense_providers.dart';
import 'package:haypet_mobile/providers/event_providers.dart';
import 'package:haypet_mobile/repositories/in_memory_expense_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_event_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_weight_repository.dart';
import 'package:haypet_mobile/providers/pet_providers.dart';
import 'package:haypet_mobile/repositories/in_memory_pet_repository.dart';
import 'package:haypet_mobile/screens/insights/insights_placeholder.dart';
import 'package:haypet_mobile/theme/theme.dart';
import 'package:haypet_mobile/widgets/insights/insight_metric_grid.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final dark in [false, true]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets(
          'insights narrow theme=$dark scale=$scale metric content and controls',
          (tester) async {
        SharedPreferences.setMockInitialValues({});
        tester.view.physicalSize = const Size(320, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final repo = InMemoryPetRepository();
        await repo.createPet(const PetDraft(name: 'Insight QA', type: 'cat'));
        await tester.pumpWidget(ProviderScope(
          overrides: [
            petRepositoryProvider.overrideWithValue(repo),
            weightRepositoryProvider
                .overrideWithValue(InMemoryWeightRepository()),
            expenseRepositoryProvider
                .overrideWithValue(InMemoryExpenseRepository()),
            eventRepositoryProvider
                .overrideWithValue(InMemoryEventRepository()),
          ],
          child: MaterialApp(
            theme: dark ? HayPetTheme.dark : HayPetTheme.light,
            builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: child!),
            home: const Scaffold(body: InsightsPlaceholder()),
          ),
        ));
        await tester.pumpAndSettle();
        expect(find.byType(InsightMetricGrid), findsOneWidget);
        expect(tester.takeException(), isNull);
        final toolbar = find.byKey(const ValueKey('insights-filter-toolbar'));
        expect(toolbar, findsOneWidget);
        expect(tester.getSize(toolbar).height,
            lessThanOrEqualTo(scale == 1 ? 112 : 150));
        for (final name in ['weight', 'expense', 'event']) {
          final tab = find.byKey(ValueKey('insights-filter-$name'));
          expect(tab.hitTestable(), findsOneWidget);
          expect(tester.getSize(tab).height, greaterThanOrEqualTo(48));
          await tester.tap(tab);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
        for (final tooltip in ['上一个周期', '下一个周期', '最新', '分享', '选择时间范围']) {
          expect(find.byTooltip(tooltip).hitTestable(), findsOneWidget);
        }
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
                    find.widgetWithIcon(IconButton, Icons.chevron_left))
                .onPressed,
            isNull);
        expect(
            tester
                .widget<IconButton>(
                    find.widgetWithIcon(IconButton, Icons.chevron_right))
                .onPressed,
            isNull);
        expect(tester.takeException(), isNull);
      });
    }
  }
  testWidgets(
      'insights starts at newest old record, navigation and latest keep metrics aligned',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final pets = InMemoryPetRepository();
    final pet = await pets
        .createPet(const PetDraft(name: 'Old records QA', type: 'parrot'));
    final weights = InMemoryWeightRepository();
    await weights.createWeight(
        pet.id, const WeightDraft(weight: 42.5, date: '2025-02-11'));
    await tester.pumpWidget(ProviderScope(
      overrides: [
        petRepositoryProvider.overrideWithValue(pets),
        weightRepositoryProvider.overrideWithValue(weights),
        expenseRepositoryProvider
            .overrideWithValue(InMemoryExpenseRepository()),
        eventRepositoryProvider.overrideWithValue(InMemoryEventRepository()),
      ],
      child: MaterialApp(
          theme: HayPetTheme.light,
          home: const Scaffold(body: InsightsPlaceholder())),
    ));
    await tester.pumpAndSettle();
    String period() => tester
        .widget<Text>(find.byKey(const ValueKey('insights-period-label')))
        .data!;
    List<InsightMetric> metrics() => tester
        .widget<InsightMetricGrid>(find.byType(InsightMetricGrid))
        .metrics;
    expect(period(), '2025-02');
    expect(metrics().first.value, contains('42.5'));
    await tester.tap(find.byTooltip('上一个周期'));
    await tester.pumpAndSettle();
    expect(period(), '2025-01');
    expect(metrics().first.value, isNot(contains('42.5')));
    expect(find.textContaining('本周期暂无体重记录'), findsOneWidget);
    await tester.tap(find.byTooltip('最新'));
    await tester.pumpAndSettle();
    expect(period(), '2025-02');
    expect(metrics().first.value, contains('42.5'));
    await tester.tap(find.byKey(const ValueKey('insights-filter-expense')));
    await tester.pumpAndSettle();
    expect(period(), '2025-02');
    await tester.tap(find.byTooltip('选择时间范围'));
    await tester.pumpAndSettle();
    await tester.tap(find.ancestor(
        of: find.text('年'),
        matching: find.byWidgetPredicate((widget) => widget is PopupMenuItem)));
    await tester.pumpAndSettle();
    expect(period(), '2025');
    expect(tester.takeException(), isNull);
  });
}
