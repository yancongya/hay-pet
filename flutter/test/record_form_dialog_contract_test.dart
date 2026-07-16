import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/l10n/app_localizations.dart';
import 'package:haypet_mobile/widgets/record/record_form_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('record composer exposes all tabs and MD3 time pickers',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(412, 882));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          locale: Locale('zh'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: RecordFormDialog(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('record-tab-weight')), findsOneWidget);
    expect(find.byKey(const ValueKey('record-tab-expense')), findsOneWidget);
    expect(find.byKey(const ValueKey('record-tab-event')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('record-keypad-date-time-picker')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('record-tab-event')));
    await tester.pumpAndSettle();
    expect(find.text('普通事件'), findsOneWidget);
    expect(find.text('打卡任务'), findsOneWidget);

    await tester.tap(find.text('打卡任务'));
    await tester.pumpAndSettle();
    expect(find.text('循环设置'), findsOneWidget);
    expect(find.byKey(const ValueKey('checkin-reminder-time')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('checkin-reminder-time')));
    await tester.pumpAndSettle();
    expect(find.text('选择提醒时间'), findsOneWidget);
    expect(find.text('取消'), findsWidgets);
    expect(find.text('确定'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
