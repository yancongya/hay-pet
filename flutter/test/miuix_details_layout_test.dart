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
      testWidgets('details 320 dp $dark $scale filters and calendar',
          (tester) async {
        SharedPreferences.setMockInitialValues({});
        tester.view.physicalSize = const Size(320, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final repo = InMemoryPetRepository();
        await repo.createPet(const PetDraft(name: 'Details QA', type: 'cat'));
        await tester.pumpWidget(ProviderScope(
          overrides: [petRepositoryProvider.overrideWithValue(repo)],
          child: MaterialApp(
            theme: dark ? HayPetTheme.dark : HayPetTheme.light,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: Scaffold(body: DetailsScreen(onAddWeight: () {})),
          ),
        ));
        await tester.pumpAndSettle();
        expect(find.text('明细'), findsOneWidget);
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
        final row = find.byType(SingleChildScrollView).at(1);
        await tester.drag(row, const Offset(-1000, 0));
        await tester.pumpAndSettle();
        final calendar = find.text('日历');
        await tester.ensureVisible(calendar);
        await tester.pumpAndSettle();
        expect(calendar.hitTestable(), findsOneWidget);
        await tester.tap(calendar);
        await tester.pumpAndSettle();
        expect(find.text('当天记录'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
