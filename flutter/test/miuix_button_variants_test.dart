import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/theme/theme.dart';

void main() {
  for (final dark in [false, true]) {
    testWidgets(
        'primary, tonal and icon variants resolve separate scheme roles $dark',
        (tester) async {
      final theme = dark ? HayPetTheme.dark : HayPetTheme.light;
      final scheme = theme.colorScheme;
      const filled = ValueKey('primary');
      const tonal = ValueKey('tonal');
      const icon = ValueKey('filled-icon');
      const iconTonal = ValueKey('tonal-icon');
      const iconPlain = ValueKey('plain-icon');
      await tester.pumpWidget(MaterialApp(
        theme: theme,
        home: Scaffold(
            body: Column(children: [
          FilledButton(
              key: filled,
              onPressed: () {},
              child: const Text('Primary action')),
          FilledButton.tonal(
              key: tonal,
              onPressed: () {},
              child: const Text('Secondary action')),
          IconButton.filled(
              key: icon,
              onPressed: () {},
              icon: const Icon(Icons.add_a_photo_outlined)),
          IconButton.filledTonal(
              key: iconTonal,
              onPressed: () {},
              icon: const Icon(Icons.sell_outlined)),
          IconButton(
              key: iconPlain,
              onPressed: () {},
              icon: const Icon(Icons.settings_outlined)),
        ])),
      ));
      Color? background(Key key) => tester
          .widget<Material>(find
              .descendant(of: find.byKey(key), matching: find.byType(Material))
              .first)
          .color;
      Color? labelColor(String label) =>
          DefaultTextStyle.of(tester.element(find.text(label))).style.color;
      Color? iconColor(IconData data) =>
          IconTheme.of(tester.element(find.byIcon(data))).color;
      expect(background(filled), scheme.primary);
      expect(labelColor('Primary action'), scheme.onPrimary);
      expect(background(tonal), scheme.secondaryContainer);
      expect(labelColor('Secondary action'), scheme.onSecondaryContainer);
      expect(background(icon), scheme.primary);
      expect(iconColor(Icons.add_a_photo_outlined), scheme.onPrimary);
      expect(background(iconTonal), scheme.secondaryContainer);
      expect(iconColor(Icons.sell_outlined), scheme.onSecondaryContainer);
      expect(iconColor(Icons.settings_outlined), scheme.onSurfaceVariant);
      for (final key in [filled, tonal, icon, iconTonal, iconPlain]) {
        final size = tester.getSize(find.byKey(key));
        expect(size.width, greaterThanOrEqualTo(48));
        expect(size.height, greaterThanOrEqualTo(48));
      }
      expect(tester.takeException(), isNull);
    });
  }
}
