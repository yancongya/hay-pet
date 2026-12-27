import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Installed package metadata, shared by the About screen and device reporting.
/// A missing/invalid platform value is unknown, not the source pubspec version.
class AppBuildInfo {
  const AppBuildInfo(
      {this.version,
      this.buildNumber,
      this.packageName,
      this.channel = 'development'});

  final String? version;
  final String? buildNumber;
  final String? packageName;
  final String channel;

  String? get deviceVersion => version == null
      ? null
      : buildNumber == null
          ? version
          : '$version+$buildNumber';

  /// Preserve the existing Device.app_version column width, never truncate.
  String? get reportableVersion {
    final value = deviceVersion;
    return value != null && value.length <= 20 ? value : null;
  }

  static AppBuildInfo fromPackage(PackageInfo package,
      {required String channel}) {
    final version = package.version.trim();
    final build = package.buildNumber.trim();
    return AppBuildInfo(
      version: RegExp(r'^\d+\.\d+\.\d+(?:-[0-9A-Za-z.-]+)?$').hasMatch(version)
          ? version
          : null,
      buildNumber: RegExp(r'^\d+(?:\.\d+)*$').hasMatch(build) ? build : null,
      packageName: package.packageName.trim().isEmpty
          ? null
          : package.packageName.trim(),
      channel: channel,
    );
  }
}

/// A build-time channel, not an assumption about store installer identity.
/// Unconfigured or mismatched builds never claim a production channel.
String resolveBuildChannel(String requested,
    {required bool web, required TargetPlatform platform}) {
  if (requested == 'staging' || requested == 'development') return requested;
  if (web && requested == 'web') return requested;
  if (!web &&
      platform == TargetPlatform.android &&
      (requested == 'android-direct' || requested == 'play-store')) {
    return requested;
  }
  if (!web &&
      platform == TargetPlatform.iOS &&
      (requested == 'testflight' || requested == 'app-store')) {
    return requested;
  }
  return 'development';
}

String get currentBuildChannel => resolveBuildChannel(
      const String.fromEnvironment('HAYPET_RELEASE_CHANNEL',
          defaultValue: 'development'),
      web: kIsWeb,
      platform: defaultTargetPlatform,
    );

/// Package metadata is non-critical and warmed in the background. In particular,
/// realtime/device registration must not await an unresponsive platform plugin.
class AppBuildInfoReader {
  AppBuildInfoReader(this._read);
  final Future<PackageInfo> Function() _read;
  AppBuildInfo? _known;

  AppBuildInfo cached(String channel) {
    final known = _known;
    return AppBuildInfo(
        version: known?.version,
        buildNumber: known?.buildNumber,
        packageName: known?.packageName,
        channel: channel);
  }

  Future<AppBuildInfo> load(String channel,
      {void Function(void Function())? onDispose}) {
    final known = cached(channel);
    if (known.version != null) return Future.value(known);
    final unknown = AppBuildInfo(channel: channel);
    final result = Completer<AppBuildInfo>();
    late final Timer timer;
    void finish(AppBuildInfo info, {bool remember = false}) {
      if (result.isCompleted) return;
      timer.cancel();
      if (remember && info.version != null) _known = info;
      result.complete(info);
    }

    timer = Timer(const Duration(seconds: 3), () => finish(unknown));
    onDispose?.call(() => finish(unknown));
    // Even if the SDK never completes, consumers can dispose/cancel the timer.
    unawaited(Future<PackageInfo>.sync(_read).then<void>(
      (value) => finish(AppBuildInfo.fromPackage(value, channel: channel),
          remember: true),
      onError: (Object _, StackTrace __) => finish(unknown),
    ));
    return result.future;
  }
}

final _buildInfoReader = AppBuildInfoReader(() => PackageInfo.fromPlatform());

/// The current known value only. The registration/sync path never waits on IO.
Future<AppBuildInfo> readCachedAppBuildInfo() async =>
    _buildInfoReader.cached(currentBuildChannel);

final appBuildInfoProvider = FutureProvider<AppBuildInfo>((ref) =>
    _buildInfoReader.load(currentBuildChannel, onDispose: ref.onDispose));
