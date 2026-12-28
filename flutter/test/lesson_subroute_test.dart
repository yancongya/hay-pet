import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/l10n/app_localizations.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/models/photo.dart';
import 'package:haypet_mobile/providers/database_providers.dart';
import 'package:haypet_mobile/providers/event_providers.dart';
import 'package:haypet_mobile/providers/expense_providers.dart';
import 'package:haypet_mobile/providers/media_access_provider.dart';
import 'package:haypet_mobile/providers/pet_providers.dart';
import 'package:haypet_mobile/providers/photo_providers.dart';
import 'package:haypet_mobile/providers/unified_records_provider.dart';
import 'package:haypet_mobile/providers/user_tag_providers.dart';
import 'package:haypet_mobile/providers/weight_providers.dart';
import 'package:haypet_mobile/repositories/in_memory_event_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_expense_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_pet_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_photo_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_user_tag_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_weight_repository.dart';
import 'package:haypet_mobile/screens/home/home_screen.dart';
import 'package:haypet_mobile/screens/online_lessons/online_lessons_screen.dart';
import 'package:haypet_mobile/screens/pet_profile/pet_profile_screen.dart';
import 'package:haypet_mobile/screens/photos/photos_screen.dart';
import 'package:haypet_mobile/screens/settings/settings_screen.dart';
import 'package:haypet_mobile/theme/appearance.dart';
import 'package:haypet_mobile/theme/theme.dart';
import 'package:haypet_mobile/widgets/hay_pet_bottom_bar.dart';
import 'package:haypet_mobile/widgets/profile_card.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/media_access_fixture.dart';

Future<void> _gesture(WidgetTester tester, String method,
    [Map<String, Object?>? data]) async {
  final message =
      const StandardMethodCodec().encodeMethodCall(MethodCall(method, data));
  await tester.binding.defaultBinaryMessenger
      .handlePlatformMessage('flutter/backgesture', message, (ByteData? _) {});
  await tester.pump();
}

Future<void> _beginGesture(WidgetTester tester) async {
  await _gesture(tester, 'startBackGesture', {
    'touchOffset': <double>[5, 300],
    'progress': 0.0,
    'swipeEdge': 0
  });
  await _gesture(tester, 'updateBackGestureProgress', {
    'touchOffset': <double>[100, 300],
    'progress': .35,
    'swipeEdge': 0
  });
}

Future<void> _tapVisible(WidgetTester tester, Finder finder,
    {bool scroll = false}) async {
  if (scroll) {
    final outer = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(finder, 120, scrollable: outer);
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
  }
  expect(finder.hitTestable(), findsOneWidget);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
      'lesson subroute returns to each real origin, keeps one mounted runtime and player',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final database = AppDatabase.memory();
    final pets = InMemoryPetRepository();
    final pet =
        await pets.createPet(const PetDraft(name: 'Pip', type: 'parrot'));
    final other =
        await pets.createPet(const PetDraft(name: 'Milo', type: 'cat'));
    final photos = InMemoryPhotoRepository();
    await photos.createPhoto(
        pet.id,
        PetPhoto(
            id: 'lesson-a',
            petId: pet.id,
            name: 'QA lesson audio',
            url: '/uploads/lesson-route.mp3',
            type: 'audio',
            category: 'course_audio',
            createdAt: DateTime(2026)));
    final events = InMemoryEventRepository();
    var grants = 0;
    final media = testMediaAccess(onGrant: () => grants++);
    final player = _RoutePlayer();
    final container = ProviderContainer(overrides: [
      databaseProvider.overrideWithValue(database),
      petRepositoryProvider.overrideWithValue(pets),
      photoRepositoryProvider.overrideWithValue(photos),
      eventRepositoryProvider.overrideWithValue(events),
      expenseRepositoryProvider.overrideWithValue(InMemoryExpenseRepository()),
      weightRepositoryProvider.overrideWithValue(InMemoryWeightRepository()),
      userTagRepositoryProvider.overrideWithValue(InMemoryUserTagRepository()),
      unifiedRecordsProvider.overrideWithValue(const []),
      mediaAccessProvider.overrideWithValue(media),
    ]);
    addTearDown(() async {
      container.dispose();
      media.dispose();
      await database.close();
    });
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
            theme: HayPetTheme.forBrightness(Brightness.light,
                appearance: const HayPetAppearance(predictiveBack: true)),
            locale: const Locale('zh'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: HomeScreen(lessonPlayer: player))));
    await tester.pumpAndSettle();
    container.read(petStateProvider.notifier).setActivePet(pet.id);
    await tester.pumpAndSettle();
    final host = find.byType(OnlineLessonsScreen, skipOffstage: false);
    expect(host, findsOneWidget);
    final state = tester.state(host);
    final shortcut = find.byKey(const ValueKey('dashboard-lesson-shortcut'));
    await _tapVisible(tester, shortcut, scroll: true);
    final page = find.byType(OnlineLessonsPage);
    expect(page, findsOneWidget);
    expect(find.byType(HayPetBottomBar), findsNothing);
    expect(find.byType(OnlineLessonsScreen), findsNothing);
    expect(tester.state(host), same(state));
    final route = ModalRoute.of(tester.element(page))!;
    expect(route.settings.name, 'online-lessons');
    expect(route.isCurrent, isTrue);
    await _tapVisible(tester, find.text('QA lesson audio'), scroll: true);
    final start = find.text('开始播放');
    await tester.ensureVisible(start);
    await tester.pumpAndSettle();
    await _tapVisible(tester, start);
    await pumpUntilMedia(tester, () => player.playing,
        reason: 'lesson starts in actual route');
    expect(player.urls, hasLength(1));
    expect(grants, 1);
    expect(await events.listEvents(pet.id), isEmpty);
    // Cancel predictive Back: still on the same route and playing.
    await _beginGesture(tester);
    expect(route.popGestureInProgress, isTrue);
    await _gesture(tester, 'cancelBackGesture');
    await tester.pumpAndSettle();
    expect(page, findsOneWidget);
    expect(player.playing, isTrue);
    // Commit predictive Back: real route disappears, runtime and playback stay.
    await _beginGesture(tester);
    expect(route.popGestureInProgress, isTrue);
    await _gesture(tester, 'commitBackGesture');
    await tester.pumpAndSettle();
    expect(page, findsNothing);
    expect(find.byType(HayPetBottomBar), findsOneWidget);
    expect(tester.state(host), same(state));
    expect(player.playing, isTrue);
    expect(player.urls, hasLength(1));
    expect(await events.listEvents(pet.id), isEmpty);
    // Completion while the route is closed is still recorded once.
    player.complete();
    await pumpUntilMedia(
        tester, () => container.read(eventStateProvider).records.isNotEmpty,
        reason:
            'retained player commits completion after leaving the subroute');
    final saved = await events.listEvents(pet.id);
    expect(saved, hasLength(1));
    expect(saved.single.recordType, 'online_lesson');
    expect(saved.single.metadata['completed'], isTrue);
    expect(player.playing, isFalse);
    // Profile entry must not pop its origin. The page's own Back returns there.
    await _tapVisible(tester, find.byType(ProfileCard), scroll: true);
    expect(find.byType(PetProfileScreen), findsOneWidget);
    await _tapVisible(tester, find.byKey(const ValueKey('profile-lesson-open')),
        scroll: true);
    expect(page, findsOneWidget);
    expect(find.byType(HayPetBottomBar), findsNothing);
    expect(tester.state(host), same(state));
    await _tapVisible(tester, find.byKey(const ValueKey('lesson-route-back')));
    expect(find.byType(PetProfileScreen), findsOneWidget);
    expect(find.byType(HayPetBottomBar), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(HayPetBottomBar), findsOneWidget);
    // Open Settings from Photos; direct lesson Back returns to Settings, then Photos.
    await _tapVisible(tester, find.byKey(const ValueKey('bottom-tab-4')));
    expect(find.byType(PhotosScreen), findsOneWidget);
    await _tapVisible(tester, find.byKey(const ValueKey('header-settings')));
    expect(find.byType(SettingsScreen), findsOneWidget);
    await _tapVisible(
        tester, find.byKey(const ValueKey('settings-lesson-open')),
        scroll: true);
    expect(page, findsOneWidget);
    expect(find.byType(HayPetBottomBar), findsNothing);
    // Tag management uses the actual lesson route's Navigator, not hidden Home.
    await _tapVisible(tester, find.byKey(const ValueKey('lesson-tag-manage')),
        scroll: true);
    expect(find.text('管理网课标签'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('管理网课标签'), findsNothing);
    expect(page, findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    await _tapVisible(
        tester, find.byKey(const ValueKey('settings-pet-profile')),
        scroll: true);
    expect(find.byType(PetProfileScreen), findsOneWidget);
    await _tapVisible(tester, find.byKey(const ValueKey('profile-lesson-open')),
        scroll: true);
    expect(page, findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(PetProfileScreen), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(PhotosScreen), findsOneWidget);
    expect(
        tester
            .widget<HayPetBottomBar>(find.byType(HayPetBottomBar))
            .currentIndex,
        4);
    expect(tester.state(host), same(state));
    expect(await events.listEvents(pet.id), hasLength(1));
    expect(player.urls, hasLength(1));
    // Pet switching while the runtime is hidden must not leave old media playing.
    await _tapVisible(tester, find.byKey(const ValueKey('bottom-tab-0')));
    await _tapVisible(tester, shortcut, scroll: true);
    await _tapVisible(tester, find.text('开始播放'), scroll: true);
    await pumpUntilMedia(tester, () => player.playing,
        reason: 'same selected audio can be started on reopen');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    container.read(petStateProvider.notifier).setActivePet(other.id);
    await pumpUntilMedia(tester, () => !player.playing,
        reason: 'hidden runtime stops on active pet change');
    expect(await events.listEvents(pet.id), hasLength(1));
    expect(await events.listEvents(other.id), isEmpty);
    // Visible route must never reuse the old pet's published view while the
    // provider reloads. Exercise both directions and inspect the first frame.
    await _tapVisible(tester, find.byKey(const ValueKey('header-settings')));
    await _tapVisible(
        tester, find.byKey(const ValueKey('settings-lesson-open')),
        scroll: true);
    expect(page, findsOneWidget);
    expect(find.text('QA lesson audio'), findsNothing);
    container.read(petStateProvider.notifier).setActivePet(pet.id);
    await tester.pumpAndSettle();
    final audio = find.text('QA lesson audio');
    await tester.scrollUntilVisible(audio, 120,
        scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(audio);
    await tester.pumpAndSettle();
    expect(audio.hitTestable(), findsOneWidget);
    container.read(petStateProvider.notifier).setActivePet(other.id);
    await tester.pump();
    expect(audio, findsNothing,
        reason: 'first visible frame cannot contain previous pet media');
    await tester.pumpAndSettle();
    expect(audio, findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    debugDefaultTargetPlatformOverride = null;
  });
}

class _RoutePlayer implements AudioPlayer {
  final states = StreamController<PlayerState>.broadcast();
  final urls = <String>[];
  final _plays = <Completer<void>>[];
  @override
  bool playing = false;
  @override
  Duration position = Duration.zero;
  @override
  Stream<PlayerState> get playerStateStream => states.stream;
  @override
  Future<Duration?> setUrl(String url,
      {Map<String, String>? headers,
      Duration? initialPosition,
      bool preload = true,
      dynamic tag}) async {
    urls.add(url);
    position = initialPosition ?? Duration.zero;
    return const Duration(seconds: 12);
  }

  @override
  Future<void> play() {
    playing = true;
    final done = Completer<void>();
    _plays.add(done);
    return done.future;
  }

  void _finish() {
    for (final done in _plays) {
      if (!done.isCompleted) done.complete();
    }
  }

  void complete() {
    states.add(PlayerState(false, ProcessingState.completed));
    _finish();
  }

  @override
  Future<void> pause() async {
    playing = false;
    _finish();
  }

  @override
  Future<void> stop() => pause();
  @override
  Future<void> seek(Duration? position, {int? index}) async {
    this.position = position ?? Duration.zero;
  }

  @override
  Future<void> dispose() async {
    await pause();
    await states.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
