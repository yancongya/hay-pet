import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/l10n/app_localizations.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/models/photo.dart';
import 'package:haypet_mobile/models/user_tag.dart';
import 'package:haypet_mobile/providers/pet_providers.dart';
import 'package:haypet_mobile/providers/media_access_provider.dart';
import 'package:haypet_mobile/providers/photo_providers.dart';
import 'package:haypet_mobile/providers/unified_records_provider.dart';
import 'package:haypet_mobile/providers/user_tag_providers.dart';
import 'package:haypet_mobile/repositories/in_memory_pet_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_photo_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_user_tag_repository.dart';
import 'package:haypet_mobile/screens/photos/photos_screen.dart';
import 'package:haypet_mobile/theme/theme.dart';
import 'package:haypet_mobile/widgets/common/media_video_player.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import 'support/fake_video_platform.dart';
import 'support/media_access_fixture.dart';

const _imageUrl =
    'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAADIAAAAyCAYAAAAeP4ixAAAASElEQVR42u3PMQ0AMAgAsGFjL/4tYQU08JLWQSN/9TsgREREREREREREREREREREREREREREREREREREREREREREREREREQ2BgNuaUcSjuqqAAAAAElFTkSuQmCC';

class _Photos extends InMemoryPhotoRepository {
  bool failDelete = false;
  bool failUpdate = false;
  int deletes = 0;

  @override
  Future<void> deletePhoto(String petId, String photoId) async {
    deletes++;
    if (failDelete) throw StateError('offline');
    await super.deletePhoto(petId, photoId);
  }

  @override
  Future<PetPhoto> updatePhoto(String petId, PetPhoto photo) {
    if (failUpdate) throw StateError('offline');
    return super.updatePhoto(petId, photo);
  }
}

Future<void> _pumpPhotosScreen(
  WidgetTester tester, {
  required InMemoryPetRepository pets,
  required _Photos photos,
  required InMemoryUserTagRepository tags,
  required Brightness brightness,
}) async {
  final media = testMediaAccess();
  addTearDown(media.dispose);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      petRepositoryProvider.overrideWithValue(pets),
      photoRepositoryProvider.overrideWithValue(photos),
      unifiedRecordsProvider.overrideWithValue(const []),
      userTagRepositoryProvider.overrideWithValue(tags),
      mediaAccessProvider.overrideWithValue(media),
    ],
    child: MaterialApp(
      theme:
          brightness == Brightness.light ? HayPetTheme.light : HayPetTheme.dark,
      locale: const Locale('zh'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: const Scaffold(body: PhotosScreen()),
    ),
  ));
  await tester.pumpAndSettle();
}

Finder _tileFor(PetPhoto photo) => find.ancestor(
      of: find.byWidgetPredicate((widget) =>
          widget is AlbumMedia &&
          widget.url == photo.url &&
          widget.fit == BoxFit.cover),
      matching: find.byType(InkWell),
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  for (final brightness in Brightness.values) {
    testWidgets(
        'album preview keeps dark controls and persists actions from $brightness',
        (tester) async {
      tester.view.physicalSize = const Size(375, 882);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final pets = InMemoryPetRepository();
      final pet = await pets.createPet(const PetDraft(name: 'Preview pet'));
      final photos = _Photos();
      final tags = InMemoryUserTagRepository();
      final privateTag = await tags.createTag(const UserTagDraft(
        scope: UserTagScope.photo,
        name: '学习记录',
      ));
      await photos.createPhoto(
          pet.id,
          PetPhoto(
            id: 'preview-photo',
            petId: pet.id,
            name: 'Preview photo',
            url: _imageUrl,
            tags: const ['weight', 'preview'],
            createdAt: DateTime(2026, 11, 3),
          ));
      await _pumpPhotosScreen(tester,
          pets: pets, photos: photos, tags: tags, brightness: brightness);
      await tester.ensureVisible(find.text('Preview photo'));
      await tester.tap(find.text('Preview photo'));
      await tester.pumpAndSettle();

      final chipContext = tester.element(find.byType(Chip).first);
      final previewTheme = Theme.of(chipContext);
      expect(previewTheme.brightness, Brightness.dark);
      expect(previewTheme.inputDecorationTheme.fillColor!.computeLuminance(),
          lessThan(0.15));
      expect(find.text('添加账号标签'), findsOneWidget);
      final fixedChip = tester.widget<Chip>(find.widgetWithText(Chip, '体重记录'));
      expect(fixedChip.onDeleted, isNull);

      photos.failUpdate = true;
      await tester.tap(find.byTooltip('收藏照片').hitTestable());
      await tester.pumpAndSettle();
      expect(find.text('收藏失败，请重试'), findsOneWidget);
      expect(find.byTooltip('收藏照片').hitTestable(), findsOneWidget);
      expect((await photos.listPhotos(pet.id)).single.isFavorite, isFalse);
      photos.failUpdate = false;
      await tester.tap(find.byTooltip('收藏照片').hitTestable());
      await tester.pumpAndSettle();
      expect(find.byTooltip('取消收藏').hitTestable(), findsOneWidget);
      expect((await photos.listPhotos(pet.id)).single.isFavorite, isTrue);

      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('学习记录').last);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(Chip, '学习记录'), findsOneWidget);
      expect((await photos.listPhotos(pet.id)).single.tags,
          contains(privateTag.id));
      await tester.tap(find.descendant(
        of: find.widgetWithText(Chip, '学习记录'),
        matching: find.byType(Icon),
      ));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(Chip, '学习记录'), findsNothing);
      expect((await photos.listPhotos(pet.id)).single.tags,
          isNot(contains(privateTag.id)));
      expect(tester.takeException(), isNull);

      await tester.tap(find.byTooltip('关闭预览'));
      await tester.pumpAndSettle();
      expect(Theme.of(tester.element(find.byType(PhotosScreen))).brightness,
          brightness);
      expect(find.byType(Chip), findsNothing);

      await tester.tap(find.text('Preview photo'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('删除照片'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, '取消'));
      await tester.pumpAndSettle();
      expect(photos.deletes, 0);
      expect(find.byTooltip('关闭预览'), findsOneWidget);

      photos.failDelete = true;
      await tester.tap(find.byTooltip('删除照片'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, '删除'));
      await tester.pumpAndSettle();
      expect(find.text('删除失败，请重试'), findsOneWidget);
      expect(await photos.listPhotos(pet.id), hasLength(1));
      expect(find.byTooltip('关闭预览'), findsOneWidget);

      photos.failDelete = false;
      await tester.tap(find.byTooltip('删除照片'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, '删除'));
      await tester.pumpAndSettle();
      expect(await photos.listPhotos(pet.id), isEmpty);
      expect(find.byTooltip('关闭预览'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets(
        'favorite reorder, swipe, close and clicked video reopen keep media identity from $brightness',
        (tester) async {
      tester.view.physicalSize = const Size(375, 882);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final originalPlatform = VideoPlayerPlatform.instance;
      final platform = FakeVideoPlatform();
      VideoPlayerPlatform.instance = platform;
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        VideoPlayerPlatform.instance = originalPlatform;
      });

      final pets = InMemoryPetRepository();
      final pet = await pets.createPet(const PetDraft(name: 'Preview pet'));
      final photos = _Photos();
      final image = PetPhoto(
        id: 'reorder-image',
        petId: pet.id,
        name: 'weight record',
        url: _imageUrl,
        source: 'record',
        recordId: 'two-media-record',
        recordType: 'weight',
        tags: const ['weight'],
        createdAt: DateTime(2026, 11, 3),
      );
      final video = image.copyWith(
        id: 'reorder-video',
        url: '/uploads/two-media-record/clip.mp4',
        type: 'video',
        mimeType: 'video/mp4',
      );
      // Equal attachment timestamps expose the favorite update's reorder.
      await photos.createPhoto(pet.id, video);
      await photos.createPhoto(pet.id, image);
      await _pumpPhotosScreen(tester,
          pets: pets,
          photos: photos,
          tags: InMemoryUserTagRepository(),
          brightness: brightness);
      final container =
          ProviderScope.containerOf(tester.element(find.byType(PhotosScreen)));
      expect(container.read(photoStateProvider).albumPhotos.map((p) => p.id),
          [image.id, video.id]);
      expect(platform.sources, isEmpty,
          reason: 'Album thumbnails must not initialize video playback.');

      final videoTile = _tileFor(video);
      final imageTile = _tileFor(image);
      expect(videoTile, findsOneWidget);
      expect(imageTile, findsOneWidget);
      await tester.ensureVisible(videoTile);
      await tester.pumpAndSettle();
      expect(tester.getCenter(videoTile).dx,
          greaterThan(tester.getCenter(imageTile).dx));
      await tester.tap(videoTile);
      await tester.pumpAndSettle();

      final activeVideo = find.byWidgetPredicate(
          (widget) => widget is MediaVideoPlayer && widget.active);
      void expectVideoPreview() {
        expect(activeVideo, findsOneWidget);
        final player = tester.widget<MediaVideoPlayer>(activeVideo);
        expect(player.key, ValueKey(video.id));
        expect(player.url, video.url);
        expect(find.byKey(ValueKey('${video.id}:${video.tags.join(',')}')),
            findsOneWidget);
      }

      expectVideoPreview();
      expect(platform.sources.single.uri,
          '$mediaTestOrigin${video.url}?access=test-file-grant');
      final firstPlayerId = platform.streams.keys.single;
      expect(platform.playing, isEmpty);
      expect(find.byTooltip('收藏照片').hitTestable(), findsOneWidget);
      await tester.tap(find.byTooltip('收藏照片').hitTestable());
      await tester.pumpAndSettle();

      expect(container.read(photoStateProvider).albumPhotos.map((p) => p.id),
          [video.id, image.id]);
      var savedPhotos = await photos.listPhotos(pet.id);
      expect(
          savedPhotos.singleWhere((p) => p.id == video.id).isFavorite, isTrue);
      expect(
          savedPhotos.singleWhere((p) => p.id == image.id).isFavorite, isFalse);
      expectVideoPreview();
      expect(find.byTooltip('取消收藏').hitTestable(), findsOneWidget);
      expect(platform.sources, hasLength(1),
          reason: 'Reordering must not replace the active video controller.');
      await tester.tap(find.byTooltip('播放视频').hitTestable());
      await tester.pump();
      expect(platform.playing, {firstPlayerId});

      await tester.drag(find.byType(PageView), const Offset(300, 0));
      await tester.pumpAndSettle();
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
      final imagePreview = find.descendant(
        of: find.byType(PageView),
        matching: find.byWidgetPredicate((widget) =>
            widget is AlbumMedia &&
            widget.url == image.url &&
            widget.type == 'image' &&
            widget.fit == BoxFit.contain),
      );
      expect(imagePreview, findsOneWidget);
      expect(find.byKey(ValueKey('${image.id}:${image.tags.join(',')}')),
          findsOneWidget);
      expect(activeVideo, findsNothing);
      final imageWidget = tester.widget<Image>(
          find.descendant(of: imagePreview, matching: find.byType(Image)));
      await tester.runAsync(
          () => precacheImage(imageWidget.image, tester.element(imagePreview)));
      await tester.pumpAndSettle();
      expect(imagePreview.hitTestable(), findsOneWidget);
      expect(find.byTooltip('收藏照片').hitTestable(), findsOneWidget);
      expect(platform.playing, isEmpty);
      expect(platform.disposed, contains(firstPlayerId));

      await tester.tap(find.byTooltip('关闭预览'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('关闭预览'), findsNothing);
      expect(find.byType(PageView), findsNothing);
      expect(find.byType(MediaVideoPlayer), findsNothing);
      await tester.ensureVisible(videoTile);
      await tester.pumpAndSettle();
      expect(videoTile.hitTestable(), findsOneWidget);
      expect(tester.getCenter(videoTile).dx,
          lessThan(tester.getCenter(imageTile).dx));

      // Both tiles have the same displayed name; click the exact media tile.
      await tester.tap(videoTile);
      await tester.pumpAndSettle();
      expectVideoPreview();
      expect(find.byTooltip('取消收藏').hitTestable(), findsOneWidget);
      expect(platform.sources.map((source) => source.uri), [
        '$mediaTestOrigin${video.url}?access=test-file-grant',
        '$mediaTestOrigin${video.url}?access=test-file-grant'
      ]);
      expect(platform.playing, isEmpty,
          reason: 'Reopening the clicked video must start paused.');
      expect(find.byTooltip('播放视频').hitTestable(), findsOneWidget);
      savedPhotos = await photos.listPhotos(pet.id);
      expect(
          savedPhotos.singleWhere((p) => p.id == video.id).isFavorite, isTrue);
      expect(
          savedPhotos.singleWhere((p) => p.id == image.id).isFavorite, isFalse);

      await tester.tap(find.byTooltip('关闭预览'));
      await tester.pumpAndSettle();
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpWidget(const SizedBox());
      expect(platform.playing, isEmpty);
      expect(platform.disposed, unorderedEquals(platform.streams.keys));
      expect(
          platform.streams.values.every((stream) => stream.isClosed), isTrue);
      expect(tester.takeException(), isNull);
    });
  }
}
