import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/database/app_database.dart';
import 'package:haypet_mobile/l10n/app_localizations.dart';
import 'package:haypet_mobile/models/weight_record.dart';
import 'package:haypet_mobile/providers/database_providers.dart';
import 'package:haypet_mobile/providers/weight_providers.dart';
import 'package:haypet_mobile/providers/pet_providers.dart';
import 'package:haypet_mobile/providers/session_providers.dart';
import 'package:haypet_mobile/repositories/in_memory_pet_repository.dart';
import 'package:haypet_mobile/screens/details_screen.dart';
import 'package:haypet_mobile/screens/home/home_screen.dart';
import 'package:haypet_mobile/screens/insights/insights_placeholder.dart';
import 'package:haypet_mobile/screens/online_lessons/online_lessons_screen.dart';
import 'package:haypet_mobile/screens/photos/photos_screen.dart';
import 'package:haypet_mobile/theme/theme.dart';
import 'package:haypet_mobile/theme/appearance.dart';
import 'package:haypet_mobile/widgets/dashboard_page.dart';
import 'package:haypet_mobile/widgets/hay_pet_bottom_bar.dart';
import 'package:haypet_mobile/widgets/insights/insight_trend_card.dart';
import 'package:haypet_mobile/widgets/record/record_form_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _captureKey = ValueKey('main-tab-motion-capture');
final _body = find.byKey(const ValueKey('home-tab-swipe-region'));
int _index(WidgetTester tester) => tester
    .widget<HayPetBottomBar>(find.byType(HayPetBottomBar, skipOffstage: false))
    .currentIndex;

Future<ProviderContainer> _mount(
  WidgetTester tester, {
  bool demo = false,
  bool dark = false,
  double width = 390,
  double scale = 1,
  bool reduceMotion = false,
  HayPetTabMotion tabMotion = HayPetTabMotion.slide,
}) async {
  SharedPreferences.setMockInitialValues(
      demo ? {'access_token': 'demo-token'} : {});
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 844);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final db = AppDatabase.memory();
  final container = ProviderContainer(overrides: [
    databaseProvider.overrideWithValue(db),
    if (!demo) petRepositoryProvider.overrideWithValue(InMemoryPetRepository()),
  ]);
  addTearDown(() async {
    container.dispose();
    await db.close();
  });
  if (demo) await container.read(sessionProvider.notifier).load();
  var theme = HayPetTheme.forBrightness(
      dark ? Brightness.dark : Brightness.light,
      appearance: HayPetAppearance(tabMotion: tabMotion));
  if (!kIsWeb && Platform.environment['HAYPET_TAB_MOTION_FONT'] != null) {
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
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(scale),
              disableAnimations: reduceMotion,
            ),
            child: child!,
          ),
          home: const HomeScreen(),
        ),
      )));
  await tester.pumpAndSettle();
  return container;
}

Future<void> _swipe(WidgetTester tester, int direction, {Offset? start}) async {
  final rect = tester.getRect(_body);
  final origin = start ??
      Offset(
        rect.center.dx + direction * rect.width * .28,
        rect.center.dy,
      );
  await tester.timedDragFrom(
    origin,
    Offset(-direction * rect.width * .48, 0),
    const Duration(milliseconds: 500),
  );
  await tester.pumpAndSettle();
}

double _offset(WidgetTester tester, int index) => tester
    .widget<FractionalTranslation>(
      find.byKey(ValueKey('main-tab-translation-$index')),
    )
    .translation
    .dx;

Future<void> _capture(WidgetTester tester, String name) async {
  if (kIsWeb || Platform.environment['HAYPET_TAB_MOTION_DIR'] == null) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_captureKey),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final dir = Directory(Platform.environment['HAYPET_TAB_MOTION_DIR']!);
      await dir.create(recursive: true);
      await File('${dir.path}/$name.png')
          .writeAsBytes(bytes!.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  });
}

void main() {
  setUpAll(() async {
    if (kIsWeb || Platform.environment['HAYPET_TAB_MOTION_DIR'] == null) return;
    for (final (variable, family) in const [
      ('HAYPET_TAB_MOTION_FONT', 'Noto Sans SC'),
      ('HAYPET_TAB_MOTION_ICON_FONT', 'MaterialIcons'),
      ('HAYPET_TAB_MOTION_LUCIDE_FONT', 'packages/lucide_icons_flutter/Lucide'),
    ]) {
      final path = Platform.environment[variable];
      if (path == null) continue;
      final loader = FontLoader(family);
      loader.addFont(File(path).readAsBytes().then(ByteData.sublistView));
      await loader.load();
    }
  });

  for (final dark in [false, true]) {
    testWidgets(
        'true two-page motion follows finger, rolls back and taps $dark',
        (tester) async {
      await _mount(tester, demo: true, dark: dark);
      final suffix = dark ? 'dark' : 'light';
      final rect = tester.getRect(_body);
      final origin = Offset(rect.left + rect.width * .78, rect.center.dy);
      final dashboard = find.byType(DashboardPage);
      final details = find.byType(DetailsScreen);
      final detailState =
          tester.state(find.byType(DetailsScreen, skipOffstage: false));
      final first = await tester.startGesture(origin);
      await first.moveBy(Offset(-rect.width * .35, 0));
      await tester.pump();
      expect(_index(tester), 0);
      expect(dashboard, findsOneWidget);
      expect(details, findsOneWidget);
      final currentDrag = _offset(tester, 0);
      expect(currentDrag, closeTo(-.35, .06));
      expect(_offset(tester, 1), closeTo(currentDrag + 1, .01));
      expect(tester.getRect(dashboard).right,
          closeTo(tester.getRect(details).left, .5));
      await _capture(tester, 'drag-two-pages-$suffix');

      // Reverse the finger before release and let the page return, instead
      // of changing tabs because the gesture crossed a threshold earlier.
      await first.moveBy(Offset(rect.width * .27, 0));
      await tester.pump(const Duration(milliseconds: 200));
      expect(_offset(tester, 0), closeTo(-.08, .05));
      await first.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 25));
      expect(_offset(tester, 0).abs(), lessThan(.09));
      await tester.pumpAndSettle();
      expect(_index(tester), 0);
      expect(details, findsNothing);
      expect(_offset(tester, 0), 0);

      final second = await tester.startGesture(origin);
      await second.moveBy(Offset(-rect.width * .46, 0));
      await tester.pump();
      expect(_offset(tester, 0), closeTo(-.46, .06));
      await second.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      expect(_offset(tester, 0), lessThan(-.46));
      expect(_offset(tester, 1), greaterThan(0));
      await _capture(tester, 'settling-two-pages-$suffix');
      await tester.pumpAndSettle();
      expect(_index(tester), 1);
      expect(tester.state(details), same(detailState));

      // A nonadjacent tab tap transitions straight to the target, no
      // invisible intermediate page or accidental lesson destination.
      await tester.tap(find.byKey(const ValueKey('bottom-tab-4')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 85));
      expect(details, findsOneWidget);
      expect(find.byType(PhotosScreen), findsOneWidget);
      expect(find.byType(InsightsPlaceholder), findsNothing);
      expect(find.byType(OnlineLessonsScreen), findsNothing);
      final tapOffset = _offset(tester, 1);
      expect(tapOffset, lessThan(-.15));
      expect(tapOffset, greaterThan(-1));
      expect(_offset(tester, 4), closeTo(tapOffset + 1, .01));
      await _capture(tester, 'tap-direct-two-pages-$suffix');
      await tester.pumpAndSettle();
      expect(_index(tester), 4);

      await tester.tap(find.byKey(const ValueKey('bottom-tab-0')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 85));
      expect(_offset(tester, 4), greaterThan(.15));
      expect(_offset(tester, 0), closeTo(_offset(tester, 4) - 1, .01));
      await tester.pumpAndSettle();
      expect(_index(tester), 0);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
      'retained detail search and filter survive a direct tab transition',
      (tester) async {
    await _mount(tester, demo: true);
    await tester.tap(find.byKey(const ValueKey('bottom-tab-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('details-filter-weight')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('搜索记录'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'QA preserved filter');
    await tester.pumpAndSettle();
    final details = tester.state(find.byType(DetailsScreen));
    await tester.tap(find.byKey(const ValueKey('bottom-tab-4')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('bottom-tab-1')));
    await tester.pumpAndSettle();
    expect(tester.state(find.byType(DetailsScreen)), same(details));
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'QA preserved filter',
    );
    final selection = tester.widget<Semantics>(
      find.byKey(const ValueKey('details-filter-weight')),
    );
    expect(selection.properties.selected, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'local slide override follows finger even when Android disables transitions',
      (tester) async {
    tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(
        tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await _mount(tester, reduceMotion: true, tabMotion: HayPetTabMotion.slide);
    final rect = tester.getRect(_body);
    final gesture = await tester
        .startGesture(Offset(rect.left + rect.width * .78, rect.center.dy));
    await gesture.moveBy(Offset(-rect.width * .42, 0));
    await tester.pump();
    expect(find.byType(DetailsScreen), findsOneWidget);
    expect(_offset(tester, 0), lessThan(-.15));
    expect(_offset(tester, 1), greaterThan(0));
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    expect(_offset(tester, 0), isNot(0));
    await tester.pumpAndSettle();
    expect(_index(tester), 1);
    expect(_offset(tester, 1), 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('explicit reduced choice applies even when system allows motion',
      (tester) async {
    await _mount(tester, tabMotion: HayPetTabMotion.reduced);
    final rect = tester.getRect(_body);
    final gesture = await tester
        .startGesture(Offset(rect.left + rect.width * .78, rect.center.dy));
    await gesture.moveBy(Offset(-rect.width * .45, 0));
    await tester.pump();
    expect(_offset(tester, 0), 0);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(_index(tester), 1);
  });

  testWidgets('reduced motion commits directly with no moving neighbor',
      (tester) async {
    await _mount(tester, reduceMotion: true, tabMotion: HayPetTabMotion.system);
    final rect = tester.getRect(_body);
    final gesture = await tester.startGesture(
      Offset(rect.left + rect.width * .78, rect.center.dy),
    );
    await gesture.moveBy(Offset(-rect.width * .45, 0));
    await tester.pump();
    expect(find.byType(DetailsScreen), findsNothing);
    expect(_offset(tester, 0), 0);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(_index(tester), 1);
    expect(_offset(tester, 1), 0);
    await tester.tap(find.byKey(const ValueKey('bottom-tab-4')));
    await tester.pump();
    expect(_index(tester), 4);
    expect(find.byType(DetailsScreen), findsNothing);
    expect(_offset(tester, 4), 0);
    expect(tester.takeException(), isNull);
  });
  for (final dark in [false, true]) {
    testWidgets('four sibling tabs swipe in order, no wrap, narrow 2x $dark',
        (tester) async {
      await _mount(tester,
          dark: dark, width: 320, scale: 2, reduceMotion: dark);
      final details =
          tester.state(find.byType(DetailsScreen, skipOffstage: false));
      final insights =
          tester.state(find.byType(InsightsPlaceholder, skipOffstage: false));
      final photos =
          tester.state(find.byType(PhotosScreen, skipOffstage: false));
      final lessons =
          tester.state(find.byType(OnlineLessonsScreen, skipOffstage: false));
      expect(_index(tester), 0);
      await _swipe(tester, -1);
      expect(_index(tester), 0);
      for (final next in [1, 2, 4]) {
        await _swipe(tester, 1);
        expect(_index(tester), next);
        expect(find.byType(RecordFormDialog), findsNothing);
        expect(find.byKey(const ValueKey('lesson-back-home')), findsNothing);
      }
      await _swipe(tester, 1);
      expect(_index(tester), 4);
      for (final next in [2, 1, 0]) {
        await _swipe(tester, -1);
        expect(_index(tester), next);
      }
      expect(tester.state(find.byType(DetailsScreen, skipOffstage: false)),
          same(details));
      expect(
          tester.state(find.byType(InsightsPlaceholder, skipOffstage: false)),
          same(insights));
      expect(tester.state(find.byType(PhotosScreen, skipOffstage: false)),
          same(photos));
      expect(
          tester.state(find.byType(OnlineLessonsScreen, skipOffstage: false)),
          same(lessons));
      final add = find.byKey(const ValueKey('bottom-add-record'));
      expect(tester.getCenter(add).dx, closeTo(160, .5));
      await tester.tap(find.byKey(const ValueKey('bottom-tab-4')));
      await tester.pumpAndSettle();
      expect(_index(tester), 4);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(_index(tester), 0);
      expect(find.byType(DashboardPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('short, vertical, cancelled and system edge drags never switch',
      (tester) async {
    await _mount(tester);
    final area = tester.getRect(_body);
    await tester.timedDragFrom(
        area.center, const Offset(-30, 0), const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(_index(tester), 0);
    await tester.dragFrom(area.center, const Offset(-30, -180));
    await tester.pumpAndSettle();
    expect(_index(tester), 0);
    final touch = await tester.startGesture(area.center);
    await touch.moveBy(const Offset(-110, 0));
    await touch.cancel();
    await tester.pumpAndSettle();
    expect(_index(tester), 0);
    await _swipe(tester, 1, start: Offset(area.right - 8, area.center.dy));
    expect(_index(tester), 0);
    await tester.tap(find.byKey(const ValueKey('bottom-tab-1')));
    await tester.pumpAndSettle();
    await _swipe(tester, -1, start: Offset(area.left + 8, area.center.dy));
    expect(_index(tester), 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'nested details and insights swipe children first and hand off only at edges',
      (tester) async {
    await _mount(tester, demo: true, reduceMotion: true);
    await tester.tap(find.byKey(const ValueKey('bottom-tab-1')));
    await tester.pumpAndSettle();
    bool selected(String key) =>
        tester
            .widget<Semantics>(find.byKey(ValueKey(key)))
            .properties
            .selected ==
        true;
    final rect = tester.getRect(_body);
    Offset start(int direction) =>
        Offset(rect.center.dx + direction * rect.width * .26, rect.top + 18);
    Future<void> swipe(int direction) =>
        _swipe(tester, direction, start: start(direction));
    expect(selected('details-filter-all'), isTrue);
    final detailHeader = find.byKey(const ValueKey('details-filter-all'));
    final bottom = find.byType(HayPetBottomBar);
    final headerBefore = tester.getRect(detailHeader);
    final bottomBefore = tester.getRect(bottom);
    final touch = await tester.startGesture(start(1));
    await touch.moveBy(Offset(-rect.width * .33, 0));
    await tester.pump();
    expect(_index(tester), 1);
    final transform = find.byKey(const ValueKey('sub-tab-translation'));
    expect(tester.widget<Transform>(transform).transform.getTranslation().x,
        lessThan(0));
    expect(tester.getRect(detailHeader), headerBefore);
    expect(tester.getRect(bottom), bottomBefore);
    await _capture(tester, 'details-content-only-drag');
    await touch.cancel();
    await tester.pumpAndSettle();
    expect(selected('details-filter-all'), isTrue);
    expect(tester.widget<Transform>(transform).transform.getTranslation().x, 0);
    for (final filter in ['weight', 'expense', 'event']) {
      await swipe(1);
      expect(_index(tester), 1);
      expect(selected('details-filter-$filter'), isTrue,
          reason: 'expected detail $filter to be selected');
    }
    await swipe(1);
    expect(_index(tester), 2);
    expect(selected('insights-filter-weight'), isTrue);
    final insightHeader = find.byKey(const ValueKey('insights-filter-toolbar'));
    final insightBefore = tester.getRect(insightHeader);
    final insightDrag = await tester.startGesture(start(1));
    await insightDrag.moveBy(Offset(-rect.width * .33, 0));
    await tester.pump();
    expect(tester.widget<Transform>(transform).transform.getTranslation().x,
        lessThan(0));
    expect(tester.getRect(insightHeader), insightBefore);
    expect(tester.getRect(bottom), bottomBefore);
    await _capture(tester, 'insights-content-only-drag');
    await insightDrag.cancel();
    await tester.pumpAndSettle();
    // Direct sub-tab tap also animates content, not the fixed controls.
    await tester.tap(find.byKey(const ValueKey('insights-filter-expense')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    expect(tester.widget<Transform>(transform).transform.getTranslation().x,
        greaterThan(0));
    expect(tester.getRect(insightHeader), insightBefore);
    await _capture(tester, 'insights-content-only-tap');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('insights-filter-weight')));
    await tester.pumpAndSettle();
    for (final type in ['expense', 'event']) {
      await swipe(1);
      expect(_index(tester), 2);
      expect(selected('insights-filter-$type'), isTrue,
          reason: 'expected insight $type to be selected');
    }
    await swipe(1);
    expect(_index(tester), 4);
    await swipe(-1);
    expect(_index(tester), 2);
    expect(selected('insights-filter-event'), isTrue);
    for (final type in ['expense', 'weight']) {
      await swipe(-1);
      expect(_index(tester), 2);
      expect(selected('insights-filter-$type'), isTrue,
          reason: 'expected insight $type to be selected');
    }
    await swipe(-1);
    expect(_index(tester), 1);
    expect(selected('details-filter-event'), isTrue);
    for (final filter in ['expense', 'weight', 'all']) {
      await swipe(-1);
      expect(_index(tester), 1);
      expect(selected('details-filter-$filter'), isTrue,
          reason: 'expected detail $filter to be selected');
    }
    await swipe(-1);
    expect(_index(tester), 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'live demo keeps chart touch, scroll position and lessons separate',
      (tester) async {
    final container = await _mount(tester, demo: true);
    final weight = container.read(weightStateProvider.notifier);
    final now = DateTime.now();
    final first = DateTime(now.year, now.month, 1).toIso8601String();
    final second = DateTime(now.year, now.month, 2).toIso8601String();
    await weight.addWeight(WeightDraft(weight: 44.1, date: first));
    await weight.addWeight(WeightDraft(weight: 44.2, date: second));
    // All-time weight trends group by year. Seed a second real bucket in
    // the demo repository, independent of the current year.
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 4));
      await weight.addWeight(WeightDraft(
        weight: 42.5,
        date: DateTime(now.year - 1, 12, 1).toIso8601String(),
      ));
    });
    await tester.pumpAndSettle();
    final dashboardScrollable = find
        .descendant(
          of: find.byType(DashboardPage),
          matching: find.byType(Scrollable),
        )
        .first;
    final scroll = tester.state<ScrollableState>(dashboardScrollable).position;
    await tester.drag(dashboardScrollable, const Offset(0, -190));
    await tester.pumpAndSettle();
    expect(scroll.pixels, greaterThan(0));
    final oldOffset = scroll.pixels;
    await tester.tap(find.byKey(const ValueKey('bottom-tab-2')));
    await tester.pumpAndSettle();
    expect(_index(tester), 2);
    // The actual trend may default to a period containing a newer event.
    // Select all time explicitly so the seeded weight records form a real
    // chart independent of the clock and demo seed's other categories.
    await tester.tap(find.byTooltip('选择时间范围'));
    await tester.pumpAndSettle();
    await tester.tap(find.ancestor(
      of: find.text('全部时间'),
      matching: find.byWidgetPredicate((widget) => widget is PopupMenuItem),
    ));
    await tester.pumpAndSettle();
    final chart = find.byType(LineChart);
    final insightsScrollable = find
        .descendant(
          of: find.byType(InsightsPlaceholder),
          matching: find.byType(Scrollable),
        )
        .first;
    final trend = find.byType(InsightTrendCard);
    await tester.scrollUntilVisible(trend, 120, scrollable: insightsScrollable);
    expect(
      tester.widget<InsightTrendCard>(trend).points.length,
      greaterThanOrEqualTo(2),
      reason: 'Actual demo trend should contain the stored weights',
    );
    await tester.scrollUntilVisible(chart, 120, scrollable: insightsScrollable);
    expect(chart, findsWidgets);
    await tester.ensureVisible(chart.first);
    await tester.pumpAndSettle();
    final r = tester.getRect(chart.first);
    await tester.timedDragFrom(
      Offset(r.left + r.width * .72, r.center.dy),
      Offset(-r.width * .45, 0),
      const Duration(milliseconds: 500),
    );
    await tester.pumpAndSettle();
    expect(_index(tester), 2, reason: 'The chart owns its scrub gesture');
    // The lazy ListView may have removed its scrolled-off controls.
    tester.state<ScrollableState>(insightsScrollable).position.jumpTo(0);
    await tester.pumpAndSettle();
    final selected = tester.widget<Semantics>(
        find.byKey(const ValueKey('insights-filter-weight')));
    expect(selected.properties.selected, isTrue,
        reason: 'The chart does not switch child tabs either');
    await tester.tap(find.byKey(const ValueKey('bottom-tab-0')));
    await tester.pumpAndSettle();
    expect(scroll.pixels, closeTo(oldOffset, .5));
    final shortcut = find.byKey(const ValueKey('dashboard-lesson-shortcut'));
    await tester.ensureVisible(shortcut);
    await tester.tap(shortcut);
    await tester.pumpAndSettle();
    expect(find.byType(OnlineLessonsPage), findsOneWidget);
    expect(find.byType(HayPetBottomBar), findsNothing);
    expect(find.byKey(const ValueKey('lesson-route-back')), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(OnlineLessonsPage), findsNothing);
    expect(_index(tester), 0);
    await tester.tap(find.byKey(const ValueKey('bottom-add-record')));
    await tester.pumpAndSettle();
    expect(find.byType(RecordFormDialog), findsOneWidget);
    expect(_index(tester), 0);
    expect(tester.takeException(), isNull);
  });
}
