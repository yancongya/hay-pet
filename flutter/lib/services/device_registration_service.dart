import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/client.dart';

class DeviceRegistrationService {
  DeviceRegistrationService({ApiClient? apiClient})
      : _apiClient = apiClient ?? ApiClient();

  static const _deviceIdKey = 'current_device_id';

  final ApiClient _apiClient;

  Future<String?> getCurrentDeviceId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_deviceIdKey);
  }

  Future<String?> registerCurrentDevice() async {
    final response = await _apiClient.post(
      '/devices',
      body: _currentDevicePayload(),
    );
    if (response is! Map<String, dynamic>) return null;

    final deviceId =
        response['device_id']?.toString() ?? response['id']?.toString();
    if (deviceId == null || deviceId.isEmpty) return null;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_deviceIdKey, deviceId);
    return deviceId;
  }

  Future<String?> ensureRegistered() async {
    final existingId = await getCurrentDeviceId();
    if (existingId != null && existingId.isNotEmpty) {
      return existingId;
    }
    return registerCurrentDevice();
  }

  Future<bool> heartbeat({String? deviceId}) async {
    final id = deviceId ?? await ensureRegistered();
    if (id == null || id.isEmpty) return false;

    try {
      await _apiClient.post('/devices/$id/heartbeat');
      return true;
    } on ApiException catch (error) {
      if (error.statusCode == 404) {
        final registeredId = await registerCurrentDevice();
        if (registeredId == null || registeredId.isEmpty) return false;
        await _apiClient.post('/devices/$registeredId/heartbeat');
        return true;
      }
      rethrow;
    }
  }

  Map<String, dynamic> _currentDevicePayload() {
    final platform = _platformName();
    return {
      'name': kIsWeb ? 'Flutter Web 预览' : 'Flutter ${_platformLabel()}',
      'platform': platform,
      'app_version': 'flutter-preview',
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
