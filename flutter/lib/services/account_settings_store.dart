import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'account_storage_scope.dart';
import 'sync_change_store.dart';
import 'sync_change_builder.dart';
import '../models/sync_change.dart';

class AccountSettingsStore {
  const AccountSettingsStore(this.scope);

  final AccountStorageScope scope;
  static final _operations = <String, Future<void>>{};
  String get preferenceKey => scope.preferenceKey('settings');

  Future<Map<String, dynamic>> read({bool Function()? isCurrentSession}) async {
    if (!scope.isUsable) return {};
    return _serialized(() async {
      _checkSession(isCurrentSession);
      final prefs = await SharedPreferences.getInstance();
      _checkSession(isCurrentSession);
      return decodeStored(prefs.getString(preferenceKey));
    });
  }

  Future<Map<String, dynamic>> update(
    Map<String, dynamic> patch, {
    bool Function()? isCurrentSession,
    Future<void> Function(Map<String, dynamic> snapshot)? afterPersist,
  }) async {
    final validated = normalizePatch(patch);
    return _serialized(() async {
      _checkSession(isCurrentSession);
      final prefs = await SharedPreferences.getInstance();
      _checkSession(isCurrentSession);
      final current = decodeStored(prefs.getString(preferenceKey));
      if (validated.isEmpty) return current;
      final next = merge(current, validated);
      await _persist(prefs, next,
          isCurrentSession: isCurrentSession, afterPersist: afterPersist);
      return next;
    });
  }

  Future<bool> applyRemote(
    Map<String, dynamic> patch, {
    required SyncChangeStore changeStore,
    bool Function()? isCurrentSession,
    DateTime? updatedAt,
  }) async {
    final validated = normalizePatch(patch);
    return _serialized(() async {
      _checkSession(isCurrentSession);
      if (!scope.isAccount) {
        throw StateError('Settings pull requires an account scope');
      }
      if (validated.isEmpty) return false;
      final pending = await changeStore.listPending();
      _checkSession(isCurrentSession);
      // Each queued settings change contains a complete settings snapshot.
      if (pending.any((change) => change.entityType == 'settings')) {
        return false;
      }
      final prefs = await SharedPreferences.getInstance();
      _checkSession(isCurrentSession);
      final next =
          merge(decodeStored(prefs.getString(preferenceKey)), validated);
      await _persist(prefs, next, isCurrentSession: isCurrentSession);
      return true;
    });
  }

  Future<PendingSyncChange> createSyncChange({
    required String key,
    required Map<String, dynamic> data,
    bool Function()? isCurrentSession,
  }) async {
    _checkSession(isCurrentSession);
    return settingsSyncChange(key: key, data: data);
  }

  Future<void> _persist(
    SharedPreferences prefs,
    Map<String, dynamic> next, {
    bool Function()? isCurrentSession,
    Future<void> Function(Map<String, dynamic>)? afterPersist,
  }) async {
    final previous = prefs.getString(preferenceKey);
    _checkSession(isCurrentSession);
    try {
      if (!await prefs.setString(preferenceKey, jsonEncode(next))) {
        throw StateError('Failed to persist account settings');
      }
      _checkSession(isCurrentSession);
      if (afterPersist != null) {
        await afterPersist(next);
        _checkSession(isCurrentSession);
      }
    } catch (_) {
      // A single preference value avoids partially written settings fields.
      // This rollback is not a transaction with Drift or the pending queue.
      final restored = previous == null
          ? await prefs.remove(preferenceKey)
          : await prefs.setString(preferenceKey, previous);
      if (!restored) throw StateError('Failed to restore account settings');
      rethrow;
    }
  }

  void _checkSession(bool Function()? isCurrentSession) {
    scope.requireUsable();
    if (isCurrentSession?.call() == false) {
      throw StateError('Session changed; retry with the current account');
    }
  }

  Future<T> _serialized<T>(Future<T> Function() operation) async {
    final key = preferenceKey;
    final previous = _operations[key];
    final completion = Completer<void>();
    _operations[key] = completion.future;
    try {
      if (previous != null) await previous;
      return await operation();
    } finally {
      if (identical(_operations[key], completion.future)) {
        _operations.remove(key);
      }
      completion.complete();
    }
  }

  static Map<String, dynamic> decodeStored(String? raw) {
    if (raw == null) return {};
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid account settings document');
    }
    return normalizePatch(decoded);
  }

  static Map<String, dynamic> merge(
          Map<String, dynamic> current, Map<String, dynamic> patch) =>
      {
        ...current,
        ...patch,
        if (patch.containsKey('media'))
          'media': {
            ...?(current['media'] as Map<String, dynamic>?),
            ...(patch['media'] as Map<String, dynamic>),
          },
      };

  static Map<String, dynamic> normalizePatch(Map<String, dynamic> input) {
    final result = <String, dynamic>{};
    final media = <String, dynamic>{};

    void put(Map<String, dynamic> target, String key, Object value) {
      if (target.containsKey(key) && target[key] != value) {
        throw FormatException('Conflicting settings aliases: $key');
      }
      target[key] = value;
    }

    void mediaValue(String rawKey, dynamic value) {
      final key = _mediaAliases[rawKey];
      if (key == null) return;
      if (key == 'allow_video') {
        if (value is! bool) throw FormatException('Invalid setting: $key');
      } else {
        // Preserve values between the UI presets, within its supported ceilings.
        final maximum = key == 'max_video_size' ? 100 : 10;
        if (value is! int || value < 1 || value > maximum) {
          throw FormatException('Invalid setting: $key');
        }
      }
      put(media, key, value as Object);
    }

    void fields(Map<String, dynamic> values) {
      for (final entry in values.entries) {
        if (entry.key.startsWith('media.')) {
          mediaValue(entry.key.substring('media.'.length), entry.value);
          continue;
        }
        final key = _aliases[entry.key];
        if (key == null) continue;
        final value = entry.value;
        if (key == 'media') {
          if (value is! Map<String, dynamic>) {
            throw const FormatException('Invalid setting: media');
          }
          for (final field in value.entries) {
            mediaValue(field.key, field.value);
          }
          continue;
        }
        final valid = switch (key) {
          'weight_unit' => const {'g', 'kg', 'lb'}.contains(value),
          'date_format' =>
            const {'YYYY-MM-DD', 'DD/MM/YYYY', 'MM/DD/YYYY'}.contains(value),
          'theme' => const {'light', 'dark', 'system'}.contains(value),
          'language' => const {'zh-CN', 'en'}.contains(value),
          'show_system_logs' => value is bool,
          _ => false,
        };
        if (!valid) throw FormatException('Invalid setting: $key');
        put(result, key, value as Object);
      }
    }

    fields(input);
    if (input.containsKey('settings')) {
      final nested = input['settings'];
      if (nested is! Map<String, dynamic>) {
        throw const FormatException('Invalid settings envelope');
      }
      fields(nested);
    }
    if (media.isNotEmpty) result['media'] = media;
    return result;
  }
}

const _aliases = {
  'weight_unit': 'weight_unit',
  'weightUnit': 'weight_unit',
  'date_format': 'date_format',
  'dateFormat': 'date_format',
  'theme': 'theme',
  'theme_mode': 'theme',
  'themeMode': 'theme',
  'language': 'language',
  'show_system_logs': 'show_system_logs',
  'showSystemLogs': 'show_system_logs',
  'media': 'media',
  'mediaSettings': 'media',
  'media_settings': 'media',
};

const _mediaAliases = {
  'max_avatar_size': 'max_avatar_size',
  'maxAvatarSize': 'max_avatar_size',
  'max_cover_size': 'max_cover_size',
  'maxCoverSize': 'max_cover_size',
  'max_record_photo_size': 'max_record_photo_size',
  'maxRecordPhotoSize': 'max_record_photo_size',
  'max_album_size': 'max_album_size',
  'maxAlbumSize': 'max_album_size',
  'max_video_size': 'max_video_size',
  'maxVideoSize': 'max_video_size',
  'allow_video': 'allow_video',
  'allowVideo': 'allow_video',
};
