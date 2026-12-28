import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/models/weight_record.dart';
import 'package:haypet_mobile/providers/event_providers.dart';
import 'package:haypet_mobile/providers/expense_providers.dart';
import 'package:haypet_mobile/providers/pet_providers.dart';
import 'package:haypet_mobile/providers/weight_providers.dart';
import 'package:haypet_mobile/repositories/in_memory_event_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_expense_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_pet_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_weight_repository.dart';
import 'package:haypet_mobile/screens/insights/insights_placeholder.dart';
import 'package:haypet_mobile/utils/weight_units.dart';
import 'package:haypet_mobile/widgets/insights/insight_metric_grid.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final scenario in [
    (
      unit: WeightUnit.gram,
      values: [46.0, 46.2, 46.1],
      summary: ['46.1 g', '46.2 g', '46.0 g', '46.1 g'],
      change: '0.1 g',
      zero: '0.0 g',
    ),
    (
      unit: WeightUnit.kilogram,
      values: [10.12, 10.16, 10.14],
      summary: ['10.14 kg', '10.16 kg', '10.12 kg', '10.14 kg'],
      change: '0.02 kg',
      zero: '0.00 kg',
    ),
    (
      unit: WeightUnit.pound,
      values: [10.12, 10.16, 10.14],
      summary: ['10.14 lb', '10.16 lb', '10.12 lb', '10.14 lb'],
      change: '0.02 lb',
      zero: '0.00 lb',
    ),
  ]) {
    final grams = scenario.values
        .map((value) => weightToGrams(value, scenario.unit.label))
        .toList();

    testWidgets('${scenario.unit.label} summary preserves display precision',
        (tester) async {
      await _pumpInsights(tester, grams: grams, unit: scenario.unit);

      _expectSummary(tester, scenario.summary);
      await _expectStatus(tester, '本周期体重上升 ${scenario.change}');
    });

    testWidgets('${scenario.unit.label} decrease preserves display precision',
        (tester) async {
      await _pumpInsights(
        tester,
        grams: grams.reversed.toList(),
        unit: scenario.unit,
      );

      await _expectStatus(tester, '本周期体重下降 ${scenario.change}');
    });

    testWidgets('${scenario.unit.label} zero is not treated as missing',
        (tester) async {
      await _pumpInsights(tester, grams: [0], unit: scenario.unit);

      _expectSummary(tester, List.filled(4, scenario.zero));
      await _expectStatus(tester, '本周期体重保持稳定');
    });

    testWidgets('${scenario.unit.label} missing weights keep placeholders',
        (tester) async {
      final container = await _pumpInsights(tester, unit: scenario.unit);

      expect(container.read(weightStateProvider).latestWeight, isNull);
      _expectSummary(tester, List.filled(4, '--'));
      await _expectStatus(tester, '暂无体重分析');
    });
  }

  testWidgets('unit changes format the same fractional gram record',
      (tester) async {
    final container = await _pumpInsights(tester, grams: [46.1]);

    for (final (unit, expected) in [
      (WeightUnit.gram, '46.1 g'),
      (WeightUnit.kilogram, '0.05 kg'),
      (WeightUnit.pound, '0.10 lb'),
    ]) {
      container.read(weightStateProvider.notifier).setUnit(unit);
      await tester.pumpAndSettle();

      _expectSummary(tester, List.filled(4, expected));
      expect(container.read(weightStateProvider).latestWeight, 46.1);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('missing active pet keeps the selection empty state',
      (tester) async {
    await _pumpInsights(tester, withPet: false);

    expect(find.text('先选择一只宠物，再查看洞察。'), findsOneWidget);
    expect(find.byType(InsightMetricGrid), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

Future<ProviderContainer> _pumpInsights(
  WidgetTester tester, {
  List<double> grams = const [],
  WeightUnit unit = WeightUnit.gram,
  bool withPet = true,
}) async {
  SharedPreferences.setMockInitialValues({});
  await tester.binding.setSurfaceSize(const Size(390, 844));
  addTearDown(() => tester.binding.setSurfaceSize(null));

  final pets = InMemoryPetRepository();
  final weights = InMemoryWeightRepository();
  if (withPet) {
    final pet = await pets.createPet(
      const PetDraft(name: 'Precision', type: 'cat'),
    );
    for (var i = 0; i < grams.length; i++) {
      await weights.createWeight(
        pet.id,
        WeightDraft(
          weight: grams[i],
          date: DateTime(2026, 1, i + 1).toIso8601String(),
        ),
      );
    }
  }

  final container = ProviderContainer(overrides: [
    petRepositoryProvider.overrideWithValue(pets),
    weightRepositoryProvider.overrideWithValue(weights),
    expenseRepositoryProvider.overrideWithValue(InMemoryExpenseRepository()),
    eventRepositoryProvider.overrideWithValue(InMemoryEventRepository()),
  ]);
  addTearDown(container.dispose);
  await container.read(petStateProvider.notifier).loadPets();
  await container.read(weightStateProvider.notifier).loadWeights();
  container.read(weightStateProvider.notifier)
    ..setUnit(unit)
    ..setRange(WeightRange.all);
  await container.read(expenseStateProvider.notifier).loadExpenses();
  await container.read(eventStateProvider.notifier).loadEvents();

  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: const MaterialApp(
      home: Scaffold(body: InsightsPlaceholder()),
    ),
  ));
  await tester.pumpAndSettle();
  if (withPet) {
    await tester.tap(find.byTooltip('选择时间范围'));
    await tester.pumpAndSettle();
    await tester.tap(find.ancestor(
        of: find.text('全部时间'),
        matching: find.byWidgetPredicate((widget) => widget is PopupMenuItem)));
    await tester.pumpAndSettle();
  }
  expect(tester.takeException(), isNull);
  return container;
}

void _expectSummary(WidgetTester tester, List<String> expected) {
  final grid = find.byType(InsightMetricGrid);
  final metrics = tester.widget<InsightMetricGrid>(grid).metrics;
  expect(metrics.map((metric) => metric.label), ['最新', '最高', '最低', '基准']);
  expect(metrics.map((metric) => metric.value), expected);
  for (final value in expected.toSet()) {
    expect(
      find.descendant(of: grid, matching: find.text(value)),
      findsNWidgets(expected.where((item) => item == value).length),
    );
  }
}

Future<void> _expectStatus(WidgetTester tester, String status) async {
  await tester.scrollUntilVisible(
    find.text(status),
    200,
    scrollable: find.byType(Scrollable).first,
  );
  expect(find.text(status), findsOneWidget);
  expect(tester.takeException(), isNull);
}
