import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/providers/media_access_provider.dart';
import 'package:haypet_mobile/screens/photos/photos_screen.dart';
import 'package:haypet_mobile/services/media_access_service.dart';
import 'package:haypet_mobile/widgets/common/media_image.dart';
import 'package:haypet_mobile/widgets/common/pet_avatar.dart';
import 'package:haypet_mobile/widgets/hero_card.dart';
import 'package:haypet_mobile/widgets/welcome_banner.dart';

import 'support/media_access_fixture.dart';

void main() {
  for (final url in [
    'https://external.example/uploads/foo.png',
    'https://external.example/uploads/foo.png?preview=1#photo',
    'https://media.example.test/uploads/foo.png',
    'http://media.example.test:8443/uploads/foo.png',
    'https://external.example/photo.png?source=/uploads/foo.png',
    '$mediaTestOrigin/public/photo.png?source=/uploads/foo.png',
  ]) {
    testWidgets('public network source retains identity without grants: $url',
        (tester) async {
      var grants = 0;
      var downloads = 0;
      final media = testMediaAccess(
          onGrant: () => grants++,
          download: (_) async {
            downloads++;
            throw StateError(
                'Public media must not use the private downloader');
          });
      addTearDown(media.dispose);
      await tester.pumpWidget(ProviderScope(
          overrides: [mediaAccessProvider.overrideWithValue(media)],
          child: MaterialApp(home: MediaImage(url))));
      await tester.pumpAndSettle();
      final image = tester.widget<Image>(find.byType(Image)).image;
      expect(image, isA<NetworkImage>());
      expect((image as NetworkImage).url, url);
      expect(image.headers, isNull);
      expect(tester.widget<MediaImage>(find.byType(MediaImage)).url, url);
      expect(grants, 0);
      expect(downloads, 0);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('absolute configured-origin upload uses the private byte reader',
      (tester) async {
    const url = '$mediaTestOrigin/uploads/foo.png';
    final media = _PendingMedia();
    addTearDown(media.dispose);
    await tester.pumpWidget(ProviderScope(
        overrides: [mediaAccessProvider.overrideWithValue(media)],
        child: const MaterialApp(home: MediaImage(url))));
    expect(media.requests, [url]);
    expect(find.byType(Image), findsNothing);
    media.result.complete(base64Decode(mediaTestPixel));
    await tester.pumpAndSettle();
    expect(tester.widget<Image>(find.byType(Image)).image, isA<MemoryImage>());
    expect(tester.widget<MediaImage>(find.byType(MediaImage)).url, url);
    expect(tester.takeException(), isNull);
  });

  testWidgets('account replacement clears pixels and ignores old pending bytes',
      (tester) async {
    final a = _PendingMedia();
    final b = _PendingMedia();
    final selected = StateProvider<MediaAccessService>((_) => a);
    final container = ProviderContainer(overrides: [
      mediaAccessProvider.overrideWith((ref) => ref.watch(selected))
    ]);
    addTearDown(container.dispose);
    addTearDown(a.dispose);
    addTearDown(b.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
            home: SizedBox(
                width: 50,
                height: 50,
                child: MediaImage('/uploads/same.png')))));
    expect(a.requests, ['/uploads/same.png']);
    a.dispose();
    container.read(selected.notifier).state = b;
    await tester.pump();
    expect(b.requests, ['/uploads/same.png']);
    a.result.complete(base64Decode(mediaTestPixel));
    await tester.pump();
    expect(find.byType(Image), findsNothing);
    b.result.complete(base64Decode(mediaTestPixel));
    await tester.pumpAndSettle();
    final pixels = tester.widget<Image>(find.byType(Image));
    expect(pixels.image, isA<MemoryImage>());
    expect(tester.takeException(), isNull);
  });

  testWidgets('same source and session rebuilds do not restart a read',
      (tester) async {
    final media = _PendingMedia();
    addTearDown(media.dispose);
    Future<void> pump() => tester.pumpWidget(ProviderScope(
        overrides: [mediaAccessProvider.overrideWithValue(media)],
        child: const MaterialApp(home: MediaImage('/uploads/image.png'))));
    await pump();
    media.result.complete(base64Decode(mediaTestPixel));
    await tester.pumpAndSettle();
    await pump();
    await tester.pumpAndSettle();
    expect(media.requests, ['/uploads/image.png']);
    expect(find.byType(Image), findsOneWidget);
  });

  for (final status in [403, 404]) {
    testWidgets(
        'avatar and album render bounded errors on $status without public fallback',
        (tester) async {
      final media = testMediaAccess(status: status);
      addTearDown(media.dispose);
      await tester.pumpWidget(ProviderScope(
          overrides: [mediaAccessProvider.overrideWithValue(media)],
          child: MaterialApp(
              home: Column(children: [
            PetAvatar(pet: _pet),
            const SizedBox(
                width: 60,
                height: 60,
                child: AlbumMedia(url: '/uploads/photo.png')),
          ]))));
      await pumpUntilMedia(
          tester,
          () =>
              find.byIcon(Icons.broken_image_outlined).evaluate().isNotEmpty &&
              find.byIcon(Icons.cruelty_free).evaluate().isNotEmpty,
          reason: 'Denied media must finish loading and show its error');
      expect(find.byIcon(Icons.cruelty_free), findsOneWidget);
      expect(find.byIcon(Icons.broken_image_outlined), findsOneWidget);
      expect(find.byType(Image), findsNothing);
      expect(tester.getSize(find.byType(PetAvatar)), const Size(40, 40));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
      'shared avatar, album and cover consumers preserve canonical identities',
      (tester) async {
    final media = testMediaAccess();
    addTearDown(media.dispose);
    await tester.pumpWidget(ProviderScope(
        overrides: [mediaAccessProvider.overrideWithValue(media)],
        child: MaterialApp(
            home: SingleChildScrollView(
                child: Column(children: [
          PetAvatar(pet: _pet),
          const SizedBox(
              width: 60,
              height: 60,
              child: AlbumMedia(url: '/uploads/photo.png')),
          HeroCard(pet: _pet),
          WelcomeBanner(pet: _pet),
        ])))));
    await pumpUntilMedia(
        tester,
        () =>
            find.byType(Image).evaluate().length ==
            find.byType(MediaImage).evaluate().length,
        reason: 'Every shared consumer must finish its private read');
    final images = tester.widgetList<Image>(find.byType(Image));
    expect(images, isNotEmpty);
    expect(images.every((image) => image.image is MemoryImage), isTrue);
    expect(
        tester
            .widgetList<MediaImage>(find.byType(MediaImage))
            .every((image) => !image.url.contains('access=')),
        isTrue);
    expect(_pet.avatarUrl, '/uploads/avatar.png');
    expect(_pet.coverUrl, '/uploads/cover.png');
    expect(tester.takeException(), isNull);
  });
}

final _pet = Pet(
    id: 'p',
    name: 'Milo',
    type: 'cat',
    avatarUrl: '/uploads/avatar.png',
    coverUrl: '/uploads/cover.png',
    createdAt: DateTime(2026),
    updatedAt: DateTime(2026));

class _PendingMedia extends MediaAccessService {
  _PendingMedia()
      : super(
            client: ApiClient(
                baseUrl: '$mediaTestOrigin/api/v1',
                tokenProvider: () async => null),
            isCurrentSession: () => true);
  final result = Completer<Uint8List>();
  final requests = <String>[];
  @override
  Future<Uint8List> readBytes(String original) {
    requests.add(original);
    return result.future;
  }
}
