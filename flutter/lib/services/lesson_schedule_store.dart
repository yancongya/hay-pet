import 'package:shared_preferences/shared_preferences.dart';

class LessonSchedule {
  const LessonSchedule({
    required this.at,
    required this.audioId,
    required this.audioUrl,
    required this.loopCount,
    required this.timerMinutes,
  });

  final DateTime at;
  final String audioId;
  final String audioUrl;
  final int loopCount;
  final int timerMinutes;

  Duration remaining(DateTime now) {
    final value = at.difference(now);
    return value.isNegative ? Duration.zero : value;
  }
}

class LessonScheduleStore {
  const LessonScheduleStore();

  static const _prefix = 'online_lessons.schedule.';

  Future<void> save(LessonSchedule schedule) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('${_prefix}at', schedule.at.toIso8601String());
    await prefs.setString('${_prefix}audio_id', schedule.audioId);
    await prefs.setString('${_prefix}audio_url', schedule.audioUrl);
    await prefs.setInt('${_prefix}loop_count', schedule.loopCount.clamp(1, 99));
    await prefs.setInt(
      '${_prefix}timer_minutes',
      schedule.timerMinutes.clamp(1, 1440),
    );
  }

  Future<LessonSchedule?> load(
      {DateTime? now, bool requireFuture = true}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final at = DateTime.tryParse(prefs.getString('${_prefix}at') ?? '');
    final audioId = prefs.getString('${_prefix}audio_id');
    final audioUrl = prefs.getString('${_prefix}audio_url');
    if (at == null || audioId == null || audioUrl == null) return null;
    if (requireFuture && !at.isAfter(now ?? DateTime.now())) return null;
    return LessonSchedule(
      at: at,
      audioId: audioId,
      audioUrl: audioUrl,
      loopCount: (prefs.getInt('${_prefix}loop_count') ?? 1).clamp(1, 99),
      timerMinutes:
          (prefs.getInt('${_prefix}timer_minutes') ?? 10).clamp(1, 1440),
    );
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    for (final suffix in const [
      'at',
      'audio_id',
      'audio_url',
      'loop_count',
      'timer_minutes',
    ]) {
      await prefs.remove('$_prefix$suffix');
    }
  }
}
