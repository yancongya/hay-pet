import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:haypet_mobile/theme/theme.dart';
import 'package:haypet_mobile/theme/appearance.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/models/weight_record.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/services/media_access_service.dart';
import 'package:haypet_mobile/services/media_use.dart';
import 'package:haypet_mobile/widgets/record/image_upload_widget.dart';

import 'record_form_dialog_contract_test.dart' show pumpComposer, tapKeys;

Future<void> _captureSlide(WidgetTester tester, String name) async {
  if (kIsWeb) return;
  final output = Platform.environment['HAYPET_RECORD_SLIDE_QA_DIR'];
  if (output == null) return;
  final view = tester.binding.renderViews.single;
  final layer = view.debugLayer! as OffsetLayer;
  await tester.runAsync(() async {
    final image = await layer.toImage(Offset.zero & view.size);
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await Directory(output).create(recursive: true);
      await File('$output/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  });
}

ThemeData _slideTheme(Brightness brightness) {
  var theme =
      brightness == Brightness.dark ? HayPetTheme.dark : HayPetTheme.light;
  if (!kIsWeb && Platform.environment['HAYPET_RECORD_SLIDE_QA_FONT'] != null) {
    theme = theme.copyWith(
        textTheme: theme.textTheme.apply(fontFamily: 'Noto Sans SC'));
  }
  return theme;
}

Finder _tab(String name) => find.byKey(ValueKey('record-tab-$name'));
Finder get _header => find.byKey(const ValueKey('record-tab-swipe-header'));
Finder get _body => find.byKey(const ValueKey('record-tab-swipe-body'));

void _expectTab(WidgetTester tester, String name) {
  for (final id in ['weight', 'expense', 'event']) {
    final node = find.descendant(
      of: _tab(id),
      matching: find.byWidgetPredicate((widget) =>
          widget is Semantics && widget.properties.selected != null),
    );
    expect(
        tester.widget<Semantics>(node.first).properties.selected, id == name);
  }
}

double _translation(WidgetTester tester,
        [String key = 'record-swipe-content']) =>
    tester
        .widget<Transform>(find.byKey(ValueKey(key)))
        .transform
        .getTranslation()
        .x;

Future<void> _swipe(WidgetTester tester, Finder target, double dx) async {
  await tester.drag(target, Offset(dx, 0));
  await tester.pumpAndSettle();
}

Future<void> _openExpense(WidgetTester tester) async {
  await tester.tap(find.text('食物'));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    if (kIsWeb || Platform.environment['HAYPET_RECORD_SLIDE_QA_DIR'] == null) {
      return;
    }
    for (final item in const [
      ('HAYPET_RECORD_SLIDE_QA_FONT', 'Noto Sans SC'),
      ('HAYPET_RECORD_SLIDE_QA_MATERIAL_FONT', 'MaterialIcons'),
      (
        'HAYPET_RECORD_SLIDE_QA_LUCIDE_FONT',
        'packages/lucide_icons_flutter/Lucide'
      ),
    ]) {
      final path = Platform.environment[item.$1];
      if (path == null) continue;
      final loader = FontLoader(item.$2);
      loader.addFont(File(path).readAsBytes().then(ByteData.sublistView));
      await loader.load();
    }
  });
  testWidgets(
      'slide override also moves the real record editor when system animation is off',
      (tester) async {
    tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(
        tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pumpComposer(tester,
        reduceMotion: true,
        theme: HayPetTheme.forBrightness(Brightness.light,
            appearance:
                const HayPetAppearance(tabMotion: HayPetTabMotion.slide)));
    final rect = tester.getRect(_body);
    final gesture =
        await tester.startGesture(Offset(rect.center.dx, rect.top + 35));
    await gesture.moveBy(const Offset(-110, 0));
    await tester.pump();
    expect(_translation(tester), closeTo(-110, 1));
    await gesture.moveBy(const Offset(-80, 0));
    await tester.pump();
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    expect(_translation(tester), isNot(0));
    await tester.pumpAndSettle();
    _expectTab(tester, 'expense');
    expect(tester.takeException(), isNull);
  });
  testWidgets(
      'horizontal body drag previews movement, cancel restores, commit changes one tab',
      (tester) async {
    await pumpComposer(tester, theme: _slideTheme(Brightness.light));
    _expectTab(tester, 'weight');
    final rect = tester.getRect(_body);
    final start = Offset(rect.center.dx, rect.top + 35);
    final gesture = await tester.startGesture(start);
    await gesture.moveBy(const Offset(-110, 0));
    await tester.pump();
    expect(_translation(tester), closeTo(-110, 1));
    final headerRect = tester.getRect(_header);
    final indicator = find.byKey(const ValueKey('record-tab-indicator'));
    expect(tester.getTopLeft(indicator).dx,
        closeTo(headerRect.left + headerRect.width / 3 * 110 / rect.width, 1));
    await _captureSlide(tester, 'drag-110-light');
    final snapshot = find.byKey(const ValueKey('record-swipe-snapshot'));
    expect(snapshot, findsOneWidget);
    expect(tester.widget<RawImage>(snapshot).image, isNotNull);
    expect(_translation(tester, 'record-swipe-incoming'),
        closeTo(rect.width - 110, 1));
    // The outgoing weight is pixels, not a second controller/media form.
    expect(find.byType(ImageUploadWidget), findsNothing);
    _expectTab(tester, 'weight');
    await gesture.moveBy(const Offset(-80, 0));
    await tester.pump();
    expect(_translation(tester), closeTo(-190, 1));
    await _captureSlide(tester, 'drag-190-light');
    expect(_translation(tester, 'record-swipe-incoming'),
        closeTo(rect.width - 190, 1));
    await gesture.cancel();
    await tester.pumpAndSettle();
    expect(_translation(tester), 0);
    _expectTab(tester, 'weight');

    await tester.dragFrom(start, const Offset(-150, 0));
    await tester.pumpAndSettle();
    _expectTab(tester, 'expense');
    await _swipe(tester, _body, -140);
    _expectTab(tester, 'event');
    await _swipe(tester, _header, -120);
    _expectTab(
      tester,
      'event',
    );
    await _swipe(tester, _header, 120);
    _expectTab(tester, 'expense');
    await _swipe(tester, _header, 120);
    _expectTab(tester, 'weight');
    await _swipe(tester, _header, 120);
    _expectTab(tester, 'weight');
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'tap transitions render a continuous full-width seam in both directions',
      (tester) async {
    await pumpComposer(tester, theme: _slideTheme(Brightness.dark));
    final width = tester.getSize(_body).width;
    await tester.tap(_tab('event'));
    await tester.pump();
    expect(_translation(tester), closeTo(0, 1));
    expect(_translation(tester, 'record-swipe-incoming'), closeTo(width, 1));
    _expectTab(tester, 'weight');
    await tester.pump(const Duration(milliseconds: 90));
    final x = _translation(tester);
    await _captureSlide(tester, 'tap-forward-dark');
    expect(x, lessThan(-width * .3));
    expect(x, greaterThan(-width));
    expect(
        _translation(tester, 'record-swipe-incoming'), closeTo(x + width, 1));
    await tester.pumpAndSettle();
    _expectTab(tester, 'event');
    expect(_translation(tester), 0);
    expect(find.byKey(const ValueKey('record-swipe-snapshot')), findsNothing);
    await tester.tap(_tab('weight'));
    await tester.pump();
    expect(_translation(tester, 'record-swipe-incoming'), closeTo(-width, 1));
    await tester.pump(const Duration(milliseconds: 90));
    final returnX = _translation(tester);
    await _captureSlide(tester, 'tap-back-dark');
    expect(returnX, greaterThan(width * .3));
    expect(returnX, lessThan(width));
    expect(_translation(tester, 'record-swipe-incoming'),
        closeTo(returnX - width, 1));
    expect(find.byType(ImageUploadWidget), findsOneWidget);
    await tester.pumpAndSettle();
    _expectTab(tester, 'weight');
    expect(tester.takeException(), isNull);
  });

  testWidgets('cancel/reverse retains one draft lease and source scroll',
      (tester) async {
    var acquisitions = 0;
    var releases = 0;
    final media = MediaAccessService(
      client: ApiClient(baseUrl: 'https://example.test/api/v1'),
      isCurrentSession: () => true,
      localUseFactory: (kind, {sources = const []}) async {
        if (kind == MediaUseKind.draft) acquisitions++;
        return MediaUse(release: () async {
          if (kind == MediaUseKind.draft) releases++;
        });
      },
    );
    addTearDown(media.dispose);
    await pumpComposer(tester, media: media);
    tester.view.physicalSize = const Size(320, 720);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    await tester.tap(_tab('event'));
    await tester.pumpAndSettle();
    final list =
        find.descendant(of: _body, matching: find.byType(Scrollable)).first;
    await tester.drag(list, const Offset(0, -200));
    await tester.pumpAndSettle();
    final sourceOffset = tester.state<ScrollableState>(list).position.pixels;
    expect(sourceOffset, greaterThan(0));
    final gesture = await tester.startGesture(tester.getCenter(_header));
    await gesture.moveBy(const Offset(155, 0));
    await tester.pump();
    expect(_translation(tester), closeTo(155, 1));
    await gesture.moveBy(const Offset(-290, 0));
    await tester.pump();
    // Final tab has no next page: boundary resistance, no wrapping.
    expect(_translation(tester), greaterThan(-60));
    expect(find.byKey(const ValueKey('record-swipe-incoming')), findsNothing);
    await gesture.cancel();
    await tester.pumpAndSettle();
    _expectTab(tester, 'event');
    expect(tester.state<ScrollableState>(list).position.pixels,
        closeTo(sourceOffset, 1));
    expect(acquisitions, 1);
    expect(releases, 0);
    await _swipe(tester, _header, 150);
    await _swipe(tester, _header, 150);
    _expectTab(tester, 'weight');
    expect(find.byType(ImageUploadWidget), findsOneWidget);
    expect(acquisitions, 1);
    expect(releases, 0);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    expect(releases, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'tap and swipe use the same draft; weight and amount remain distinct',
      (tester) async {
    await pumpComposer(tester);
    await tapKeys(tester, ['4', '2']);
    expect(find.text('42g'), findsOneWidget);
    final weightNote = find.byType(TextField).first;
    await tester.enterText(weightNote, 'Shared draft');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await _swipe(tester, _header, -120);
    _expectTab(tester, 'expense');
    await _openExpense(tester);
    expect(find.text('Shared draft'), findsOneWidget);
    await tapKeys(tester, ['7', '5']);
    expect(find.text('¥ 75'), findsOneWidget);
    await _swipe(tester, _header, -120);
    _expectTab(tester, 'event');
    await _swipe(tester, _header, 120);
    _expectTab(tester, 'expense');
    await _openExpense(tester);
    expect(find.text('¥ 75'), findsOneWidget);
    expect(find.text('Shared draft'), findsOneWidget);
    await tester.tap(_tab('weight'));
    await tester.pumpAndSettle();
    _expectTab(tester, 'weight');
    expect(find.text('42g'), findsOneWidget);
    expect(find.text('Shared draft'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'editable input, attachments, date and edges do not start page swipe',
      (tester) async {
    await pumpComposer(tester);
    final protected = [
      find.byType(TextField).first,
      find.byType(ImageUploadWidget),
      find.byKey(const ValueKey('record-date-time-picker')),
      find.byKey(const ValueKey('record-keypad-date-time-picker')),
    ];
    for (final target in protected) {
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await _swipe(tester, target, -110);
      _expectTab(tester, 'weight');
    }
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    final rect = tester.getRect(_body);
    await tester.dragFrom(
        Offset(rect.right - 4, rect.top + 35), const Offset(-140, 0));
    await tester.pumpAndSettle();
    _expectTab(tester, 'weight');
    await _swipe(tester, _header, -120);
    _expectTab(tester, 'expense');
    await tester.dragFrom(
        Offset(rect.left + 4, rect.top + 35), const Offset(140, 0));
    await tester.pumpAndSettle();
    _expectTab(tester, 'expense');
    expect(tester.takeException(), isNull);
  });

  testWidgets('reselect current expense closes detail without a tab animation',
      (tester) async {
    await pumpComposer(tester);
    await tester.tap(_tab('expense'));
    await tester.pumpAndSettle();
    await _openExpense(tester);
    expect(find.byTooltip('返回分类'), findsOneWidget);
    await tester.tap(_tab('expense'));
    await tester.pumpAndSettle();
    _expectTab(tester, 'expense');
    expect(find.byTooltip('返回分类'), findsNothing);
    expect(find.byKey(const ValueKey('record-swipe-snapshot')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('editing lock prevents both header and page swipes',
      (tester) async {
    await pumpComposer(
      tester,
      record: WeightRecord(
        id: 'fixture-weight',
        petId: 'fixture-pet',
        weight: 43,
        date: '2026-11-06T10:00:00',
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      ),
    );
    await _swipe(tester, _header, -140);
    final rect = tester.getRect(_body);
    await tester.dragFrom(
        Offset(rect.center.dx, rect.top + 30), const Offset(-140, 0));
    await tester.pumpAndSettle();
    _expectTab(tester, 'weight');
    expect(find.textContaining('43'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'busy attachment prevents swipe; releases back to normal afterward',
      (tester) async {
    await pumpComposer(tester);
    final upload =
        tester.widget<ImageUploadWidget>(find.byType(ImageUploadWidget));
    upload.onBusyChanged!(true);
    await tester.pump();
    await tester.drag(_header, const Offset(-140, 0));
    await tester.pump(const Duration(milliseconds: 500));
    _expectTab(tester, 'weight');
    upload.onBusyChanged!(false);
    await tester.pumpAndSettle();
    await _swipe(tester, _header, -140);
    _expectTab(tester, 'expense');
    expect(tester.takeException(), isNull);
  });

  testWidgets('320dp 2x header and vertical category scroll remain usable',
      (tester) async {
    await pumpComposer(tester);
    tester.view.physicalSize = const Size(320, 720);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    expect(find.text('体重').hitTestable(), findsOneWidget);
    expect(find.text('花费').hitTestable(), findsOneWidget);
    expect(find.text('事件').hitTestable(), findsOneWidget);
    await _swipe(tester, _header, -100);
    await _swipe(tester, _header, -100);
    _expectTab(tester, 'event');
    await tester.tap(find.text('打卡任务'));
    await tester.pumpAndSettle();
    final list =
        find.descendant(of: _body, matching: find.byType(Scrollable)).first;
    final position = tester.state<ScrollableState>(list).position;
    expect(position.maxScrollExtent, greaterThan(0));
    final before = position.pixels;
    await tester.drag(list, const Offset(0, -160));
    await tester.pumpAndSettle();
    expect(position.pixels, greaterThan(before));
    _expectTab(tester, 'event');
    expect(tester.takeException(), isNull);
  });
}
