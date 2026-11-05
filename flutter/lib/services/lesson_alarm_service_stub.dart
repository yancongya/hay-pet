import 'lesson_schedule_store.dart';

class LessonAlarmService {
  static Future<void> initialize() async {}

  static Future<bool> schedule({
    required DateTime at,
    required String audioId,
    required String audioName,
    required String audioUrl,
    required int loopCount,
    required int timerMinutes,
    LessonAccountBinding? account,
  }) async =>
      false;

  static Future<void> cancel() async {}

  static bool get supportsBackgroundPlayback => false;
}
