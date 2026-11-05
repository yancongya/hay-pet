import 'dart:convert';

import '../models/sync_change.dart';
import '../utils/api_timestamp.dart';
import 'native_pet_restoration_plan.dart';
import 'sync_change_store.dart';

class NativePetRestorationJob {
  NativePetRestorationJob({
    required this.plan,
    required this.targetName,
    Map<String, Map<String, dynamic>> uploads = const {},
    Map<String, PendingSyncChange> requests = const {},
    Set<String> completed = const {},
    List<Map<String, dynamic>> previousAttempts = const [],
    this.lastError,
  })  : uploads = Map.unmodifiable({
          for (final entry in uploads.entries)
            entry.key: _immutableMap(entry.value),
        }),
        requests = Map.unmodifiable({
          for (final entry in requests.entries)
            entry.key: entry.value.copyWith(
                data: entry.value.data == null
                    ? null
                    : _immutableMap(entry.value.data!),
                lastError: entry.value.lastError),
        }),
        completed = Set.unmodifiable(completed),
        previousAttempts =
            List.unmodifiable(previousAttempts.map(_immutableMap));

  final NativePetRestorationPlan plan;
  final String targetName;
  final Map<String, Map<String, dynamic>> uploads;
  final Map<String, PendingSyncChange> requests;
  final Set<String> completed;
  final List<Map<String, dynamic>> previousAttempts;
  final String? lastError;

  NativePetRestorationJob copyWith({
    Map<String, Map<String, dynamic>>? uploads,
    Map<String, PendingSyncChange>? requests,
    Set<String>? completed,
    String? lastError,
  }) =>
      NativePetRestorationJob(
        plan: plan,
        targetName: targetName,
        uploads: uploads ?? this.uploads,
        requests: requests ?? this.requests,
        completed: completed ?? this.completed,
        previousAttempts: previousAttempts,
        lastError: lastError,
      );

  Map<String, dynamic> toJson() => {
        'version': 1,
        'plan': plan.toJson(),
        'target_name': targetName,
        'uploads': uploads,
        'requests': {
          for (final entry in requests.entries) entry.key: entry.value.toJson(),
        },
        'completed': completed.toList()..sort(),
        'previous_attempts': previousAttempts,
        'last_error': lastError,
      };

  factory NativePetRestorationJob.fromJson(Map<String, dynamic> value) {
    if (value['version'] != 1 ||
        value['target_name'] is! String ||
        (value['target_name'] as String).trim().isEmpty ||
        value['completed'] is! List ||
        value['previous_attempts'] is! List ||
        (value['last_error'] != null && value['last_error'] is! String)) {
      throw const FormatException('本机恢复进度格式无效，原始数据仍保留');
    }
    final plan = NativePetRestorationPlan.fromJson(_map(value['plan']));
    final requests = {
      for (final entry in _map(value['requests']).entries)
        entry.key:
            SyncChangeStore.decodePending(jsonEncode([_map(entry.value)]))
                .single,
    };
    final validEntries = {
      for (final entry in plan.entries) entry.key: entry,
      for (final entry in plan.entries)
        if (entry.type == 'pet') '${entry.key}:media': entry,
    };
    final completed = <String>{};
    for (final key in value['completed'] as List) {
      if (key is! String || !requests.containsKey(key) || !completed.add(key)) {
        throw const FormatException('本机恢复进度与已提交请求不一致');
      }
    }
    for (final entry in requests.entries) {
      final request = entry.value;
      final planned = validEntries[entry.key];
      final isUpdate =
          entry.key.endsWith(':media') || planned?.isRecordAttachment == true;
      if (planned == null ||
          request.localId !=
              '${request.entityType}:${request.entityId}:${request.action}:${request.updatedAt.microsecondsSinceEpoch}' ||
          request.entityType != planned.type ||
          request.action != (isUpdate ? 'update' : 'create') ||
          request.data?['id'] != request.entityId ||
          (planned.targetId != null && request.entityId != planned.targetId) ||
          (planned.isRecordAttachment &&
              (request.data?['source'] != 'record' ||
                  request.data?['record_id'] != planned.data['record_id'] ||
                  request.data?['record_type'] !=
                      planned.data['record_type'])) ||
          (request.entityType == 'pet'
              ? request.entityId != plan.targetPetId
              : request.data?['pet_id'] != plan.targetPetId)) {
        throw const FormatException('本机恢复请求与目标宠物不一致');
      }
      if (isUpdate) {
        final expected = request.data?['expected_updated_at'];
        if (expected is! String ||
            DateTime.tryParse(expected) == null ||
            request.updatedAt !=
                parseApiTimestamp(expected)
                    .add(const Duration(microseconds: 1)) ||
            (planned.isRecordAttachment &&
                request.data?['require_unmodified_record_attachment'] !=
                    true)) {
          throw const FormatException('本机恢复请求缺少有效版本保护，已停止执行，原始数据仍保留');
        }
      }
    }
    final uploads = {
      for (final entry in _map(value['uploads']).entries)
        entry.key: _map(entry.value),
    };
    if (uploads.keys.any((key) => !plan.mediaUrls.contains(key))) {
      throw const FormatException('本机恢复媒体不属于当前恢复计划');
    }
    for (final upload in uploads.values) {
      final url = upload['url'];
      final key = upload['storage_key'];
      final uri = url is String ? Uri.tryParse(url) : null;
      if (uri == null ||
          uri.hasScheme ||
          uri.hasAuthority ||
          uri.hasQuery ||
          uri.hasFragment ||
          key is! String ||
          url != '/uploads/$key' ||
          key.split('/').length != 3 ||
          key.split('/')[1] != plan.targetPetId ||
          key
              .split('/')
              .any((part) => part.isEmpty || part == '.' || part == '..') ||
          upload['size_bytes'] is! int ||
          (upload['size_bytes'] as int) <= 0 ||
          upload['mime_type'] is! String) {
        throw const FormatException('恢复附件的上传结果无效');
      }
    }
    if (completed.any((key) => !validEntries.containsKey(key))) {
      throw const FormatException('本机恢复步骤无效');
    }
    return NativePetRestorationJob(
      plan: plan,
      targetName: value['target_name'] as String,
      uploads: uploads,
      requests: requests,
      completed: completed,
      previousAttempts: (value['previous_attempts'] as List).map(_map).toList(),
      lastError: value['last_error'] as String?,
    );
  }

  static Map<String, dynamic> _map(Object? value) {
    if (value is! Map<String, dynamic>) {
      throw const FormatException('本机恢复进度格式无效');
    }
    return value;
  }

  static Map<String, dynamic> _immutableMap(Map<String, dynamic> value) =>
      Map.unmodifiable({
        for (final entry in value.entries) entry.key: _immutable(entry.value)
      });

  static Object? _immutable(Object? value) {
    if (value is Map<String, dynamic>) return _immutableMap(value);
    if (value is List) return List.unmodifiable(value.map(_immutable));
    if (value == null || value is String || value is bool || value is num) {
      return value;
    }
    throw const FormatException('恢复进度包含不可保存的数据');
  }
}
