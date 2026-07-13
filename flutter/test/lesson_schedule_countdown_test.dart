import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/widgets/lesson_schedule_countdown.dart';

void main() {
  testWidgets('countdown renders stable zero for elapsed schedule',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: LessonScheduleCountdown(
          scheduledAt: DateTime.now().subtract(const Duration(minutes: 1)),
          supportsBackgroundPlayback: true,
        ),
      ),
    );

    expect(find.text('倒计时 00:00:00'), findsOneWidget);
  });

  testWidgets('empty schedule explains platform behavior', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: LessonScheduleCountdown(
          scheduledAt: null,
          supportsBackgroundPlayback: false,
        ),
      ),
    );

    expect(find.textContaining('应用存活时自动播放'), findsOneWidget);
  });
}
