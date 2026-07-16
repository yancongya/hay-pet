import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/l10n/app_localizations.dart';
import 'package:haypet_mobile/providers/event_providers.dart';
import 'package:haypet_mobile/providers/expense_providers.dart';
import 'package:haypet_mobile/providers/pet_providers.dart';
import 'package:haypet_mobile/providers/photo_providers.dart';
import 'package:haypet_mobile/providers/weight_providers.dart';
import 'package:haypet_mobile/repositories/in_memory_event_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_expense_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_pet_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_photo_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_weight_repository.dart';
import 'package:haypet_mobile/screens/home/home_screen.dart';

void main() {
  testWidgets('annual report entry asks for year before generating',
      (tester) async {
    tester.view.physicalSize = const Size(428, 882);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          petRepositoryProvider.overrideWithValue(
            InMemoryPetRepository(seedMock: true),
          ),
          weightRepositoryProvider.overrideWithValue(
            InMemoryWeightRepository(seedMock: true),
          ),
          expenseRepositoryProvider.overrideWithValue(
            InMemoryExpenseRepository(seedMock: true),
          ),
          eventRepositoryProvider.overrideWithValue(
            InMemoryEventRepository(seedMock: true),
          ),
          photoRepositoryProvider.overrideWithValue(
            InMemoryPhotoRepository(),
          ),
        ],
        child: const MaterialApp(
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
    await tester.pump(const Duration(milliseconds: 800));

    await tester.tap(find.byIcon(Icons.auto_awesome));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('生成年度报告'), findsOneWidget);
    expect(find.text('2026 年度小传'), findsOneWidget);
    expect(find.text('口粮补给官'), findsNothing);

    await tester.ensureVisible(find.text('2026 年度小传'));
    await tester.pump(const Duration(milliseconds: 120));
    await tester.tap(
      find.ancestor(
        of: find.text('2026 年度小传'),
        matching: find.byType(InkWell),
      ),
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 100));

    expect(find.textContaining('成长小传'), findsWidgets);
    expect(find.text('年度回顾'), findsOneWidget);
    expect(find.text('生成年度海报'), findsNothing);

    for (var i = 0; i < 7; i++) {
      await tester.fling(find.byType(PageView), const Offset(0, -620), 1200);
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
    }

    expect(find.text('年度称号'), findsOneWidget);
    expect(find.text('生成年度海报'), findsWidgets);

    await tester.tap(find.byIcon(Icons.ios_share));
    await tester.pump(const Duration(milliseconds: 4200));

    expect(find.text('下载图片'), findsOneWidget);
  });
}
