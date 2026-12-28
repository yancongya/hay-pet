import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/models/pet.dart';
import 'package:haypet_mobile/providers/pet_providers.dart';
import 'package:haypet_mobile/providers/unified_records_provider.dart';
import 'package:haypet_mobile/repositories/in_memory_pet_repository.dart';
import 'package:haypet_mobile/screens/details_screen.dart';
import 'package:haypet_mobile/utils/record_projection.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _monthLabel(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}';

Finder _toolbarLabel(String label) => find.descendant(
      of: find.byWidgetPredicate(
          (widget) => widget is PopupMenuButton && widget.tooltip == '选择时间范围'),
      matching: find.text(label),
    );

UnifiedRecord _record(String title, DateTime date) => UnifiedRecord(
      id: title,
      type: 'weight',
      date: date,
      title: title,
      subtitle: 'Fixture only',
      trailing: '45',
      icon: Icons.monitor_weight_outlined,
      iconColor: Colors.green,
      titleColor: Colors.green,
      raw: Object(),
    );

Future<void> _mount(WidgetTester tester, List<UnifiedRecord> records) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(390, 600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final repo = InMemoryPetRepository();
  await repo.createPet(const PetDraft(name: 'Details period QA', type: 'cat'));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        petRepositoryProvider.overrideWithValue(repo),
        unifiedRecordsProvider.overrideWithValue(records),
      ],
      child: MaterialApp(
        home: Scaffold(body: DetailsScreen(onAddWeight: () {})),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  final now = DateTime.now();
  final current = DateTime(now.year, now.month);
  final previous = DateTime(now.year, now.month - 1);
  final gap = DateTime(now.year, now.month - 2);
  final older = DateTime(now.year, now.month - 3);
  final records = [
    for (var day = 28; day > 0; day--)
      _record('current-$day', DateTime(current.year, current.month, day)),
    _record('previous-anchor', DateTime(previous.year, previous.month, 28)),
    for (var day = 27; day > 0; day--)
      _record('previous-$day', DateTime(previous.year, previous.month, day)),
    _record('older-anchor', DateTime(older.year, older.month, 28)),
    ...List.generate(
      6,
      (i) => _record('older-$i', DateTime(older.year, older.month, 27 - i)),
    ),
  ];

  testWidgets('previous period reaches a lazy offscreen populated month',
      (tester) async {
    await _mount(tester, records);
    expect(_toolbarLabel(_monthLabel(current)), findsOneWidget);
    expect(find.text('previous-anchor'), findsNothing,
        reason: 'The previous period must start outside the lazy viewport.');
    await tester.tap(find.byTooltip('上一个周期'));
    await tester.pumpAndSettle();
    expect(_toolbarLabel(_monthLabel(previous)), findsOneWidget);
    expect(find.text('previous-anchor').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('rapid period navigation and an empty gap preserve selection',
      (tester) async {
    await _mount(tester, records);
    final prev = find.byTooltip('上一个周期');
    final next = find.byTooltip('下一个周期');
    await tester.tap(prev);
    await tester.tap(prev);
    await tester.pumpAndSettle();
    expect(_toolbarLabel(_monthLabel(gap)), findsOneWidget);
    expect(find.text('该周期暂无记录'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(_toolbarLabel(_monthLabel(gap)), findsOneWidget);
    await tester.tap(prev);
    await tester.pumpAndSettle();
    expect(_toolbarLabel(_monthLabel(older)), findsOneWidget);
    expect(find.text('older-anchor').hitTestable(), findsOneWidget);
    await tester.tap(next);
    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(_toolbarLabel(_monthLabel(previous)), findsOneWidget);
    expect(find.text('previous-anchor').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'continuous lazy timeline scroll changes focus in both directions',
      (tester) async {
    await _mount(tester, records);
    await tester.tap(find.byTooltip('上一个周期'));
    await tester.pumpAndSettle();
    expect(find.text('previous-anchor').hitTestable(), findsOneWidget);
    final timeline = find.byType(CustomScrollView);
    expect(timeline, findsOneWidget);
    expect(
        find
            .byWidgetPredicate(
              (widget) => widget.runtimeType.toString() == '_RecordGroup',
              skipOffstage: false,
            )
            .evaluate()
            .length,
        lessThan(20),
        reason: 'Only mounted/cached historical groups may be built.');

    // The center split must still expose dates newer than the selected month.
    await tester.timedDrag(
        timeline, const Offset(0, 360), const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(_toolbarLabel(_monthLabel(current)), findsOneWidget);

    // Reversing the manual scroll crosses the same month boundary again.
    await tester.timedDrag(
        timeline, const Offset(0, -560), const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(_toolbarLabel(_monthLabel(previous)), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('year and quarter selectors use exact records and empty periods',
      (tester) async {
    final lastYear = DateTime(current.year - 1, 12, 28);
    final yearly = [
      ...records.where((r) => r.date.year == current.year),
      _record('last-year-anchor', lastYear),
    ];
    await _mount(tester, yearly);

    Future<void> selectRange(String label) async {
      await tester.tap(find.byTooltip('选择时间范围'));
      await tester.pumpAndSettle();
      await tester.tap(find.ancestor(
        of: find.text(label),
        matching: find.byWidgetPredicate((widget) => widget is PopupMenuItem),
      ));
      await tester.pumpAndSettle();
    }

    await selectRange('年');
    expect(_toolbarLabel('${current.year}'), findsOneWidget);
    await tester.tap(find.byTooltip('上一个周期'));
    await tester.pumpAndSettle();
    expect(_toolbarLabel('${lastYear.year}'), findsOneWidget);
    expect(find.text('last-year-anchor').hitTestable(), findsOneWidget);

    await selectRange('季');
    final selected = DateTime(lastYear.year, current.month);
    final quarter = ((selected.month - 1) ~/ 3) + 1;
    expect(_toolbarLabel('${selected.year} Q$quarter'), findsOneWidget);
    // Even if the chosen quarter has no records, its label must not migrate.
    if (quarter != 4) expect(find.text('该周期暂无记录'), findsOneWidget);
    await tester.tap(find.byTooltip('下一个周期'));
    await tester.pumpAndSettle();
    final nextQuarter = DateTime(selected.year, selected.month + 3);
    expect(
      _toolbarLabel(
          '${nextQuarter.year} Q${((nextQuarter.month - 1) ~/ 3) + 1}'),
      findsOneWidget,
    );
    await selectRange('全部时间');
    expect(_toolbarLabel('全部'), findsOneWidget);
    expect(
        tester
            .widget<IconButton>(
                find.widgetWithIcon(IconButton, Icons.chevron_left))
            .onPressed,
        isNull);
    expect(find.text('current-28').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
