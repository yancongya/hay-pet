import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/services/lesson_schedule_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('schedule round trip clamps playback limits', () async {
    final at = DateTime.utc(2026, 7, 14, 8);
    const store = LessonScheduleStore();
    await store.save(
      LessonSchedule(
        at: at,
        audioId: 'audio-1',
        audioName: '早安歌',
        audioUrl: 'https://example.test/audio.mp3',
        loopCount: 120,
        timerMinutes: 0,
      ),
    );

    final schedule =
        await store.load(now: at.subtract(const Duration(days: 1)));
    expect(schedule?.audioId, 'audio-1');
    expect(schedule?.audioName, '早安歌');
    expect(schedule?.loopCount, 99);
    expect(schedule?.timerMinutes, 1);
  });

  test('expired schedule is hidden from UI but available to alarm callback',
      () async {
    final at = DateTime.utc(2026, 7, 14, 8);
    const store = LessonScheduleStore();
    await store.save(
      LessonSchedule(
        at: at,
        audioId: 'audio-1',
        audioName: '早安歌',
        audioUrl: 'file:///lesson.mp3',
        loopCount: 2,
        timerMinutes: 10,
      ),
    );

    expect(await store.load(now: at.add(const Duration(seconds: 1))), isNull);
    expect((await store.load(requireFuture: false))?.audioId, 'audio-1');
    await store.clear();
    expect(await store.load(requireFuture: false), isNull);
  });

  test('background playback result survives restart until explicitly cleared',
      () async {
    final startedAt = DateTime.utc(2026, 7, 14, 8);
    const store = LessonPlaybackResultStore();
    await store.save(
      LessonPlaybackResult(
        audioId: 'audio-1',
        audioName: '早安歌',
        startedAt: startedAt,
        endedAt: startedAt.add(const Duration(minutes: 3)),
        playedSeconds: 180,
        completedLoops: 2,
      ),
    );

    final result = await store.load();
    expect(result?.audioName, '早安歌');
    expect(result?.playedSeconds, 180);
    expect(result?.completedLoops, 2);
    await store.clear();
    expect(await store.load(), isNull);
  });
}
