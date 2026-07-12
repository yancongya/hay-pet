import 'package:flutter/material.dart';

class LessonScheduleCountdown extends StatelessWidget {
  const LessonScheduleCountdown({
    super.key,
    required this.scheduledAt,
    required this.supportsBackgroundPlayback,
  });

  final DateTime? scheduledAt;
  final bool supportsBackgroundPlayback;

  @override
  Widget build(BuildContext context) {
    final at = scheduledAt;
    if (at == null) {
      return Text(
        supportsBackgroundPlayback
            ? 'Android 系统闹钟可在后台唤醒播放'
            : '计划仅保存在当前设备；应用存活时自动播放',
      );
    }
    final remaining = at.difference(DateTime.now());
    final safe = remaining.isNegative ? Duration.zero : remaining;
    String twoDigits(int value) => value.toString().padLeft(2, '0');
    final value = '${twoDigits(safe.inHours)}:'
        '${twoDigits(safe.inMinutes.remainder(60))}:'
        '${twoDigits(safe.inSeconds.remainder(60))}';
    return Text('倒计时 $value');
  }
}
