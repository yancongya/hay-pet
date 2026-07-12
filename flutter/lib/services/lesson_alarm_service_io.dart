import 'dart:convert';
import 'dart:io';

import 'package:android_alarm_manager_plus/android_alarm_manager_plus.dart';
import 'package:flutter/widgets.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _lessonAlarmId = 24071;

@pragma('vm:entry-point')
Future<void> playScheduledLessonAlarm() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  await prefs.reload();
  final url = prefs.getString('online_lessons.schedule.audio_url');
  if (url == null || url.isEmpty) return;

  final loopCount =
      (prefs.getInt('online_lessons.schedule.loop_count') ?? 1).clamp(1, 99);
  final timerMinutes =
      (prefs.getInt('online_lessons.schedule.timer_minutes') ?? 10)
          .clamp(1, 1440);
  final startedAt = DateTime.now();
  final deadline = startedAt.add(Duration(minutes: timerMinutes));
  var completedLoops = 0;
  final player = AudioPlayer();

  try {
    await player.setUrl(url);
    for (var index = 0;
        index < loopCount && DateTime.now().isBefore(deadline);
        index += 1) {
      await player.seek(Duration.zero);
      final remaining = deadline.difference(DateTime.now());
      await Future.any<void>([
        player.play(),
        Future<void>.delayed(remaining),
      ]);
      if (player.processingState == ProcessingState.completed) {
        completedLoops += 1;
      } else {
        break;
      }
    }
  } catch (_) {
    // The foreground UI surfaces failed background runs from this result.
  } finally {
    await player.stop();
    await player.dispose();
    final endedAt = DateTime.now();
    await prefs.setString(
      'online_lessons.schedule.last_result',
      jsonEncode({
        'started_at': startedAt.toIso8601String(),
        'ended_at': endedAt.toIso8601String(),
        'played_seconds': endedAt.difference(startedAt).inSeconds,
        'completed_loops': completedLoops,
      }),
    );
    await prefs.remove('online_lessons.schedule.at');
  }
}

class LessonAlarmService {
  static Future<void> initialize() async {
    if (Platform.isAndroid) {
      await AndroidAlarmManager.initialize();
    }
  }

  static Future<bool> schedule({
    required DateTime at,
    required String audioUrl,
    required int loopCount,
    required int timerMinutes,
  }) async {
    if (!Platform.isAndroid) return false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('online_lessons.schedule.audio_url', audioUrl);
    return AndroidAlarmManager.oneShotAt(
      at,
      _lessonAlarmId,
      playScheduledLessonAlarm,
      exact: true,
      wakeup: true,
      allowWhileIdle: true,
      rescheduleOnReboot: true,
    );
  }

  static Future<void> cancel() async {
    if (Platform.isAndroid) {
      await AndroidAlarmManager.cancel(_lessonAlarmId);
    }
  }

  static bool get supportsBackgroundPlayback => Platform.isAndroid;
}
