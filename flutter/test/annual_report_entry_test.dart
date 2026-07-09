import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/l10n/app_localizations.dart';
import 'package:haypet_mobile/providers/event_providers.dart';
import 'package:haypet_mobile/providers/expense_providers.dart';
import 'package:haypet_mobile/providers/pet_providers.dart';
import 'package:haypet_mobile/providers/weight_providers.dart';
import 'package:haypet_mobile/repositories/in_memory_event_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_expense_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_pet_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_weight_repository.dart';
import 'package:haypet_mobile/screens/home/home_screen.dart';

void main() {
  testWidgets('annual report entry asks for year before generating',
      (tester) async {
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
  });
}
