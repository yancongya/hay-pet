import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/models/ai_chat.dart';
import 'package:haypet_mobile/providers/ai_chat_provider.dart';
import 'package:haypet_mobile/providers/media_access_provider.dart';
import 'package:haypet_mobile/screens/ai/ai_chat_screen.dart';
import 'package:haypet_mobile/services/media_access_service.dart';
import 'package:haypet_mobile/widgets/common/media_image.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'support/media_access_fixture.dart';

const _path = '/uploads/account/pet/chat.png';
const _markdown = '! [not an image]\n\n![宠物近照]($_path)';
const _storageKey = 'ai.chat.messages.v1';

Future<ProviderContainer> _pumpChat(
  WidgetTester tester,
  MediaAccessService media, {
  String markdown = _markdown,
  StateProvider<MediaAccessService>? selected,
}) async {
  final message = AIChatMessage(
    id: 'media-message',
    role: AIChatRole.assistant,
    content: markdown,
    createdAt: DateTime(2026, 11, 5),
  );
  SharedPreferences.setMockInitialValues({
    _storageKey: jsonEncode([message.toJson()]),
  });
  final container = ProviderContainer(overrides: [
    if (selected == null)
      mediaAccessProvider.overrideWithValue(media)
    else
      mediaAccessProvider.overrideWith((ref) => ref.watch(selected)),
  ]);
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(
      container: container, child: const MaterialApp(home: AIChatScreen())));
  await tester.pumpAndSettle();
  return container;
}

bool _decodedImage(WidgetTester tester) => tester
    .widgetList<RawImage>(find.byType(RawImage))
    .any((image) => image.image != null);

void main() {
  testWidgets('quick command is a real action button with a 48dp target',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 882));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final media = testMediaAccess();
    addTearDown(media.dispose);
    await _pumpChat(tester, media, markdown: 'Test summary');
    final weight = find.widgetWithText(OutlinedButton, '体重趋势');
    expect(weight, findsOneWidget);
    expect(tester.getSize(weight).height, greaterThanOrEqualTo(48));
    expect(tester.getSize(weight).width, greaterThanOrEqualTo(48));
    expect(tester.takeException(), isNull);
  });

  for (final size in [const Size(375, 812), const Size(1280, 900)]) {
    testWidgets('Markdown private image uses shared media at $size',
        (tester) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var grants = 0;
      final media = testMediaAccess(onGrant: () => grants++);
      addTearDown(media.dispose);
      final container = await _pumpChat(tester, media);
      await pumpUntilMedia(tester, () => _decodedImage(tester),
          reason:
              'Markdown image must finish its authorized read and decoding');

      expect(grants, 1);
      expect(
          tester.widget<MarkdownBody>(find.byType(MarkdownBody)).imageBuilder,
          isNotNull);
      final image = tester.widget<Image>(find.byType(Image));
      expect(image.image, isA<MemoryImage>());
      expect((image.image as MemoryImage).bytes, base64Decode(mediaTestPixel));
      expect(tester.widget<MediaImage>(find.byType(MediaImage)).url, _path);
      expect(container.read(aiChatProvider).messages.single.content, _markdown);
      final prefs = await SharedPreferences.getInstance();
      final persisted = jsonDecode(prefs.getString(_storageKey)!) as List;
      expect(persisted.single['content'], _markdown);
      expect(prefs.getString(_storageKey), isNot(contains('access=')));
      final rect = tester.getRect(find.byType(MediaImage));
      expect(rect.width, lessThanOrEqualTo(320));
      expect(rect.height, 200);
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.right, lessThanOrEqualTo(size.width));
      expect(tester.takeException(), isNull);
    });
  }

  for (final status in [403, 404]) {
    testWidgets('Markdown $status shows a safe localized failure',
        (tester) async {
      var grants = 0;
      final media = testMediaAccess(status: status, onGrant: () => grants++);
      addTearDown(media.dispose);
      await _pumpChat(tester, media);
      final message = status == 403 ? '当前账号无权读取此媒体' : '媒体不存在或已被删除';
      await pumpUntilMedia(
          tester, () => find.text(message).evaluate().isNotEmpty,
          reason:
              'Denied Markdown image must finish loading and show its error');
      expect(find.byIcon(Icons.broken_image_outlined), findsOneWidget);
      expect(find.byType(Image), findsNothing);
      expect(grants, status == 403 ? 2 : 1);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
      'Markdown ignores old-account bytes and preserves source on switch',
      (tester) async {
    final aResponse = Completer<http.Response>();
    final bResponse = Completer<http.Response>();
    var aStarted = false;
    var bStarted = false;
    final a = testMediaAccess(download: (_) {
      aStarted = true;
      return aResponse.future;
    });
    final b = testMediaAccess(download: (_) {
      bStarted = true;
      return bResponse.future;
    });
    addTearDown(a.dispose);
    addTearDown(b.dispose);
    final selected = StateProvider<MediaAccessService>((_) => a);
    final container = await _pumpChat(tester, a, selected: selected);
    await pumpUntilMedia(tester, () => aStarted,
        reason: 'Old account must have an in-flight media read');
    final oldFuture = tester
        .widget<FutureBuilder<Uint8List>>(find
            .byWidgetPredicate((widget) => widget is FutureBuilder<Uint8List>))
        .future!;
    var oldFinished = false;
    Object? oldError;
    oldFuture.then<void>((_) => oldFinished = true, onError: (Object error) {
      oldError = error;
      oldFinished = true;
    });
    a.dispose();
    container.read(selected.notifier).state = b;
    await pumpUntilMedia(tester, () => bStarted,
        reason: 'Replacement account must issue its own read');
    aResponse.complete(http.Response.bytes([0], 200));
    await pumpUntilMedia(tester, () => oldFinished,
        reason: 'Old read must reject its late response');
    expect(
        oldError,
        isA<MediaAccessException>().having(
            (error) => error.kind, 'kind', MediaAccessFailure.staleSession));
    expect(find.byType(Image), findsNothing);
    expect(find.byIcon(Icons.broken_image_outlined), findsNothing);
    bResponse.complete(http.Response.bytes(base64Decode(mediaTestPixel), 200));
    await pumpUntilMedia(tester, () => _decodedImage(tester),
        reason: 'Only replacement-account pixels may render');
    expect(
        (tester.widget<Image>(find.byType(Image)).image as MemoryImage).bytes,
        base64Decode(mediaTestPixel));
    expect(container.read(aiChatProvider).messages.single.content, _markdown);
    expect(tester.takeException(), isNull);
  });

  for (final source in [
    '/defaults/cat-avatar.jpg',
    'https://external.example.test/photo.jpg',
    'https://external.example.test/uploads/foo.png',
  ]) {
    testWidgets(
        'Markdown public image does not acquire an upload grant: $source',
        (tester) async {
      var grants = 0;
      final media = testMediaAccess(onGrant: () => grants++);
      addTearDown(media.dispose);
      await _pumpChat(tester, media, markdown: '![图片]($source)');
      expect(tester.widget<MediaImage>(find.byType(MediaImage)).url, source);
      final image = tester.widget<Image>(find.byType(Image)).image;
      if (source.startsWith('/defaults/')) {
        expect(image, isA<AssetImage>());
      } else {
        expect(image, isA<NetworkImage>());
        expect((image as NetworkImage).headers, isNull);
      }
      expect(grants, 0);
      expect(tester.takeException(), isNull);
    });
  }

  for (final source in [
    'file:///private/chat.png',
    'https://external.example.test/photo.png?access=do-not-forward',
    'https://user:secret@external.example.test/photo.png',
  ]) {
    testWidgets(
        'Markdown rejects local files and credential-bearing URLs: $source',
        (tester) async {
      var grants = 0;
      final media = testMediaAccess(onGrant: () => grants++);
      addTearDown(media.dispose);
      await _pumpChat(tester, media, markdown: '![图片]($source)');
      expect(find.text('图片无法加载'), findsOneWidget);
      expect(find.byType(Image), findsNothing);
      expect(grants, 0);
      expect(tester.takeException(), isNull);
    });
  }
}
