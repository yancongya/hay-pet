import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/l10n/app_localizations.dart';
import 'package:haypet_mobile/models/event_record.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/providers/account_storage_providers.dart';
import 'package:haypet_mobile/providers/event_providers.dart';
import 'package:haypet_mobile/providers/media_access_provider.dart';
import 'package:haypet_mobile/providers/pet_providers.dart';
import 'package:haypet_mobile/providers/photo_providers.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/providers/settings_providers.dart';
import 'package:haypet_mobile/providers/unified_records_provider.dart';
import 'package:haypet_mobile/providers/user_tag_providers.dart';
import 'package:haypet_mobile/providers/weight_providers.dart';
import 'package:haypet_mobile/repositories/in_memory_event_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_pet_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_photo_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_user_tag_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_weight_repository.dart';
import 'package:haypet_mobile/screens/pet_profile/pet_profile_screen.dart';
import 'package:haypet_mobile/screens/photos/photos_screen.dart';
import 'package:haypet_mobile/services/account_settings_store.dart';
import 'package:haypet_mobile/services/account_storage_scope.dart';
import 'package:haypet_mobile/services/settings_field_protocol.dart';
import 'package:haypet_mobile/services/sync_change_store.dart';
import 'package:haypet_mobile/widgets/record/image_upload_widget.dart';
import 'package:haypet_mobile/theme/theme.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import 'support/media_access_fixture.dart';

const _backend = 'https://media-settings.test/api/v1';
const _pixel =
    'iVBORw0KGgoAAAANSUhEUgAAADIAAAAyCAYAAAAeP4ixAAAASElEQVR42u3PMQ0AMAgAsGFjL/4tYQU08JLWQSN/9TsgREREREREREREREREREREREREREREREREREREREREREREREREREQ2BgNuaUcSjuqqAAAAAElFTkSuQmCC';

void main() {
  late ProviderContainer container;
  late _Photos photos;
  late InMemoryPetRepository pets;
  late Pet pet;
  late Directory directory;
  late Future<Object?> Function(MethodCall) pick;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    directory = Directory.systemTemp.createTempSync('haypet-settings-media-');
    pets = InMemoryPetRepository();
    pet = await pets.createPet(const PetDraft(name: 'Media settings pet'));
    photos = _Photos();
    final scope =
        AccountStorageScope.account(backendUrl: _backend, userId: 'a');
    final media = testMediaAccess();
    addTearDown(media.dispose);
    container = ProviderContainer(overrides: [
      apiBaseUrlProvider.overrideWithValue(_backend),
      accountApiClientProvider.overrideWithValue(_SettingsApi()),
      accountSettingsStoreProvider
          .overrideWithValue(AccountSettingsStore(scope)),
      syncChangeStoreProvider.overrideWithValue(SyncChangeStore.scoped(scope)),
      petRepositoryProvider.overrideWithValue(pets),
      photoRepositoryProvider.overrideWithValue(photos),
      weightStateProvider.overrideWith((ref) => _WeightNotifier(ref)),
      eventStateProvider.overrideWith((ref) => _AuditNotifier(ref)),
      unifiedRecordsProvider.overrideWithValue(const []),
      userTagRepositoryProvider.overrideWithValue(InMemoryUserTagRepository()),
      mediaAccessProvider.overrideWithValue(media),
    ]);
    await container
        .read(sessionProvider.notifier)
        .setToken('test-a', verifiedUserId: 'a');
    await container.read(petStateProvider.notifier).loadPets();
    pick = (_) async => null;
  });

  tearDown(() {
    container.dispose();
    directory.deleteSync(recursive: true);
  });

  String file(String name, {int? size}) {
    final bytes = name.endsWith('.mp4')
        ? <int>[0, 0, 0, 24, ...'ftypisom'.codeUnits]
        : base64Decode(_pixel);
    return (File(p.join(directory.path, name))
          ..writeAsBytesSync(size == null ? bytes : List<int>.filled(size, 0)))
        .path;
  }

  Future<void> captureSheet(WidgetTester tester, String name) async {
    final directory = Platform.environment['HAYPET_UNIFIED_ALBUM_QA_DIR'];
    if (directory == null) return;
    final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('unified-album-qa')));
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1);
      try {
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await Directory(directory).create(recursive: true);
        await File(p.join(directory, '$name.png'))
            .writeAsBytes(bytes!.buffer.asUint8List());
      } finally {
        image.dispose();
      }
    });
  }

  setUpAll(() async {
    if (Platform.environment['HAYPET_UNIFIED_ALBUM_QA_DIR'] == null) return;
    for (final (name, env) in [
      ('Noto Sans SC', 'HAYPET_ALBUM_QA_FONT'),
      ('MaterialIcons', 'HAYPET_ALBUM_QA_ICON_FONT'),
      (
        'packages/lucide_icons_flutter/Lucide',
        'HAYPET_UNIFIED_ALBUM_QA_LUCIDE_FONT'
      )
    ]) {
      final path = Platform.environment[env];
      if (path == null) continue;
      final loader = FontLoader(name);
      loader.addFont(File(path).readAsBytes().then(ByteData.sublistView));
      await loader.load();
    }
  });

  Future<void> open(WidgetTester tester, Widget body) async {
    await tester.binding.setSurfaceSize(const Size(428, 882));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const channel = MethodChannel('plugins.flutter.io/image_picker');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel,
        (call) async {
      final result = await pick(call);
      return ['pickMedia', 'pickMultiImage'].contains(call.method) &&
              result != null
          ? [result]
          : result;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: RepaintBoundary(
            key: const ValueKey('unified-album-qa'),
            child: MaterialApp(
                theme:
                    Platform.environment['HAYPET_UNIFIED_ALBUM_QA_DIR'] != null
                        ? HayPetTheme.light.copyWith(
                            textTheme: HayPetTheme.light.textTheme
                                .apply(fontFamily: 'Noto Sans SC'))
                        : null,
                locale: const Locale('zh'),
                supportedLocales: AppLocalizations.supportedLocales,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                home: Scaffold(body: body)))));
    await tester.pumpAndSettle();
    await container.read(settingsProvider.notifier).load();
    await tester.pumpAndSettle();
  }

  Future<void> settings(WidgetTester tester, MediaSettings media) async {
    await container.read(settingsProvider.notifier).updateMedia(media);
    await tester.pumpAndSettle();
  }

  Future<void> tapAndWait(
      WidgetTester tester, String label, bool Function() done) async {
    await tester.runAsync(() async {
      await tester.tap(label == '相册'
          ? find.byKey(const ValueKey('media-source-album'))
          : find.text(label));
      for (var i = 0; i < 200 && !done(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        await tester.pump();
      }
    });
    expect(done(), isTrue);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  testWidgets('album source sheet observes allow-video while open',
      (tester) async {
    await open(tester, const PhotosScreen());
    await tester.tap(find.byTooltip('添加到相册'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('media-source-album')), findsOneWidget);
    expect(
      find.byWidgetPredicate((widget) =>
          widget is Semantics &&
          widget.properties.identifier == 'media-source-album'),
      findsOneWidget,
    );
    expect(find.text('录制视频'), findsOneWidget);
    await captureSheet(tester, 'album-source-mixed');
    await settings(tester, const MediaSettings(allowVideo: false));
    expect(find.byKey(const ValueKey('media-source-album')), findsOneWidget);
    expect(find.text('从相册选择视频'), findsNothing);
    expect(find.text('录制视频'), findsNothing);
    await captureSheet(tester, 'album-source-image-only');
    await settings(tester, const MediaSettings());
    expect(find.byKey(const ValueKey('media-source-album')), findsOneWidget);
    expect(find.text('录制视频'), findsOneWidget);
  });

  testWidgets('disabled video album selects images only through native picker',
      (tester) async {
    final path = file('photo.png');
    await open(tester, const PhotosScreen());
    await settings(tester, const MediaSettings(allowVideo: false));
    pick = (call) async {
      expect(call.method, 'pickImage');
      return path;
    };
    await tester.tap(find.byTooltip('添加到相册'));
    await tester.pumpAndSettle();
    await tapAndWait(tester, '相册',
        () => container.read(photoStateProvider).albumPhotos.isNotEmpty);
    expect(photos.uploads, 1);
  });

  testWidgets('disabled record video selects multi-image through native picker',
      (tester) async {
    final path = file('photo.png');
    final changes = <List<String>>[];
    await open(
        tester, ImageUploadWidget(images: const [], onChanged: changes.add));
    await settings(tester, const MediaSettings(allowVideo: false));
    pick = (call) async {
      expect(call.method, 'pickMultiImage');
      expect(call.arguments['limit'], 3);
      return path;
    };
    await tester.tap(find.text('添加照片或视频'));
    await tester.pumpAndSettle();
    expect(
      find.byWidgetPredicate((widget) =>
          widget is Semantics &&
          widget.properties.identifier == 'media-source-album'),
      findsOneWidget,
    );
    await captureSheet(tester, 'record-source-image-only');
    await tapAndWait(tester, '相册', () => changes.isNotEmpty);
    expect(photos.uploads, 1);
  });

  testWidgets('last record attachment uses single mixed picker',
      (tester) async {
    final path = file('clip.mp4');
    final changes = <List<String>>[];
    await open(
        tester,
        ImageUploadWidget(
            images: const ['mock://one.png', 'mock://two.png'],
            onChanged: changes.add));
    pick = (call) async {
      expect(call.method, 'pickMedia');
      expect(call.arguments['allowMultiple'], isFalse);
      return path;
    };
    await tester.tap(find.byKey(const ValueKey('record-attachment-add')));
    await tester.pumpAndSettle();
    await captureSheet(tester, 'record-source-mixed');
    await tapAndWait(tester, '相册', () => changes.isNotEmpty);
    expect(photos.uploads, 1);
    expect(changes.single.length, 3);
  });

  for (final video in [false, true]) {
    testWidgets(
        'album enforces latest ${video ? 'video' : 'photo'} limit after picker',
        (tester) async {
      final path =
          file(video ? 'clip.mp4' : 'photo.png', size: 2 * 1024 * 1024);
      await open(tester, const PhotosScreen());
      pick = (_) async {
        await container
            .read(settingsProvider.notifier)
            .updateMedia(const MediaSettings(maxAlbumSize: 1, maxVideoSize: 1));
        return path;
      };
      await tester.tap(find.byTooltip('添加到相册'));
      await tester.pumpAndSettle();
      final error = '${video ? '视频' : '照片'}不能超过 1 MB';
      await tapAndWait(
          tester, '相册', () => find.text(error).evaluate().isNotEmpty);
      expect(photos.uploads, 0);
      expect(await photos.listPhotos(pet.id), isEmpty);
    });
  }

  for (final duringUpload in [false, true]) {
    testWidgets(
        'album rejects video disabled during ${duringUpload ? 'upload' : 'picker'}',
        (tester) async {
      final path = file('clip.mp4');
      await open(tester, const PhotosScreen());
      Future<void> disable() => container
          .read(settingsProvider.notifier)
          .updateMedia(const MediaSettings(allowVideo: false));
      pick = (_) async {
        if (!duringUpload) await disable();
        return path;
      };
      if (duringUpload) photos.onUpload = disable;
      await tester.tap(find.byTooltip('添加到相册'));
      await tester.pumpAndSettle();
      await tapAndWait(
          tester, '相册', () => find.text('设置已禁止上传视频').evaluate().isNotEmpty);
      expect(photos.uploads, duringUpload ? 1 : 0);
      expect(await photos.listPhotos(pet.id), isEmpty);
    });
  }

  testWidgets('album accepts a photo within the configured limit',
      (tester) async {
    final path = file('photo.png');
    pick = (_) async => path;
    await open(tester, const PhotosScreen());
    await settings(tester, const MediaSettings(maxAlbumSize: 1));
    await tester.tap(find.byTooltip('添加到相册'));
    await tester.pumpAndSettle();
    await tapAndWait(tester, '相册',
        () => container.read(photoStateProvider).albumPhotos.isNotEmpty);
    expect(photos.uploads, 1);
    expect((await photos.listPhotos(pet.id)).single.name, 'photo.png');
  });

  for (final target in ['头像', '封面']) {
    for (final oversized in [false, true]) {
      testWidgets(
          '$target uses its latest limit after picker (oversized: $oversized)',
          (tester) async {
        final path =
            file('photo.png', size: oversized ? 2 * 1024 * 1024 : null);
        await open(tester, const PetProfileScreen());
        pick = (_) async {
          await container.read(settingsProvider.notifier).updateMedia(
              target == '头像'
                  ? const MediaSettings(maxAvatarSize: 1, maxCoverSize: 10)
                  : const MediaSettings(maxAvatarSize: 10, maxCoverSize: 1));
          return path;
        };
        await tester.tap(target == '头像'
            ? find.byIcon(Icons.photo_camera_outlined)
            : find.text('设置封面'));
        await tester.pumpAndSettle();
        final message = oversized ? '$target不能超过 1 MB' : '$target已保存';
        await tapAndWait(tester, '从相册选择$target',
            () => find.text(message).evaluate().isNotEmpty);
        final saved = (await pets.listPets()).single;
        final value = target == '头像' ? saved.avatarUrl : saved.coverUrl;
        expect(value, oversized ? isNull : startsWith('data:image/'));
        expect(target == '头像' ? saved.coverUrl : saved.avatarUrl, isNull);
      });
    }
  }

  for (final video in [false, true]) {
    testWidgets(
        'record attachments enforce latest ${video ? 'video' : 'photo'} limit',
        (tester) async {
      final path =
          file(video ? 'clip.mp4' : 'photo.png', size: 2 * 1024 * 1024);
      final changes = <List<String>>[];
      await open(
          tester, ImageUploadWidget(images: const [], onChanged: changes.add));
      pick = (_) async {
        await container.read(settingsProvider.notifier).updateMedia(
            const MediaSettings(maxRecordPhotoSize: 1, maxVideoSize: 1));
        return path;
      };
      await tester.tap(find.text('添加照片或视频'));
      await tester.pumpAndSettle();
      final error = '${video ? '视频' : '照片'}不能超过 1 MB';
      await tapAndWait(
          tester, '相册', () => find.text(error).evaluate().isNotEmpty);
      expect(photos.uploads, 0);
      expect(changes, isEmpty);
    });
  }

  for (final duringUpload in [false, true]) {
    testWidgets(
        'record attachment rejects video disabled during ${duringUpload ? 'upload' : 'picker'}',
        (tester) async {
      final path = file('clip.mp4');
      final changes = <List<String>>[];
      await open(
          tester, ImageUploadWidget(images: const [], onChanged: changes.add));
      Future<void> disable() => container
          .read(settingsProvider.notifier)
          .updateMedia(const MediaSettings(allowVideo: false));
      pick = (_) async {
        if (!duringUpload) await disable();
        return path;
      };
      if (duringUpload) photos.onUpload = disable;
      await tester.tap(find.text('添加照片或视频'));
      await tester.pumpAndSettle();
      await tapAndWait(
          tester, '相册', () => find.text('设置已禁止上传视频').evaluate().isNotEmpty);
      expect(photos.uploads, duringUpload ? 1 : 0);
      expect(changes, isEmpty);
    });
  }
}

class _Photos extends InMemoryPhotoRepository {
  int uploads = 0;
  Future<void> Function()? onUpload;
  @override
  Future<Map<String, dynamic>> uploadMedia(String petId,
      {required String filename, required List<int> bytes}) async {
    uploads++;
    await onUpload?.call();
    return {
      'url': '/uploads/$petId/$filename',
      'name': filename,
      'size_bytes': bytes.length
    };
  }
}

class _SettingsApi extends ApiClient {
  _SettingsApi() : super(baseUrl: _backend);
  @override
  Future<dynamic> get(String path, {Map<String, String>? query}) async => {
        'protocol_version': 2,
        'settings': settingsPatch(settingsDefaults),
        'field_versions': <String, dynamic>{},
      };
}

class _WeightNotifier extends WeightNotifier {
  _WeightNotifier(Ref ref) : super(InMemoryWeightRepository(), ref);
  @override
  Future<void> loadWeights() async {}
}

class _AuditNotifier extends EventNotifier {
  _AuditNotifier(Ref ref) : super(InMemoryEventRepository(), ref);
  @override
  Future<void> loadEvents() async {}
  @override
  Future<void> addRecord(EventDraft draft) async {}
}
