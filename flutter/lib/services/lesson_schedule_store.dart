import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class LessonSchedule {
  const LessonSchedule({
    required this.at,
    required this.audioId,
    required this.audioName,
    required this.audioUrl,
    required this.loopCount,
    required this.timerMinutes,
  });

  final DateTime at;
  final String audioId;
  final String audioName;
  final String audioUrl;
  final int loopCount;
  final int timerMinutes;

  Duration remaining(DateTime now) {
    final value = at.difference(now);
    return value.isNegative ? Duration.zero : value;
  }
}

class LessonPlaybackResult {
  const LessonPlaybackResult({
    required this.audioId,
    required this.audioName,
    required this.startedAt,
    required this.endedAt,
    required this.playedSeconds,
    required this.completedLoops,
  });

  final String audioId;
  final String audioName;
  final DateTime startedAt;
  final DateTime endedAt;
  final int playedSeconds;
  final int completedLoops;
}

class LessonPlaybackResultStore {
  const LessonPlaybackResultStore();

  static const _key = 'online_lessons.schedule.last_result';

  Future<void> save(LessonPlaybackResult result) async {
    await (await SharedPreferences.getInstance()).setString(
      _key,
      jsonEncode({
        'audio_id': result.audioId,
        'audio_name': result.audioName,
        'started_at': result.startedAt.toIso8601String(),
        'ended_at': result.endedAt.toIso8601String(),
        'played_seconds': result.playedSeconds,
        'completed_loops': result.completedLoops,
      }),
    );
  }

  Future<LessonPlaybackResult?> load() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final raw = prefs.getString(_key);
    if (raw == null) return null;
    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final startedAt = DateTime.parse(data['started_at'].toString());
      final endedAt = DateTime.parse(data['ended_at'].toString());
      return LessonPlaybackResult(
        audioId: data['audio_id']?.toString() ?? '',
        audioName: data['audio_name']?.toString() ?? '网课音频',
        startedAt: startedAt,
        endedAt: endedAt,
        playedSeconds: (data['played_seconds'] as num?)?.toInt() ?? 0,
        completedLoops: (data['completed_loops'] as num?)?.toInt() ?? 0,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> clear() async {
    await (await SharedPreferences.getInstance()).remove(_key);
  }
}

class LessonScheduleStore {
  const LessonScheduleStore();

  static const _prefix = 'online_lessons.schedule.';

  Future<void> save(LessonSchedule schedule) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('${_prefix}at', schedule.at.toIso8601String());
    await prefs.setString('${_prefix}audio_id', schedule.audioId);
    await prefs.setString('${_prefix}audio_name', schedule.audioName);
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
    final audioName = prefs.getString('${_prefix}audio_name') ?? '网课音频';
    final audioUrl = prefs.getString('${_prefix}audio_url');
    if (at == null || audioId == null || audioUrl == null) return null;
    if (requireFuture && !at.isAfter(now ?? DateTime.now())) return null;
    return LessonSchedule(
      at: at,
      audioId: audioId,
      audioName: audioName,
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
      'audio_name',
      'audio_url',
      'loop_count',
      'timer_minutes',
    ]) {
      await prefs.remove('$_prefix$suffix');
    }
  }
}
