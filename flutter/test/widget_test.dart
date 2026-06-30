import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/app.dart';
import 'package:haypet_mobile/providers/pet_providers.dart';
import 'package:haypet_mobile/providers/weight_providers.dart';
import 'package:haypet_mobile/repositories/in_memory_pet_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_weight_repository.dart';

ProviderScope _testApp() {
  return ProviderScope(
    overrides: [
      petRepositoryProvider.overrideWithValue(InMemoryPetRepository()),
      weightRepositoryProvider.overrideWithValue(InMemoryWeightRepository()),
    ],
    child: const HayPetApp(),
  );
}

void main() {
  testWidgets('renders web-like home shell', (tester) async {
    await tester.pumpWidget(_testApp());
    await tester.pumpAndSettle();

    expect(find.text('Hay!Pet'), findsOneWidget);
    expect(find.text('首页'), findsOneWidget);
    expect(find.text('档案'), findsOneWidget);
    expect(find.text('洞察'), findsOneWidget);
    expect(find.text('相册'), findsOneWidget);
    expect(find.byIcon(Icons.add), findsWidgets);
  });

  testWidgets('opens the details page from the bottom nav', (tester) async {
    await tester.pumpWidget(_testApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('档案'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
