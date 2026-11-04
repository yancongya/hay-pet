import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/client.dart';
import '../models/pet_config.dart';
import 'default_pet_config.dart';
import 'pet_config_repository.dart';

class ApiPetConfigRepository implements PetConfigRepository {
  ApiPetConfigRepository(
    this._apiClient, {
    String? verifiedAccountId,
    bool Function()? isCurrentSession,
  })  : _verifiedAccountId = verifiedAccountId,
        _isCurrentSession = isCurrentSession;

  final ApiClient _apiClient;
  final String? _verifiedAccountId;
  final bool Function()? _isCurrentSession;
  int _request = 0;

  // Only an account verified for this session may reuse persistent config.
  // Standalone callers can still fetch, but never inherit an unknown owner.
  String? get _cacheKey {
    final accountId = _verifiedAccountId?.trim();
    if (accountId == null || accountId.isEmpty) return null;
    final backend = _apiClient.baseUrl.replaceFirst(RegExp(r'/+$'), '');
    final scope = jsonEncode([backend, accountId]);
    return 'pet_config.cache.v2.${sha256.convert(utf8.encode(scope))}';
  }

  bool _isCurrent(int request) =>
      request == _request && (_isCurrentSession?.call() ?? true);

  PetConfigLoadResult _bundled([Object? error]) => PetConfigLoadResult(
        config: defaultPetConfig,
        source: PetConfigSource.bundled,
        error: error,
      );

  @override
  Future<PetConfig> loadConfig({bool forceRefresh = false}) async =>
      (await loadConfigResult(forceRefresh: forceRefresh)).config;

  @override
  Future<PetConfigLoadResult> loadConfigResult({
    bool forceRefresh = false,
  }) async {
    final request = ++_request;
    try {
      if (!await _apiClient.hasToken() || !_isCurrent(request)) {
        return _bundled();
      }
      final response = await _apiClient.get('/pet-config/effective');
      if (!_isCurrent(request)) return _bundled();
      final config = _parseConfig(response);
      await _saveCache(config, request);
      if (!_isCurrent(request)) return _bundled();
      return PetConfigLoadResult(
        config: config,
        source: PetConfigSource.backend,
      );
    } catch (error) {
      if (!_isCurrent(request)) return _bundled();
      if (error is ApiException &&
          (error.statusCode == 401 || error.statusCode == 403)) {
        await _removeCache(request);
        return _isCurrent(request) ? _bundled(error) : _bundled();
      }
      final cached = await _loadCache();
      if (!_isCurrent(request)) return _bundled();
      return cached == null
          ? _bundled(error)
          : PetConfigLoadResult(
              config: cached,
              source: PetConfigSource.cache,
              error: error,
            );
    }
  }

  PetConfig _parseConfig(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['version'] is! num ||
        ['types', 'breeds', 'colors', 'avatar_presets']
            .any((key) => value[key] is! List)) {
      throw const FormatException('Invalid pet config response');
    }
    return PetConfig.fromJson(value);
  }

  Future<PetConfig?> _loadCache() async {
    final key = _cacheKey;
    if (key == null) return null;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(key);
      if (raw == null || raw.isEmpty) return null;
      return _parseConfig(jsonDecode(raw));
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveCache(PetConfig config, int request) async {
    final key = _cacheKey;
    if (key == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!_isCurrent(request)) return;
      await prefs.setString(key, jsonEncode(config.toJson()));
    } catch (_) {
      // A fresh backend config remains valid when local persistence fails.
    }
  }

  Future<void> _removeCache(int request) async {
    final key = _cacheKey;
    if (key == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_isCurrent(request)) await prefs.remove(key);
    } catch (_) {
      // Authentication rejection must still reach the caller.
    }
  }
}
