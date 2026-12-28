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

    await tester.scrollUntilVisible(
        find.byKey(const ValueKey('profile-tags-section')), 300,
        scrollable: find.byType(Scrollable).first);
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

  testWidgets(
      'profile layout moves fields, creates and retains custom text, resets without data loss',
      (tester) async {
    final repository = InMemoryPetRepository();
    await repository.createPet(const PetDraft(
        name: 'QA宠物',
        acquisitionPrice: 123.45,
        contractDate: '2025-01-01',
        medicalHistory: '历史资料'));
    await tester.binding.setSurfaceSize(const Size(390, 820));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(ProviderScope(
      overrides: [petRepositoryProvider.overrideWithValue(repository)],
      child: const MaterialApp(
          locale: Locale('zh'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate
          ],
          home: PetProfileScreen()),
    ));
    await tester.pumpAndSettle();
    Future<void> tapKey(String key) async {
      final finder = find.byKey(ValueKey(key));
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await tester.scrollUntilVisible(
        find.byKey(const ValueKey('profile-edit-layout')), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('基础档案'), findsOneWidget);
    expect(find.text('签订契约时间'), findsOneWidget);
    expect(find.text('123.45 CNY'), findsOneWidget);
    await tapKey('profile-edit-layout');
    // Reorder using the real drag handle, and move a built-in field to custom.
    final handle = find.byKey(const ValueKey('profile-drag-name'));
    await Scrollable.ensureVisible(tester.element(handle), alignment: 0.3);
    await tester.pumpAndSettle();
    final before = tester.getCenter(handle);
    final target =
        tester.getCenter(find.byKey(const ValueKey('profile-drag-type')));
    final gesture = await tester.startGesture(before);
    await tester.pump(const Duration(milliseconds: 100));
    await gesture.moveBy(const Offset(0, 12));
    await tester.pump(const Duration(milliseconds: 100));
    await gesture.moveTo(target + const Offset(0, 55));
    await tester.pump(const Duration(milliseconds: 250));
    await gesture.up();
    await tester.pumpAndSettle();
    await tapKey('profile-visibility-bandNumber');
    await tapKey('profile-add-custom');
    await tester.enterText(
        find.byKey(const ValueKey('profile-custom-title')), '最爱食物');
    await tester.enterText(
        find.byKey(const ValueKey('profile-custom-content')), '小米');
    await tester.tap(find.byKey(const ValueKey('profile-custom-confirm')));
    await tester.pumpAndSettle();
    await tapKey('profile-save-layout-bottom');
    var pet = (await repository.listPets()).single;
    expect(pet.hiddenProfileFields, contains('bandNumber'));
    expect(pet.customProfileFields.single.title, '最爱食物');
    expect(pet.customProfileFields.single.content, '小米');
    expect(pet.profileFieldOrder.indexOf('type'),
        lessThan(pet.profileFieldOrder.indexOf('name')));
    expect(pet.acquisitionPrice, 123.45);
    expect(pet.medicalHistory, '历史资料');
    await tapKey('profile-edit-layout');
    await tapKey('profile-reset-layout');
    await tapKey('profile-save-layout');
    pet = (await repository.listPets()).single;
    expect(pet.hiddenProfileFields, isNot(contains('bandNumber')));
    expect(pet.profileFieldOrder.first, 'name');
    expect(pet.customProfileFields.single.content, '小米');
    expect(pet.hiddenProfileFields,
        contains('custom:${pet.customProfileFields.single.id}'));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'acquisition price rejects invalid values, saves and clears independently',
      (tester) async {
    final repository = InMemoryPetRepository();
    await repository.createPet(const PetDraft(name: 'QA宠物', notes: '保留'));
    await tester.binding.setSurfaceSize(const Size(390, 820));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(ProviderScope(
      overrides: [petRepositoryProvider.overrideWithValue(repository)],
      child: const MaterialApp(
          locale: Locale('zh'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate
          ],
          home: PetProfileScreen()),
    ));
    await tester.pumpAndSettle();
    final edit = find.byKey(const ValueKey('profile-edit-acquisitionPrice'));
    await tester.scrollUntilVisible(edit, 250,
        scrollable: find.byType(Scrollable).first);
    await Scrollable.ensureVisible(tester.element(edit), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(edit);
    await tester.pumpAndSettle();
    final input = find.descendant(
        of: find.byKey(const ValueKey('profile-text-acquisitionPrice')),
        matching: find.byType(TextField));
    await tester.enterText(input, '-1');
    final save = find.byTooltip('保存');
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect((await repository.listPets()).single.acquisitionPrice, isNull);
    await tester.enterText(input, '88.50');
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect((await repository.listPets()).single.acquisitionPrice, 88.5);
    await Scrollable.ensureVisible(tester.element(edit), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(edit);
    await tester.pumpAndSettle();
    await tester.enterText(input, '');
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
    final pet = (await repository.listPets()).single;
    expect(pet.acquisitionPrice, isNull);
    expect(pet.notes, '保留');
    expect(tester.takeException(), isNull);
  });

  for (final brightness in [Brightness.light, Brightness.dark]) {
    testWidgets(
        'profile layout and long custom fields at narrow 2x ${brightness.name}',
        (tester) async {
      final repository = InMemoryPetRepository();
      await repository.createPet(const PetDraft(
        name: 'QA宠物',
        type: 'cat',
        acquisitionPrice: 0,
        profileFieldOrder: ['name', 'custom:demo'],
        hiddenProfileFields: ['custom:demo', 'medicalHistory'],
        customProfileFields: [
          PetCustomField(
              id: 'demo',
              title: '自定义非常长的标题以检查换行和文字溢出',
              content: '这是自定义长文本，用于检查档案布局在窄屏放大字体情况下的行为。')
        ],
      ));
      await tester.binding.setSurfaceSize(const Size(320, 780));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(ProviderScope(
        overrides: [petRepositoryProvider.overrideWithValue(repository)],
        child: MaterialApp(
            locale: const Locale('zh'),
            theme: ThemeData(brightness: brightness),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate
            ],
            builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(2)),
                child: child!),
            home: const PetProfileScreen()),
      ));
      await tester.pumpAndSettle();
      final layout = find.byKey(const ValueKey('profile-edit-layout'));
      await tester.scrollUntilVisible(layout, 250,
          scrollable: find.byType(Scrollable).first);
      await Scrollable.ensureVisible(tester.element(layout), alignment: .2);
      await tester.pumpAndSettle();
      await tester.tap(layout);
      await tester.pumpAndSettle();
      final custom = find.byKey(const ValueKey('profile-layout-custom:demo'));
      await Scrollable.ensureVisible(tester.element(custom), alignment: .5);
      await tester.pumpAndSettle();
      expect(
          find
              .byKey(const ValueKey('profile-visibility-custom:demo'))
              .hitTestable(),
          findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
