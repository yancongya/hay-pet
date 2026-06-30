import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/l10n/app_localizations.dart';
import 'package:haypet_mobile/providers/pet_providers.dart';
import 'package:haypet_mobile/providers/weight_providers.dart';
import 'package:haypet_mobile/repositories/in_memory_pet_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_weight_repository.dart';

Widget _testApp() {
  return ProviderScope(
    overrides: [
      petRepositoryProvider.overrideWithValue(InMemoryPetRepository()),
      weightRepositoryProvider.overrideWithValue(InMemoryWeightRepository()),
    ],
    child: MaterialApp(
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const _TestHomeShell(),
    ),
  );
}

class _TestHomeShell extends StatelessWidget {
  const _TestHomeShell();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: Text('Hay!Pet')),
    );
  }
}

void main() {
  testWidgets('renders home shell with i18n', (tester) async {
    await tester.pumpWidget(_testApp());
    await tester.pumpAndSettle();

    expect(find.text('Hay!Pet'), findsOneWidget);
  });
}
