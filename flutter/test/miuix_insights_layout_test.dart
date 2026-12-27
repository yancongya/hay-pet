import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/models/pet.dart';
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
          overrides: [petRepositoryProvider.overrideWithValue(repo)],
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
        for (final label in ['花费', '事件']) {
          final row = find.byType(SingleChildScrollView).first;
          await tester.drag(row, const Offset(-240, 0));
          await tester.pumpAndSettle();
          final tab = find.text(label).first;
          await tester.ensureVisible(tab);
          await tester.pumpAndSettle();
          expect(tab.hitTestable(), findsOneWidget);
          await tester.tap(tab);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      });
    }
  }
}
