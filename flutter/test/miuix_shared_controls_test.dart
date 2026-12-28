import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/theme/theme.dart';
import 'package:haypet_mobile/theme/appearance.dart';

void main() {
  double contrast(Color a, Color b) {
    final x = a.computeLuminance();
    final y = b.computeLuminance();
    return x > y ? (x + .05) / (y + .05) : (y + .05) / (x + .05);
  }

  for (final brightness in Brightness.values) {
    for (final accent in HayPetAccent.values) {
      test('borderless switch contrast and disabled state $brightness $accent',
          () {
        final theme = HayPetTheme.forBrightness(brightness,
            appearance: HayPetAppearance(accent: accent));
        final sw = theme.switchTheme;
        for (final states in <Set<WidgetState>>[
          {},
          {WidgetState.selected},
        ]) {
          final track = sw.trackColor!.resolve(states)!;
          final thumb = sw.thumbColor!.resolve(states)!;
          expect(contrast(thumb, track), greaterThanOrEqualTo(3));
          expect(sw.trackOutlineColor!.resolve(states), Colors.transparent);
        }
        expect(sw.trackColor!.resolve({WidgetState.disabled}),
            isNot(sw.trackColor!.resolve({})));
        expect(sw.materialTapTargetSize, MaterialTapTargetSize.padded);
      });
    }
  }
  for (final dark in [false, true]) {
    final theme = dark ? HayPetTheme.dark : HayPetTheme.light;
    final scheme = theme.colorScheme;
    test('shared selection, menus and pickers use semantic surface roles $dark',
        () {
      const selected = {WidgetState.selected};
      expect(theme.checkboxTheme.fillColor!.resolve(selected), scheme.primary);
      expect(
          theme.checkboxTheme.checkColor!.resolve(selected), scheme.onPrimary);
      expect(theme.radioTheme.fillColor!.resolve(selected), scheme.primary);
      expect(
          theme.segmentedButtonTheme.style!.backgroundColor!.resolve(selected),
          scheme.primaryContainer);
      expect(
          theme.segmentedButtonTheme.style!.foregroundColor!.resolve(selected),
          scheme.onPrimaryContainer);
      expect(theme.popupMenuTheme.color, scheme.surface);
      expect(theme.datePickerTheme.backgroundColor, scheme.surface);
      expect(theme.datePickerTheme.dayBackgroundColor!.resolve(selected),
          scheme.primary);
      expect(theme.datePickerTheme.dayForegroundColor!.resolve(selected),
          scheme.onPrimary);
      expect(theme.timePickerTheme.backgroundColor, scheme.surface);
      expect(theme.timePickerTheme.dialHandColor, scheme.primary);
      expect(
          (theme.timePickerTheme.hourMinuteColor! as WidgetStateColor)
              .resolve(selected),
          scheme.primaryContainer);
    });

    for (final (width, scale) in [(390.0, 1.0), (320.0, 2.0)]) {
      testWidgets(
          'selection controls and date/time dialogs remain interactive $dark $width $scale',
          (tester) async {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        var value = 'a';
        var checked = false;
        String? action;
        DateTime? date;
        TimeOfDay? time;
        await tester.pumpWidget(MaterialApp(
          theme: theme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: Scaffold(
              body: StatefulBuilder(
                  builder: (context, setState) => SingleChildScrollView(
                          child: Column(
                        children: [
                          SegmentedButton<String>(
                            segments: const [
                              ButtonSegment(value: 'a', label: Text('A')),
                              ButtonSegment(value: 'b', label: Text('B')),
                            ],
                            selected: {value},
                            onSelectionChanged: (selection) =>
                                setState(() => value = selection.single),
                          ),
                          SwitchListTile(
                            title: const Text('Switch'),
                            value: checked,
                            onChanged: (v) => setState(() => checked = v),
                          ),
                          CheckboxListTile(
                              title: const Text('Checkbox'),
                              value: checked,
                              onChanged: (v) => setState(() => checked = v!)),
                          PopupMenuButton<String>(
                            tooltip: 'More',
                            onSelected: (v) => action = v,
                            itemBuilder: (_) => const [
                              PopupMenuItem(value: 'one', child: Text('Action'))
                            ],
                          ),
                          FilledButton(
                            onPressed: () async => date = await showDatePicker(
                                context: context,
                                initialDate: DateTime(2026, 12, 28),
                                firstDate: DateTime(2020),
                                lastDate: DateTime(2030)),
                            child: const Text('Date'),
                          ),
                          FilledButton(
                            onPressed: () async => time = await showTimePicker(
                                context: context,
                                initialTime:
                                    const TimeOfDay(hour: 14, minute: 30)),
                            child: const Text('Time'),
                          ),
                        ],
                      )))),
        ));
        await tester.pumpAndSettle();
        await tester.tap(find.text('B'));
        await tester.pumpAndSettle();
        expect(value, 'b');
        await tester.tap(find.byType(Checkbox));
        await tester.pumpAndSettle();
        expect(checked, true);
        final toggle = find.byType(Switch);
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        expect(checked, false);
        // SwitchListTile owns the complete accessible hit region; the
        // visible switch is deliberately smaller, like Miuix's 28dp track.
        final row = find.byType(SwitchListTile);
        expect(tester.getSize(row).height, greaterThanOrEqualTo(48));
        await tester.tap(find.text('Switch'));
        await tester.pumpAndSettle();
        expect(checked, true);
        await tester.tap(find.byTooltip('More'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Action'));
        await tester.pumpAndSettle();
        expect(action, 'one');
        await tester.tap(find.text('Date'));
        await tester.pumpAndSettle();
        expect(find.byType(DatePickerDialog), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
        expect(date, DateTime(2026, 12, 28));
        await tester.tap(find.text('Time'));
        await tester.pumpAndSettle();
        expect(find.byType(TimePickerDialog), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
        expect(time, const TimeOfDay(hour: 14, minute: 30));
        expect(tester.takeException(), isNull);
      });
    }
  }
}
