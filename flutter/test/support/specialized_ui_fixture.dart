import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/l10n/app_localizations.dart';
import 'package:haypet_mobile/theme/theme.dart';

Future<void> loadSpecializedQaFonts() async {
  if (kIsWeb || Platform.environment['HAYPET_SPECIAL_QA_DIR'] == null) return;
  for (final (font, variable) in [
    ('Noto Sans SC', 'HAYPET_SPECIAL_QA_FONT'),
    ('MaterialIcons', 'HAYPET_SPECIAL_QA_ICON_FONT'),
  ]) {
    final path = Platform.environment[variable];
    if (path == null) continue;
    final loader = FontLoader(font);
    loader.addFont(File(path).readAsBytes().then(ByteData.sublistView));
    await loader.load();
  }
}

Widget specialQaApp(Widget child, Brightness brightness,
    {double scale = 1, bool reduceMotion = false}) {
  var theme =
      brightness == Brightness.dark ? HayPetTheme.dark : HayPetTheme.light;
  if (!kIsWeb && Platform.environment['HAYPET_SPECIAL_QA_FONT'] != null) {
    theme = theme.copyWith(
        textTheme: theme.textTheme.apply(fontFamily: 'Noto Sans SC'),
        primaryTextTheme:
            theme.primaryTextTheme.apply(fontFamily: 'Noto Sans SC'));
  }
  return RepaintBoundary(
    key: const ValueKey('specialized-qa-capture'),
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme,
      locale: const Locale('zh'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(scale),
              disableAnimations: reduceMotion),
          child: child!),
      home: child,
    ),
  );
}

Future<void> captureSpecializedQa(WidgetTester tester, String name) async {
  if (kIsWeb) return;
  final path = Platform.environment['HAYPET_SPECIAL_QA_DIR'];
  if (path == null) return;
  final render = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('specialized-qa-capture')));
  await tester.runAsync(() async {
    final image = await render.toImage(pixelRatio: 1);
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await Directory(path).create(recursive: true);
      await File('$path/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  });
}
