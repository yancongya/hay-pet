import 'dart:io';

import 'package:android_alarm_manager_plus/android_alarm_manager_plus.dart';
import 'package:flutter/widgets.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'lesson_schedule_store.dart';

const _lessonAlarmId = 24071;

@pragma('vm:entry-point')
Future<void> playScheduledLessonAlarm() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  await prefs.reload();
  final schedule = await const LessonScheduleStore().load(requireFuture: false);
  if (schedule == null || schedule.audioUrl.isEmpty) return;
  final loopCount = schedule.loopCount;
  final timerMinutes = schedule.timerMinutes;
  final startedAt = DateTime.now();
  final deadline = startedAt.add(Duration(minutes: timerMinutes));
  var completedLoops = 0;
  final player = AudioPlayer();

  try {
    await player.setUrl(schedule.audioUrl);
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
    await const LessonPlaybackResultStore().save(
      LessonPlaybackResult(
        audioId: schedule.audioId,
        audioName: schedule.audioName,
        startedAt: startedAt,
        endedAt: endedAt,
        playedSeconds: endedAt.difference(startedAt).inSeconds,
        completedLoops: completedLoops,
      ),
    );
    await const LessonScheduleStore().clear();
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
    required String audioId,
    required String audioName,
    required String audioUrl,
    required int loopCount,
    required int timerMinutes,
  }) async {
    if (!Platform.isAndroid) return false;
    await const LessonScheduleStore().save(
      LessonSchedule(
        at: at,
        audioId: audioId,
        audioName: audioName,
        audioUrl: audioUrl,
        loopCount: loopCount,
        timerMinutes: timerMinutes,
      ),
    );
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
