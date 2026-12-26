import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:haypet_mobile/l10n/app_localizations.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/providers/pet_providers.dart';
import 'package:haypet_mobile/repositories/in_memory_pet_repository.dart';
import 'package:haypet_mobile/screens/pet_profile/pet_profile_screen.dart';

void main() {
  testWidgets('pet profile uses synchronized tags and a date picker',
      (tester) async {
    final repository = InMemoryPetRepository();
    await repository.createPet(
      const PetDraft(
        name: '小绿',
        type: 'parrot',
        species: 'budgerigar',
        color: 'green',
        gender: 'male',
        birthDate: '2020-01-01',
        neutered: false,
        avatarUrl: '/defaults/bird-avatar-green.svg',
        personalityTags: ['活泼', '亲人'],
        habitTags: ['活泼', '爱唱歌'],
      ),
    );

    await tester.binding.setSurfaceSize(const Size(428, 882));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [petRepositoryProvider.overrideWithValue(repository)],
        child: const MaterialApp(
          locale: Locale('zh'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: PetProfileScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('鹦鹉 · 虎皮鹦鹉 · 绿色'), findsOneWidget);
    expect(find.byType(SvgPicture), findsWidgets);

    await tester.drag(find.byType(ListView).last, const Offset(0, -500));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('profile-edit-birthDate')));
    await tester.pumpAndSettle();
    expect(
        find.byKey(const ValueKey('profile-date-birthDate')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('profile-date-birthDate')));
    await tester.pumpAndSettle();
    expect(find.text('选择日期'), findsOneWidget);
    expect(find.text('取消'), findsOneWidget);
    expect(find.text('确定'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();

    await tester
        .tap(find.byKey(const ValueKey('profile-clear-date-birthDate')));
    await tester.tap(find.byIcon(Icons.check).first);
    await tester.pumpAndSettle();
    expect((await repository.listPets()).single.birthDate, isNull);

    await tester.drag(find.byType(ListView).last, const Offset(0, -650));
    await tester.pumpAndSettle();
    expect(find.text('活泼'), findsNWidgets(2));
    expect(find.text('亲人'), findsOneWidget);
    expect(find.text('爱唱歌'), findsOneWidget);
    final tagDeleteIcons = find.descendant(
      of: find.byKey(const ValueKey('profile-tags-section')),
      matching: find.byIcon(Icons.close),
    );
    expect(tagDeleteIcons, findsNWidgets(4));
    await tester.tap(tagDeleteIcons.first);
    await tester.pumpAndSettle();
    expect((await repository.listPets()).single.personalityTags,
        isNot(contains('活泼')));
    final saved = (await repository.listPets()).single;
    expect(saved.personalityTags, ['亲人']);
    expect(saved.habitTags, ['活泼', '爱唱歌']);
    expect(saved.neutered, isFalse);
  });
}
