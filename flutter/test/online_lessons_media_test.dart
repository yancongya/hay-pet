import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/models/photo.dart';
import 'package:haypet_mobile/providers/event_providers.dart';
import 'package:haypet_mobile/providers/media_access_provider.dart';
import 'package:haypet_mobile/providers/pet_providers.dart';
import 'package:haypet_mobile/providers/photo_providers.dart';
import 'package:haypet_mobile/providers/user_tag_providers.dart';
import 'package:haypet_mobile/repositories/in_memory_event_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_pet_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_photo_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_user_tag_repository.dart';
import 'package:haypet_mobile/screens/online_lessons/online_lessons_screen.dart';
import 'package:haypet_mobile/services/media_access_service.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/media_access_fixture.dart';

void main() {
  late _Player player;
  late InMemoryEventRepository events;
  late InMemoryPhotoRepository photos;
  late Pet pet;
  late ProviderContainer container;
  late StateProvider<MediaAccessService> selectedMedia;
  late MediaAccessService media;
  var grants = 0;

  Future<void> pump(WidgetTester tester,
      {String audioUrl = '/uploads/lesson.mp3',
      Future<String?> Function(String source)? localUrlReader}) async {
    SharedPreferences.setMockInitialValues({});
    player = _Player();
    events = InMemoryEventRepository();
    photos = InMemoryPhotoRepository();
    final pets = InMemoryPetRepository();
    pet = await pets.createPet(const PetDraft(name: 'Lesson pet'));
    await photos.createPhoto(
        pet.id,
        PetPhoto(
            id: 'audio',
            petId: pet.id,
            name: 'Private lesson',
            url: audioUrl,
            type: 'audio',
            category: 'course_audio',
            createdAt: DateTime(2026)));
    grants = 0;
    media = testMediaAccess(
        onGrant: () => grants++, localUrlReader: localUrlReader);
    selectedMedia = StateProvider((_) => media);
    container = ProviderContainer(overrides: [
      mediaAccessProvider.overrideWith((ref) => ref.watch(selectedMedia)),
      petRepositoryProvider.overrideWithValue(pets),
      photoRepositoryProvider.overrideWithValue(photos),
      eventRepositoryProvider.overrideWithValue(events),
      userTagRepositoryProvider.overrideWithValue(InMemoryUserTagRepository()),
    ]);
    addTearDown(container.dispose);
    addTearDown(media.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
            home: Scaffold(body: OnlineLessonsScreen(player: player)))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Private lesson'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('开始播放'));
  }

  testWidgets(
      'playback binds before play, preserves canonical audio and counts completion once',
      (tester) async {
    await pump(tester);
    await tester.tap(find.text('开始播放'));
    await tester.pumpAndSettle();
    expect(player.listenedBeforePlay, isTrue);
    expect(player.urls.single,
        '$mediaTestOrigin/uploads/lesson.mp3?access=test-file-grant');
    await tester.tap(find.text('开始播放'));
    await tester.pumpAndSettle();
    expect(player.urls, hasLength(1));
    player.complete();
    player.complete();
    await pumpUntilMedia(
        tester, () => container.read(eventStateProvider).records.isNotEmpty,
        reason:
            'Completion must finish cancelling the stream and save an event');
    final records = await events.listEvents(pet.id);
    expect(records, hasLength(1));
    expect(records.single.metadata['completed'], isTrue);
    expect(records.single.metadata['loop_count'], 1);
    expect((await photos.listPhotos(pet.id)).single.url, '/uploads/lesson.mp3');
    expect(records.single.metadata.toString(), isNot(contains('access=')));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('managed lesson audio resolves through the shared file reader',
      (tester) async {
    final original = 'local-media://${'a' * 64}/${'b' * 32}.mp3';
    const fileUrl = 'file:///owned/media/lesson.mp3';
    final reads = <String>[];
    await pump(tester, audioUrl: original, localUrlReader: (source) async {
      reads.add(source);
      return fileUrl;
    });
    await tester.tap(find.text('开始播放'));
    await tester.pumpAndSettle();
    expect(reads, [original]);
    expect(player.urls, [fileUrl]);
    expect(grants, 0);
    expect((await photos.listPhotos(pet.id)).single.url, original);
    expect(await events.listEvents(pet.id), isEmpty);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'failed load has no success event and account switch stops old playback',
      (tester) async {
    await pump(tester);
    player.failLoad = true;
    await tester.tap(find.text('开始播放'));
    await tester.pumpAndSettle();
    expect(await events.listEvents(pet.id), isEmpty);
    expect(find.text('音频无法读取或播放，请检查登录状态和文件后重试'), findsOneWidget);
    player.failLoad = false;
    await tester.tap(find.text('开始播放'));
    await tester.pumpAndSettle();
    final replacement = testMediaAccess();
    addTearDown(replacement.dispose);
    media.dispose();
    container.read(selectedMedia.notifier).state = replacement;
    await tester.pumpAndSettle();
    expect(player.playing, isFalse);
    player.complete();
    await tester.pumpAndSettle();
    expect(await events.listEvents(pet.id), isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'grant renewal retains lesson position and does not add a second session',
      (tester) async {
    await pump(tester);
    await tester.tap(find.text('开始播放'));
    await tester.pumpAndSettle();
    player.position = const Duration(seconds: 7);
    player.states.addError(StateError('expired media'));
    await tester.pumpAndSettle();
    expect(grants, 2);
    expect(player.positions.last, const Duration(seconds: 7));
    expect(await events.listEvents(pet.id), isEmpty);
    player.complete();
    await pumpUntilMedia(
        tester, () => container.read(eventStateProvider).records.isNotEmpty,
        reason: 'Renewed playback must save its one completion event');
    expect(await events.listEvents(pet.id), hasLength(1));
    await tester.pumpWidget(const SizedBox());
  });
}

class _Player implements AudioPlayer {
  final states = StreamController<PlayerState>.broadcast();
  final urls = <String>[];
  final positions = <Duration?>[];
  final plays = <Completer<void>>[];
  bool failLoad = false;
  bool listenedBeforePlay = false;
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
    if (failLoad) throw StateError('decode failed');
    urls.add(url);
    positions.add(initialPosition);
    position = initialPosition ?? Duration.zero;
    return const Duration(seconds: 12);
  }

  @override
  Future<void> play() {
    listenedBeforePlay = states.hasListener;
    playing = true;
    final done = Completer<void>();
    plays.add(done);
    return done.future;
  }

  void complete() {
    if (!states.isClosed) {
      states.add(PlayerState(false, ProcessingState.completed));
    }
    _finishPlays();
  }

  void _finishPlays() {
    for (final done in plays) {
      if (!done.isCompleted) done.complete();
    }
  }

  @override
  Future<void> pause() async {
    playing = false;
    _finishPlays();
  }

  @override
  Future<void> stop() => pause();
  @override
  Future<void> seek(Duration? position, {int? index}) async {
    this.position = position ?? Duration.zero;
  }

  @override
  Future<void> dispose() async {
    _finishPlays();
    await states.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
