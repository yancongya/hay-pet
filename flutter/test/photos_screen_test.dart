import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/widgets/common/miuix_select.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/providers/database_providers.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/l10n/app_localizations.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/models/photo.dart';
import 'package:haypet_mobile/models/user_tag.dart';
import 'package:haypet_mobile/providers/pet_providers.dart';
import 'package:haypet_mobile/providers/media_access_provider.dart';
import 'package:haypet_mobile/providers/photo_providers.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/providers/unified_records_provider.dart';
import 'package:haypet_mobile/providers/user_tag_providers.dart';
import 'package:haypet_mobile/repositories/in_memory_pet_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_photo_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_user_tag_repository.dart';
import 'package:haypet_mobile/screens/photos/photos_screen.dart';
import 'package:haypet_mobile/services/media_access_service.dart';
import 'package:haypet_mobile/services/media_use.dart';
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
  Future<void> Function()? beforeUpload;
  Future<void> Function()? beforeCreate;

  @override
  Future<Map<String, dynamic>> uploadMedia(String petId,
      {required String filename, required List<int> bytes}) async {
    await beforeUpload?.call();
    return {
      ...await super.uploadMedia(petId, filename: filename, bytes: bytes),
      'url': _imageUrl,
    };
  }

  @override
  Future<PetPhoto> createPhoto(String petId, PetPhoto photo) async {
    await beforeCreate?.call();
    return super.createPhoto(petId, photo);
  }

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
  MediaAccessService? mediaOverride,
  double textScale = 1,
}) async {
  final media = mediaOverride ?? testMediaAccess();
  var theme =
      brightness == Brightness.light ? HayPetTheme.light : HayPetTheme.dark;
  if (!kIsWeb && Platform.environment['HAYPET_ALBUM_QA_FONT'] != null) {
    theme = theme.copyWith(
      textTheme: theme.textTheme.apply(fontFamily: 'Noto Sans SC'),
      primaryTextTheme:
          theme.primaryTextTheme.apply(fontFamily: 'Noto Sans SC'),
    );
  }
  final database = AppDatabase.memory();
  addTearDown(database.close);
  addTearDown(media.dispose);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(database),
      petRepositoryProvider.overrideWithValue(pets),
      photoRepositoryProvider.overrideWithValue(photos),
      unifiedRecordsProvider.overrideWithValue(const []),
      userTagRepositoryProvider.overrideWithValue(tags),
      mediaAccessProvider.overrideWithValue(media),
    ],
    child: MaterialApp(
      theme: theme,
      locale: const Locale('zh'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
        ),
        child: child!,
      ),
      home: const RepaintBoundary(
        key: ValueKey('photos-qa-capture'),
        child: Scaffold(body: PhotosScreen()),
      ),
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
  setUpAll(() async {
    if (kIsWeb || Platform.environment['HAYPET_ALBUM_QA_DIR'] == null) return;
    final font = Platform.environment['HAYPET_ALBUM_QA_FONT'];
    final icons = Platform.environment['HAYPET_ALBUM_QA_ICON_FONT'];
    if (font != null) {
      final loader = FontLoader('Noto Sans SC');
      loader.addFont(File(font).readAsBytes().then(ByteData.sublistView));
      await loader.load();
    }
    if (icons != null) {
      final loader = FontLoader('MaterialIcons');
      loader.addFont(File(icons).readAsBytes().then(ByteData.sublistView));
      await loader.load();
    }
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));
  testWidgets('demo album uses temporary picker URL and reset clears it',
      (tester) async {
    final dir = Directory.systemTemp.createTempSync('demo-album-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/sample.png')
      ..writeAsBytesSync(base64Decode(mediaTestPixel));
    const channel = MethodChannel('plugins.flutter.io/image_picker');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel,
        (call) async {
      expect(call.method, 'pickMedia');
      return [file.path];
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));
    final database = AppDatabase.memory();
    addTearDown(database.close);
    final media = testMediaAccess();
    addTearDown(media.dispose);
    final container = ProviderContainer(overrides: [
      databaseProvider.overrideWithValue(database),
      mediaAccessProvider.overrideWithValue(media),
      unifiedRecordsProvider.overrideWithValue(const []),
      userTagRepositoryProvider.overrideWithValue(InMemoryUserTagRepository())
    ]);
    var disposed = false;
    addTearDown(() {
      if (!disposed) container.dispose();
    });
    final session = container.read(sessionProvider.notifier);
    await session.enterDemoMode('sandbox');
    await container.read(petStateProvider.notifier).loadPets();
    final petId = container.read(petStateProvider).activePet!.id;
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
            locale: Locale('zh'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: Scaffold(body: PhotosScreen()))));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('添加到相册'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('media-source-album')));
    await pumpUntilMedia(
        tester,
        () => container
            .read(photoStateProvider)
            .albumPhotos
            .any((photo) => photo.url == file.path),
        reason: 'demo picker should create previewable ephemeral photo');
    expect(
        container
            .read(photoStateProvider)
            .albumPhotos
            .singleWhere((photo) => photo.url == file.path)
            .type,
        'image');
    expect(
        (await container.read(photoRepositoryProvider).listPhotos(petId))
            .any((photo) => photo.url == file.path),
        isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    await session.logout();
    await tester.pump(const Duration(milliseconds: 10));
    await session.enterDemoMode('sandbox again');
    await tester.pump(const Duration(milliseconds: 10));
    expect(
        (await container.read(photoRepositoryProvider).listPhotos(petId))
            .any((photo) => photo.url == file.path),
        isFalse);
    container.dispose();
    disposed = true;
    await tester.pump(const Duration(milliseconds: 10));
    expect(tester.takeException(), isNull);
  });

  for (final brightness in Brightness.values) {
    for (final (width, scale) in [(320.0, 1.0), (320.0, 2.0), (390.0, 1.0)]) {
      testWidgets(
          'compact album toolbar leaves room for media at $width / $scale / $brightness',
          (tester) async {
        tester.view.physicalSize = Size(width, 820);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final pets = InMemoryPetRepository();
        final pet = await pets.createPet(const PetDraft(name: '小绿'));
        final photos = _Photos();
        final now = DateTime.now();
        final sample = PetPhoto(
          id: 'qa-picture',
          petId: pet.id,
          name: '日常照片',
          url: _imageUrl,
          createdAt: now,
        );
        await photos.createPhoto(pet.id, sample);
        await photos.createPhoto(
          pet.id,
          sample.copyWith(
              id: 'qa-record',
              name: '体重附件',
              source: 'record',
              recordId: 'qa-record',
              recordType: 'weight',
              tags: ['weight']),
        );
        await _pumpPhotosScreen(
          tester,
          pets: pets,
          photos: photos,
          tags: InMemoryUserTagRepository(),
          brightness: brightness,
          textScale: scale,
        );
        final toolbar = find.byKey(const ValueKey('photos-filter-toolbar'));
        final rect = tester.getRect(toolbar);
        expect(rect.height, lessThan(scale == 1 ? 180 : 265),
            reason: 'The default toolbar must not consume the media viewport.');
        expect(find.byType(TextField), findsNothing);
        expect(find.byType(FilterChip), findsNothing);
        expect(find.text('日常照片'), findsOneWidget);
        expect(_tileFor(sample).first.hitTestable(), findsOneWidget);
        for (final action in [
          '相册统计',
          '管理标签',
          '添加到相册',
          '搜索相册',
          '更多筛选',
          '选择时间范围'
        ]) {
          final control = find.byTooltip(action);
          expect(control.hitTestable(), findsOneWidget, reason: action);
          final size = tester.getSize(control);
          expect(size.width, greaterThanOrEqualTo(48), reason: action);
          expect(size.height, greaterThanOrEqualTo(48), reason: action);
        }
        final sourceHeights = <double>[];
        for (final source in PhotoSourceFilter.values) {
          final control = find.byKey(ValueKey('photos-source-${source.name}'));
          expect(control.hitTestable(), findsOneWidget);
          final height = tester.getSize(control).height;
          expect(height, greaterThanOrEqualTo(48));
          sourceHeights.add(height);
        }
        expect(sourceHeights.toSet(), hasLength(1),
            reason: 'The selected segment background must fill the same row.');
        final recordName = find.text('体重附件');
        final recordTile =
            find.ancestor(of: recordName, matching: find.byType(InkWell)).first;
        final favorite =
            find.descendant(of: recordTile, matching: find.byTooltip('收藏'));
        expect(tester.getRect(recordName).overlaps(tester.getRect(favorite)),
            isFalse,
            reason: 'Large text must not cover the favorite action.');
        expect(tester.takeException(), isNull);
        // Optional screenshots of the real widget with explicitly synthetic
        // fixture data; never collect the physical device/account here.
        if (!kIsWeb && Platform.environment['HAYPET_ALBUM_QA_DIR'] != null) {
          final media = find.descendant(
            of: find.byType(AlbumMedia),
            matching: find.byType(Image),
          );
          for (final element in media.evaluate()) {
            final imageProvider = (element.widget as Image).image;
            await tester.runAsync(() => precacheImage(imageProvider, element));
          }
          await tester.pumpAndSettle();
          final boundary = tester.renderObject<RenderRepaintBoundary>(
            find.byKey(const ValueKey('photos-qa-capture')),
          );
          await tester.runAsync(() async {
            final image = await boundary.toImage(pixelRatio: 1);
            try {
              final bytes =
                  await image.toByteData(format: ui.ImageByteFormat.png);
              final dir =
                  Directory(Platform.environment['HAYPET_ALBUM_QA_DIR']!);
              await dir.create(recursive: true);
              await File(
                      '${dir.path}/album-${brightness.name}-${width.toInt()}-${scale.toInt()}x.png')
                  .writeAsBytes(bytes!.buffer.asUint8List());
              await File(
                      '${dir.path}/album-${brightness.name}-${width.toInt()}-${scale.toInt()}x.json')
                  .writeAsString(jsonEncode({
                'width': width,
                'textScale': scale,
                'brightness': brightness.name,
                'toolbarHeight': rect.height,
                'fixture': 'synthetic-widget'
              }));
            } finally {
              image.dispose();
            }
          });
        }
      });
    }
  }

  testWidgets(
      'compact album controls retain sources, search, tags, view and date filters',
      (tester) async {
    tester.view.physicalSize = const Size(390, 820);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final pets = InMemoryPetRepository();
    final pet = await pets.createPet(const PetDraft(name: 'Album QA'));
    final photos = _Photos();
    final tags = InMemoryUserTagRepository();
    final privateTag = await tags.createTag(const UserTagDraft(
      scope: UserTagScope.photo,
      name: '长名称测试标签',
    ));
    await photos.createPhoto(
      pet.id,
      PetPhoto(
          id: 'manual',
          petId: pet.id,
          name: 'Manual sample',
          url: _imageUrl,
          tags: [privateTag.id],
          createdAt: DateTime(2025, 12, 12)),
    );
    await photos.createPhoto(
      pet.id,
      PetPhoto(
          id: 'record',
          petId: pet.id,
          name: 'Record sample',
          url: _imageUrl,
          source: 'record',
          recordId: 'weight-r',
          recordType: 'weight',
          tags: ['weight'],
          createdAt: DateTime(2026, 2, 3)),
    );
    await _pumpPhotosScreen(tester,
        pets: pets, photos: photos, tags: tags, brightness: Brightness.light);
    final container =
        ProviderScope.containerOf(tester.element(find.byType(PhotosScreen)));
    PhotoState state() => container.read(photoStateProvider);
    Future<void> press(Finder finder) async {
      await tester.ensureVisible(finder);
      expect(finder.hitTestable(), findsOneWidget);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Future<void> menu(String tooltip, String item) async {
      await press(find.byTooltip(tooltip));
      await press(find.ancestor(
        of: find.text(item),
        matching: find.byWidgetPredicate((widget) => widget is PopupMenuItem),
      ));
    }

    await press(find.byTooltip('相册统计'));
    final statsDialog = find.byType(AlertDialog);
    expect(find.descendant(of: statsDialog, matching: find.text('总数 2')),
        findsOneWidget);
    await press(find.descendant(of: statsDialog, matching: find.text('完成')));
    await press(find.byKey(const ValueKey('photos-source-manual')));
    expect(state().sourceFilter, PhotoSourceFilter.manual);
    expect(find.text('Manual sample'), findsOneWidget);
    expect(find.text('Record sample'), findsNothing);
    await press(find.byKey(const ValueKey('photos-source-record')));
    expect(state().sourceFilter, PhotoSourceFilter.record);
    expect(find.text('Record sample'), findsOneWidget);
    await press(find.byKey(const ValueKey('photos-source-all')));
    await press(find.byTooltip('搜索相册'));
    final search = find.byKey(const ValueKey('photos-search-input'));
    await tester.enterText(search, 'Manual');
    await tester.pumpAndSettle();
    expect(state().searchQuery, 'Manual');
    expect(find.text('Record sample'), findsNothing);
    await press(find.byTooltip('清除搜索'));
    expect(state().searchQuery, isEmpty);
    await press(find.byTooltip('搜索相册'));
    expect(search, findsNothing);

    await menu('更多筛选', '标签筛选');
    final privateCheckbox = find.byKey(ValueKey('photos-tag-${privateTag.id}'));
    await tester.scrollUntilVisible(privateCheckbox, 120,
        scrollable: find
            .descendant(
                of: find.byType(BottomSheet), matching: find.byType(Scrollable))
            .first);
    await tester.pumpAndSettle();
    await press(privateCheckbox);
    expect(state().activeTags, [privateTag.id]);
    await press(find.byTooltip('完成筛选'));
    expect(find.text('Manual sample'), findsOneWidget);
    expect(find.text('Record sample'), findsNothing);
    await menu('更多筛选，已选 1 个标签', '清除标签');
    expect(state().activeTags, isEmpty);

    await menu('更多筛选', '时间线');
    expect(state().viewMode, PhotoViewMode.timeline);
    await menu('更多筛选', '瀑布');
    expect(state().viewMode, PhotoViewMode.waterfall);
    await menu('更多筛选', '网格');
    expect(state().viewMode, PhotoViewMode.grid);

    await menu('选择时间范围', '跳到最新月份');
    expect(state().timeScope, PhotoTimeScope.month);
    expect((state().currentYear, state().currentMonth), (2026, 2));
    expect(find.text('Record sample'), findsOneWidget);
    await menu('选择时间范围', '季');
    await press(find.byTooltip('上一个周期'));
    expect((state().currentYear, state().currentMonth), (2025, 11));
    expect(find.text('Manual sample'), findsOneWidget);
    await press(find.byTooltip('下一个周期'));
    expect((state().currentYear, state().currentMonth), (2026, 2));
    await menu('选择时间范围', '年');
    expect(state().timeScope, PhotoTimeScope.year);
    await menu('选择时间范围', '全部时间');
    expect(state().timeScope, PhotoTimeScope.all);
    await press(find.byTooltip('管理标签'));
    expect(find.text('标签管理'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  if (!kIsWeb) {
    for (final dispose in [false, true]) {
      testWidgets(
          'album closes late draft after context ends (dispose: $dispose)',
          (tester) async {
        final pending = Completer<MediaUse>();
        var acquisitions = 0;
        var releases = 0;
        var pickerCalls = 0;
        var uploads = 0;
        const channel = MethodChannel('plugins.flutter.io/image_picker');
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          (call) async {
            pickerCalls++;
            return null;
          },
        );
        addTearDown(() => tester.binding.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null));
        final pets = InMemoryPetRepository();
        await pets.createPet(const PetDraft(name: 'Late draft pet'));
        final photos = _Photos()..beforeUpload = () async => uploads++;
        await _pumpPhotosScreen(tester,
            pets: pets,
            photos: photos,
            tags: InMemoryUserTagRepository(),
            brightness: Brightness.light,
            mediaOverride: MediaAccessService(
              client: ApiClient(baseUrl: 'https://example.test/api/v1'),
              isCurrentSession: () => true,
              localUseFactory: (kind, {sources = const []}) {
                acquisitions++;
                return pending.future;
              },
            ));
        final container = ProviderScope.containerOf(
            tester.element(find.byType(PhotosScreen)));
        await tester.tap(find.byTooltip('添加到相册'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('media-source-album')));
        await tester.pump();
        expect(acquisitions, 1);
        if (dispose) {
          await tester.pumpWidget(const SizedBox.shrink());
        } else {
          await container.read(sessionProvider.notifier).setToken(null);
        }
        pending.complete(MediaUse(release: () async => releases++));
        await tester.pumpAndSettle();
        expect(releases, 1);
        expect(pickerCalls, 0);
        expect(uploads, 0);
        expect(tester.takeException(), isNull);
      });
    }

    for (final failSave in [false, true]) {
      testWidgets(
          'album draft covers picker through metadata (fail: $failSave)',
          (tester) async {
        final directory = Directory.systemTemp.createTempSync('album-draft-');
        addTearDown(() => directory.deleteSync(recursive: true));
        final file = File('${directory.path}/photo.png')
          ..writeAsBytesSync(base64Decode(mediaTestPixel));
        final events = <String>[];
        var releases = 0;
        final save = Completer<void>();
        const channel = MethodChannel('plugins.flutter.io/image_picker');
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          (call) async {
            expect(events, ['begin']);
            expect(releases, 0);
            events.add('pick');
            expect(call.method, 'pickMedia');
            expect(call.arguments['allowMultiple'], isFalse);
            return [file.path];
          },
        );
        addTearDown(() => tester.binding.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null));
        final pets = InMemoryPetRepository();
        final pet = await pets.createPet(const PetDraft(name: 'Draft pet'));
        final photos = _Photos()
          ..beforeUpload = () async {
            expect(Zone.current[#albumDraft], isTrue);
            expect(releases, 0);
            events.add('upload');
          }
          ..beforeCreate = () async {
            expect(Zone.current[#albumDraft], isTrue);
            expect(releases, 0);
            events.add('create');
            await save.future;
            if (failSave) throw Exception('相册保存失败测试');
            events.add('saved');
          };
        final media = MediaAccessService(
          client: ApiClient(baseUrl: 'https://example.test/api/v1'),
          isCurrentSession: () => true,
          localUseFactory: (kind, {sources = const []}) async {
            expect(kind, MediaUseKind.draft);
            events.add('begin');
            return MediaUse(
              zoneValues: const {#albumDraft: true},
              release: () async {
                events.add('close');
                releases++;
              },
            );
          },
        );
        await _pumpPhotosScreen(tester,
            pets: pets,
            photos: photos,
            tags: InMemoryUserTagRepository(),
            brightness: Brightness.light,
            mediaOverride: media);
        await tester.tap(find.byTooltip('添加到相册'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('media-source-album')));
        await pumpUntilMedia(tester, () => events.contains('create'),
            reason: 'The metadata write should start inside the upload draft');
        expect(events, ['begin', 'pick', 'upload', 'create']);
        expect(releases, 0);
        save.complete();
        await pumpUntilMedia(tester, () => releases == 1,
            reason: 'The upload draft should close after metadata settles');
        expect(events, [
          'begin',
          'pick',
          'upload',
          'create',
          if (!failSave) 'saved',
          'close',
        ]);
        expect(await photos.listPhotos(pet.id), hasLength(failSave ? 0 : 1));
        expect(tester.takeException(), isNull);
      });
    }

    for (final failPicker in [false, true]) {
      testWidgets('album closes draft on picker exit (error: $failPicker)',
          (tester) async {
        var acquisitions = 0;
        var releases = 0;
        var uploads = 0;
        const channel = MethodChannel('plugins.flutter.io/image_picker');
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          (call) async {
            expect(acquisitions, 1);
            expect(releases, 0);
            if (failPicker) throw PlatformException(code: 'picker-failed');
            return null;
          },
        );
        addTearDown(() => tester.binding.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null));
        final pets = InMemoryPetRepository();
        await pets.createPet(const PetDraft(name: 'Picker pet'));
        final photos = _Photos()..beforeUpload = () async => uploads++;
        await _pumpPhotosScreen(tester,
            pets: pets,
            photos: photos,
            tags: InMemoryUserTagRepository(),
            brightness: Brightness.light,
            mediaOverride: MediaAccessService(
              client: ApiClient(baseUrl: 'https://example.test/api/v1'),
              isCurrentSession: () => true,
              localUseFactory: (kind, {sources = const []}) async {
                acquisitions++;
                return MediaUse(release: () async => releases++);
              },
            ));
        await tester.tap(find.byTooltip('添加到相册'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('media-source-album')));
        await tester.pumpAndSettle();
        expect(releases, 1);
        expect(uploads, 0);
        expect(tester.takeException(), isNull);
      });
    }
  }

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
      await tester.tap(find.byTooltip('收藏').hitTestable());
      await tester.pumpAndSettle();
      expect(find.text('收藏失败，请重试'), findsOneWidget);
      expect(find.byTooltip('收藏').hitTestable(), findsOneWidget);
      expect((await photos.listPhotos(pet.id)).single.isFavorite, isFalse);
      photos.failUpdate = false;
      await tester.tap(find.byTooltip('收藏').hitTestable());
      await tester.pumpAndSettle();
      expect(find.byTooltip('取消收藏').hitTestable(), findsOneWidget);
      expect((await photos.listPhotos(pet.id)).single.isFavorite, isTrue);

      await tester.tap(find.byType(HayPetSelect<String>));
      await tester.pumpAndSettle();
      final picker = find.byKey(const ValueKey('haypet-select-wheel'));
      expect(picker, findsOneWidget);
      await tester
          .tap(find.descendant(of: picker, matching: find.text('学习记录')));
      await tester.pumpAndSettle();
      expect((await photos.listPhotos(pet.id)).single.tags,
          isNot(contains(privateTag.id)));
      await tester.tap(find.byKey(const ValueKey('haypet-select-confirm')));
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
      expect(find.byTooltip('收藏').hitTestable(), findsOneWidget);
      await tester.tap(find.byTooltip('收藏').hitTestable());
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
      expect(find.byTooltip('收藏').hitTestable(), findsOneWidget);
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
