import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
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
import 'package:haypet_mobile/services/media_use.dart';
import 'package:haypet_mobile/widgets/common/preference_group.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/media_access_fixture.dart';
import 'support/specialized_ui_fixture.dart';

void main() {
  setUpAll(loadSpecializedQaFonts);
  late _Player player;
  late InMemoryEventRepository events;
  late InMemoryPhotoRepository photos;
  late Pet pet;
  late ProviderContainer container;
  late StateProvider<MediaAccessService> selectedMedia;
  late MediaAccessService media;
  late _Picker picker;
  final uses = <_TrackedUse>[];
  var grants = 0;

  setUp(() {
    picker = _Picker();
    FilePicker.platform = picker;
  });

  Future<void> pump(WidgetTester tester,
      {String audioUrl = '/uploads/lesson.mp3',
      InMemoryPhotoRepository? photoRepository,
      Future<String?> Function(String source)? localUrlReader,
      Brightness? qaBrightness,
      double qaScale = 1}) async {
    SharedPreferences.setMockInitialValues({});
    player = _Player();
    events = InMemoryEventRepository();
    photos = photoRepository ?? InMemoryPhotoRepository();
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
    uses.clear();
    media = _TrackedMedia(
        testMediaAccess(
            onGrant: () => grants++, localUrlReader: localUrlReader),
        uses);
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
        child: qaBrightness == null
            ? MaterialApp(
                home: Scaffold(body: OnlineLessonsScreen(player: player)))
            : specialQaApp(Scaffold(body: OnlineLessonsScreen(player: player)),
                qaBrightness,
                scale: qaScale)));
    await tester.pumpAndSettle();
    if (qaBrightness != null) {
      final audio = find.text('Private lesson');
      final scroll = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(audio, 180, scrollable: scroll);
      for (var i = 0; i < 8 && audio.hitTestable().evaluate().isEmpty; i++) {
        await tester.drag(scroll, const Offset(0, -160));
        await tester.pumpAndSettle();
      }
      expect(audio.hitTestable(), findsOneWidget);
    }
    await tester.tap(find.text('Private lesson'));
    await tester.pumpAndSettle();
    if (qaBrightness != null) {
      final play = find.text('开始播放');
      final scroll = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(play, -160, scrollable: scroll);
      await tester.ensureVisible(play);
      await tester.pumpAndSettle();
      expect(play.hitTestable(), findsOneWidget);
    }
    await tester.ensureVisible(find.text('开始播放'));
  }

  for (final brightness in Brightness.values) {
    for (final (width, scale) in [(390.0, 1.0), (320.0, 2.0)]) {
      testWidgets(
          'lesson player and grouped controls at $brightness $width $scale',
          (tester) async {
        tester.view.physicalSize = Size(width, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await pump(tester, qaBrightness: brightness, qaScale: scale);
        final loop = find.byType(TextFormField).first;
        await tester.scrollUntilVisible(loop, -160,
            scrollable: find.byType(Scrollable).first);
        await tester.ensureVisible(loop);
        await tester.pumpAndSettle();
        expect(loop.hitTestable(), findsOneWidget);
        await captureSpecializedQa(
            tester, 'lesson-player-config-$brightness-$width-$scale');
        final start = find.text('开始播放');
        await tester.ensureVisible(start);
        await tester.pumpAndSettle();
        expect(start.hitTestable(), findsOneWidget);
        await captureSpecializedQa(
            tester, 'lesson-player-$brightness-$width-$scale');
        await tester.tap(start);
        await tester.pumpAndSettle();
        expect(player.playing, isTrue);
        await tester.scrollUntilVisible(find.text('记录停止'), 100,
            scrollable: find.byType(Scrollable).first);
        expect(find.text('记录停止').hitTestable(), findsOneWidget);
        await tester.tap(find.text('记录停止'));
        await pumpUntilMedia(
            tester, () => !player.playing && uses.every((u) => u.closed),
            reason:
                'Manual stop must finish player shutdown and release the draft');
        expect(player.playing, isFalse);
        if (width == 320) {
          final manage = find.byKey(const ValueKey('lesson-tag-manage'));
          final scroll = find.byType(Scrollable).first;
          await tester.scrollUntilVisible(manage, -180, scrollable: scroll);
          // A built ListView child can still be just above the viewport.
          // Use real downward gestures to reach it regardless of font metrics.
          for (var i = 0;
              i < 8 && manage.hitTestable().evaluate().isEmpty;
              i++) {
            await tester.drag(scroll, const Offset(0, 160));
            await tester.pumpAndSettle();
          }
          expect(manage.hitTestable(), findsOneWidget);
          await tester.tap(manage);
          await tester.pumpAndSettle();
          expect(find.text('管理网课标签').hitTestable(), findsOneWidget);
          final input = find.byWidgetPredicate(
              (w) => w is TextField && w.decoration?.labelText == '新标签名称');
          await tester.ensureVisible(input);
          await tester.pumpAndSettle();
          expect(input.hitTestable(), findsOneWidget);
          await tester.enterText(input, '训练计划');
          await tester.pumpAndSettle();
          final add = find.widgetWithText(FilledButton, '添加');
          await tester.ensureVisible(add);
          await tester.pumpAndSettle();
          expect(add.hitTestable(), findsOneWidget);
          await tester.tap(add);
          await tester.pumpAndSettle();
          expect(find.text('训练计划'), findsWidgets);
          await captureSpecializedQa(
              tester, 'lesson-tags-$brightness-$width-$scale');
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
        }
        expect(tester.takeException(), isNull);
      });
    }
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
    expect(uses.single.kind, MediaUseKind.playback);
    expect(uses.single.sources, ['/uploads/lesson.mp3']);
    expect(uses.single.closed, isFalse);
    final shortcut = find.byKey(const ValueKey('lesson-home-shortcut'));
    await tester.scrollUntilVisible(shortcut, -180,
        scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(shortcut);
    await tester.pumpAndSettle();
    expect(tester.widget<HayPetPreferenceSwitch>(shortcut).value, isTrue);
    await tester
        .tap(find.descendant(of: shortcut, matching: find.byType(Switch)));
    await tester.pumpAndSettle();
    expect(tester.widget<HayPetPreferenceSwitch>(shortcut).value, isFalse);
    expect(player.playing, isTrue);
    expect(uses.single.closed, isFalse);
    expect(player.urls, hasLength(1));
    expect(await events.listEvents(pet.id), isEmpty);
    await tester.scrollUntilVisible(find.text('开始播放'), 180,
        scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(find.text('开始播放'));
    await tester.pumpAndSettle();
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
    expect(uses.single.closed, isTrue);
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
    expect(uses.single.closed, isFalse);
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
    expect(uses.single.closed, isTrue);
    player.failLoad = false;
    await tester.tap(find.text('开始播放'));
    await tester.pumpAndSettle();
    final replacement = testMediaAccess();
    addTearDown(replacement.dispose);
    media.dispose();
    container.read(selectedMedia.notifier).state = replacement;
    await pumpUntilMedia(tester, () => uses.every((use) => use.closed),
        reason: 'Account replacement must cancel the stream and stop playback');
    expect(player.playing, isFalse);
    expect(uses.every((use) => use.closed), isTrue);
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
    expect(uses, hasLength(1));
    expect(uses.single.refreshes, [false, true]);
    expect(uses.single.closed, isFalse);
    expect(await events.listEvents(pet.id), isEmpty);
    player.complete();
    await pumpUntilMedia(
        tester, () => container.read(eventStateProvider).records.isNotEmpty,
        reason: 'Renewed playback must save its one completion event');
    expect(await events.listEvents(pet.id), hasLength(1));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('stop retains the old use and cannot close a restarted playback',
      (tester) async {
    await pump(tester);
    await tester.tap(find.text('开始播放'));
    await tester.pumpAndSettle();
    final stop = player.stopGate = Completer<void>();
    await tester.tap(find.text('记录停止'));
    await tester.pumpAndSettle();
    expect(uses.single.closed, isFalse);
    expect(player.playing, isTrue);
    await tester.tap(find.text('开始播放'));
    await tester.pumpAndSettle();
    expect(uses, hasLength(1));
    stop.complete();
    await pumpUntilMedia(tester, () => player.urls.length == 2,
        reason: 'A restart must wait for the preceding native stop');
    expect(uses.first.closed, isTrue);
    expect(uses.last.closed, isFalse);
    expect(player.playing, isTrue);
    expect(await events.listEvents(pet.id), hasLength(1));
    await tester.pumpWidget(const SizedBox());
    await pumpUntilMedia(tester, () => uses.last.closed,
        reason: 'Unmount must dispose the restarted player before release');
  });

  testWidgets('unmount during setUrl retains use through delayed disposal',
      (tester) async {
    await pump(tester);
    final load = player.loadGate = Completer<void>();
    final disposal = player.disposeGate = Completer<void>();
    await tester.tap(find.text('开始播放'));
    await tester.pumpAndSettle();
    expect(player.urls, hasLength(1));
    expect(uses.single.closed, isFalse);
    await tester.pumpWidget(const SizedBox());
    load.complete();
    await tester.pump();
    expect(uses.single.closed, isFalse);
    disposal.complete();
    await pumpUntilMedia(tester, () => uses.single.closed,
        reason: 'The lease must wait for native player disposal');
    expect(player.disposed, isTrue);
    expect(player.playing, isFalse);
    expect(await events.listEvents(pet.id), isEmpty);
  });

  testWidgets(
      'selecting another audio stops the previous source before release',
      (tester) async {
    await pump(tester);
    await tester.tap(find.text('开始播放'));
    await tester.pumpAndSettle();
    await photos.createPhoto(
        pet.id,
        PetPhoto(
            id: 'second-audio',
            petId: pet.id,
            name: 'Second lesson',
            url: '/uploads/second.mp3',
            type: 'audio',
            category: 'course_audio',
            createdAt: DateTime(2026, 2)));
    await container
        .read(photoStateProvider.notifier)
        .load(pet.id, forceRefresh: true);
    await tester.pumpAndSettle();
    final stop = player.stopGate = Completer<void>();
    await tester.ensureVisible(find.text('Second lesson'));
    await tester.tap(find.text('Second lesson'));
    await tester.pumpAndSettle();
    expect(uses.single.closed, isFalse);
    stop.complete();
    await pumpUntilMedia(
        tester, () => container.read(eventStateProvider).records.isNotEmpty,
        reason: 'Audio selection must stop and record the previous source');
    expect(uses.single.closed, isTrue);
    expect(player.playing, isFalse);
    final records = await events.listEvents(pet.id);
    expect(records.single.metadata['audio_id'], 'audio');
    expect(records.single.metadata['stopped_reason'], 'changed');
    await tester.ensureVisible(find.text('开始播放'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('开始播放'));
    await pumpUntilMedia(tester, () => player.urls.length == 2,
        reason: 'The selected audio must enter the player after the old stop');
    expect(uses.last.sources, ['/uploads/second.mp3']);
    expect(uses.last.closed, isFalse);
    await tester.pumpWidget(const SizedBox());
    await pumpUntilMedia(tester, () => uses.last.closed,
        reason: 'The replacement audio must retain its own playback lifetime');
  });

  testWidgets('stale setUrl completion releases only the abandoned use',
      (tester) async {
    await pump(tester);
    final load = player.loadGate = Completer<void>();
    await tester.tap(find.text('开始播放'));
    await tester.pumpAndSettle();
    media.dispose();
    load.complete();
    await pumpUntilMedia(tester, () => uses.single.closed,
        reason: 'A stale load must release even before provider replacement');
    expect(player.playing, isFalse);
    expect(await events.listEvents(pet.id), isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('account switch during setUrl stops before releasing old use',
      (tester) async {
    await pump(tester);
    final load = player.loadGate = Completer<void>();
    await tester.tap(find.text('开始播放'));
    await tester.pumpAndSettle();
    final stop = player.stopGate = Completer<void>();
    final replacement = _TrackedMedia(testMediaAccess(), uses);
    addTearDown(replacement.dispose);
    media.dispose();
    container.read(selectedMedia.notifier).state = replacement;
    await tester.pumpAndSettle();
    load.complete();
    await tester.pump();
    expect(uses.single.closed, isFalse);
    stop.complete();
    await pumpUntilMedia(tester, () => uses.single.closed,
        reason: 'The old account use must survive until stop completes');
    expect(player.playing, isFalse);
    expect(await events.listEvents(pet.id), isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('late URL resolution after exit closes without loading a source',
      (tester) async {
    final read = Completer<String?>();
    await pump(tester, localUrlReader: (_) => read.future);
    await tester.tap(find.text('开始播放'));
    await tester.pumpAndSettle();
    expect(uses.single.closed, isFalse);
    await tester.pumpWidget(const SizedBox());
    read.complete('file:///owned/lesson.mp3');
    await pumpUntilMedia(tester, () => uses.single.closed,
        reason: 'A cancelled URL load must release its unattached use');
    expect(player.urls, isEmpty);
    expect(await events.listEvents(pet.id), isEmpty);
  });

  testWidgets('the stop timer releases playback after stopping the player',
      (tester) async {
    await pump(tester);
    await tester.tap(find.text('开始播放'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(minutes: 10));
    await pumpUntilMedia(
        tester, () => container.read(eventStateProvider).records.isNotEmpty,
        reason: 'The stop timer must preserve the existing playback record');
    expect(uses.single.closed, isTrue);
    expect(player.playing, isFalse);
    final records = await events.listEvents(pet.id);
    expect(records.single.metadata['stopped_reason'], 'timer');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('audio draft covers selection, upload and photo persistence',
      (tester) async {
    final repository = _UploadPhotos();
    await pump(tester, photoRepository: repository);
    await tester.ensureVisible(find.text('上传音频'));
    await tester.tap(find.text('上传音频'));
    await tester.pumpAndSettle();
    final draft = uses.single;
    expect(draft.kind, MediaUseKind.draft);
    expect(picker.use, same(draft));
    expect(draft.closed, isFalse);

    picker.result.complete(_pickedAudio());
    await pumpUntilMedia(tester, () => repository.uploadUse != null,
        reason: 'The selected file must reach the upload within its draft');
    expect(repository.uploadUse, same(draft));
    expect(draft.closed, isFalse);
    repository.uploadGate.complete();
    await pumpUntilMedia(tester, () => repository.saveUse != null,
        reason: 'Metadata persistence must be entered within the same draft');
    expect(repository.saveUse, same(draft));
    expect(draft.closed, isFalse);
    repository.saveGate.complete();
    await pumpUntilMedia(tester, () => draft.closed,
        reason: 'The draft must release after addPhoto finishes');
    expect(await photos.listPhotos(pet.id), hasLength(2));
    expect(find.text('上传中'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  for (final outcome in [
    'cancel',
    'upload failure',
    'save failure',
    'session'
  ]) {
    testWidgets('audio draft closes after $outcome', (tester) async {
      final repository = _UploadPhotos()
        ..failUpload = outcome == 'upload failure'
        ..failSave = outcome == 'save failure';
      repository.uploadGate.complete();
      repository.saveGate.complete();
      await pump(tester, photoRepository: repository);
      await tester.ensureVisible(find.text('上传音频'));
      await tester.tap(find.text('上传音频'));
      await tester.pumpAndSettle();
      final draft = uses.single;
      expect(picker.use, same(draft));
      if (outcome == 'session') {
        final replacement = _TrackedMedia(testMediaAccess(), uses);
        addTearDown(replacement.dispose);
        media.dispose();
        container.read(selectedMedia.notifier).state = replacement;
        await tester.pumpAndSettle();
      }
      picker.result.complete(outcome == 'cancel' ? null : _pickedAudio());
      await pumpUntilMedia(tester, () => draft.closed,
          reason: 'Every terminal upload path must release its draft');
      expect(await photos.listPhotos(pet.id), hasLength(1));
      if (outcome == 'cancel' || outcome == 'session') {
        expect(repository.uploadUse, isNull);
      }
      expect(find.text('上传中'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });
  }
}

FilePickerResult _pickedAudio() => FilePickerResult([
      PlatformFile(
          name: 'new-lesson.mp3',
          size: 3,
          bytes: Uint8List.fromList([1, 2, 3])),
    ]);

class _Picker extends FilePicker {
  final result = Completer<FilePickerResult?>();
  _TrackedUse? use;

  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    bool allowCompression = true,
    int compressionQuality = 30,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) {
    use = _TrackedUse.current;
    expect(type, FileType.audio);
    expect(withData, isTrue);
    return result.future;
  }
}

class _UploadPhotos extends InMemoryPhotoRepository {
  final uploadGate = Completer<void>();
  final saveGate = Completer<void>();
  _TrackedUse? uploadUse;
  _TrackedUse? saveUse;
  bool failUpload = false;
  bool failSave = false;

  @override
  Future<Map<String, dynamic>> uploadMedia(String petId,
      {required String filename, required List<int> bytes}) async {
    uploadUse = _TrackedUse.current;
    await uploadGate.future;
    if (failUpload) throw StateError('upload failed');
    return super.uploadMedia(petId, filename: filename, bytes: bytes);
  }

  @override
  Future<PetPhoto> createPhoto(String petId, PetPhoto photo) async {
    if (uploadUse != null) {
      saveUse = _TrackedUse.current;
      await saveGate.future;
      if (failSave) throw StateError('save failed');
    }
    return super.createPhoto(petId, photo);
  }
}

class _Player implements AudioPlayer {
  final states = StreamController<PlayerState>.broadcast();
  final urls = <String>[];
  final positions = <Duration?>[];
  final plays = <Completer<void>>[];
  bool failLoad = false;
  bool listenedBeforePlay = false;
  Completer<void>? loadGate;
  Completer<void>? stopGate;
  Completer<void>? disposeGate;
  bool disposed = false;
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
    await loadGate?.future;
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
  Future<void> stop() async {
    await stopGate?.future;
    await pause();
  }

  @override
  Future<void> seek(Duration? position, {int? index}) async {
    this.position = position ?? Duration.zero;
  }

  @override
  Future<void> dispose() async {
    await disposeGate?.future;
    playing = false;
    _finishPlays();
    await states.close();
    disposed = true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final _useZoneKey = Object();

class _TrackedUse {
  _TrackedUse(this.kind, Iterable<String> sources) : sources = sources.toList();

  final MediaUseKind kind;
  final List<String> sources;
  final refreshes = <bool>[];
  bool closed = false;
  late final handle = MediaUse(
    zoneValues: {_useZoneKey: this},
    release: () async {
      closed = true;
    },
  );

  static _TrackedUse get current => Zone.current[_useZoneKey] as _TrackedUse;
}

class _TrackedMedia extends MediaAccessService {
  _TrackedMedia(this.delegate, List<_TrackedUse> uses)
      : super(
          client: ApiClient(baseUrl: '$mediaTestOrigin/api/v1'),
          isCurrentSession: () => delegate.isCurrentSession,
          localUseFactory: (kind, {sources = const <String>[]}) async {
            final use = _TrackedUse(kind, sources);
            uses.add(use);
            return use.handle;
          },
        );

  final MediaAccessService delegate;

  @override
  Future<String> readUrl(String original, {bool refresh = false}) {
    final use = _TrackedUse.current;
    expect(use.closed, isFalse);
    use.refreshes.add(refresh);
    return delegate.readUrl(original, refresh: refresh);
  }

  @override
  void dispose() {
    delegate.dispose();
    super.dispose();
  }
}
