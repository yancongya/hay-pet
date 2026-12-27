import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import 'app_build_info.dart';

/// Only explicitly configured Android direct-install builds may fetch metadata.
/// URLs are compile-time trust anchors; the manifest cannot choose navigation.
class FullReleaseConfig {
  const FullReleaseConfig(this.manifest, this.downloadPage, this.signerSha256);
  final Uri manifest;
  final Uri downloadPage;
  final String signerSha256;

  static FullReleaseConfig? resolve({
    required String channel,
    required bool web,
    required TargetPlatform platform,
    required String manifestUrl,
    required String downloadPageUrl,
    required String signerSha256,
  }) {
    if (web ||
        platform != TargetPlatform.android ||
        channel != 'android-direct') {
      return null;
    }
    final manifest = _trustedHttps(manifestUrl);
    final page = _trustedHttps(downloadPageUrl);
    final signer = signerSha256.replaceAll(':', '').toLowerCase();
    if (manifest == null ||
        page == null ||
        !RegExp(r'^[0-9a-f]{64}$').hasMatch(signer)) {
      return null;
    }
    return FullReleaseConfig(manifest, page, signer);
  }

  static Uri? _trustedHttps(String value) {
    final uri = Uri.tryParse(value);
    if (uri == null ||
        uri.scheme != 'https' ||
        !uri.hasAuthority ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        uri.port != 443 ||
        uri.path.isEmpty ||
        uri.pathSegments.any((s) => s == '..' || s == '.')) {
      return null;
    }
    return uri;
  }
}

class AndroidRelease {
  const AndroidRelease(this.version, this.buildNumber);
  final String version;
  final int buildNumber;

  /// No URL, token, command or installer instruction is accepted from the feed.
  static AndroidRelease parse(
      String body, AppBuildInfo installed, String signerSha256) {
    if (body.length > 16384) throw const FormatException('Manifest too large');
    final data = jsonDecode(body);
    if (data is! Map<String, dynamic> ||
        data['schema'] != 1 ||
        data['signer_sha256'] != signerSha256 ||
        data['artifact_sha256'] is! String ||
        !RegExp(r'^[0-9a-f]{64}$')
            .hasMatch(data['artifact_sha256'] as String) ||
        data['artifact_bytes'] is! int ||
        (data['artifact_bytes'] as int) <= 0 ||
        data['channel'] != 'android-direct' ||
        data['package_id'] != installed.packageName ||
        installed.packageName == null ||
        data['version'] is! String ||
        !RegExp(r'^\d+\.\d+\.\d+$').hasMatch(data['version'] as String) ||
        data['build_number'] is! int ||
        (data['build_number'] as int) <= 0 ||
        (data['build_number'] as int) > 2100000000) {
      throw const FormatException('Invalid Android direct release manifest');
    }
    return AndroidRelease(
        data['version'] as String, data['build_number'] as int);
  }

  bool isNewerThan(AppBuildInfo installed) {
    final old = int.tryParse(installed.buildNumber ?? '');
    if (old == null || old <= 0 || installed.version == null) return false;
    final current = installed.version!.split('.');
    if (current.length != 3 || current.any((v) => int.tryParse(v) == null)) {
      return false;
    }
    final next = version.split('.').map(int.parse).toList();
    for (var i = 0; i < 3; i++) {
      final comparison = next[i].compareTo(int.parse(current[i]));
      if (comparison < 0) return false;
      if (comparison > 0) break;
    }
    return buildNumber > old;
  }
}

enum FullReleasePhase { unavailable, idle, checking, available, retry }

class FullReleaseState {
  const FullReleaseState(this.phase, {this.release});
  final FullReleasePhase phase;
  final AndroidRelease? release;
  String get statusText => switch (phase) {
        FullReleasePhase.unavailable => '未配置整包更新渠道',
        FullReleasePhase.idle => '未发现更高版本，可检查更新',
        FullReleasePhase.checking => '正在检查整包更新…',
        FullReleasePhase.available =>
          '新版 ${release!.version}+${release!.buildNumber} 可下载',
        FullReleasePhase.retry => '未能确认版本，请稍后重试',
      };
}

/// Only the configured HeyPet public Release asset may follow GitHub's
/// redirect chain. Other HTTPS manifest endpoints remain non-redirecting.
const _githubReleaseManifest =
    'https://github.com/yancongya/hay-pet/releases/latest/download/android-direct-manifest.json';

bool _isHeyPetTaggedManifest(Uri uri) {
  final segments = uri.pathSegments;
  return uri.host == 'github.com' &&
      !uri.hasQuery &&
      segments.length == 6 &&
      segments[0] == 'yancongya' &&
      segments[1] == 'hay-pet' &&
      segments[2] == 'releases' &&
      segments[3] == 'download' &&
      segments[4].isNotEmpty &&
      !segments[4].contains('/') &&
      segments[4] != '.' &&
      segments[4] != '..' &&
      segments[5] == 'android-direct-manifest.json';
}

Uri? _githubManifestRedirect(Uri initial, Uri current, String? location) {
  if (initial.toString() != _githubReleaseManifest || location == null) {
    return null;
  }
  final target = current.resolve(location);
  if (target.scheme != 'https' ||
      target.port != 443 ||
      target.userInfo.isNotEmpty ||
      target.hasFragment ||
      target == current) {
    return null;
  }
  final fromLatest = current.toString() == _githubReleaseManifest;
  final fromTag = _isHeyPetTaggedManifest(current);
  if (fromLatest && _isHeyPetTaggedManifest(target)) return target;
  if ((fromLatest || fromTag) &&
      target.host == 'release-assets.githubusercontent.com' &&
      target.path.isNotEmpty) {
    // GitHub's asset CDN uses short-lived signed query strings. Never log them,
    // attach credentials, accept arbitrary hosts, or follow CDN redirects.
    return target;
  }
  return null;
}

/// Small HTTPS metadata request, without account credentials. The manifest
/// cannot select a download URL; only the displayed version is influenced.
Future<String> readFullReleaseManifest(Uri uri, {http.Client? client}) async {
  final transport = client ?? http.Client();
  try {
    var current = uri;
    for (var hop = 0; hop <= 2; hop++) {
      final request = http.Request('GET', current)
        ..followRedirects = false
        ..headers['Accept'] = 'application/json';
      final response =
          await transport.send(request).timeout(const Duration(seconds: 8));
      if (const {301, 302, 303, 307, 308}.contains(response.statusCode)) {
        final next =
            _githubManifestRedirect(uri, current, response.headers['location']);
        await response.stream.listen((_) {}).cancel();
        if (next == null || hop == 2) {
          throw const FormatException('Release manifest redirect rejected');
        }
        current = next;
        continue;
      }
      if (response.statusCode != 200 || (response.contentLength ?? 0) > 16384) {
        await response.stream.listen((_) {}).cancel();
        throw const FormatException('Release manifest unavailable');
      }
      final bytes = <int>[];
      await for (final chunk
          in response.stream.timeout(const Duration(seconds: 8))) {
        bytes.addAll(chunk);
        if (bytes.length > 16384) {
          throw const FormatException('Manifest too large');
        }
      }
      return utf8.decode(bytes);
    }
    throw const FormatException('Release manifest unavailable');
  } finally {
    if (client == null) transport.close();
  }
}

class FullReleaseNotifier extends StateNotifier<FullReleaseState> {
  FullReleaseNotifier(
    this.config,
    this._installed, {
    Future<String> Function(Uri)? fetch,
    Future<bool> Function(Uri)? openPage,
    DateTime Function()? now,
  })  : _fetch = fetch ?? readFullReleaseManifest,
        _openPage = openPage ??
            ((uri) => launchUrl(uri, mode: LaunchMode.externalApplication)),
        _now = now ?? DateTime.now,
        super(FullReleaseState(config == null
            ? FullReleasePhase.unavailable
            : FullReleasePhase.idle));

  final FullReleaseConfig? config;
  final Future<AppBuildInfo> Function() _installed;
  final Future<String> Function(Uri) _fetch;
  final Future<bool> Function(Uri) _openPage;
  final DateTime Function() _now;
  DateTime? _lastCheck;
  bool _running = false;

  Future<void> check({bool automatic = false}) async {
    final target = config;
    if (!mounted || target == null || _running) return;
    if (automatic &&
        _lastCheck != null &&
        _now().difference(_lastCheck!) < const Duration(minutes: 5)) {
      return;
    }
    _lastCheck = _now();
    _running = true;
    state = const FullReleaseState(FullReleasePhase.checking);
    try {
      final info = await _installed();
      if (!mounted) return;
      if (info.channel != 'android-direct' ||
          info.packageName == null ||
          info.version == null ||
          int.tryParse(info.buildNumber ?? '') == null) {
        state = const FullReleaseState(FullReleasePhase.retry);
        return;
      }
      final data =
          await _fetch(target.manifest).timeout(const Duration(seconds: 10));
      if (!mounted) return;
      final release = AndroidRelease.parse(data, info, target.signerSha256);
      state = release.isNewerThan(info)
          ? FullReleaseState(FullReleasePhase.available, release: release)
          : const FullReleaseState(FullReleasePhase.idle);
    } catch (_) {
      if (mounted) state = const FullReleaseState(FullReleasePhase.retry);
    } finally {
      _running = false;
    }
  }

  /// Run only from an explicit user gesture. Never install or launch on check.
  Future<bool> openDownloadPage() async {
    final target = config;
    if (!mounted ||
        target == null ||
        state.phase != FullReleasePhase.available) {
      return false;
    }
    try {
      return await _openPage(target.downloadPage);
    } catch (_) {
      return false;
    }
  }
}

final fullReleaseProvider =
    StateNotifierProvider<FullReleaseNotifier, FullReleaseState>((ref) {
  final config = FullReleaseConfig.resolve(
    channel: currentBuildChannel,
    web: kIsWeb,
    platform: defaultTargetPlatform,
    manifestUrl:
        const String.fromEnvironment('HAYPET_ANDROID_RELEASE_MANIFEST_URL'),
    downloadPageUrl:
        const String.fromEnvironment('HAYPET_ANDROID_RELEASE_PAGE_URL'),
    signerSha256:
        const String.fromEnvironment('HAYPET_ANDROID_RELEASE_CERT_SHA256'),
  );
  return FullReleaseNotifier(
      config, () => ref.read(appBuildInfoProvider.future));
});
