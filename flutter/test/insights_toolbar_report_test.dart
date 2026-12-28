import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/models/weight_record.dart';
import 'package:haypet_mobile/models/expense_record.dart';
import 'package:haypet_mobile/providers/pet_providers.dart';
import 'package:haypet_mobile/providers/weight_providers.dart';
import 'package:haypet_mobile/providers/expense_providers.dart';
import 'package:haypet_mobile/providers/event_providers.dart';
import 'package:haypet_mobile/providers/media_access_provider.dart';
import 'package:haypet_mobile/repositories/in_memory_pet_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_weight_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_expense_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_event_repository.dart';
import 'package:haypet_mobile/screens/insights/insights_placeholder.dart';
import 'package:haypet_mobile/screens/reports/report_print_dialog.dart';
import 'package:haypet_mobile/theme/appearance.dart';
import 'package:haypet_mobile/theme/theme.dart';
import 'package:haypet_mobile/utils/insights_metrics.dart';
import 'package:haypet_mobile/widgets/insights/insight_metric_grid.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/media_access_fixture.dart';
import 'support/specialized_ui_fixture.dart';

Future<void> _pumpInsights(
  WidgetTester tester, {
  bool withRecords = true,
  bool systemDisabled = false,
  HayPetTabMotion motion = HayPetTabMotion.system,
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
      FakeAccessibilityFeatures(disableAnimations: systemDisabled);
  addTearDown(
      tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue);
  final petRepository = InMemoryPetRepository();
  final pet = await petRepository
      .createPet(const PetDraft(name: 'QA pet', type: 'parrot'));
  final weights = InMemoryWeightRepository();
  final expenses = InMemoryExpenseRepository();
  if (withRecords) {
    await weights.createWeight(
        pet.id, const WeightDraft(weight: 42.5, date: '2025-02-11'));
    await expenses.createExpense(pet.id,
        const ExpenseDraft(amount: 39, category: 'food', date: '2025-04-09'));
  }
  final media = testMediaAccess();
  addTearDown(media.dispose);
  var theme = HayPetTheme.forBrightness(Brightness.light,
      appearance: HayPetAppearance(tabMotion: motion));
  if (!kIsWeb && Platform.environment['HAYPET_SPECIAL_QA_FONT'] != null) {
    theme = theme.copyWith(
      textTheme: theme.textTheme.apply(fontFamily: 'Noto Sans SC'),
      primaryTextTheme:
          theme.primaryTextTheme.apply(fontFamily: 'Noto Sans SC'),
    );
  }
  await tester.pumpWidget(ProviderScope(
    overrides: [
      petRepositoryProvider.overrideWithValue(petRepository),
      weightRepositoryProvider.overrideWithValue(weights),
      expenseRepositoryProvider.overrideWithValue(expenses),
      eventRepositoryProvider.overrideWithValue(InMemoryEventRepository()),
      mediaAccessProvider.overrideWithValue(media),
    ],
    child: RepaintBoundary(
      key: const ValueKey('specialized-qa-capture'),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(disableAnimations: systemDisabled),
          child: child!,
        ),
        home: const Scaffold(body: InsightsPlaceholder()),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

Finder get _latest => find.byKey(const ValueKey('insights-go-latest'));
Finder get _paper => find.byKey(const ValueKey('report-visible-paper'));

String _period(WidgetTester tester) => tester
    .widget<Text>(find.byKey(const ValueKey('insights-period-label')))
    .data!;

Future<void> _selectAll(WidgetTester tester) async {
  await tester.tap(find.byTooltip('选择时间范围'));
  await tester.pumpAndSettle();
  await tester.tap(find.ancestor(
    of: find.text('全部时间'),
    matching: find.byWidgetPredicate((widget) => widget is PopupMenuItem),
  ));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadSpecializedQaFonts);
  testWidgets('latest goes to selected record type; all-time returns to month',
      (tester) async {
    await _pumpInsights(tester);
    expect(_period(tester), '2025-04');
    await tester.tap(_latest);
    await tester.pumpAndSettle();
    expect(_period(tester), '2025-02');
    expect(
        tester
            .widget<InsightMetricGrid>(find.byType(InsightMetricGrid))
            .metrics
            .first
            .value,
        contains('42.5'));
    await tester.tap(_latest);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('已在最新记录周期'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    await _selectAll(tester);
    expect(_period(tester), '全部');
    expect(tester.widget<IconButton>(_latest).onPressed, isNotNull);
    await tester.tap(_latest);
    await tester.pumpAndSettle();
    expect(_period(tester), '2025-02');
    await tester.tap(find.byKey(const ValueKey('insights-filter-expense')));
    await tester.pumpAndSettle();
    await tester.tap(_latest);
    await tester.pumpAndSettle();
    expect(_period(tester), '2025-04');
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'latest with no data still explains current period and resets all-time',
      (tester) async {
    await _pumpInsights(tester, withRecords: false);
    final expected =
        buildInsightPeriod(InsightScope.month, DateTime.now()).label;
    expect(_period(tester), expected);
    await tester.tap(_latest);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('暂无记录，已在当前周期'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    await _selectAll(tester);
    await tester.tap(_latest);
    await tester.pumpAndSettle();
    expect(_period(tester), expected);
    expect(tester.takeException(), isNull);
  });

  for (final (motion, systemDisabled, animated) in [
    (HayPetTabMotion.system, false, true),
    (HayPetTabMotion.system, true, false),
    (HayPetTabMotion.slide, true, true),
    (HayPetTabMotion.reduced, false, false),
  ]) {
    testWidgets(
        'insight share print motion: ${motion.name} platformReduced=$systemDisabled',
        (tester) async {
      await _pumpInsights(tester,
          motion: motion, systemDisabled: systemDisabled);
      await tester.tap(_latest);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('分享'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      final report =
          tester.widget<ReportPrintDialog>(find.byType(ReportPrintDialog));
      expect(report.kind, FlutterReportKind.weight);
      expect(report.metrics.period.label, '2025-02');
      final openingHeight = tester.getSize(_paper).height;
      if (motion == HayPetTabMotion.slide) {
        await captureSpecializedQa(tester, 'insight-share-print-opening');
      }
      final action = find.text('下载图片');
      expect(action, findsOneWidget);
      final share = find.text('系统分享');
      expect(share, findsOneWidget);
      if (animated) {
        expect(openingHeight, lessThan(100));
        expect(action.hitTestable(), findsNothing);
        expect(share.hitTestable(), findsNothing);
        await tester.pump(const Duration(milliseconds: 1800));
        final middleHeight = tester.getSize(_paper).height;
        if (motion == HayPetTabMotion.slide) {
          await captureSpecializedQa(tester, 'insight-share-print-middle');
        }
        expect(middleHeight, greaterThan(openingHeight + 10));
        expect(middleHeight, lessThan(700));
        expect(action.hitTestable(), findsNothing);
        expect(share.hitTestable(), findsNothing);
      } else {
        expect(openingHeight, greaterThan(700));
      }
      // The dialog route and its underlying dashboard may continue scheduling
      // frames; advance the known print/route durations and check actual UI.
      await tester.pump(const Duration(milliseconds: 2200));
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.getSize(_paper).height, greaterThan(700));
      if (motion == HayPetTabMotion.slide) {
        await captureSpecializedQa(tester, 'insight-share-print-complete');
      }
      expect(action.hitTestable(), findsOneWidget);
      expect(share.hitTestable(), findsOneWidget);
      expect(
          tester.getSize(find.byKey(const ValueKey('report-export-artwork'))),
          const Size(372, 820));
      await tester.tap(find.byTooltip('关闭报告预览'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump();
      expect(find.byType(ReportPrintDialog), findsNothing);
      expect(_period(tester), '2025-02');
      expect(tester.takeException(), isNull);
    });
  }
}
