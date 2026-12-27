import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shorebird_code_push/shorebird_code_push.dart';

import 'app_build_info.dart';

/// A release channel determines the only track the installed build can request.
/// Development/Web and unsupported platforms never call the update service.
UpdateTrack? patchTrack(String channel,
    {required bool web, required TargetPlatform platform}) {
  if (web ||
      (platform != TargetPlatform.android && platform != TargetPlatform.iOS)) {
    return null;
  }
  if (channel == 'staging' ||
      (platform == TargetPlatform.iOS && channel == 'testflight')) {
    return UpdateTrack.staging;
  }
  if (platform == TargetPlatform.android &&
      (channel == 'android-direct' || channel == 'play-store')) {
    return UpdateTrack.stable;
  }
  if (platform == TargetPlatform.iOS && channel == 'app-store') {
    return UpdateTrack.stable;
  }
  return null;
}

abstract interface class PatchClient {
  bool get isAvailable;
  Future<int?> currentPatch();
  Future<int?> nextPatch();
  Future<UpdateStatus> check();
  Future<void> download();
}

class ShorebirdPatchClient implements PatchClient {
  ShorebirdPatchClient(this.track, {ShorebirdUpdater? updater})
      : _updater = updater ?? ShorebirdUpdater();
  final UpdateTrack track;
  final ShorebirdUpdater _updater;
  @override
  bool get isAvailable => _updater.isAvailable;
  @override
  Future<int?> currentPatch() async =>
      (await _updater.readCurrentPatch())?.number;
  @override
  Future<int?> nextPatch() async => (await _updater.readNextPatch())?.number;
  @override
  Future<UpdateStatus> check() => _updater.checkForUpdate(track: track);
  @override
  Future<void> download() => _updater.update(track: track);
}

enum PatchPhase {
  unavailable,
  idle,
  checking,
  downloading,
  restartRequired,
  retry
}

class PatchUpdateState {
  const PatchUpdateState(this.phase, {this.current, this.next});
  final PatchPhase phase;
  final int? current;
  final int? next;
  bool get isBusy =>
      phase == PatchPhase.checking || phase == PatchPhase.downloading;
  bool get canCheck =>
      phase != PatchPhase.unavailable &&
      !isBusy &&
      phase != PatchPhase.restartRequired;
  String get statusText => switch (phase) {
        PatchPhase.unavailable => '当前构建不支持签名热补丁',
        PatchPhase.idle => '未检测到待重启补丁，可检查更新',
        PatchPhase.checking => '正在检查补丁…',
        PatchPhase.downloading => '正在后台下载补丁…',
        PatchPhase.restartRequired => '补丁变更待重启，保存当前操作后关闭应用并重新打开',
        PatchPhase.retry => '未能确认补丁状态，请稍后重试',
      };
}

class PatchUpdateNotifier extends StateNotifier<PatchUpdateState> {
  PatchUpdateNotifier(this._client, {DateTime Function()? now})
      : _now = now ?? DateTime.now,
        super(PatchUpdateState(_client?.isAvailable == true
            ? PatchPhase.idle
            : PatchPhase.unavailable));

  final PatchClient? _client;
  final DateTime Function() _now;
  DateTime? _lastAutomaticCheck;
  bool _running = false;

  /// Background check/download never blocks startup or restarts the process.
  /// The SDK may return upToDate on a failed/offline check, so don't claim latest.
  Future<void> checkAndDownload({bool automatic = false}) async {
    final client = _client;
    if (!mounted || client == null || !client.isAvailable || _running) return;
    if (automatic) {
      final previous = _lastAutomaticCheck;
      if (previous != null &&
          _now().difference(previous) < const Duration(minutes: 5)) {
        return;
      }
      _lastAutomaticCheck = _now();
    }
    _running = true;
    var current = state.current;
    var next = state.next;
    state = PatchUpdateState(PatchPhase.checking, current: current, next: next);
    void publish(PatchPhase phase) {
      if (mounted) {
        state = PatchUpdateState(phase, current: current, next: next);
      }
    }

    try {
      current = await client.currentPatch();
      next = await client.nextPatch();
      if (!mounted) return;
      if (current != next) {
        publish(PatchPhase.restartRequired);
        return;
      }
      final status = await client.check();
      if (!mounted) return;
      if (status == UpdateStatus.unavailable) {
        publish(PatchPhase.unavailable);
        return;
      }
      if (status == UpdateStatus.outdated) {
        publish(PatchPhase.downloading);
        await client.download();
        if (!mounted) return;
      }
      // Successful download call alone does not prove a patch is installed.
      // A rollback to the base is represented by next=null, current!=null.
      current = await client.currentPatch();
      next = await client.nextPatch();
      if (current != next) {
        publish(PatchPhase.restartRequired);
      } else if (status == UpdateStatus.restartRequired) {
        publish(PatchPhase.retry);
      } else {
        publish(PatchPhase.idle);
      }
    } catch (_) {
      publish(PatchPhase.retry);
    } finally {
      _running = false;
    }
  }
}

final patchUpdateProvider =
    StateNotifierProvider<PatchUpdateNotifier, PatchUpdateState>((ref) {
  final track = patchTrack(currentBuildChannel,
      web: kIsWeb, platform: defaultTargetPlatform);
  return PatchUpdateNotifier(
      track == null ? null : ShorebirdPatchClient(track));
});
