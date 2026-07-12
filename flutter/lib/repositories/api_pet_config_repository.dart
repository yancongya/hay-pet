import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../api/client.dart';
import '../models/pet_config.dart';
import 'default_pet_config.dart';
import 'pet_config_repository.dart';

class ApiPetConfigRepository implements PetConfigRepository {
  ApiPetConfigRepository(this._apiClient);

  static const _cacheKey = 'pet_config.cache.v1';

  final ApiClient _apiClient;

  @override
  Future<PetConfig> loadConfig({bool forceRefresh = false}) async {
    if (!forceRefresh) {
      final cached = await _loadCache();
      if (cached != null && !await _apiClient.hasToken()) return cached;
    }

    if (await _apiClient.hasToken()) {
      dynamic response;
      try {
        response = await _apiClient.get('/pet-config/effective');
      } catch (_) {
        final cached = await _loadCache();
        if (cached != null) return cached;
        return defaultPetConfig;
      }
      final config = PetConfig.fromJson(response as Map<String, dynamic>);
      try {
        await _saveCache(config);
      } catch (_) {
        // A fresh backend config is still valid even if local persistence fails.
      }
      return config;
    }

    final cached = await _loadCache();
    return cached ?? defaultPetConfig;
  }

  Future<PetConfig?> _loadCache() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_cacheKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      return PetConfig.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveCache(PetConfig config) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_cacheKey, jsonEncode(config.toJson()));
  }
}
