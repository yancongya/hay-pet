import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/l10n/app_localizations.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/providers/database_providers.dart';
import 'package:haypet_mobile/providers/account_storage_providers.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/providers/lesson_shortcut_provider.dart';
import 'package:haypet_mobile/widgets/common/preference_group.dart';
import 'package:haypet_mobile/widgets/profile_card.dart';
import 'package:haypet_mobile/theme/theme.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/screens/online_lessons/online_lessons_screen.dart';
import 'package:haypet_mobile/providers/pet_providers.dart';
import 'package:haypet_mobile/repositories/in_memory_pet_repository.dart';
import 'package:haypet_mobile/screens/home/home_screen.dart';
import 'package:haypet_mobile/screens/pet_profile/pet_profile_screen.dart';
import 'package:haypet_mobile/widgets/hay_pet_bottom_bar.dart';
import 'package:haypet_mobile/widgets/auth/demo_mode_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    if (kIsWeb || Platform.environment['HAYPET_LESSON_QA_DIR'] == null) return;
    for (final entry in const [
      ('HAYPET_LESSON_QA_FONT', 'Noto Sans SC'),
      ('HAYPET_LESSON_QA_ICON_FONT', 'MaterialIcons'),
    ]) {
      final path = Platform.environment[entry.$1];
      if (path == null) continue;
      final loader = FontLoader(entry.$2);
      loader.addFont(File(path).readAsBytes().then(ByteData.sublistView));
      await loader.load();
    }
  });
  testWidgets('app opens on home and add pet enters the real profile form',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(428, 882));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          petRepositoryProvider.overrideWithValue(InMemoryPetRepository()),
        ],
        child: const MaterialApp(
          locale: Locale('zh'),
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
    await tester.pumpAndSettle();

    expect(find.text('还没有添加宠物'), findsOneWidget);
    expect(find.text('登录或注册'), findsNothing);
    expect(find.text('配置自建服务端'), findsOneWidget);
    expect(find.byKey(const ValueKey('bottom-tab-0')), findsOneWidget);

    await tester.tap(find.text('添加宠物'));
    await tester.pumpAndSettle();

    expect(find.text('宠物档案'), findsOneWidget);
    expect(find.text('还没有宠物档案'), findsOneWidget);
    expect(find.textContaining('待接入'), findsNothing);
  });

  testWidgets(
      'pet-specific lesson shortcut is optional and retains mounted player',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(428, 882));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final database = AppDatabase.memory();
    addTearDown(database.close);
    final repo = InMemoryPetRepository();
    final parrot =
        await repo.createPet(const PetDraft(name: 'Pip', type: 'parrot'));
    final cat = await repo.createPet(const PetDraft(name: 'Milo', type: 'cat'));
    final scope =
        AccountStorageScope.visitor(backendUrl: 'https://qa.example/api/v1');
    await tester.pumpWidget(ProviderScope(
      overrides: [
        petRepositoryProvider.overrideWithValue(repo),
        accountStorageScopeProvider.overrideWithValue(scope),
        databaseProvider.overrideWithValue(database),
      ],
      child: const MaterialApp(
        locale: Locale('zh'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: HomeScreen(),
      ),
    ));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();
    final container =
        ProviderScope.containerOf(tester.element(find.byType(HomeScreen)));
    container.read(petStateProvider.notifier).setActivePet(parrot.id);
    await tester.pumpAndSettle();
    final shortcut = find.byKey(const ValueKey('dashboard-lesson-shortcut'));
    expect(shortcut, findsOneWidget);
    final mountedLesson =
        tester.state(find.byType(OnlineLessonsScreen, skipOffstage: false));
    await tester.tap(shortcut);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('lesson-route-back')), findsOneWidget);
    expect(find.byType(OnlineLessonsPage), findsOneWidget);
    expect(find.byType(HayPetBottomBar), findsNothing);
    expect(tester.state(find.byType(OnlineLessonsScreen, skipOffstage: false)),
        same(mountedLesson));
    await _toggleLessonShortcut(tester, from: true);
    expect(tester.state(find.byType(OnlineLessonsScreen, skipOffstage: false)),
        same(mountedLesson));
    await _backFromLessons(tester);
    expect(shortcut, findsNothing);
    expect(tester.state(find.byType(OnlineLessonsScreen, skipOffstage: false)),
        same(mountedLesson));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(scope.preferenceKey('lesson_shortcut.${parrot.id}')),
        isFalse);

    // The always-available profile entry is no longer a preference setting.
    await _openLessonsFromProfile(tester);
    expect(tester.state(find.byType(OnlineLessonsScreen, skipOffstage: false)),
        same(mountedLesson));
    await _toggleLessonShortcut(tester, from: false);
    await _backFromLessons(tester, fromProfile: true);
    expect(shortcut, findsOneWidget);
    expect(prefs.getBool(scope.preferenceKey('lesson_shortcut.${parrot.id}')),
        isTrue);

    container.read(petStateProvider.notifier).setActivePet(cat.id);
    await tester.pumpAndSettle();
    expect(shortcut, findsNothing);
    await _openLessonsFromProfile(tester);
    await _toggleLessonShortcut(tester, from: false);
    await _backFromLessons(tester, fromProfile: true);
    expect(shortcut, findsOneWidget);
    expect(prefs.getBool(scope.preferenceKey('lesson_shortcut.${cat.id}')),
        isTrue);
    expect(prefs.getBool(scope.preferenceKey('lesson_shortcut.${parrot.id}')),
        isTrue);
    expect(find.byKey(const ValueKey('bottom-tab-3')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('demo lesson shortcut toggles per pet, resets and never persists',
      (tester) async {
    final visitorScope =
        AccountStorageScope.visitor(backendUrl: 'https://qa.example/api/v1');
    final savedVisitorKey =
        visitorScope.preferenceKey('lesson_shortcut.pet-mango');
    final accountScope = AccountStorageScope.account(
        backendUrl: 'https://qa.example/api/v1', userId: 'qa-user');
    final savedAccountKey =
        accountScope.preferenceKey('lesson_shortcut.pet-luna');
    SharedPreferences.setMockInitialValues({
      'access_token': 'demo-token',
      savedVisitorKey: true,
      savedAccountKey: false,
    });
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final database = AppDatabase.memory();
    addTearDown(database.close);
    final container = ProviderContainer(overrides: [
      databaseProvider.overrideWithValue(database),
    ]);
    addTearDown(container.dispose);
    final session = container.read(sessionProvider.notifier);
    await session.load();
    var theme = HayPetTheme.light;
    if (!kIsWeb && Platform.environment['HAYPET_LESSON_QA_FONT'] != null) {
      theme = theme.copyWith(
          textTheme: theme.textTheme.apply(fontFamily: 'Noto Sans SC'),
          primaryTextTheme:
              theme.primaryTextTheme.apply(fontFamily: 'Noto Sans SC'));
    }
    await tester.pumpWidget(RepaintBoundary(
      key: const ValueKey('lesson-shortcut-capture'),
      child: UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: theme,
          debugShowCheckedModeBanner: false,
          locale: const Locale('zh'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: const HomeScreen(),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(container.read(sessionProvider).isDemo, isTrue);
    expect(container.read(petStateProvider).activePet?.id, 'pet-mango');
    final shortcut = find.byKey(const ValueKey('dashboard-lesson-shortcut'));
    expect(shortcut, findsOneWidget);
    await tester.tap(shortcut);
    await tester.pumpAndSettle();
    await _captureLesson(tester, 'demo-lesson-parrot-before');
    await _toggleLessonShortcut(tester, from: true);
    await _captureLesson(tester, 'demo-lesson-parrot-hidden');
    await _backFromLessons(tester);
    expect(shortcut, findsNothing);
    await _captureLesson(tester, 'demo-home-parrot-hidden');

    container.read(petStateProvider.notifier).setActivePet('pet-luna');
    await tester.pumpAndSettle();
    expect(shortcut, findsNothing);
    await _openLessonsFromProfile(tester,
        captureProfile: 'demo-profile-cat-entry-only');
    await _toggleLessonShortcut(tester, from: false);
    await _captureLesson(tester, 'demo-lesson-cat-enabled');
    await _backFromLessons(tester, fromProfile: true);
    expect(shortcut, findsOneWidget);
    await _captureLesson(tester, 'demo-home-cat-enabled');
    container.read(petStateProvider.notifier).setActivePet('pet-mango');
    await tester.pumpAndSettle();
    expect(shortcut, findsNothing, reason: 'Demo override is per pet');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys().where((k) => k.contains('lesson_shortcut.')).toSet(),
        {savedVisitorKey, savedAccountKey});
    expect(prefs.getBool(savedVisitorKey), isTrue);
    expect(prefs.getBool(savedAccountKey), isFalse);

    await session.logout();
    await tester.pumpAndSettle();
    expect(container.read(sessionProvider).isVisitor, isTrue);
    await session.enterDemoMode('QA');
    await tester.pumpAndSettle();
    expect(container.read(petStateProvider).activePet?.id, 'pet-mango');
    expect(shortcut, findsOneWidget,
        reason: 'Re-entry restores parrot default');
    container.read(petStateProvider.notifier).setActivePet('pet-luna');
    await tester.pumpAndSettle();
    expect(shortcut, findsNothing, reason: 'Re-entry restores cat default');
    expect(prefs.getKeys().where((k) => k.contains('lesson_shortcut.')).toSet(),
        {savedVisitorKey, savedAccountKey});
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('lesson shortcut stays in verified account and backend scope',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    const backend = 'https://qa.example.invalid/api/v1';
    final container = ProviderContainer(overrides: [
      apiBaseUrlProvider.overrideWithValue(backend),
    ]);
    addTearDown(container.dispose);
    final session = container.read(sessionProvider.notifier);
    await session.load();
    final now = DateTime(2026);
    final pet = Pet(
        id: 'same-pet',
        name: 'QA pet',
        type: 'parrot',
        createdAt: now,
        updatedAt: now);
    await session.setToken('synthetic-account-a', verifiedUserId: 'account-a');
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(home: Consumer(builder: (context, ref, _) {
        final visible =
            ref.watch(lessonShortcutProvider(lessonShortcutKey(pet)));
        return Scaffold(
            body: Switch(
          value: visible.valueOrNull ?? true,
          onChanged: visible.hasValue
              ? (value) => setLessonShortcut(ref, pet, value)
              : null,
        ));
      })),
    ));
    await tester.pumpAndSettle();
    final scopeA = container.read(accountStorageScopeProvider);
    expect(scopeA.userId, 'account-a');
    expect(scopeA.backendUrl, backend);
    final toggle = find.byType(Switch);
    expect(tester.widget<Switch>(toggle).value, isTrue);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(toggle).value, isFalse);
    final prefs = await SharedPreferences.getInstance();
    final key = 'lesson_shortcut.${pet.id}';
    expect(prefs.getBool(scopeA.preferenceKey(key)), isFalse);

    await session.setToken('synthetic-account-b', verifiedUserId: 'account-b');
    await tester.pumpAndSettle();
    final scopeB = container.read(accountStorageScopeProvider);
    expect(scopeB.userId, 'account-b');
    expect(scopeB.namespace, isNot(scopeA.namespace));
    expect(tester.widget<Switch>(toggle).value, isTrue);
    expect(prefs.containsKey(scopeB.preferenceKey(key)), isFalse);

    await session.setToken('synthetic-account-a', verifiedUserId: 'account-a');
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(toggle).value, isFalse);
    expect(prefs.getBool(scopeA.preferenceKey(key)), isFalse);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('entering demo mode completes dialog transition safely',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(428, 882));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          locale: Locale('zh'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Scaffold(body: DemoModeButton()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('演示体验（样例数据）'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '自动化验收');
    await tester.tap(find.text('进入体验'));
    await tester.pump(const Duration(seconds: 1));

    expect(find.textContaining('已进入演示模式'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _toggleLessonShortcut(WidgetTester tester,
    {required bool from}) async {
  final preference = find.byKey(const ValueKey('lesson-home-shortcut'));
  await tester.ensureVisible(preference);
  await tester.pumpAndSettle();
  final setting = tester.widget<HayPetPreferenceSwitch>(preference);
  expect(setting.value, from);
  expect(setting.onChanged, isNotNull);
  final toggle = find.descendant(of: preference, matching: find.byType(Switch));
  expect(toggle.hitTestable(), findsOneWidget);
  await tester.tap(toggle);
  await tester.pumpAndSettle();
  expect(tester.widget<HayPetPreferenceSwitch>(preference).value, !from);
}

Future<void> _backFromLessons(WidgetTester tester,
    {bool fromProfile = false}) async {
  await tester.tap(find.byKey(const ValueKey('lesson-route-back')));
  await tester.pumpAndSettle();
  expect(find.byType(OnlineLessonsPage), findsNothing);
  if (fromProfile) {
    expect(find.byType(PetProfileScreen), findsOneWidget);
    expect(find.byType(HayPetBottomBar), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }
  expect(find.byType(HayPetBottomBar), findsOneWidget);
}

Future<void> _openLessonsFromProfile(WidgetTester tester,
    {String? captureProfile}) async {
  final profile = find.byType(ProfileCard);
  await tester.ensureVisible(profile);
  await tester.tap(profile);
  await tester.pumpAndSettle();
  expect(find.text('宠物档案'), findsOneWidget);
  expect(find.byKey(const ValueKey('profile-lesson-shortcut')), findsNothing);
  expect(find.text('首页网课快捷入口'), findsNothing);
  final entry = find.byKey(const ValueKey('profile-lesson-open'));
  await tester.scrollUntilVisible(entry, 160,
      scrollable: find.byType(Scrollable).first);
  await tester.ensureVisible(entry);
  await tester.pumpAndSettle();
  if (captureProfile != null) await _captureLesson(tester, captureProfile);
  await tester.tap(entry);
  await tester.pumpAndSettle();
  expect(find.byKey(const ValueKey('lesson-home-shortcut')), findsOneWidget);
}

Future<void> _captureLesson(WidgetTester tester, String name) async {
  if (kIsWeb) return;
  final output = Platform.environment['HAYPET_LESSON_QA_DIR'];
  if (output == null) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('lesson-shortcut-capture')));
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await Directory(output).create(recursive: true);
      await File('$output/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  });
}
