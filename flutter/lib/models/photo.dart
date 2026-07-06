class PetPhoto {
  const PetPhoto({
    required this.id,
    required this.petId,
    required this.name,
    required this.url,
    this.type = 'image',
    this.source = 'manual',
    this.recordId,
    this.recordType,
    this.category,
    this.tags = const [],
    this.isFavorite = false,
    this.takenAt,
    required this.createdAt,
  });

  final String id;
  final String petId;
  final String name;
  final String url;
  final String type;
  final String source;
  final String? recordId;
  final String? recordType;
  final String? category;
  final List<String> tags;
  final bool isFavorite;
  final String? takenAt;
  final DateTime createdAt;

  bool get isVideo => type == 'video';
  bool get isRecordAttachment => source == 'record';

  PetPhoto copyWith({
    String? id,
    String? petId,
    String? name,
    String? url,
    String? type,
    String? source,
    String? recordId,
    String? recordType,
    String? category,
    List<String>? tags,
    bool? isFavorite,
    String? takenAt,
    DateTime? createdAt,
  }) {
    return PetPhoto(
      id: id ?? this.id,
      petId: petId ?? this.petId,
      name: name ?? this.name,
      url: url ?? this.url,
      type: type ?? this.type,
      source: source ?? this.source,
      recordId: recordId ?? this.recordId,
      recordType: recordType ?? this.recordType,
      category: category ?? this.category,
      tags: tags ?? this.tags,
      isFavorite: isFavorite ?? this.isFavorite,
      takenAt: takenAt ?? this.takenAt,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  factory PetPhoto.fromJson(Map<String, dynamic> json) {
    return PetPhoto(
      id: json['id'] as String,
      petId: json['pet_id'] as String,
      name: json['name'] as String,
      url: json['url'] as String,
      type: json['type'] as String? ?? 'image',
      source: json['source'] as String? ?? 'manual',
      recordId: json['record_id'] as String?,
      recordType: json['record_type'] as String?,
      category: json['category'] as String?,
      tags: _parseTags(json['tags']),
      isFavorite: json['is_favorite'] as bool? ?? false,
      takenAt: json['taken_at'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toApiJson() {
    return {
      'name': name,
      'url': url,
      'type': type,
      'source': source,
      'record_id': recordId,
      'record_type': recordType,
      'category': category,
      'tags': tags,
      'is_favorite': isFavorite,
      'taken_at': takenAt,
    };
  }
}

List<String> _parseTags(dynamic value) {
  if (value is List) {
    return value.map((item) => item.toString()).toList();
  }
  if (value is String && value.trim().isNotEmpty) {
    final trimmed = value.trim();
    if (trimmed.startsWith('[') && trimmed.endsWith(']')) {
      return trimmed
          .substring(1, trimmed.length - 1)
          .split(',')
          .map((item) => item.replaceAll('"', '').trim())
          .where((item) => item.isNotEmpty)
          .toList();
    }
    return [trimmed];
  }
  return const [];
}
