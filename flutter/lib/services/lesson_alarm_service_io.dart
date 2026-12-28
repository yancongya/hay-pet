import 'dart:io';
import 'dart:async';

import 'package:android_alarm_manager_plus/android_alarm_manager_plus.dart';
import 'package:flutter/widgets.dart';
import 'package:just_audio/just_audio.dart';
import 'package:flutter/foundation.dart';
import 'server_endpoint_store.dart';
import 'session_credential_store.dart';
import 'package:http/http.dart' as http;

import '../api/client.dart';
import '../database/app_database.dart';
import 'account_identity_store.dart';
import 'account_storage_scope.dart';
import 'lesson_schedule_store.dart';
import 'media_access_service.dart';
import 'media_use.dart';
import 'native_media_store.dart';

const _lessonAlarmId = 24071;

@pragma('vm:entry-point')
Future<void> playScheduledLessonAlarm() async {
  WidgetsFlutterBinding.ensureInitialized();
  final schedule = await const LessonScheduleStore().load(requireFuture: false);
  if (schedule == null || schedule.audioUrl.isEmpty) return;
  final account = schedule.account;
  if (account == null) return;
  final expectedBackend = normalizeAccountBackend(account.backendUrl);
  final active =
      await const ServerEndpointStore().load(allowLocalHttp: !kReleaseMode);
  if (normalizeAccountBackend(active.effective) != expectedBackend) return;
  final token =
      (await SessionCredentialStore().read(account.backendUrl, reload: true))
          .token;
  if (token == null) return;
  var current = true;
  Future<bool> checkSession() async {
    if (!current) return false;
    try {
      final credential =
          await SessionCredentialStore().read(account.backendUrl, reload: true);
      final selected =
          await const ServerEndpointStore().load(allowLocalHttp: !kReleaseMode);
      final owner = await const AccountIdentityStore()
          .lookup(backendUrl: account.backendUrl, token: token);
      current = credential.token == token &&
          normalizeAccountBackend(selected.effective) == expectedBackend &&
          account.matches(
              backendUrl: account.backendUrl,
              userId: owner,
              petId: account.petId,
              token: token);
    } catch (_) {
      current = false;
    }
    return current;
  }

  if (!await checkSession()) return;
  final scope = AccountStorageScope.account(
      backendUrl: account.backendUrl, userId: account.userId);
  var mediaActive = true;
  AppDatabase? mediaDatabase;
  NativeMediaStore? localMedia;
  Future<T> withLocalMedia<T>(
      Future<T> Function(NativeMediaStore store) read) async {
    if (!mediaActive || !await checkSession() || !mediaActive) {
      throw MediaAccessException(MediaAccessFailure.staleSession);
    }
    final store = localMedia ??= NativeMediaStore(
      mediaDatabase ??= AppDatabase.open(scope: scope),
      scope: scope,
      isCurrentSession: () => current && mediaActive,
    );
    final value = await read(store);
    if (!mediaActive || !await checkSession() || !mediaActive) {
      if (value is MediaUse) await value.close();
      throw MediaAccessException(MediaAccessFailure.staleSession);
    }
    return value;
  }

  final apiHttp = http.Client();
  final media = MediaAccessService(
    client: ApiClient(
        baseUrl: account.backendUrl,
        httpClient: apiHttp,
        tokenProvider: () async {
          if (!await checkSession()) throw StateError('Stale lesson session');
          return token;
        }),
    isCurrentSession: () => current && mediaActive,
    localUrlReader: (source) =>
        withLocalMedia((store) => store.readLocalUrl(source)),
    localBytesReader: (source) =>
        withLocalMedia((store) => store.readLocalBytes(source)),
    localUseFactory: (kind, {sources = const <String>[]}) =>
        withLocalMedia((store) => store.beginUse(kind, sources: sources)),
  );
  final loopCount = schedule.loopCount;
  final timerMinutes = schedule.timerMinutes;
  final startedAt = DateTime.now();
  final deadline = startedAt.add(Duration(minutes: timerMinutes));
  var completedLoops = 0;
  final player = AudioPlayer();
  MediaUse? use;
  DateTime? playbackStarted;
  DateTime? lastRenewal;
  var checkingSession = false;
  final sessionTimer = Timer.periodic(const Duration(seconds: 1), (_) async {
    if (checkingSession) return;
    checkingSession = true;
    try {
      if (!await checkSession() && mediaActive) await player.stop();
    } catch (_) {
      current = false;
    } finally {
      checkingSession = false;
    }
  });

  try {
    use = await media.beginUse(
      MediaUseKind.playback,
      sources: [schedule.audioUrl],
    );
    final url = await use.run(() => media.readUrl(schedule.audioUrl));
    if (!await checkSession()) return;
    await player.setUrl(url);
    if (!await checkSession()) return;
    playbackStarted = DateTime.now();
    for (var index = 0;
        index < loopCount && current && DateTime.now().isBefore(deadline);
        index += 1) {
      for (var attempt = 0; attempt < 2; attempt++) {
        try {
          if (attempt == 0) await player.seek(Duration.zero);
          if (!await checkSession()) break;
          final remaining = deadline.difference(DateTime.now());
          if (remaining.isNegative) break;
          await Future.any<void>(
              [player.play(), Future<void>.delayed(remaining)]);
          break;
        } catch (_) {
          if (attempt > 0 ||
              !await checkSession() ||
              !media.isPrivateMedia(schedule.audioUrl) ||
              (lastRenewal != null &&
                  DateTime.now().difference(lastRenewal) <
                      const Duration(seconds: 30))) {
            rethrow;
          }
          lastRenewal = DateTime.now();
          final position = player.position;
          final renewed = await use.run(
            () => media.readUrl(schedule.audioUrl, refresh: true),
          );
          if (!await checkSession()) break;
          await player.setUrl(renewed, initialPosition: position);
          if (!await checkSession()) break;
        }
      }
      if (!await checkSession()) break;
      if (player.processingState == ProcessingState.completed) {
        completedLoops += 1;
      } else {
        break;
      }
    }
  } catch (_) {
    // The foreground UI surfaces failed background runs from this result.
  } finally {
    sessionTimer.cancel();
    mediaActive = false;
    try {
      await player.stop();
    } finally {
      try {
        await player.dispose();
        // A failed native disposal must retain its persistent file protection.
        await use?.close();
      } finally {
        media.dispose();
        apiHttp.close();
        await mediaDatabase?.close();
      }
    }
    final endedAt = DateTime.now();
    if (await checkSession()) {
      await const LessonPlaybackResultStore().save(
        LessonPlaybackResult(
          audioId: schedule.audioId,
          audioName: schedule.audioName,
          startedAt: playbackStarted ?? startedAt,
          endedAt: endedAt,
          playedSeconds: playbackStarted == null
              ? 0
              : endedAt.difference(playbackStarted).inSeconds,
          completedLoops: completedLoops,
          completed: completedLoops == loopCount,
          account: account,
        ),
      );
      await const LessonScheduleStore().clear();
    }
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
    LessonAccountBinding? account,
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
        account: account,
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
