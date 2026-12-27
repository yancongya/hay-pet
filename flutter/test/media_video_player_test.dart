import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/l10n/app_localizations.dart';
import 'package:haypet_mobile/providers/photo_providers.dart';
import 'package:haypet_mobile/providers/media_access_provider.dart';
import 'package:haypet_mobile/services/media_access_service.dart';
import 'package:haypet_mobile/services/media_use.dart';
import 'package:haypet_mobile/utils/record_projection.dart';
import 'package:haypet_mobile/utils/media_resolver.dart';
import 'package:haypet_mobile/widgets/common/media_video_player.dart';
import 'package:path/path.dart' as p;
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import 'support/fake_video_platform.dart';
import 'support/media_access_fixture.dart';

void main() {
  late _DelayedVideoPlatform platform;
  late MediaAccessService media;
  final uses = <_TrackedUse>[];
  MediaAccessService track(MediaAccessService delegate) =>
      _TrackedMedia(delegate, uses);
  setUp(() {
    final original = VideoPlayerPlatform.instance;
    platform = _DelayedVideoPlatform();
    VideoPlayerPlatform.instance = platform;
    addTearDown(() => VideoPlayerPlatform.instance = original);
    uses.clear();
    media = track(testMediaAccess());
    addTearDown(media.dispose);
  });

  Future<void> pump(WidgetTester tester,
      {String url = '/uploads/pet/video.mp4?download=1',
      bool active = true}) async {
    await tester.pumpWidget(ProviderScope(
        overrides: [mediaAccessProvider.overrideWithValue(media)],
        child: MaterialApp(
          locale: const Locale('zh'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Scaffold(body: MediaVideoPlayer(url: url, active: active)),
        )));
    await tester.pump();
    await tester.pump();
    await flushDisposals(tester);
  }

  test('classifies metadata and URL path rather than query suffix', () {
    expect(isVideoMedia('https://test/image.png?file=video.mp4'), isFalse);
    expect(isVideoMedia('https://test/clip.MP4?token=abc#t=2'), isTrue);
    expect(isVideoMedia('blob:opaque', mimeType: 'video/mp4'), isTrue);
    expect(isVideoMedia('https://test/opaque', type: 'video'), isTrue);
    expect(isVideoMedia('/uploads/movie.MKV?download=1'), isTrue);
    expect(isVideoMedia('https://test/clip.mp4', type: 'image'), isFalse);
  });

  test('record projection preserves video type for the album', () {
    final photos = recordsToPhotos('pet', [
      UnifiedRecord(
        id: 'record',
        type: 'weight',
        date: DateTime(2026, 11, 3),
        title: '体重',
        subtitle: '',
        trailing: '40',
        icon: Icons.monitor_weight,
        iconColor: Colors.green,
        titleColor: Colors.black,
        raw: Object(),
        images: ['/uploads/pet/clip.webm?download=1', '/uploads/pet/photo.png'],
      )
    ]);
    expect(photos.map((photo) => photo.type), ['video', 'image']);
    expect(photos.every((photo) => photo.isRecordAttachment), isTrue);
  });

  testWidgets(
      'native managed video passes only the resolved file URI to player',
      (tester) async {
    final original = 'local-media://${'a' * 64}/${'b' * 32}.mp4';
    final fileUrl =
        File(p.join(Directory.systemTemp.path, 'owned', 'media', 'video.mp4'))
            .uri
            .toString();
    final reads = <String>[];
    var grants = 0;
    media.dispose();
    media = track(testMediaAccess(
        onGrant: () => grants++,
        localUrlReader: (source) async {
          reads.add(source);
          return fileUrl;
        }));
    addTearDown(media.dispose);
    await pump(tester, url: original);
    expect(reads, [original]);
    expect(platform.sources.single.sourceType, DataSourceType.file);
    expect(platform.sources.single.uri, fileUrl);
    expect(grants, 0);
    expect(tester.widget<MediaVideoPlayer>(find.byType(MediaVideoPlayer)).url,
        original);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await flushDisposals(tester);
  }, skip: kIsWeb);

  testWidgets('managed video without a native reader never reaches the player',
      (tester) async {
    await pump(tester, url: 'local-media://${'a' * 64}/${'b' * 32}.mp4');
    expect(platform.sources, isEmpty);
    expect(find.text('视频无法播放，请检查网络或文件格式后重试'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  for (final size in [const Size(320, 568), const Size(1280, 720)]) {
    testWidgets('paused preview plays, seeks, mutes and disposes at $size',
        (tester) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await pump(tester);
      expect(platform.sources.single.uri,
          '$mediaTestOrigin/uploads/pet/video.mp4?access=test-file-grant');
      expect(platform.playing, isEmpty);
      expect(find.text('0:00 / 0:12'), findsOneWidget);
      await tester.tap(find.byTooltip('播放视频'));
      await tester.pump();
      expect(platform.playing, {0});
      await tester.tap(find.byTooltip('静音'));
      await tester.pump();
      expect(platform.volumes[0], 0);
      final slider =
          tester.widget<Slider>(find.byKey(const ValueKey('video-seek')));
      slider.onChanged!(6000);
      slider.onChangeEnd!(6000);
      await tester.pump();
      expect(platform.positions[0], const Duration(seconds: 6));
      await tester.tap(find.byTooltip('暂停视频'));
      await tester.pump();
      expect(platform.playing, isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await flushDisposals(tester);
      expect(platform.disposed, {0});
    });
  }

  testWidgets('page changes dispose and returning remains paused',
      (tester) async {
    await pump(tester);
    await tester.tap(find.byTooltip('播放视频'));
    await tester.pump();
    await pump(tester, active: false);
    expect(platform.disposed, {0});
    expect(platform.playing, isEmpty);
    await pump(tester);
    expect(platform.sources, hasLength(2));
    expect(platform.playing, isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('background pauses without automatically resuming',
      (tester) async {
    await pump(tester);
    await tester.tap(find.byTooltip('播放视频'));
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(platform.playing, isEmpty);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(platform.playing, isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a covered route pauses and returning does not resume',
      (tester) async {
    await pump(tester);
    await tester.tap(find.byTooltip('播放视频'));
    await tester.pump();
    final navigator =
        Navigator.of(tester.element(find.byType(MediaVideoPlayer)));
    unawaited(navigator.push(MaterialPageRoute<void>(
      builder: (_) => const Scaffold(body: Text('Covered')),
    )));
    await tester.pumpAndSettle();
    expect(platform.playing, isEmpty);
    navigator.pop();
    await tester.pumpAndSettle();
    expect(platform.playing, isEmpty);
    await tester.pumpWidget(const SizedBox());
    await flushDisposals(tester);
  });

  testWidgets('background cancels a replay still waiting for seek',
      (tester) async {
    await pump(tester);
    platform.streams[0]!.add(VideoEvent(eventType: VideoEventType.completed));
    await tester.pumpAndSettle();
    platform.seekGate = Completer<void>();
    await tester.tap(find.byTooltip('重新播放视频'));
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    platform.seekGate!.complete();
    await tester.pump();
    expect(platform.playing, isEmpty);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(platform.playing, isEmpty);
    await tester.pumpWidget(const SizedBox());
    await flushDisposals(tester);
  });

  testWidgets('localizes failure and retry replaces the failed controller',
      (tester) async {
    platform.fail = true;
    await pump(tester, url: 'https://public.test/video.mp4');
    expect(find.text('视频无法播放，请检查网络或文件格式后重试'), findsOneWidget);
    expect(find.textContaining('decoder-private-error'), findsNothing);
    platform.fail = false;
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    await flushDisposals(tester);
    expect(platform.disposed, {0});
    expect(find.byTooltip('播放视频'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('late initialization cannot restore a removed player',
      (tester) async {
    platform.delayInitialization = true;
    await pump(tester);
    await pump(tester, url: '/uploads/new.mp4');
    platform.initialize(1);
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    await flushDisposals(tester);
    expect(platform.playing, isEmpty);
    expect(platform.disposed, {0, 1});
    expect(tester.takeException(), isNull);
  });

  testWidgets('renewal preserves position and volume without a periodic reset',
      (tester) async {
    var grants = 0;
    media.dispose();
    media = track(testMediaAccess(onGrant: () => grants++));
    addTearDown(media.dispose);
    await pump(tester);
    await tester.tap(find.byTooltip('播放视频'));
    await tester.pump();
    final slider =
        tester.widget<Slider>(find.byKey(const ValueKey('video-seek')));
    slider.onChangeEnd!(6000);
    await tester.pump();
    await tester.tap(find.byTooltip('静音'));
    await tester.pump();
    expect(platform.sources, hasLength(1));
    platform.streams[0]!
        .addError(PlatformException(code: 'expired', message: 'expired'));
    await tester.pump();
    await tester.pump();
    await flushDisposals(tester);
    expect(grants, 2);
    expect(platform.sources, hasLength(2));
    expect(platform.positions[1], const Duration(seconds: 6));
    expect(platform.volumes[1], 0);
    expect(platform.playing, {1});
    expect(uses, hasLength(2));
    await pumpUntilMedia(tester, () => uses.first.closed,
        reason:
            'Renewal releases the old claim after native disposal finishes');
    expect(uses.last.closed, isFalse);
    expect(uses.last.refreshes, [true]);
    await tester.pumpWidget(const SizedBox());
    await flushDisposals(tester);
  });

  testWidgets('account replacement disposes the old source and remains paused',
      (tester) async {
    await pump(tester);
    await tester.tap(find.byTooltip('播放视频'));
    await tester.pump();
    media.dispose();
    media = track(testMediaAccess());
    addTearDown(media.dispose);
    await pump(tester);
    expect(platform.disposed, contains(0));
    expect(platform.playing, isEmpty);
    expect(platform.sources, hasLength(2));
    await tester.pumpWidget(const SizedBox());
    await flushDisposals(tester);
  });

  testWidgets('each video use closes only after its own controller disposal',
      (tester) async {
    await pump(tester);
    expect(uses.single.kind, MediaUseKind.playback);
    expect(uses.single.sources, ['/uploads/pet/video.mp4?download=1']);
    expect(uses.single.refreshes, [false]);
    expect(uses.single.closed, isFalse);
    await tester.tap(find.byTooltip('播放视频'));
    await tester.pump();
    await tester.tap(find.byTooltip('暂停视频'));
    await tester.pump();
    expect(uses.single.closed, isFalse);

    final oldDisposal = Completer<void>();
    platform.disposalGates[0] = oldDisposal;
    await pump(tester, url: '/uploads/second.mp4');
    expect(uses, hasLength(2));
    expect(uses.every((use) => !use.closed), isTrue);
    oldDisposal.complete();
    await flushDisposals(tester);
    expect(platform.finishedDisposals, contains(0));
    expect(uses.first.closed, isTrue);
    expect(uses.last.closed, isFalse);

    final newDisposal = Completer<void>();
    platform.disposalGates[1] = newDisposal;
    await tester.pumpWidget(const SizedBox());
    await flushDisposals(tester);
    expect(uses.last.closed, isFalse);
    newDisposal.complete();
    await flushDisposals(tester);
    expect(platform.finishedDisposals, {0, 1});
    expect(uses.every((use) => use.closed), isTrue);
  });

  testWidgets('a cancelled URL read closes its use without creating a decoder',
      (tester) async {
    final read = Completer<String?>();
    media.dispose();
    media = track(testMediaAccess(localUrlReader: (_) => read.future));
    addTearDown(media.dispose);
    await pump(tester);
    expect(uses.single.closed, isFalse);
    await tester.pumpWidget(const SizedBox());
    read.complete('file:///owned/video.mp4');
    await flushDisposals(tester);
    expect(platform.sources, isEmpty);
    expect(uses.single.closed, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('failed URL resolution releases its uninitialized use',
      (tester) async {
    await pump(tester, url: 'local-media://${'a' * 64}/${'b' * 32}.mp4');
    expect(platform.sources, isEmpty);
    expect(uses.single.closed, isTrue);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('initialization timeout retains protection until native disposal',
      (tester) async {
    platform.delayInitialization = true;
    final disposal = Completer<void>();
    platform.disposalGates[0] = disposal;
    await pump(tester);
    await tester.pump(const Duration(seconds: 31));
    await flushDisposals(tester);
    expect(find.text('视频无法播放，请检查网络或文件格式后重试'), findsOneWidget);
    expect(uses.single.closed, isFalse);
    disposal.complete();
    await pumpUntilMedia(tester, () => uses.single.closed,
        reason: 'The timed out decoder must finish disposal before releasing');
    expect(uses.single.closed, isTrue);
    platform.delayInitialization = false;
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(uses, hasLength(2));
    expect(uses.last.closed, isFalse);
    await tester.pumpWidget(const SizedBox());
    await pumpUntilMedia(tester, () => uses.last.closed,
        reason: 'The retry decoder must release its own claim after disposal');
    expect(uses.last.closed, isTrue);
  });
}

class _DelayedVideoPlatform extends FakeVideoPlatform {
  final disposalGates = <int, Completer<void>>{};
  final finishedDisposals = <int>{};

  @override
  Future<void> dispose(int playerId) async {
    await disposalGates[playerId]?.future;
    await super.dispose(playerId);
    finishedDisposals.add(playerId);
  }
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
    final use = Zone.current[_useZoneKey] as _TrackedUse?;
    expect(use, isNotNull, reason: 'Every URL resolution must run in its use');
    expect(use!.closed, isFalse);
    use.refreshes.add(refresh);
    return delegate.readUrl(original, refresh: refresh);
  }

  @override
  void dispose() {
    delegate.dispose();
    super.dispose();
  }
}

Future<void> flushDisposals(WidgetTester tester) async {
  // Platform stream cancellation completes outside Flutter's fake frame clock.
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  await tester.pump();
}
