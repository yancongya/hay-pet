class LessonAlarmService {
  static Future<void> initialize() async {}

  static Future<bool> schedule({
    required DateTime at,
    required String audioUrl,
    required int loopCount,
    required int timerMinutes,
  }) async =>
      false;

  static Future<void> cancel() async {}

  static bool get supportsBackgroundPlayback => false;
}
