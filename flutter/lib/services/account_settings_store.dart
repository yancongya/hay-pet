import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'account_storage_scope.dart';
import 'sync_change_store.dart';
import 'sync_change_builder.dart';
import '../models/sync_change.dart';
import '../utils/api_timestamp.dart';
import 'settings_field_protocol.dart';

typedef SettingsFieldWriter = Future<void> Function(
    Map<String, dynamic> next, Future<void> Function()? afterPersist);

class AccountSettingsStore {
  const AccountSettingsStore(this.scope);

  final AccountStorageScope scope;
  static final _operations = <String, Future<void>>{};
  String get preferenceKey => scope.preferenceKey('settings');

  Future<T> fieldTransaction<T>(
          Future<T> Function(Map<String, dynamic>, SettingsFieldMetadata,
                  SettingsFieldWriter)
              operation,
          {bool Function()? isCurrentSession}) =>
      _serialized(() async {
        _checkSession(isCurrentSession);
        final prefs = await SharedPreferences.getInstance();
        _checkSession(isCurrentSession);
        final raw = prefs.getString(preferenceKey);
        final current = decodeStored(raw);
        final document = raw == null
            ? <String, dynamic>{}
            : jsonDecode(raw) as Map<String, dynamic>;
        final metadata =
            SettingsFieldMetadata.decode(document['__field_sync'] as String?);
        return operation(current, metadata, (next, afterPersist) async {
          await _persist(prefs, next,
              isCurrentSession: isCurrentSession,
              fieldMetadata: metadata.encode(),
              afterPersist:
                  afterPersist == null ? null : (_) => afterPersist());
        });
      });

  Future<Map<String, dynamic>> saveFields(Map<String, dynamic> patch,
      {required SyncChangeStore changeStore,
      bool enqueue = true,
      bool Function()? isCurrentSession}) {
    final requested = settingsLeaves(normalizePatch(patch));
    return fieldTransaction((current, metadata, write) async {
      final values = settingsLeaves(current);
      final changed = <String, dynamic>{
        for (final entry in requested.entries)
          if ((values[entry.key] ?? settingsDefaults[entry.key]) != entry.value)
            entry.key: entry.value
      };
      if (changed.isEmpty) return current;
      final pending = await changeStore.listPending();
      _checkSession(isCurrentSession);
      final next = merge(current, settingsPatch(changed));
      final changes = [
        if (enqueue)
          for (final entry in changed.entries)
            settingsFieldChange(
                entry.key, entry.value, metadata, pending, fieldNow())
      ];
      await write(next, () async {
        await changeStore.enqueueSettingsFields(changes,
            isCurrentSession: isCurrentSession);
      });
      return next;
    }, isCurrentSession: isCurrentSession);
  }

  DateTime fieldNow() => DateTime.now().toUtc();

  Future<Map<String, SettingsFieldVersion>> readFieldVersions(
          {bool Function()? isCurrentSession}) =>
      fieldTransaction(
          (current, metadata, write) async => Map.of(metadata.versions),
          isCurrentSession: isCurrentSession);

  Future<void> applyFieldSnapshot(Map<String, dynamic> response,
      {required SyncChangeStore changeStore,
      bool Function()? isCurrentSession}) {
    if (response['protocol_version'] != 2 ||
        response['settings'] is! Map<String, dynamic>) {
      throw const FormatException('服务器设置协议无效，请升级后重试');
    }
    final incoming = settingsLeaves(
        normalizePatch(response['settings'] as Map<String, dynamic>));
    if (incoming.length != settingsDefaults.length) {
      throw const FormatException('服务器设置快照不完整，已保留本地数据');
    }
    final versions =
        SettingsFieldMetadata.parseVersions(response['field_versions']);
    return fieldTransaction((current, metadata, write) async {
      if (!scope.isAccount) throw StateError('设置同步需要已确认的登录账号');
      final before = metadata.encode();
      final pending = await changeStore.listPending();
      _checkSession(isCurrentSession);
      final next =
          mergeSettingsFields(current, incoming, versions, metadata, pending);
      if (jsonEncode(current) != jsonEncode(next) ||
          before != metadata.encode()) {
        await write(next, null);
      }
    }, isCurrentSession: isCurrentSession);
  }

  Future<bool> applySettingsChange(Map<String, dynamic> change,
      {required SyncChangeStore changeStore,
      bool Function()? isCurrentSession}) {
    final id = change['entity_id'];
    final action = change['action'];
    if (id is! String || id.trim().isEmpty || action is! String) {
      throw const FormatException('设置同步标识无效');
    }
    final rawData = change['data'];
    if (action != 'delete' &&
        rawData != null &&
        rawData is! Map<String, dynamic>) {
      throw const FormatException('设置同步内容无效');
    }
    // Historical delete writers sometimes retained their previous payload.
    final data = rawData is Map<String, dynamic> ? rawData : null;
    return fieldTransaction((current, metadata, write) async {
      if (!scope.isAccount) throw StateError('设置同步需要已确认的登录账号');
      final revision = change['change_id'];
      var incoming = scopedSettingsLeaves(id, action, data, metadata);
      final canonicalId = canonicalEntityId(id);
      final opaqueDelete = action == 'delete' &&
          data?['protocol_version'] != 2 &&
          !settingsDefaults.containsKey(canonicalId) &&
          canonicalId != 'media';
      if (opaqueDelete && revision is int && revision > 0) {
        // A cursor retry must not expand a deletion after later fields arrive.
        final fields = metadata.legacyDeleteScopes
            .putIfAbsent('$revision', () => incoming.keys.toSet());
        incoming = {for (final field in fields) field: settingsDefaults[field]};
        if (incoming.isEmpty) await write(current, null);
      }
      if (incoming.isEmpty) return false;
      final stamp = change['updated_at'];
      if (revision is! int || revision <= 0 || stamp is! String) {
        throw const FormatException('设置同步缺少有效字段版本');
      }
      final version = SettingsFieldVersion(revision, parseApiTimestamp(stamp));
      final pending = await changeStore.listPending();
      _checkSession(isCurrentSession);
      final next = mergeSettingsFields(current, incoming,
          {for (final leaf in incoming.keys) leaf: version}, metadata, pending,
          legacy: data?['protocol_version'] != 2);
      if (data?['protocol_version'] != 2 && action != 'delete') {
        metadata.legacyScopes.putIfAbsent(id, () => {}).addAll(incoming.keys);
      }
      await write(next, null);
      return true;
    }, isCurrentSession: isCurrentSession);
  }

  Future<void> acknowledgeFields(
          {required List<PendingSyncChange> submitted,
          required Map<String, SettingsFieldReceipt> receipts,
          required SyncChangeStore changeStore,
          required Future<void> Function() reconcile,
          bool Function()? isCurrentSession}) =>
      fieldTransaction((current, metadata, write) async {
        final pending = await changeStore.listPending();
        _checkSession(isCurrentSession);
        acknowledgeSettingsFields(
            current, metadata, pending, submitted, receipts);
        await write(current, reconcile);
      }, isCurrentSession: isCurrentSession);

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
    // This can run inside update's serialized afterPersist callback.
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(preferenceKey);
    final document = raw == null
        ? <String, dynamic>{}
        : jsonDecode(raw) as Map<String, dynamic>;
    final metadata =
        SettingsFieldMetadata.decode(document['__field_sync'] as String?);
    final pending = await SyncChangeStore.scoped(scope).listPending();
    _checkSession(isCurrentSession);
    final stamp = settingsWriteTime(
        scopedSettingsLeaves(key, 'update', data, metadata).keys.toSet(),
        metadata,
        pending,
        fieldNow());
    return settingsSyncChange(key: key, data: data).copyWith(
        updatedAt: stamp,
        localId: 'settings:$key:update:${stamp.microsecondsSinceEpoch}');
  }

  Future<void> _persist(
    SharedPreferences prefs,
    Map<String, dynamic> next, {
    bool Function()? isCurrentSession,
    Future<void> Function(Map<String, dynamic>)? afterPersist,
    String? fieldMetadata,
  }) async {
    final previous = prefs.getString(preferenceKey);
    final oldMetadata = previous == null
        ? null
        : (jsonDecode(previous) as Map<String, dynamic>)['__field_sync'];
    final metadata = fieldMetadata ?? oldMetadata;
    _checkSession(isCurrentSession);
    try {
      if (!await prefs.setString(
          preferenceKey,
          jsonEncode({
            ...next,
            if (metadata != null) '__field_sync': metadata,
          }))) {
        throw StateError('设置保存失败，请重试');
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
      if (!restored) throw StateError('设置恢复失败，已停止同步，请重试');
      rethrow;
    }
  }

  void _checkSession(bool Function()? isCurrentSession) {
    scope.requireUsable();
    if (isCurrentSession?.call() == false) {
      throw StateError('登录账号已变更，请重试');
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
      value ??= settingsDefaults['media.$key'];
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
        final value = entry.value ?? settingsDefaults[key];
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

  static String canonicalEntityId(String id) {
    if (id.startsWith('media.')) {
      final leaf = _mediaAliases[id.substring(6)];
      return leaf == null ? id : 'media.$leaf';
    }
    return _aliases[id] ?? id;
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
