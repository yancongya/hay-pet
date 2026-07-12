class PetStorageStats {
  const PetStorageStats({
    required this.name,
    required this.recordCount,
    required this.mediaBytes,
    required this.totalBytes,
  });

  final String name;
  final int recordCount;
  final int mediaBytes;
  final int totalBytes;

  factory PetStorageStats.fromJson(Map<String, dynamic> json) {
    return PetStorageStats(
      name: json['pet_name'] as String? ?? '未命名宠物',
      recordCount: (json['record_count'] as num?)?.toInt() ?? 0,
      mediaBytes: (json['media_bytes'] as num?)?.toInt() ?? 0,
      totalBytes: (json['total_bytes'] as num?)?.toInt() ?? 0,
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
  });

  final String? userId;
  final int petCount;
  final int recordCount;
  final int mediaBytes;
  final int totalBytes;
  final DateTime? latestSyncAt;
  final List<PetStorageStats> pets;

  factory AccountStorageStats.fromJson(Map<String, dynamic> json) {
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
    );
  }
}

String formatStorageBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  return '${(bytes / 1024 / 1024).toStringAsFixed(2)} MB';
}
