import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/models/expense_record.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/providers/media_access_provider.dart';
import 'package:haypet_mobile/screens/reports/report_print_dialog.dart';
import 'package:haypet_mobile/screens/reports/annual_report_story_screen.dart';
import 'package:haypet_mobile/utils/insights_metrics.dart';
import 'package:haypet_mobile/utils/weight_units.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'support/media_access_fixture.dart';
import 'support/specialized_ui_fixture.dart';

void main() {
  setUpAll(loadSpecializedQaFonts);
  for (final brightness in Brightness.values) {
    for (final (width, scale) in [(390.0, 1.0), (320.0, 2.0)]) {
      testWidgets('annual story outer navigation at $brightness $width $scale',
          (tester) async {
        tester.view.physicalSize = Size(width, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final media = testMediaAccess();
        addTearDown(media.dispose);
        await tester.pumpWidget(ProviderScope(
            overrides: [mediaAccessProvider.overrideWithValue(media)],
            child: specialQaApp(
                AnnualReportStoryScreen(
                    pet: _pet, metrics: _metrics, year: 2026),
                brightness,
                scale: scale,
                reduceMotion: true)));
        await tester.pumpAndSettle();
        final next = find.byTooltip('下一页');
        expect(next.hitTestable(), findsOneWidget);
        expect(tester.getSize(next).height, greaterThanOrEqualTo(48));
        await captureSpecializedQa(
            tester, 'annual-story-$brightness-$width-$scale');
        await tester.tap(next);
        await tester.pumpAndSettle();
        expect(find.text('小脚印总览'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
      testWidgets(
          'report outer actions and fixed paper at $brightness $width $scale',
          (tester) async {
        tester.view.physicalSize = Size(width, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final media = testMediaAccess();
        addTearDown(media.dispose);
        await tester.pumpWidget(ProviderScope(
            overrides: [mediaAccessProvider.overrideWithValue(media)],
            child: specialQaApp(
                ReportPrintDialog(
                    kind: FlutterReportKind.weight,
                    pet: _pet,
                    metrics: _metrics,
                    year: 2026),
                brightness,
                scale: scale,
                reduceMotion: true)));
        await tester.pumpAndSettle();
        expect(find.text('下载图片').hitTestable(), findsOneWidget);
        expect(find.text('系统分享').hitTestable(), findsOneWidget);
        expect(
            tester.getSize(find.byKey(const ValueKey('report-export-artwork'))),
            const Size(372, 820));
        final close = find.byTooltip('关闭报告预览');
        expect(tester.getSize(close).height, greaterThanOrEqualTo(48));
        await captureSpecializedQa(
            tester, 'report-preview-$brightness-$width-$scale');
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('narrow preview contains the full fixed-size report artwork',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 882));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final media = testMediaAccess();
    addTearDown(media.dispose);
    await tester.pumpWidget(ProviderScope(
      overrides: [mediaAccessProvider.overrideWithValue(media)],
      child: MaterialApp(
        home: ReportPrintDialog(
          kind: FlutterReportKind.weight,
          pet: _pet,
          metrics: _metrics,
          year: 2026,
        ),
      ),
    ));
    for (var i = 0; i < 42; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final artwork = find.byKey(const ValueKey('report-export-artwork'));
    expect(artwork, findsOneWidget);
    expect(tester.getSize(artwork), const Size(372, 820));
    final visibleArtwork = tester.getRect(artwork);
    expect(visibleArtwork.left, greaterThanOrEqualTo(0));
    expect(visibleArtwork.right, lessThanOrEqualTo(320));
    expect(find.text('下载图片').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'reduced motion makes the report immediately available at large text',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 882));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final media = testMediaAccess();
    addTearDown(media.dispose);
    await tester.pumpWidget(ProviderScope(
      overrides: [mediaAccessProvider.overrideWithValue(media)],
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: true,
            textScaler: const TextScaler.linear(2),
          ),
          child: child!,
        ),
        home: ReportPrintDialog(
          kind: FlutterReportKind.weight,
          pet: _pet,
          metrics: _metrics,
          year: 2026,
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('下载图片').hitTestable(), findsOneWidget);
    final artwork = find.byKey(const ValueKey('report-export-artwork'));
    expect(tester.getSize(artwork), const Size(372, 820));
    expect(tester.getRect(artwork).right, lessThanOrEqualTo(320));
    expect(tester.takeException(), isNull);
  });

  testWidgets('renders annual and insight print reports', (tester) async {
    for (final scenario in _scenarios) {
      final flutterErrors = <FlutterErrorDetails>[];
      final previousOnError = FlutterError.onError;
      FlutterError.onError = flutterErrors.add;
      final media = testMediaAccess();
      addTearDown(media.dispose);

      await tester.pumpWidget(
        ProviderScope(
            overrides: [mediaAccessProvider.overrideWithValue(media)],
            child: MaterialApp(
              home: Scaffold(
                body: ReportPrintDialog(
                  kind: scenario.kind,
                  pet: _pet,
                  metrics: _metrics,
                  year: 2026,
                  annualTitle: scenario.annualTitle,
                  annualPhotoCount: scenario.annualPhotoCount,
                ),
              ),
            )),
      );

      for (var i = 0; i < 42; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      FlutterError.onError = previousOnError;

      expect(find.text(scenario.expectedText), findsOneWidget);
      if (scenario.kind == FlutterReportKind.event) {
        expect(find.text('暂无可靠统计'), findsOneWidget);
        expect(find.text('完成率 暂无可靠统计'), findsOneWidget);
      }
      if (scenario.annualPhotoCount > 0) {
        expect(find.text('${scenario.annualPhotoCount}'), findsOneWidget);
      }
      expect(find.text('下载图片'), findsOneWidget);
      expect(find.text('系统分享'), findsOneWidget);
      final qrCodes = tester.widgetList<QrImageView>(find.byType(QrImageView));
      expect(qrCodes, isNotEmpty);
      expect(
        qrCodes.every(
          (qr) => qr.semanticsLabel.startsWith('报告二维码：haypet://'),
        ),
        isTrue,
        reason: '${scenario.kind.name} must encode a real HeyPet deep link',
      );
      expect(
        flutterErrors.where(
          (error) => error.exceptionAsString().contains('overflowed by'),
        ),
        isEmpty,
        reason: '${scenario.kind.name} poster should not paint overflow bars',
      );

      FlutterError.onError = flutterErrors.add;
      await tester.dragFrom(const Offset(400, 450), const Offset(0, -360));
      for (var i = 0; i < 42; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      FlutterError.onError = previousOnError;
      expect(
        flutterErrors.where(
          (error) => error.exceptionAsString().contains('overflowed by'),
        ),
        isEmpty,
        reason: '${scenario.kind.name} reverse animation should not overflow',
      );
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('account switch removes an old report and its export controls',
      (tester) async {
    final a = testMediaAccess();
    final b = testMediaAccess();
    addTearDown(a.dispose);
    addTearDown(b.dispose);
    final selected = StateProvider((_) => a);
    final container = ProviderContainer(overrides: [
      mediaAccessProvider.overrideWith((ref) => ref.watch(selected)),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
            home: ReportPrintDialog(
                kind: FlutterReportKind.annual,
                pet: _pet,
                metrics: _metrics,
                year: 2026))));
    await tester.pump(const Duration(seconds: 4));
    a.dispose();
    container.read(selected.notifier).state = b;
    await tester.pump();
    expect(find.text('账号状态已变更，请重新打开报告'), findsOneWidget);
    expect(find.text('下载图片'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}

const _scenarios = [
  _ReportScenario(
    FlutterReportKind.annual,
    '鸟粮补给官',
    annualTitle: '鸟粮补给官',
    annualPhotoCount: 7,
  ),
  _ReportScenario(FlutterReportKind.weight, '健康区间观察'),
  _ReportScenario(FlutterReportKind.expense, '本期照顾投入 500 元'),
  _ReportScenario(FlutterReportKind.event, '2026 小绿 的事件笔记'),
];

class _ReportScenario {
  const _ReportScenario(
    this.kind,
    this.expectedText, {
    this.annualTitle,
    this.annualPhotoCount = 0,
  });

  final FlutterReportKind kind;
  final String expectedText;
  final String? annualTitle;
  final int annualPhotoCount;
}

final _pet = Pet(
  id: 'pet-1',
  name: '小绿',
  type: 'parrot',
  species: 'budgerigar',
  color: 'green',
  gender: 'male',
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

final _metrics = InsightMetrics(
  period: InsightPeriod(
    scope: InsightScope.year,
    focusDate: DateTime(2026),
    start: DateTime(2026),
    end: DateTime(2027),
    label: '2026',
  ),
  weight: const WeightInsightMetrics(
    records: [],
    latest: 43,
    max: 44,
    min: 42,
    average: 43,
    change: 1,
    trend: [
      InsightTrendPoint(label: '1月', value: 42),
      InsightTrendPoint(label: '2月', value: 42.6),
      InsightTrendPoint(label: '3月', value: 43),
    ],
    unit: WeightUnit.gram,
  ),
  expense: ExpenseInsightMetrics(
    records: [
      ExpenseRecord(
        id: 'expense-1',
        petId: 'pet-1',
        amount: 500,
        category: 'supplies',
        date: '2026-01-01',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      ),
    ],
    total: 500,
    dailyAverage: 2,
    transactionAverage: 100,
    categoryRanking: const [
      InsightRankItem(label: '笼子/鸟舍', value: 270, percent: 0.54),
      InsightRankItem(label: '鸟粮', value: 95, percent: 0.19),
      InsightRankItem(label: '医疗', value: 80, percent: 0.16),
    ],
    trend: const [
      InsightTrendPoint(label: '1月', value: 120),
      InsightTrendPoint(label: '2月', value: 180),
      InsightTrendPoint(label: '3月', value: 200),
    ],
  ),
  event: const EventInsightMetrics(
    records: [],
    typeRanking: [
      InsightRankItem(label: '洗澡', value: 4, percent: 0.5),
      InsightRankItem(label: '体检', value: 1, percent: 0.125),
      InsightRankItem(label: '剪羽', value: 1, percent: 0.125),
    ],
    taskCount: 2,
    totalCheckins: 17,
    averageStreak: 5,
    completionRate: null,
    commonEventHits: ['洗澡', '体检'],
    trend: [
      InsightTrendPoint(label: '1月', value: 2),
      InsightTrendPoint(label: '2月', value: 4),
    ],
  ),
  totalRecords: 156,
  activeDays: 89,
);
