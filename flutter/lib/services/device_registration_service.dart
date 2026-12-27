import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/client.dart';
import 'account_storage_scope.dart';
import 'app_build_info.dart';

class DeviceRegistrationService {
  DeviceRegistrationService({
    required this.scope,
    ApiClient? apiClient,
    this.isCurrentSession,
    Future<AppBuildInfo> Function()? loadBuildInfo,
  })  : _apiClient = apiClient ?? ApiClient(),
        _loadBuildInfo = loadBuildInfo ?? readCachedAppBuildInfo;

  static final _operations = <String, Future<void>>{};

  final AccountStorageScope scope;
  final ApiClient _apiClient;
  final Future<AppBuildInfo> Function() _loadBuildInfo;
  final bool Function()? isCurrentSession;

  String get _deviceIdKey => scope.preferenceKey('device_id');

  Future<String?> getCurrentDeviceId() => _serialized(_readDeviceId);

  Future<String?> _readDeviceId() async {
    _checkSession();
    final prefs = await SharedPreferences.getInstance();
    _checkSession();
    return prefs.getString(_deviceIdKey);
  }

  Future<String?> registerCurrentDevice() => ensureRegistered();

  Future<String> _registerDevice() async {
    final response = await _post(
      '/devices',
      body: await _currentDevicePayload(),
    );
    _checkAccount();
    if (response is! Map<String, dynamic>) {
      throw const FormatException('Invalid device registration response');
    }

    final deviceId = response['device_id'] ?? response['id'];
    if (deviceId is! String || deviceId.trim().isEmpty) {
      throw const FormatException('Missing device registration ID');
    }

    final prefs = await SharedPreferences.getInstance();
    _checkAccount();
    final key = _deviceIdKey;
    final previous = prefs.getString(key);
    try {
      if (!await prefs.setString(key, deviceId)) {
        throw StateError('Failed to persist device registration');
      }
      _checkAccount();
    } catch (_) {
      // The preference cache changes before its platform write completes.
      // Restore only the captured scope while holding its registration gate.
      final restored = previous == null
          ? await prefs.remove(key)
          : await prefs.setString(key, previous);
      if (!restored) {
        throw StateError('Failed to restore device registration');
      }
      rethrow;
    }
    return deviceId;
  }

  Future<String?> ensureRegistered() => _serialized(() async {
        _checkAccount();
        final existingId = await _readDeviceId();
        _checkAccount();
        if (existingId != null && existingId.isNotEmpty) return existingId;
        return _registerDevice();
      });

  Future<bool> heartbeat({String? deviceId}) async {
    _checkAccount();
    final id = deviceId ?? await ensureRegistered();
    _checkAccount();
    if (id == null || id.isEmpty) return false;

    final version = (await _loadBuildInfo()).reportableVersion;
    _checkAccount();
    final metadata = version == null ? null : {'app_version': version};
    try {
      await _post('/devices/$id/heartbeat', body: metadata);
      _checkAccount();
      return true;
    } on ApiException catch (error) {
      _checkAccount();
      if (error.statusCode == 404) {
        final registeredId = await _serialized(() async {
          _checkAccount();
          final currentId = await _readDeviceId();
          _checkAccount();
          if (currentId != null && currentId.isNotEmpty && currentId != id) {
            return currentId;
          }
          return _registerDevice();
        });
        _checkAccount();
        await _post('/devices/$registeredId/heartbeat', body: metadata);
        _checkAccount();
        return true;
      }
      rethrow;
    }
  }

  Future<dynamic> _post(String path, {Map<String, dynamic>? body}) async {
    _checkAccount();
    try {
      final response = await _apiClient.post(path, body: body);
      _checkAccount();
      return response;
    } catch (_) {
      _checkAccount();
      rethrow;
    }
  }

  void _checkSession() {
    scope.requireUsable();
    if (isCurrentSession?.call() == false) {
      throw StateError('Session changed; retry with the current account');
    }
  }

  void _checkAccount() {
    _checkSession();
    if (!scope.isAccount) {
      throw StateError('Device registration requires a verified account');
    }
    if (normalizeAccountBackend(_apiClient.baseUrl) != scope.backendUrl) {
      throw StateError('设备注册服务地址与当前账号不一致，请重新登录');
    }
  }

  Future<T> _serialized<T>(Future<T> Function() operation) async {
    _checkSession();
    final key = _deviceIdKey;
    final previous = _operations[key];
    final completion = Completer<void>();
    _operations[key] = completion.future;
    try {
      if (previous != null) await previous;
      _checkSession();
      final result = await operation();
      _checkSession();
      return result;
    } finally {
      if (identical(_operations[key], completion.future)) {
        _operations.remove(key);
      }
      completion.complete();
    }
  }

  Future<Map<String, dynamic>> _currentDevicePayload() async {
    final version = (await _loadBuildInfo()).reportableVersion;
    _checkAccount();
    final platform = _platformName();
    return {
      'name': kIsWeb ? 'Flutter Web 预览' : 'Flutter ${_platformLabel()}',
      'platform': platform,
      if (version != null) 'app_version': version,
      'os_version': _platformLabel(),
      'device_model': kIsWeb ? 'Web preview' : 'Flutter runtime',
    };
  }

  String _platformName() {
    if (kIsWeb) return 'web';
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => 'android',
      TargetPlatform.iOS => 'ios',
      TargetPlatform.macOS => 'macos',
      TargetPlatform.windows => 'windows',
      TargetPlatform.linux => 'linux',
      TargetPlatform.fuchsia => 'fuchsia',
    };
  }

  String _platformLabel() {
    if (kIsWeb) return 'Web';
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => 'Android',
      TargetPlatform.iOS => 'iOS',
      TargetPlatform.macOS => 'macOS',
      TargetPlatform.windows => 'Windows',
      TargetPlatform.linux => 'Linux',
      TargetPlatform.fuchsia => 'Fuchsia',
    };
  }
}
