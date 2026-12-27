import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/services/patch_update_service.dart';
import 'package:shorebird_code_push/shorebird_code_push.dart';

class FakePatchClient implements PatchClient {
  @override
  bool isAvailable = true;
  int? current;
  int? next;
  int checks = 0;
  int downloads = 0;
  UpdateStatus status = UpdateStatus.upToDate;
  Future<UpdateStatus> Function()? onCheck;
  Future<void> Function()? onDownload;
  @override
  Future<int?> currentPatch() async => current;
  @override
  Future<int?> nextPatch() async => next;
  @override
  Future<UpdateStatus> check() async {
    checks++;
    return onCheck == null ? status : await onCheck!();
  }

  @override
  Future<void> download() async {
    downloads++;
    await onDownload?.call();
  }
}

void main() {
  test('trusted platform and channel determine only permitted track', () {
    expect(patchTrack('staging', web: false, platform: TargetPlatform.android),
        UpdateTrack.staging);
    expect(patchTrack('testflight', web: false, platform: TargetPlatform.iOS),
        UpdateTrack.staging);
    expect(
        patchTrack('play-store', web: false, platform: TargetPlatform.android),
        UpdateTrack.stable);
    expect(patchTrack('app-store', web: false, platform: TargetPlatform.iOS),
        UpdateTrack.stable);
    expect(patchTrack('play-store', web: false, platform: TargetPlatform.iOS),
        isNull);
    expect(patchTrack('staging', web: true, platform: TargetPlatform.android),
        isNull);
    expect(patchTrack('staging', web: false, platform: TargetPlatform.windows),
        isNull);
    expect(
        patchTrack('development', web: false, platform: TargetPlatform.android),
        isNull);
  });
  test('ordinary unavailable build never checks or downloads', () async {
    final client = FakePatchClient()..isAvailable = false;
    final notifier = PatchUpdateNotifier(client);
    addTearDown(notifier.dispose);
    await notifier.checkAndDownload(automatic: true);
    expect(notifier.state.phase, PatchPhase.unavailable);
    expect(client.checks, 0);
    expect(client.downloads, 0);
    expect(notifier.state.canCheck, isFalse);
  });
  test(
      'download plus observed next patch requires cold restart, no false success',
      () async {
    final client = FakePatchClient()..status = UpdateStatus.outdated;
    client.onDownload = () async {
      client.next = 4;
    };
    final notifier = PatchUpdateNotifier(client);
    addTearDown(notifier.dispose);
    await notifier.checkAndDownload();
    expect(client.downloads, 1);
    expect(notifier.state.phase, PatchPhase.restartRequired);
    expect(notifier.state.current, isNull);
    expect(notifier.state.next, 4);
    expect(notifier.state.statusText, contains('保存'));
    expect(notifier.state.canCheck, isFalse);
  });
  test('download return with no new patch does not claim success', () async {
    final client = FakePatchClient()..status = UpdateStatus.outdated;
    final notifier = PatchUpdateNotifier(client);
    addTearDown(notifier.dispose);
    await notifier.checkAndDownload();
    expect(client.downloads, 1);
    expect(notifier.state.phase, PatchPhase.idle);
    expect(notifier.state.statusText, isNot(contains('最新')));
  });
  test('offline/failed download is retryable, current patch retained',
      () async {
    final client = FakePatchClient()
      ..current = 2
      ..next = 2
      ..status = UpdateStatus.outdated;
    client.onDownload = () async {
      throw const UpdateException(
          message: 'offline', reason: UpdateFailureReason.downloadFailed);
    };
    final notifier = PatchUpdateNotifier(client);
    addTearDown(notifier.dispose);
    await notifier.checkAndDownload();
    expect(notifier.state.phase, PatchPhase.retry);
    expect(notifier.state.current, 2);
    expect(notifier.state.canCheck, isTrue);
    client.onDownload = () async {
      client.next = 3;
    };
    await notifier.checkAndDownload();
    expect(notifier.state.phase, PatchPhase.restartRequired);
    expect(notifier.state.next, 3);
  });
  test(
      'already downloaded patch or rollback to base needs restart without another download',
      () async {
    final client = FakePatchClient()
      ..current = 3
      ..next = null;
    final notifier = PatchUpdateNotifier(client);
    addTearDown(notifier.dispose);
    await notifier.checkAndDownload();
    expect(notifier.state.phase, PatchPhase.restartRequired);
    expect(notifier.state.current, 3);
    expect(notifier.state.next, isNull);
    expect(client.checks, 0);
    expect(client.downloads, 0);
  });
  test('rollback reported by check is confirmed by next patch, not assumed',
      () async {
    final client = FakePatchClient()
      ..current = 2
      ..next = 2;
    client.onCheck = () async {
      client.next = null;
      return UpdateStatus.restartRequired;
    };
    final notifier = PatchUpdateNotifier(client);
    addTearDown(notifier.dispose);
    await notifier.checkAndDownload();
    expect(notifier.state.phase, PatchPhase.restartRequired);
    expect(notifier.state.next, isNull);
    client.next = 2;
    client.onCheck = () async => UpdateStatus.restartRequired;
    await notifier.checkAndDownload();
    expect(notifier.state.phase, PatchPhase.retry);
  });
  test('single-flight and resume throttle, explicit retry bypasses cooldown',
      () async {
    final client = FakePatchClient();
    final check = Completer<UpdateStatus>();
    final started = Completer<void>();
    var now = DateTime(2026, 12, 27);
    client.onCheck = () {
      started.complete();
      return check.future;
    };
    final notifier = PatchUpdateNotifier(client, now: () => now);
    addTearDown(notifier.dispose);
    final first = notifier.checkAndDownload(automatic: true);
    await started.future;
    expect(notifier.state.phase, PatchPhase.checking);
    await notifier.checkAndDownload();
    expect(client.checks, 1);
    check.complete(UpdateStatus.upToDate);
    await first;
    client.onCheck = null;
    await notifier.checkAndDownload(automatic: true);
    expect(client.checks, 1);
    await notifier.checkAndDownload();
    expect(client.checks, 2);
    now = now.add(const Duration(minutes: 5));
    await notifier.checkAndDownload(automatic: true);
    expect(client.checks, 3);
  });
  test('disposed update check does not start another download', () async {
    final client = FakePatchClient();
    final check = Completer<UpdateStatus>();
    final started = Completer<void>();
    client.onCheck = () {
      started.complete();
      return check.future;
    };
    final notifier = PatchUpdateNotifier(client);
    final pending = notifier.checkAndDownload();
    await started.future;
    notifier.dispose();
    check.complete(UpdateStatus.outdated);
    await pending;
    expect(client.downloads, 0);
  });
}
