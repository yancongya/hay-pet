import 'dart:convert';

import '../models/sync_change.dart';
import 'account_settings_store.dart';

const settingsDefaults = <String, dynamic>{
  'weight_unit': 'g',
  'date_format': 'YYYY-MM-DD',
  'theme': 'system',
  'language': 'zh-CN',
  'show_system_logs': true,
  'media.max_avatar_size': 5,
  'media.max_cover_size': 5,
  'media.max_record_photo_size': 5,
  'media.max_album_size': 10,
  'media.max_video_size': 50,
  'media.allow_video': true,
};

Map<String, dynamic> settingsLeaves(Map<String, dynamic> patch) => {
      for (final entry in patch.entries)
        if (entry.key != 'media') entry.key: entry.value,
      if (patch['media'] is Map<String, dynamic>)
        for (final entry in (patch['media'] as Map<String, dynamic>).entries)
          'media.${entry.key}': entry.value,
    };

Map<String, dynamic> settingsPatch(Map<String, dynamic> leaves) => {
      for (final entry in leaves.entries)
        if (!entry.key.startsWith('media.')) entry.key: entry.value,
      if (leaves.keys.any((key) => key.startsWith('media.')))
        'media': {
          for (final entry in leaves.entries)
            if (entry.key.startsWith('media.'))
              entry.key.substring(6): entry.value,
        },
    };

class SettingsFieldVersion {
  const SettingsFieldVersion(this.revision, this.updatedAt);
  final int revision;
  final DateTime updatedAt;

  factory SettingsFieldVersion.fromJson(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['revision'] is! int ||
        value['revision'] <= 0) {
      throw const FormatException('设置同步缺少有效字段版本');
    }
    return SettingsFieldVersion(
        value['revision'] as int, settingsTimestamp(value['updated_at']));
  }

  Map<String, dynamic> toJson() => {
        'revision': revision,
        'updated_at': updatedAt.toUtc().toIso8601String(),
      };
}

DateTime settingsTimestamp(Object? value) {
  if (value is! String || !RegExp(r'(Z|[+-]00:00)$').hasMatch(value)) {
    throw const FormatException('设置同步缺少有效 UTC 时间');
  }
  final parsed = DateTime.tryParse(value);
  if (parsed == null) throw const FormatException('设置同步时间无效');
  return parsed.toUtc();
}

class SettingsFieldMetadata {
  SettingsFieldMetadata(
      {Map<String, SettingsFieldVersion>? versions,
      Map<String, SettingsFieldVersion>? observedVersions,
      Map<String, Set<String>>? legacyScopes,
      Map<String, DateTime>? legacyTimestamps,
      Map<String, Set<String>>? legacyDeleteScopes})
      : versions = versions ?? {},
        observedVersions = observedVersions ?? {},
        legacyScopes = legacyScopes ?? {},
        legacyTimestamps = legacyTimestamps ?? {},
        legacyDeleteScopes = legacyDeleteScopes ?? {};
  final Map<String, SettingsFieldVersion> versions;
  // Pending edits retain their value/version, but newer writes need this clock.
  final Map<String, SettingsFieldVersion> observedVersions;
  final Map<String, Set<String>> legacyScopes;
  final Map<String, DateTime> legacyTimestamps;
  final Map<String, Set<String>> legacyDeleteScopes;

  factory SettingsFieldMetadata.fromLegacy(
      String? raw, Map<String, dynamic> snapshot, int? versionMicros) {
    final metadata = SettingsFieldMetadata.decode(raw);
    if (raw == null && versionMicros != null) {
      final stamp =
          DateTime.fromMicrosecondsSinceEpoch(versionMicros, isUtc: true);
      for (final leaf in settingsLeaves(snapshot).keys) {
        metadata.legacyTimestamps[leaf] = stamp;
      }
    }
    return metadata;
  }

  factory SettingsFieldMetadata.decode(String? raw) {
    if (raw == null) return SettingsFieldMetadata();
    final data = jsonDecode(raw);
    if (data is! Map<String, dynamic> ||
        data['fields'] is! Map<String, dynamic> ||
        data['legacy_scopes'] is! Map<String, dynamic>) {
      throw const FormatException('本地设置字段版本损坏，已保留原始数据');
    }
    final scopes = <String, Set<String>>{};
    for (final entry
        in (data['legacy_scopes'] as Map<String, dynamic>).entries) {
      if (entry.value is! List ||
          (entry.value as List)
              .any((key) => !settingsDefaults.containsKey(key))) {
        throw const FormatException('本地旧设置范围损坏，已保留原始数据');
      }
      scopes[entry.key] = (entry.value as List).cast<String>().toSet();
    }
    final timestamps = data['legacy_timestamps'];
    final deletes = data['legacy_deletes'];
    if (timestamps != null &&
        (timestamps is! Map<String, dynamic> ||
            timestamps.keys.any((key) => !settingsDefaults.containsKey(key)))) {
      throw const FormatException('本地旧设置时间损坏，已保留原始数据');
    }
    if (deletes != null &&
        (deletes is! Map<String, dynamic> ||
            deletes.entries.any((entry) =>
                (int.tryParse(entry.key) ?? 0) <= 0 ||
                entry.value is! List ||
                (entry.value as List)
                    .any((key) => !settingsDefaults.containsKey(key))))) {
      throw const FormatException('本地旧设置删除范围损坏，已保留原始数据');
    }
    return SettingsFieldMetadata(
        versions: parseVersions(data['fields']),
        observedVersions: data.containsKey('observed_fields')
            ? parseVersions(data['observed_fields'])
            : null,
        legacyScopes: scopes,
        legacyTimestamps: timestamps == null
            ? null
            : {
                for (final entry
                    in (timestamps as Map<String, dynamic>).entries)
                  entry.key: settingsTimestamp(entry.value),
              },
        legacyDeleteScopes: deletes == null
            ? null
            : {
                for (final entry in (deletes as Map<String, dynamic>).entries)
                  entry.key: (entry.value as List).cast<String>().toSet(),
              });
  }

  static Map<String, SettingsFieldVersion> parseVersions(Object? raw) {
    if (raw is! Map<String, dynamic>) {
      throw const FormatException('设置同步字段版本格式无效');
    }
    return {
      for (final entry in raw.entries)
        if (settingsDefaults.containsKey(entry.key))
          entry.key: SettingsFieldVersion.fromJson(entry.value),
    };
  }

  String encode() => jsonEncode({
        'fields': {for (final e in versions.entries) e.key: e.value.toJson()},
        if (observedVersions.isNotEmpty)
          'observed_fields': {
            for (final e in observedVersions.entries) e.key: e.value.toJson()
          },
        'legacy_scopes': {
          for (final e in legacyScopes.entries) e.key: e.value.toList()..sort()
        },
        if (legacyTimestamps.isNotEmpty)
          'legacy_timestamps': {
            for (final e in legacyTimestamps.entries)
              e.key: e.value.toUtc().toIso8601String(),
          },
        if (legacyDeleteScopes.isNotEmpty)
          'legacy_deletes': {
            for (final e in legacyDeleteScopes.entries)
              e.key: e.value.toList()..sort(),
          },
      });
}

class SettingsFieldReceipt {
  const SettingsFieldReceipt(this.version, this.fields);
  final SettingsFieldVersion version;
  final Set<String> fields;

  factory SettingsFieldReceipt.fromJson(
      Map<String, dynamic> raw, PendingSyncChange change) {
    final fields = raw['settings_fields'];
    if (fields is! List ||
        (change.data?['protocol_version'] == 2 && fields.isEmpty) ||
        fields.any((field) => !settingsDefaults.containsKey(field)) ||
        fields.toSet().length != fields.length) {
      throw const FormatException('设置同步回执缺少有效字段，请升级服务器后重试');
    }
    final expected = scopedSettingsLeaves(change.entityId, change.action,
            change.data, SettingsFieldMetadata())
        .keys
        .toSet();
    final canonicalId = AccountSettingsStore.canonicalEntityId(change.entityId);
    final unscopedLegacyDelete = change.data?['protocol_version'] != 2 &&
        change.action == 'delete' &&
        !settingsDefaults.containsKey(canonicalId) &&
        canonicalId != 'media';
    if (!unscopedLegacyDelete &&
        (fields.length != expected.length || !expected.containsAll(fields))) {
      throw const FormatException('设置同步回执字段不匹配，已保留待同步更改');
    }
    return SettingsFieldReceipt(
        SettingsFieldVersion.fromJson({
          'revision': raw['settings_revision'],
          'updated_at': raw['effective_updated_at']
        }),
        fields.cast<String>().toSet());
  }
}

Map<String, dynamic> scopedSettingsLeaves(String id, String action,
    Map<String, dynamic>? data, SettingsFieldMetadata metadata) {
  final v2 = data?['protocol_version'] == 2;
  if (v2 && !settingsDefaults.containsKey(id)) {
    throw const FormatException('设置 v2 必须指定一个有效字段');
  }
  final originalId = id;
  if (!v2) id = AccountSettingsStore.canonicalEntityId(id);
  if (action == 'delete') {
    final keys = settingsDefaults.containsKey(id)
        ? {id}
        : id == 'media'
            ? settingsDefaults.keys.where((k) => k.startsWith('media.')).toSet()
            : metadata.legacyScopes[originalId] ?? <String>{};
    return {for (final key in keys) key: settingsDefaults[key]};
  }
  if (!const {'create', 'update'}.contains(action)) {
    throw const FormatException('设置同步操作或内容无效');
  }
  if (data == null) return {};
  final leaves = settingsLeaves(AccountSettingsStore.normalizePatch(data));
  if (v2) {
    final nested = data['settings'];
    if (nested is! Map<String, dynamic> ||
        leaves.length != 1 ||
        data.keys
            .any((key) => key != 'settings' && key != 'protocol_version') ||
        !leaves.containsKey(id) ||
        jsonEncode(nested) != jsonEncode(settingsPatch(leaves)) &&
            jsonEncode(nested) != jsonEncode(settingsPatch({id: null}))) {
      throw const FormatException('设置 v2 必须只包含指定的规范字段');
    }
  }
  if (settingsDefaults.containsKey(id)) {
    return {if (leaves.containsKey(id)) id: leaves[id]};
  }
  if (id == 'media') {
    return {
      for (final entry in leaves.entries)
        if (entry.key.startsWith('media.')) entry.key: entry.value
    };
  }
  return leaves;
}

Set<String> pendingSettingsLeaves(
        Iterable<PendingSyncChange> pending, SettingsFieldMetadata metadata) =>
    {
      for (final change in pending)
        if (change.entityType == 'settings')
          ...scopedSettingsLeaves(
                  change.entityId, change.action, change.data, metadata)
              .keys,
    };

DateTime settingsWriteTime(Set<String> leaves, SettingsFieldMetadata metadata,
    Iterable<PendingSyncChange> pending, DateTime now) {
  var micros = now.microsecondsSinceEpoch;
  for (final leaf in leaves) {
    final legacy = metadata.legacyTimestamps[leaf]?.microsecondsSinceEpoch;
    if (legacy != null && micros <= legacy) micros = legacy + 1;
    for (final version in [
      metadata.versions[leaf],
      metadata.observedVersions[leaf]
    ]) {
      final known = version?.updatedAt.microsecondsSinceEpoch;
      if (known != null && micros <= known) micros = known + 1;
    }
  }
  for (final change in pending) {
    if (change.entityType == 'settings' &&
        scopedSettingsLeaves(
                change.entityId, change.action, change.data, metadata)
            .keys
            .any(leaves.contains) &&
        micros <= change.updatedAt.microsecondsSinceEpoch) {
      micros = change.updatedAt.microsecondsSinceEpoch + 1;
    }
  }
  return DateTime.fromMicrosecondsSinceEpoch(micros, isUtc: true);
}

PendingSyncChange settingsFieldChange(
    String leaf,
    dynamic value,
    SettingsFieldMetadata metadata,
    Iterable<PendingSyncChange> pending,
    DateTime now) {
  final stamp = settingsWriteTime({leaf}, metadata, pending, now);
  final micros = stamp.microsecondsSinceEpoch;
  return PendingSyncChange(
      localId: 'settings:$leaf:update:$micros',
      entityType: 'settings',
      entityId: leaf,
      action: 'update',
      updatedAt: stamp,
      data: {
        'protocol_version': 2,
        'settings': settingsPatch({leaf: value})
      });
}

Map<String, dynamic> mergeSettingsFields(
    Map<String, dynamic> current,
    Map<String, dynamic> incoming,
    Map<String, SettingsFieldVersion> versions,
    SettingsFieldMetadata metadata,
    List<PendingSyncChange> pending,
    {bool legacy = false}) {
  final next = settingsLeaves(current);
  final protected = pendingSettingsLeaves(pending, metadata);
  for (final entry in incoming.entries) {
    final version = versions[entry.key];
    // Missing server history must not turn a migrated/local value into a reset.
    if (version == null) continue;
    if (protected.contains(entry.key)) {
      final observed =
          metadata.observedVersions[entry.key] ?? metadata.versions[entry.key];
      if (observed == null ||
          _compareFieldVersions(version, observed, legacy) > 0) {
        metadata.observedVersions[entry.key] = version;
      }
      continue;
    }
    final legacyStamp = metadata.legacyTimestamps[entry.key];
    if (legacyStamp != null) {
      if (version.updatedAt.isBefore(legacyStamp)) continue;
      if (version.updatedAt == legacyStamp && next[entry.key] != entry.value) {
        throw StateError('旧设置时间版本冲突，已保留本地更改');
      }
    }
    final previous = metadata.versions[entry.key];
    if (previous != null) {
      final order = legacy && version.updatedAt != previous.updatedAt
          ? version.updatedAt.compareTo(previous.updatedAt)
          : version.revision.compareTo(previous.revision);
      if (order < 0) continue;
      if (order == 0 &&
          next.containsKey(entry.key) &&
          next[entry.key] != entry.value) {
        throw StateError('设置字段版本冲突，已保留本地更改');
      }
    }
    next[entry.key] = entry.value;
    metadata.versions[entry.key] = version;
    metadata.legacyTimestamps.remove(entry.key);
    final observed = metadata.observedVersions[entry.key];
    if (observed != null &&
        _compareFieldVersions(version, observed, legacy) >= 0) {
      metadata.observedVersions.remove(entry.key);
    }
  }
  return settingsPatch(next);
}

int _compareFieldVersions(
        SettingsFieldVersion left, SettingsFieldVersion right, bool legacy) =>
    legacy && left.updatedAt != right.updatedAt
        ? left.updatedAt.compareTo(right.updatedAt)
        : left.revision.compareTo(right.revision);

void acknowledgeSettingsFields(
    Map<String, dynamic> current,
    SettingsFieldMetadata metadata,
    List<PendingSyncChange> pending,
    List<PendingSyncChange> submitted,
    Map<String, SettingsFieldReceipt> receipts) {
  final snapshots = {
    for (final item in submitted) item.localId: jsonEncode(item.toJson())
  };
  for (final item in submitted) {
    final receipt = receipts[item.localId];
    if (receipt == null) continue;
    for (final leaf in receipt.fields) {
      final observed =
          metadata.observedVersions[leaf] ?? metadata.versions[leaf];
      if (observed == null || receipt.version.revision > observed.revision) {
        metadata.observedVersions[leaf] = receipt.version;
      }
    }
  }
  final values = settingsLeaves(current);
  for (final item in pending) {
    final receipt = receipts[item.localId];
    if (receipt == null ||
        snapshots[item.localId] != jsonEncode(item.toJson())) {
      continue;
    }
    final newer = pendingSettingsLeaves(
        pending.where((other) =>
            other.localId != item.localId &&
            other.updatedAt.isAfter(item.updatedAt)),
        metadata);
    final accepted = item.action == 'delete'
        ? {for (final leaf in receipt.fields) leaf: settingsDefaults[leaf]}
        : scopedSettingsLeaves(item.entityId, item.action, item.data, metadata);
    for (final leaf in receipt.fields) {
      if (newer.contains(leaf) || values[leaf] != accepted[leaf]) continue;
      final previous = metadata.versions[leaf];
      if (previous == null || receipt.version.revision > previous.revision) {
        metadata.versions[leaf] = receipt.version;
        metadata.legacyTimestamps.remove(leaf);
      }
      final observed = metadata.observedVersions[leaf];
      if (observed != null && receipt.version.revision >= observed.revision) {
        metadata.observedVersions.remove(leaf);
      }
    }
  }
}
