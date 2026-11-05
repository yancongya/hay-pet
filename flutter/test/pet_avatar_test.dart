import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/providers/media_access_provider.dart';
import 'package:haypet_mobile/widgets/common/avatar_svg.dart';
import 'package:haypet_mobile/widgets/common/pet_avatar.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'support/media_access_fixture.dart';

const _pixel =
    'iVBORw0KGgoAAAANSUhEUgAAADIAAAAyCAYAAAAeP4ixAAAASElEQVR42u3PMQ0AMAgAsGFjL/4tYQU08JLWQSN/9TsgREREREREREREREREREREREREREREREREREREREREREREREREREQ2BgNuaUcSjuqqAAAAAElFTkSuQmCC';

Future<void> _pumpAvatar(WidgetTester tester, String? url) async {
  final pet = Pet(
    id: 'avatar-test',
    name: 'Milo',
    type: 'cat',
    avatarUrl: url,
    createdAt: DateTime(2026),
    updatedAt: DateTime(2026),
  );
  final media = testMediaAccess(
      bytes: [0], status: url?.contains('.SVG') == true ? 404 : 200);
  addTearDown(media.dispose);
  await tester.pumpWidget(ProviderScope(
      overrides: [mediaAccessProvider.overrideWithValue(media)],
      child: MaterialApp(
        home: Center(child: PetAvatar(pet: pet, size: 54)),
      )));
  await tester.pumpAndSettle();
  if (url?.startsWith('/uploads/') == true) {
    await pumpUntilMedia(
        tester, () => find.byIcon(Icons.cruelty_free).evaluate().isNotEmpty,
        reason: 'Private avatar read/decode failure must show its fallback');
  }
}

void main() {
  testWidgets('uploaded raster avatars use the API origin and recover on error',
      (tester) async {
    const path = '/uploads/defaults/accounts/owner/avatar.png';
    await _pumpAvatar(tester, path);
    final image = tester.widget<Image>(find.byType(Image));
    expect(image.image, isA<MemoryImage>());
    expect(image.errorBuilder, isNotNull);
    expect(find.byIcon(Icons.cruelty_free), findsOneWidget);
    expect(tester.getSize(find.byType(PetAvatar)), const Size(54, 54));
    expect(tester.takeException(), isNull);
  });

  testWidgets('uploaded SVG errors fall back without leaking async exceptions',
      (tester) async {
    const path = '/uploads/defaults/accounts/owner/avatar.SVG?v=1';
    await _pumpAvatar(tester, path);
    expect(find.byType(AvatarSvg), findsNothing);
    expect(find.byIcon(Icons.cruelty_free), findsOneWidget);
    expect(find.byType(SvgPicture), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('network SVG bytes are decoded and malformed SVGs are isolated',
      (tester) async {
    const source = '<svg xmlns="http://www.w3.org/2000/svg" width="20" '
        'height="20"><rect width="20" height="20" fill="blue"/></svg>';
    final requested = <String>[];
    await http.runWithClient(() async {
      for (final valid in [true, false]) {
        await _pumpAvatar(tester, 'https://example.test/$valid.svg');
        final loader = tester.widget<FutureBuilder>(find.descendant(
          of: find.byType(AvatarSvg),
          matching: find.byWidgetPredicate((widget) => widget is FutureBuilder),
        ));
        var loaded = false;
        Object? loadError;
        loader.future!.then<void>((_) {
          loaded = true;
        }, onError: (Object error) {
          loadError = error;
          loaded = true;
        });
        // Isolate completion and the widget's FakeAsync callbacks both need
        // processing; sleeping once or awaiting only one zone can race or hang.
        final deadline = Stopwatch()..start();
        while (!loaded && deadline.elapsed < const Duration(seconds: 10)) {
          await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 10)));
          await tester.pump();
        }
        expect(loaded, isTrue, reason: 'SVG compilation did not complete');
        expect(loadError, valid ? isNull : isNotNull);
        await tester.pumpAndSettle();
        expect(find.byType(SvgPicture), valid ? findsOneWidget : findsNothing);
        expect(find.byIcon(Icons.cruelty_free),
            valid ? findsNothing : findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    },
        () => MockClient((request) async {
              requested.add(request.url.path);
              return http.Response(
                  request.url.path == '/true.svg' ? source : 'invalid svg',
                  200);
            }));
    expect(requested, ['/true.svg', '/false.svg']);
  });

  testWidgets('preset-only usage shares the same image renderer',
      (tester) async {
    final media = testMediaAccess();
    addTearDown(media.dispose);
    await tester.pumpWidget(ProviderScope(
        overrides: [mediaAccessProvider.overrideWithValue(media)],
        child: const MaterialApp(
            home: Center(
          child: PetAvatar.image(imageUrl: '/uploads/preset.png', size: 54),
        ))));
    await pumpUntilMedia(tester, () => find.byType(Image).evaluate().isNotEmpty,
        reason: 'Private preset must finish loading');
    final image = tester.widget<Image>(find.byType(Image));
    expect(image.image, isA<MemoryImage>());
    expect(tester.getSize(find.byType(PetAvatar)), const Size(54, 54));
    expect(tester.takeException(), isNull);
  });

  testWidgets('bundled raster and SVG presets use assets', (tester) async {
    await _pumpAvatar(tester, '/defaults/cat-avatar.jpg');
    final image = tester.widget<Image>(find.byType(Image));
    expect(
        (image.image as AssetImage).assetName, 'assets/images/cat-avatar.jpg');
    await _pumpAvatar(tester, '/defaults/bird-avatar-green.svg');
    final svg = tester.widget<SvgPicture>(find.byType(SvgPicture));
    expect(svg.bytesLoader, isA<SvgAssetLoader>());
    expect((svg.bytesLoader as SvgAssetLoader).assetName,
        'assets/images/bird-avatar-green.svg');
    expect(tester.takeException(), isNull);
  });

  testWidgets('inline raster bytes do not go through an HTTP image provider',
      (tester) async {
    await _pumpAvatar(tester, 'data:image/png;base64,$_pixel');
    final image = tester.widget<Image>(find.byType(Image));
    expect(image.image, isA<MemoryImage>());
    expect((image.image as MemoryImage).bytes, base64Decode(_pixel));
    expect(tester.takeException(), isNull);
  });

  testWidgets('missing and malformed avatars keep a bounded fallback',
      (tester) async {
    for (final url in [null, '', 'mock://avatar', 'data:image/png;base64,%']) {
      await _pumpAvatar(tester, url);
      expect(tester.getSize(find.byType(PetAvatar)), const Size(54, 54));
      expect(tester.takeException(), isNull);
    }
  });
}
