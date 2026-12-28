import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/l10n/app_localizations.dart';
import 'package:haypet_mobile/models/photo.dart';
import 'package:haypet_mobile/models/weight_record.dart';
import 'package:haypet_mobile/providers/database_providers.dart';
import 'package:haypet_mobile/providers/photo_providers.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/providers/weight_providers.dart';
import 'package:haypet_mobile/repositories/in_memory_photo_repository.dart';
import 'package:haypet_mobile/screens/home/home_screen.dart';
import 'package:haypet_mobile/theme/theme.dart';
import 'package:haypet_mobile/widgets/common/miuix_toolbar_search.dart';
import 'package:haypet_mobile/screens/photos/photos_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _png =
    'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAADIAAAAyCAYAAAAeP4ixAAAASElEQVR42u3PMQ0AMAgAsGFjL/4tYQU08JLWQSN/9TsgREREREREREREREREREREREREREREREREREREREREREREREREREQ2BgNuaUcSjuqqAAAAAElFTkSuQmCC';
const _captureKey = ValueKey('main-tab-capture');

Future<void> _capture(WidgetTester tester, String name) async {
  if (kIsWeb || Platform.environment['HAYPET_MAIN_UI_QA_DIR'] == null) return;
  final boundary =
      tester.renderObject<RenderRepaintBoundary>(find.byKey(_captureKey));
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final dir = Directory(Platform.environment['HAYPET_MAIN_UI_QA_DIR']!);
      await dir.create(recursive: true);
      await File('${dir.path}/$name.png')
          .writeAsBytes(bytes!.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  });
}

Future<void> _mount(
  WidgetTester tester, {
  required double width,
  required double scale,
  required bool dark,
}) async {
  SharedPreferences.setMockInitialValues({'access_token': 'demo-token'});
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 844);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final db = AppDatabase.memory();
  final photos = InMemoryPhotoRepository();
  await photos.createPhoto(
      'pet-mango',
      PetPhoto(
        id: 'qa-photo',
        petId: 'pet-mango',
        name: '测试相册图像',
        url: _png,
        createdAt: DateTime.now(),
      ));
  final container = ProviderContainer(overrides: [
    databaseProvider.overrideWithValue(db),
    photoRepositoryProvider.overrideWithValue(photos),
  ]);
  addTearDown(() async {
    container.dispose();
    await db.close();
  });
  await container.read(sessionProvider.notifier).load();
  var theme = dark ? HayPetTheme.dark : HayPetTheme.light;
  if (!kIsWeb && Platform.environment['HAYPET_MAIN_UI_QA_FONT'] != null) {
    theme = theme.copyWith(
      textTheme: theme.textTheme.apply(fontFamily: 'Noto Sans SC'),
      primaryTextTheme:
          theme.primaryTextTheme.apply(fontFamily: 'Noto Sans SC'),
    );
  }
  await tester.pumpWidget(RepaintBoundary(
    key: _captureKey,
    child: UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme,
        locale: const Locale('zh'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: const HomeScreen(),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  final now = DateTime.now();
  final weights = container.read(weightStateProvider.notifier);
  await weights.addWeight(WeightDraft(
      weight: 44.1, date: DateTime(now.year, now.month, 1).toIso8601String()));
  await weights.addWeight(WeightDraft(
      weight: 44.2, date: DateTime(now.year, now.month, 2).toIso8601String()));
  await tester.pumpAndSettle();
}

Future<void> _tab(WidgetTester tester, int tab) async {
  await tester.tap(find.byKey(ValueKey('bottom-tab-$tab')));
  await tester.pumpAndSettle();
}

void _segments(WidgetTester tester, String prefix, List<String> ids) {
  final rects = [
    for (final id in ids) tester.getRect(find.byKey(ValueKey('$prefix-$id'))),
  ];
  for (var i = 0; i < rects.length; i++) {
    expect(rects[i].width, greaterThanOrEqualTo(48));
    expect(rects[i].height, greaterThanOrEqualTo(48));
    expect(rects[i].top, closeTo(rects.first.top, .5));
    expect(rects[i].bottom, closeTo(rects.first.bottom, .5));
    if (i > 0) expect(rects[i].left, greaterThanOrEqualTo(rects[i - 1].right));
    expect(find.byKey(ValueKey('$prefix-${ids[i]}')).hitTestable(),
        findsOneWidget);
  }
}

void _searchField(WidgetTester tester) {
  expect(find.byType(HayPetToolbarSearch), findsOneWidget);
  final field = tester.widget<TextField>(find.byType(TextField));
  final decoration = field.decoration!;
  expect(decoration.filled, isTrue);
  expect((decoration.enabledBorder as OutlineInputBorder).borderSide,
      BorderSide.none);
  expect(
      tester.getSize(find.byType(TextField)).height, greaterThanOrEqualTo(48));
}

void main() {
  setUpAll(() async {
    if (kIsWeb || Platform.environment['HAYPET_MAIN_UI_QA_DIR'] == null) return;
    for (final (variable, family) in const [
      ('HAYPET_MAIN_UI_QA_FONT', 'Noto Sans SC'),
      ('HAYPET_MAIN_UI_QA_ICON_FONT', 'MaterialIcons'),
    ]) {
      final path = Platform.environment[variable];
      if (path == null) continue;
      final loader = FontLoader(family);
      loader.addFont(File(path).readAsBytes().then(ByteData.sublistView));
      await loader.load();
    }
  });

  for (final dark in [false, true]) {
    for (final (width, scale) in [(390.0, 1.0), (320.0, 2.0)]) {
      testWidgets('main tabs controls $dark ${width.toInt()} $scale',
          (tester) async {
        await _mount(tester, width: width, scale: scale, dark: dark);
        final suffix =
            '${dark ? 'dark' : 'light'}-${width.toInt()}-${scale.toInt()}x';
        await _capture(tester, 'home-$suffix');
        await _tab(tester, 1);
        _segments(
            tester, 'details-filter', ['all', 'weight', 'expense', 'event']);
        await tester.tap(find.byKey(const ValueKey('details-filter-weight')));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('搜索记录'));
        await tester.pumpAndSettle();
        _searchField(tester);
        await _capture(tester, 'details-search-$suffix');
        await tester.enterText(find.byType(TextField), 'QA');
        await tester.pumpAndSettle();
        final clear = find.byTooltip('清除');
        expect(tester.getSize(clear).width, greaterThanOrEqualTo(48));
        await tester.tap(clear);
        await tester.pumpAndSettle();
        expect(
            tester.widget<TextField>(find.byType(TextField)).controller!.text,
            isEmpty);
        await tester.tap(find.byTooltip('搜索记录'));
        await tester.pumpAndSettle();
        await _tab(tester, 2);
        _segments(tester, 'insights-filter', ['weight', 'expense', 'event']);
        await tester.tap(find.byKey(const ValueKey('insights-filter-expense')));
        await tester.pumpAndSettle();
        await _capture(tester, 'insights-$suffix');
        await _tab(tester, 4);
        _segments(tester, 'photos-source', ['all', 'manual', 'record']);
        await tester.tap(find.byKey(const ValueKey('photos-source-manual')));
        await tester.pumpAndSettle();
        final favorite = find.byTooltip('收藏').first;
        expect(tester.getSize(favorite).width, greaterThanOrEqualTo(48));
        expect(tester.getSize(favorite).height, greaterThanOrEqualTo(48));
        await tester.tap(favorite);
        await tester.pumpAndSettle();
        expect(find.byTooltip('取消收藏'), findsOneWidget);
        final mediaImages = find.descendant(
          of: find.byType(AlbumMedia),
          matching: find.byType(Image),
        );
        for (final element in mediaImages.evaluate()) {
          final provider = (element.widget as Image).image;
          await tester.runAsync(() => precacheImage(provider, element));
        }
        await tester.pumpAndSettle();
        await _capture(tester, 'album-$suffix');
        await tester.tap(find.byTooltip('搜索相册'));
        await tester.pumpAndSettle();
        _searchField(tester);
        await tester.enterText(find.byType(TextField), 'QA no such media');
        await tester.pumpAndSettle();
        expect(find.text('没有符合当前筛选的内容'), findsOneWidget);
        expect(find.text('添加到相册'), findsOneWidget);
        await _capture(tester, 'album-empty-search-$suffix');
        await tester.tap(find.byTooltip('清除搜索'));
        await tester.pumpAndSettle();
        expect(
            tester.widget<TextField>(find.byType(TextField)).controller!.text,
            isEmpty);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
