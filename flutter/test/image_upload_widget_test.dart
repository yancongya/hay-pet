import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/l10n/app_localizations.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/models/weight_record.dart';
import 'package:haypet_mobile/providers/pet_providers.dart';
import 'package:haypet_mobile/providers/database_providers.dart';
import 'package:haypet_mobile/providers/media_access_provider.dart';
import 'package:haypet_mobile/providers/photo_providers.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/repositories/api_photo_repository.dart';
import 'package:haypet_mobile/repositories/in_memory_pet_repository.dart';
import 'package:haypet_mobile/utils/media_resolver.dart';
import 'package:haypet_mobile/utils/picked_media_type.dart';
import 'package:haypet_mobile/widgets/record/image_upload_widget.dart';
import 'package:haypet_mobile/services/media_access_service.dart';
import 'package:haypet_mobile/services/media_use.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import 'support/fake_video_platform.dart';
import 'support/media_access_fixture.dart';

// Flutter's BSD-licensed test/image_data.dart 50x50 blue PNG fixture.
const _pixel =
    'iVBORw0KGgoAAAANSUhEUgAAADIAAAAyCAYAAAAeP4ixAAAASElEQVR42u3PMQ0AMAgAsGFjL/4tYQU08JLWQSN/9TsgREREREREREREREREREREREREREREREREREREREREREREREREREQ2BgNuaUcSjuqqAAAAAElFTkSuQmCC';
const _dataImage = 'data:image/png;base64,$_pixel';
const _previewKey = ValueKey('record-attachment-preview');
const _thumbnailKey = ValueKey('record-attachment-0');
const _existingImage = '/uploads/account/pet/existing.png';
const _uploadedImage = '/uploads/account/pet/uploaded.png';
late AppDatabase _database;

Future<void> _pumpAttachments(
  WidgetTester tester,
  List<String> images, {
  FutureOr<MediaUse>? mediaUse,
  MediaAccessService? mediaOverride,
}) async {
  final media = mediaOverride ?? testMediaAccess();
  addTearDown(media.dispose);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      mediaAccessProvider.overrideWithValue(media),
      databaseProvider.overrideWithValue(_database),
    ],
    child: MaterialApp(
      locale: const Locale('zh'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 280,
            child: ImageUploadWidget(images: images, mediaUse: mediaUse),
          ),
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  if (images.any((url) => url.startsWith('/uploads/') && !isVideoMedia(url))) {
    await pumpUntilMedia(tester, () => find.byType(Image).evaluate().isNotEmpty,
        reason: 'Private attachment thumbnail must finish loading');
  }
}

Image _imageIn(WidgetTester tester, Finder parent) => tester.widget<Image>(
      find.descendant(of: parent, matching: find.byType(Image)),
    );

Future<void> _openPreview(WidgetTester tester) async {
  await tester.tap(find.byKey(_thumbnailKey));
  await tester.pumpAndSettle();
  expect(find.byKey(_previewKey), findsOneWidget);
  final backdrop = tester.widget<GestureDetector>(
    find.byKey(const ValueKey('record-attachment-preview-background')),
  );
  expect(backdrop.excludeFromSemantics, isTrue,
      reason:
          'Fullscreen dismiss semantics must not cover interactive media controls');

  if (find.byType(InteractiveViewer).evaluate().isNotEmpty) {
    await pumpUntilMedia(
        tester,
        () => find
            .descendant(
                of: find.byKey(_previewKey), matching: find.byType(Image))
            .evaluate()
            .isNotEmpty,
        reason: 'Image preview must finish loading');
  }
}

Future<void> _closePreview(WidgetTester tester) async {
  await tester.tap(find.byTooltip('关闭预览'));
  await tester.pumpAndSettle();
  expect(find.byKey(_previewKey), findsNothing);
  expect(find.byKey(_thumbnailKey), findsOneWidget);
  expect(tester.takeException(), isNull);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    _database = AppDatabase.memory();
  });
  tearDown(() => _database.close());
  setUp(() {
    final original = VideoPlayerPlatform.instance;
    VideoPlayerPlatform.instance = FakeVideoPlatform();
    addTearDown(() => VideoPlayerPlatform.instance = original);
  });

  testWidgets('standalone draft pins initial sources until disposal',
      (tester) async {
    var releases = 0;
    final kinds = <MediaUseKind>[];
    final initialSources = <List<String>>[];
    final media = MediaAccessService(
      client: ApiClient(baseUrl: 'https://example.test/api/v1'),
      isCurrentSession: () => true,
      localUseFactory: (kind, {sources = const []}) async {
        kinds.add(kind);
        initialSources.add(List.of(sources));
        return MediaUse(release: () async => releases++);
      },
    );
    await _pumpAttachments(tester, ['/uploads/existing.mp4'],
        mediaOverride: media);
    expect(kinds, [MediaUseKind.draft]);
    expect(initialSources, [
      ['/uploads/existing.mp4']
    ]);
    expect(releases, 0);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(releases, 1);
  });

  testWidgets('late standalone acquisition is closed after disposal',
      (tester) async {
    final pending = Completer<MediaUse>();
    var releases = 0;
    final media = MediaAccessService(
      client: ApiClient(baseUrl: 'https://example.test/api/v1'),
      isCurrentSession: () => true,
      localUseFactory: (kind, {sources = const []}) => pending.future,
    );
    await _pumpAttachments(tester, [], mediaOverride: media);
    await tester.pumpWidget(const SizedBox.shrink());
    pending.complete(MediaUse(release: () async => releases++));
    await tester.pump();
    expect(releases, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('standalone disposal waits for work already running in its draft',
      (tester) async {
    var releases = 0;
    final pending = Completer<void>();
    final use = MediaUse(release: () async => releases++);
    final media = MediaAccessService(
      client: ApiClient(baseUrl: 'https://example.test/api/v1'),
      isCurrentSession: () => true,
      localUseFactory: (kind, {sources = const []}) async => use,
    );
    await _pumpAttachments(tester, [], mediaOverride: media);
    final running = use.run(() => pending.future);
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(releases, 0);
    pending.complete();
    await running;
    await tester.pump();
    expect(releases, 1);
    expect(tester.takeException(), isNull);
  });

  for (final delayed in [false, true]) {
    testWidgets('borrowed draft is never closed by child (late: $delayed)',
        (tester) async {
      var releases = 0;
      final use = MediaUse(release: () async => releases++);
      final pending = Completer<MediaUse>();
      await _pumpAttachments(tester, [],
          mediaUse: delayed ? pending.future : Future<MediaUse>.value(use));
      await tester.pumpWidget(const SizedBox.shrink());
      if (delayed) pending.complete(use);
      await tester.pump();
      expect(releases, 0);
      await use.close();
      expect(releases, 1);
      expect(tester.takeException(), isNull);
    });
  }

  for (final url in [
    'https://example.test/photo.jpg',
    'http://example.test/photo.PNG?size=large#image',
    '/uploads/account/pet/photo.jpg',
    'blob:https://example.test/opaque-image-id',
    'https://example.test/photo.jpg?download=clip.mp4',
  ]) {
    testWidgets('resolves $url in thumbnail and preview', (tester) async {
      await _pumpAttachments(tester, [url]);
      final thumbnail = _imageIn(tester, find.byKey(_thumbnailKey));
      if (url.startsWith('/uploads/')) {
        expect(thumbnail.image, isA<MemoryImage>());
      } else {
        expect((thumbnail.image as NetworkImage).url, url);
      }
      expect(thumbnail.fit, BoxFit.cover);

      await _openPreview(tester);
      final preview = _imageIn(tester, find.byKey(_previewKey));
      if (url.startsWith('/uploads/')) {
        expect(preview.image, isA<MemoryImage>());
      } else {
        expect((preview.image as NetworkImage).url, url);
      }
      expect(preview.fit, BoxFit.contain);
      expect(find.byType(InteractiveViewer), findsOneWidget);
      await _closePreview(tester);
    });
  }

  testWidgets('decodes data images for both thumbnail and zoomable preview',
      (tester) async {
    await _pumpAttachments(tester, [_dataImage]);
    final thumbnail = _imageIn(tester, find.byKey(_thumbnailKey));
    expect(thumbnail.image, isA<MemoryImage>());
    expect((thumbnail.image as MemoryImage).bytes, base64Decode(_pixel));

    await _openPreview(tester);
    expect(_imageIn(tester, find.byKey(_previewKey)).image, isA<MemoryImage>());
    final viewer = tester.widget<InteractiveViewer>(
      find.byType(InteractiveViewer),
    );
    expect(viewer.maxScale, greaterThan(1));
    await _closePreview(tester);
  });

  if (kIsWeb) {
    testWidgets('renders image bytes from a real browser blob URL',
        (tester) async {
      final file = XFile.fromData(
        base64Decode(_pixel),
        name: 'preview.png',
        mimeType: 'image/png',
      );
      expect(file.path, startsWith('blob:'));
      await _pumpAttachments(tester, []);
      await tester.runAsync(() => precacheImage(
            NetworkImage(file.path),
            tester.element(find.byType(ImageUploadWidget)),
          ).timeout(const Duration(seconds: 10)));
      await _pumpAttachments(tester, [file.path]);
      final thumbnail = tester.widget<RawImage>(find.byType(RawImage));
      expect(thumbnail.image?.width, 50);
      expect(thumbnail.image?.height, 50);
      await _openPreview(tester);
      final preview = tester.widget<RawImage>(find.descendant(
        of: find.byKey(_previewKey),
        matching: find.byType(RawImage),
      ));
      expect(preview.image?.width, 50);
      await _closePreview(tester);
    });
  }

  if (!kIsWeb) {
    for (final useFileUri in [false, true]) {
      testWidgets('loads a native local image (file URI: $useFileUri)',
          (tester) async {
        final directory = Directory.systemTemp.createTempSync('haypet-media-');
        addTearDown(() => directory.deleteSync(recursive: true));
        final file = File(p.join(directory.path, 'photo with spaces.png'))
          ..writeAsBytesSync(base64Decode(_pixel));
        final path = useFileUri ? file.uri.toString() : file.path;

        await _pumpAttachments(tester, []);
        await tester.runAsync(() => precacheImage(
              FileImage(file),
              tester.element(find.byType(ImageUploadWidget)),
            ).timeout(const Duration(seconds: 10)));
        await _pumpAttachments(tester, [path]);
        final thumbnail = _imageIn(tester, find.byKey(_thumbnailKey));
        expect(thumbnail.image, isA<FileImage>());
        expect((thumbnail.image as FileImage).file.path, file.path);

        await _openPreview(tester);
        final preview = _imageIn(tester, find.byKey(_previewKey));
        expect(preview.image, isA<FileImage>());
        expect((preview.image as FileImage).file.path, file.path);
        await _closePreview(tester);
      });
    }
  }

  for (final url in [
    'https://example.test/clip.MP4?download=1#t=2',
    '/uploads/account/pet/clip.mov?download=1',
    '/local/clip.m4v',
    'file:///local/clip.webm',
    'data:video/mp4;base64,AAAA',
    'https://example.test/clip.OGV',
  ]) {
    testWidgets(
        'recognizes video type and opens shared playback controls: $url',
        (tester) async {
      await _pumpAttachments(tester, [url]);
      expect(find.text('视频'), findsOneWidget);
      expect(find.byType(Image), findsNothing);
      await _openPreview(tester);
      expect(find.byTooltip('播放视频'), findsOneWidget);
      expect(find.byType(InteractiveViewer), findsNothing);
      await _closePreview(tester);
    });
  }

  for (final size in [const Size(375, 812), const Size(1280, 800)]) {
    testWidgets('preview fills the viewport and supports back/close at $size',
        (tester) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await _pumpAttachments(tester, [_dataImage]);
      final originalSize = tester.getSize(find.byType(ImageUploadWidget));

      await _openPreview(tester);
      expect(tester.getSize(find.byKey(_previewKey)), size);
      await tester.tap(find.byType(InteractiveViewer));
      await tester.pumpAndSettle();
      expect(find.byKey(_previewKey), findsOneWidget);
      await _closePreview(tester);
      expect(tester.getSize(find.byType(ImageUploadWidget)), originalSize);

      await _openPreview(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(_previewKey), findsNothing);

      await _openPreview(tester);
      await tester.tapAt(Offset(8, size.height - 8));
      await tester.pumpAndSettle();
      expect(find.byKey(_previewKey), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('failed image loading remains closable', (tester) async {
    await _pumpAttachments(tester, ['data:image/png;base64,AAAA']);
    await _openPreview(tester);
    expect(find.byIcon(Icons.broken_image_outlined), findsWidgets);
    await _closePreview(tester);
  });

  if (!kIsWeb) {
    for (final readable in [true, false]) {
      testWidgets('native indexed upload requires readable bytes: $readable',
          (tester) async {
        const local = 'local-media://owned/indexed.png';
        final bytes = base64Decode(_pixel);
        final file = _pickedFile('photo.png', bytes);
        _stubPicker(tester, [file.path]);
        final client = _UploadClient()
          ..respond =
              (_) async => http.Response(jsonEncode({'url': local}), 200);
        var reads = 0;
        final media = testMediaAccess(localBytesReader: (source) async {
          if (source != local) return null;
          reads++;
          if (!readable) {
            throw MediaAccessException(MediaAccessFailure.notFound);
          }
          return bytes;
        });
        final harness =
            await _pumpUploadHarness(tester, client, mediaOverride: media);
        await _runPicker(tester, '拍照');
        expect(reads, greaterThanOrEqualTo(1));
        expect(harness.selection.value,
            readable ? [_existingImage, local] : [_existingImage]);
        if (!readable) {
          expect(harness.changes, isEmpty);
          expect(find.text('媒体不存在或已被删除'), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      });
    }

    for (final (source, isVideo) in [
      ('相册', false),
      ('拍照', false),
      ('相册', true),
      ('录制视频', true)
    ]) {
      testWidgets(
          '$source ($isVideo) uploads bytes before emitting a durable record URL',
          (tester) async {
        final name = isVideo ? 'clip.mp4' : 'photo.png';
        final bytes = isVideo ? [0, 1, 2, 255, 80] : base64Decode(_pixel);
        final file = _pickedFile(name, bytes);
        _stubPicker(tester, [file.path]);
        final client = _UploadClient();
        var released = false;
        final use = MediaUse(
          zoneValues: const {#attachmentDraft: true},
          release: () async => released = true,
        );
        final harness = await _pumpUploadHarness(tester, client, mediaUse: use);
        client.respond = (_) async {
          expect(Zone.current[#attachmentDraft], isTrue);
          expect(released, isFalse);
          expect(harness.selection.value, [_existingImage]);
          expect(harness.changes, isEmpty);
          expect(harness.busyStates, [true]);
          return http.Response(jsonEncode({'url': _uploadedImage}), 200);
        };

        await _runPicker(tester, source);

        expect(client.requests, hasLength(1));
        final request = client.requests.single;
        expect(request.method, 'POST');
        expect(request.url.path, '/api/v1/pets/${harness.petId}/media/upload');
        expect(request.headers['Authorization'], 'Bearer test-upload-session');
        expect(request.files.single.field, 'file');
        expect(request.files.single.filename, name);
        expect(client.payloads.single, bytes);
        expect(harness.changes, [
          [_existingImage, _uploadedImage]
        ]);
        expect(harness.selection.value, isNot(contains(file.path)));
        expect(harness.busyStates, [true, false]);
        expect(harness.events, ['busy:true', 'changed', 'busy:false']);
        final draft = WeightDraft(
          weight: 400,
          date: '2026-11-03T10:00:00',
          images: harness.selection.value,
        );
        expect(draft.toApiJson()['images'], [_existingImage, _uploadedImage]);
        if (isVideo) expect(find.text('视频'), findsOneWidget);
        expect(released, isFalse);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        expect(released, isFalse);
        await use.close();
        expect(released, isTrue);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets(
        'one album chooser selects a mixed batch and enforces remaining limit',
        (tester) async {
      final photo = _pickedFile('photo.png', base64Decode(_pixel));
      final clip =
          _pickedFile('clip.mp4', [0, 0, 0, 24, ...'ftypisom'.codeUnits]);
      final extra = _pickedFile('extra.png', base64Decode(_pixel));
      const channel = MethodChannel('plugins.flutter.io/image_picker');
      var calls = 0;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel,
          (call) async {
        calls++;
        expect(call.method, 'pickMedia');
        expect(call.arguments['allowMultiple'], isTrue);
        expect(call.arguments['limit'], 2);
        return [photo.path, clip.path, extra.path];
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null));
      final client = _UploadClient()
        ..respond = (i) async => http.Response(
            jsonEncode({
              'url': i == 0
                  ? '/uploads/account/pet/photo.png'
                  : '/uploads/account/pet/clip.mp4'
            }),
            200);
      final harness = await _pumpUploadHarness(tester, client);
      await _runPicker(tester, '相册');
      expect(calls, 1);
      expect(client.requests.map((request) => request.files.single.filename),
          ['photo.png', 'clip.mp4']);
      expect(harness.selection.value, [
        _existingImage,
        '/uploads/account/pet/photo.png',
        '/uploads/account/pet/clip.mp4'
      ]);
      expect(find.text('视频'), findsOneWidget);
      expect(find.byKey(const ValueKey('record-attachment-add')), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a disguised video fails before any mixed-batch upload',
        (tester) async {
      final photo = _pickedFile('photo.png', base64Decode(_pixel));
      final disguised =
          _pickedFile('disguised.png', [0, 0, 0, 24, ...'ftypisom'.codeUnits]);
      _stubPicker(tester, [photo.path, disguised.path]);
      final client = _UploadClient();
      final harness = await _pumpUploadHarness(tester, client);
      await _runPicker(tester, '相册');
      expect(client.requests, isEmpty);
      expect(harness.selection.value, [_existingImage]);
      expect(find.text('媒体内容与文件类型不一致，请重新选择'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    test('bounded content sniff distinguishes HEIF/AVIF and MP4', () async {
      expect(sniffPickedMediaVideo([0, 0, 0, 24, ...'ftypheic'.codeUnits]),
          isFalse);
      expect(sniffPickedMediaVideo([0, 0, 0, 24, ...'ftypavif'.codeUnits]),
          isFalse);
      expect(sniffPickedMediaVideo([0, 0, 0, 24, ...'ftypisom'.codeUnits]),
          isTrue);
      expect(sniffPickedMediaVideo(base64Decode(_pixel)), isFalse);
      expect(sniffPickedMediaVideo([0, 1, 2]), isNull);
    });

    testWidgets('a failed multi-image upload preserves the previous selection',
        (tester) async {
      final first = _pickedFile('first.png', base64Decode(_pixel));
      final second = _pickedFile('second.png', base64Decode(_pixel));
      _stubPicker(tester, [first.path, second.path]);
      final client = _UploadClient()
        ..respond = (index) async => index == 0
            ? http.Response(jsonEncode({'url': _uploadedImage}), 200)
            : http.Response('upload failed', 503);
      final harness = await _pumpUploadHarness(tester, client);

      await _runPicker(tester, '相册');

      expect(client.payloads, hasLength(2));
      expect(harness.changes, isEmpty);
      expect(harness.selection.value, [_existingImage]);
      expect(harness.busyStates, [true, false]);
      expect(find.text('服务器暂时不可用，请稍后重试'), findsOneWidget);
      expect(
          find.byKey(const ValueKey('record-attachment-add')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('picker cancellation clears busy without changing attachments',
        (tester) async {
      _stubPicker(tester, []);
      final client = _UploadClient();
      final harness = await _pumpUploadHarness(tester, client);

      await _runPicker(tester, '相册');

      expect(harness.busyStates, [true, false]);
      expect(harness.changes, isEmpty);
      expect(harness.selection.value, [_existingImage]);
      expect(client.requests, isEmpty);
      expect(tester.takeException(), isNull);
    });

    for (final status in [200, 503]) {
      testWidgets('does not notify busy or selection after unmount ($status)',
          (tester) async {
        final file = _pickedFile('photo.png', base64Decode(_pixel));
        _stubPicker(tester, [file.path]);
        final response = Completer<http.Response>();
        final started = Completer<void>();
        final client = _UploadClient()
          ..respond = (_) {
            started.complete();
            return response.future;
          };
        final harness = await _pumpUploadHarness(tester, client);
        await tester.tap(find.byKey(const ValueKey('record-attachment-add')));
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(find.text('拍照'));
          await tester.pump();
          final deadline = DateTime.now().add(const Duration(seconds: 10));
          while (!started.isCompleted && DateTime.now().isBefore(deadline)) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
            await tester.pump(const Duration(milliseconds: 10));
          }
          expect(started.isCompleted, isTrue);
        });
        expect(harness.busyStates, [true]);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(() async {
          response.complete(
            http.Response(jsonEncode({'url': _uploadedImage}), status),
          );
          await Future<void>.delayed(Duration.zero);
        });
        await tester.pumpAndSettle();

        expect(harness.busyStates, [true]);
        expect(harness.changes, isEmpty);
        expect(tester.takeException(), isNull);
      });
    }

    for (final invalidUrl in [
      '',
      'blob:https://example.test/temporary',
      'data:image/png;base64,$_pixel',
      '/tmp/temporary.png',
      'file:///tmp/temporary.png',
    ]) {
      testWidgets('real mode rejects a non-durable upload result: $invalidUrl',
          (tester) async {
        final file = _pickedFile('photo.png', base64Decode(_pixel));
        _stubPicker(tester, [file.path]);
        final client = _UploadClient()
          ..respond =
              (_) async => http.Response(jsonEncode({'url': invalidUrl}), 200);
        final harness = await _pumpUploadHarness(tester, client);

        await _runPicker(tester, '拍照');

        expect(client.requests, hasLength(1));
        expect(harness.changes, isEmpty);
        expect(harness.selection.value, [_existingImage]);
        expect(find.text('附件上传未返回有效地址，请重试'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('visitor selection remains local without calling media upload',
        (tester) async {
      final path = _pickedFile('visitor-video.mp4', [0, 1, 2]).path;
      _stubPicker(tester, [path]);
      final client = _UploadClient();
      final harness = await _pumpUploadHarness(tester, client, real: false);

      await _runPicker(tester, '相册');

      expect(client.requests, isEmpty);
      expect(harness.selection.value, [_existingImage, path]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('demo mixed album selection stays local without uploads',
        (tester) async {
      final photo = _pickedFile('demo.png', base64Decode(_pixel));
      final clip =
          _pickedFile('demo.mp4', [0, 0, 0, 24, ...'ftypisom'.codeUnits]);
      _stubPicker(tester, [photo.path, clip.path]);
      final client = _UploadClient();
      final harness =
          await _pumpUploadHarness(tester, client, real: false, demo: true);
      await _runPicker(tester, '相册');
      expect(client.requests, isEmpty);
      expect(harness.selection.value, [_existingImage, photo.path, clip.path]);
      expect(find.text('视频'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    for (final switchAccount in [false, true]) {
      testWidgets(
          'discards upload after ${switchAccount ? 'account' : 'pet'} change',
          (tester) async {
        final file = _pickedFile('photo.png', base64Decode(_pixel));
        _stubPicker(tester, [file.path]);
        final client = _UploadClient();
        final harness = await _pumpUploadHarness(tester, client);
        client.respond = (_) async {
          if (switchAccount) {
            await harness.container
                .read(sessionProvider.notifier)
                .setToken('different-upload-session');
          } else {
            final pet =
                harness.container.read(petStateProvider).pets.singleWhere(
                      (pet) => pet.id != harness.petId,
                    );
            harness.container
                .read(petStateProvider.notifier)
                .setActivePet(pet.id);
          }
          return http.Response(jsonEncode({'url': _uploadedImage}), 200);
        };

        await _runPicker(tester, '拍照');

        expect(client.requests, hasLength(1));
        expect(harness.changes, isEmpty);
        expect(harness.selection.value, [_existingImage]);
        expect(find.text('账号或宠物已切换，请重新选择附件'), findsOneWidget,
            reason: tester
                .widgetList<SnackBar>(find.byType(SnackBar))
                .map((snack) => snack.content is Text
                    ? (snack.content as Text).data
                    : snack.content.toString())
                .join('; '));
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('real mode requires an active pet before opening the picker',
        (tester) async {
      _stubPicker(tester, ['/unused/photo.png']);
      final client = _UploadClient();
      final harness = await _pumpUploadHarness(tester, client, withPet: false);

      await _runPicker(tester, '拍照');

      expect(client.requests, isEmpty);
      expect(harness.changes, isEmpty);
      expect(find.text('请先选择宠物，再添加附件'), findsOneWidget);
      expect(harness.busyStates, isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('remembers video picker type for an opaque local filename',
        (tester) async {
      const channel = MethodChannel('plugins.flutter.io/image_picker');
      final blob = _pickedFile('opaque-video-id', [0, 1, 2]).path;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        (call) async => call.method == 'pickVideo' ? blob : null,
      );
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null));

      var images = <String>[];
      final media = testMediaAccess();
      addTearDown(media.dispose);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(_database),
          mediaAccessProvider.overrideWithValue(media),
        ],
        child: MaterialApp(
          locale: const Locale('zh'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => ImageUploadWidget(
                images: images,
                onChanged: (value) => setState(() => images = value),
              ),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.text('添加照片或视频'));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(find.text('录制视频'));
        for (var i = 0; i < 100 && images.isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await tester.pump();
        }
      });
      await tester.pumpAndSettle();

      expect(images, [blob]);
      expect(find.text('视频'), findsOneWidget);
      await _openPreview(tester);
      expect(find.byTooltip('播放视频'), findsOneWidget);
      await _closePreview(tester);
    });
  }
}

File _pickedFile(String name, List<int> bytes) {
  final directory = Directory.systemTemp.createTempSync('haypet-upload-');
  addTearDown(() => directory.deleteSync(recursive: true));
  return File(p.join(directory.path, name))..writeAsBytesSync(bytes);
}

void _stubPicker(WidgetTester tester, List<String> paths) {
  const channel = MethodChannel('plugins.flutter.io/image_picker');
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    channel,
    (call) async => ['pickMedia', 'pickMultiImage'].contains(call.method)
        ? paths
        : paths.firstOrNull,
  );
  addTearDown(() => tester.binding.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, null));
}

Future<void> _runPicker(WidgetTester tester, String source) async {
  await tester.tap(find.byKey(const ValueKey('record-attachment-add')));
  await tester.pumpAndSettle();
  await tester.runAsync(() async {
    await tester.tap(source == '相册'
        ? find.byKey(const ValueKey('media-source-album'))
        : find.text(source));
    await tester.pump();
    final deadline = DateTime.now().add(const Duration(seconds: 10));
    while (find
            .byKey(const ValueKey('record-attachment-uploading'))
            .evaluate()
            .isNotEmpty &&
        DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
      await tester.pump(const Duration(milliseconds: 10));
    }
  });
  expect(
      find.byKey(const ValueKey('record-attachment-uploading')), findsNothing);
  await tester.pumpAndSettle();
}

class _UploadClient extends http.BaseClient {
  final requests = <http.MultipartRequest>[];
  final payloads = <List<int>>[];
  Future<http.Response> Function(int) respond =
      (_) async => http.Response(jsonEncode({'url': _uploadedImage}), 200);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final multipart = request as http.MultipartRequest;
    requests.add(multipart);
    payloads.add(await multipart.files.single.finalize().toBytes());
    final response = await respond(requests.length - 1);
    return http.StreamedResponse(
      Stream.value(response.bodyBytes),
      response.statusCode,
    );
  }
}

class _UploadHarness {
  _UploadHarness(this.container, this.petId);

  final ProviderContainer container;
  final String? petId;
  final selection = ValueNotifier<List<String>>([_existingImage]);
  final changes = <List<String>>[];
  final busyStates = <bool>[];
  final events = <String>[];
}

Future<_UploadHarness> _pumpUploadHarness(
  WidgetTester tester,
  _UploadClient client, {
  bool real = true,
  bool demo = false,
  bool withPet = true,
  MediaAccessService? mediaOverride,
  FutureOr<MediaUse>? mediaUse,
}) async {
  SharedPreferences.setMockInitialValues({
    if (real) 'access_token': 'test-upload-session',
  });
  final pets = InMemoryPetRepository();
  if (withPet) {
    await pets.createPet(const PetDraft(name: 'First'));
    await pets.createPet(const PetDraft(name: 'Second'));
  }
  final media = mediaOverride ?? testMediaAccess();
  addTearDown(media.dispose);
  final container = ProviderContainer(overrides: [
    databaseProvider.overrideWithValue(_database),
    mediaAccessProvider.overrideWithValue(media),
    petRepositoryProvider.overrideWithValue(pets),
    photoRepositoryProvider.overrideWithValue(ApiPhotoRepository(ApiClient(
      baseUrl: 'https://example.test/api/v1',
      httpClient: client,
      tokenProvider: () async => 'test-upload-session',
    ))),
  ]);
  addTearDown(container.dispose);
  await container.read(sessionProvider.notifier).load();
  if (demo) {
    await container.read(sessionProvider.notifier).enterDemoMode('sandbox');
  }
  await container.read(petStateProvider.notifier).loadPets();
  final harness = _UploadHarness(
    container,
    container.read(petStateProvider).activePet?.id,
  );
  addTearDown(harness.selection.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      home: Scaffold(
        body: ValueListenableBuilder<List<String>>(
          valueListenable: harness.selection,
          builder: (context, images, child) => ImageUploadWidget(
            images: images,
            mediaUse: mediaUse,
            onChanged: (value) {
              harness.events.add('changed');
              harness.changes.add(value);
              harness.selection.value = value;
            },
            onBusyChanged: (busy) {
              harness.events.add('busy:$busy');
              harness.busyStates.add(busy);
            },
          ),
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  return harness;
}
