import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/theme/miuix_preview.dart';
import 'package:haypet_mobile/widgets/common/preference_group.dart';

void main() {
  for (final brightness in Brightness.values) {
    for (final width in [320.0, 390.0, 768.0, 1280.0]) {
      for (final scale in [1.0, 1.3, 2.0]) {
        testWidgets('group ${brightness.name} /${width.toInt()} /$scale',
            (tester) async {
          tester.view.physicalSize = Size(width, 1000);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          var taps = 0;
          var checked = false;
          await tester.pumpWidget(MaterialApp(
            theme: hayPetMiuixPreviewTheme(brightness),
            builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: child!),
            home: Scaffold(
                body: SingleChildScrollView(
                    child: StatefulBuilder(
              builder: (context, setState) =>
                  HayPetPreferenceGroup(title: 'Preferences', children: [
                HayPetPreferenceTile(
                    title: '账户与同步 Account',
                    summary: 'Long localized summary of this feature',
                    icon: Icons.pets,
                    onTap: () => taps++),
                HayPetPreferenceSwitch(
                    title: '云同步 Cloud sync',
                    icon: Icons.cloud_outlined,
                    value: checked,
                    onChanged: (v) => setState(() => checked = v)),
                HayPetPreferenceTile(
                    title: 'Disabled', enabled: false, onTap: () => taps++),
              ]),
            ))),
          ));
          expect(tester.takeException(), isNull);
          await tester.tap(find.text('账户与同步 Account'));
          await tester.pumpAndSettle();
          expect(taps, 1);
          await tester.tap(find.byType(Switch));
          await tester.pumpAndSettle();
          expect(checked, isTrue);
          await tester.tap(find.text('Disabled'));
          await tester.pumpAndSettle();
          expect(taps, 1);
          expect(tester.takeException(), isNull);
        });
      }
    }
  }
}
