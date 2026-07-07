class PendingSyncChange {
  const PendingSyncChange({
    required this.localId,
    required this.entityType,
    required this.entityId,
    required this.action,
    required this.updatedAt,
    this.data,
    this.deviceId,
    this.retryCount = 0,
    this.lastError,
  });

  final String localId;
  final String entityType;
  final String entityId;
  final String action;
  final Map<String, dynamic>? data;
  final String? deviceId;
  final DateTime updatedAt;
  final int retryCount;
  final String? lastError;

  PendingSyncChange copyWith({
    String? localId,
    String? entityType,
    String? entityId,
    String? action,
    Map<String, dynamic>? data,
    String? deviceId,
    DateTime? updatedAt,
    int? retryCount,
    String? lastError,
  }) {
    return PendingSyncChange(
      localId: localId ?? this.localId,
      entityType: entityType ?? this.entityType,
      entityId: entityId ?? this.entityId,
      action: action ?? this.action,
      data: data ?? this.data,
      deviceId: deviceId ?? this.deviceId,
      updatedAt: updatedAt ?? this.updatedAt,
      retryCount: retryCount ?? this.retryCount,
      lastError: lastError,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'local_id': localId,
      'entity_type': entityType,
      'entity_id': entityId,
      'action': action,
      'data': data,
      'device_id': deviceId,
      'updated_at': updatedAt.toUtc().toIso8601String(),
      'retry_count': retryCount,
      'last_error': lastError,
    };
  }

  Map<String, dynamic> toPushJson() {
    return {
      'entity_type': entityType,
      'entity_id': entityId,
      'action': action,
      'data': data,
      'device_id': deviceId,
      'updated_at': updatedAt.toUtc().toIso8601String(),
    };
  }

  factory PendingSyncChange.fromJson(Map<String, dynamic> json) {
    return PendingSyncChange(
      localId: json['local_id']?.toString() ?? '',
      entityType: json['entity_type']?.toString() ?? '',
      entityId: json['entity_id']?.toString() ?? '',
      action: json['action']?.toString() ?? 'update',
      data: json['data'] is Map<String, dynamic>
          ? json['data'] as Map<String, dynamic>
          : null,
      deviceId: json['device_id']?.toString(),
      updatedAt: DateTime.tryParse(json['updated_at']?.toString() ?? '') ??
          DateTime.now(),
      retryCount: (json['retry_count'] as num?)?.toInt() ?? 0,
      lastError: json['last_error']?.toString(),
    );
  }
}

class SyncPushSummary {
  const SyncPushSummary({
    required this.accepted,
    required this.rejected,
    required this.skipped,
  });

  final int accepted;
  final int rejected;
  final int skipped;
}
