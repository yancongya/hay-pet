class StorageCategoryStats {
  const StorageCategoryStats({
    required this.count,
    required this.bytes,
    this.fileBytes,
    this.metadataBytes,
  });

  final int count;
  final int bytes;
  final int? fileBytes;
  final int? metadataBytes;

  factory StorageCategoryStats.fromJson(Map<String, dynamic> json) {
    return StorageCategoryStats(
      count: _storageInt(json['count']) ?? 0,
      bytes: _storageInt(json['bytes']) ?? 0,
      fileBytes: _storageInt(json['file_bytes']),
      metadataBytes: _storageInt(json['metadata_bytes']),
    );
  }
}

class PetStorageStats {
  const PetStorageStats({
    this.petId,
    required this.name,
    required this.recordCount,
    required this.mediaBytes,
    required this.totalBytes,
    this.structuredBytes,
    this.mediaFileCount,
    this.categories = const {},
  });

  final String? petId;
  final String name;
  final int recordCount;
  final int mediaBytes;
  final int totalBytes;
  final int? structuredBytes;
  final int? mediaFileCount;
  final Map<String, StorageCategoryStats> categories;

  factory PetStorageStats.fromJson(Map<String, dynamic> json) {
    return PetStorageStats(
      petId: json['pet_id']?.toString(),
      name: json['pet_name'] as String? ?? '未命名宠物',
      recordCount: (json['record_count'] as num?)?.toInt() ?? 0,
      mediaBytes: (json['media_bytes'] as num?)?.toInt() ?? 0,
      totalBytes: (json['total_bytes'] as num?)?.toInt() ?? 0,
      structuredBytes: _storageInt(json['structured_bytes']),
      mediaFileCount: _storageInt(json['media_file_count']),
      categories: _storageCategories(json['categories']),
    );
  }
}

class AccountStorageStats {
  const AccountStorageStats({
    this.userId,
    required this.petCount,
    required this.recordCount,
    required this.mediaBytes,
    required this.totalBytes,
    required this.latestSyncAt,
    this.pets = const [],
    this.schemaVersion = 1,
    this.structuredBytes,
    this.accountStructuredBytes,
    this.mediaFileCount,
    this.unassignedMediaBytes,
    this.pendingUploadBytes,
    this.measurementComplete = false,
    this.warnings = const [],
    this.categories = const {},
  });

  final String? userId;
  final int petCount;
  final int recordCount;
  final int mediaBytes;
  final int totalBytes;
  final DateTime? latestSyncAt;
  final List<PetStorageStats> pets;
  final int schemaVersion;
  final int? structuredBytes;
  final int? accountStructuredBytes;
  final int? mediaFileCount;
  final int? unassignedMediaBytes;
  final int? pendingUploadBytes;
  final bool measurementComplete;
  final List<String> warnings;
  final Map<String, StorageCategoryStats> categories;

  bool get hasDetailedMeasurement =>
      schemaVersion >= 2 &&
      mediaBytes >= 0 &&
      totalBytes >= 0 &&
      structuredBytes != null &&
      mediaFileCount != null &&
      unassignedMediaBytes != null &&
      pendingUploadBytes != null;

  factory AccountStorageStats.fromJson(Map<String, dynamic> json) {
    final version = _storageInt(json['schema_version']) ?? 1;
    if (version >= 2 &&
        (_storageInt(json['media_bytes']) == null ||
            _storageInt(json['total_bytes']) == null)) {
      throw const FormatException('Invalid measured storage totals');
    }
    return AccountStorageStats(
      userId: json['user_id']?.toString(),
      petCount: (json['pet_count'] as num?)?.toInt() ?? 0,
      recordCount: (json['record_count'] as num?)?.toInt() ?? 0,
      mediaBytes: (json['media_bytes'] as num?)?.toInt() ?? 0,
      totalBytes: (json['total_bytes'] as num?)?.toInt() ?? 0,
      latestSyncAt: DateTime.tryParse(json['latest_sync_at']?.toString() ?? ''),
      pets: (json['pets'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(PetStorageStats.fromJson)
          .toList(),
      schemaVersion: version,
      structuredBytes: _storageInt(json['structured_bytes']),
      accountStructuredBytes: _storageInt(json['account_structured_bytes']),
      mediaFileCount: _storageInt(json['media_file_count']),
      unassignedMediaBytes: _storageInt(json['unassigned_media_bytes']),
      pendingUploadBytes: _storageInt(json['pending_upload_bytes']),
      measurementComplete: json['measurement_complete'] == true,
      warnings: (json['warnings'] as List<dynamic>? ?? const [])
          .whereType<String>()
          .toList(),
      categories: _storageCategories(json['categories']),
    );
  }
}

int? _storageInt(dynamic value) {
  if (value is int) return value >= 0 ? value : null;
  if (value is double &&
      value.isFinite &&
      value >= 0 &&
      value == value.truncateToDouble()) {
    return value.toInt();
  }
  return null;
}

Map<String, StorageCategoryStats> _storageCategories(dynamic value) {
  if (value is! Map<String, dynamic>) return const {};
  return {
    for (final entry in value.entries)
      if (entry.value is Map<String, dynamic>)
        entry.key:
            StorageCategoryStats.fromJson(entry.value as Map<String, dynamic>),
  };
}

String formatStorageBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  return '${(bytes / 1024 / 1024).toStringAsFixed(2)} MB';
}
