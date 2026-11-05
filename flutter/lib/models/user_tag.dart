import '../utils/api_timestamp.dart';

enum UserTagScope {
  photo,
  event,
  onlineLesson;

  String get apiValue => switch (this) {
        UserTagScope.photo => 'photo',
        UserTagScope.event => 'event',
        UserTagScope.onlineLesson => 'online_lesson',
      };

  static UserTagScope parse(String value) => switch (value) {
        'event' => UserTagScope.event,
        'online_lesson' => UserTagScope.onlineLesson,
        _ => UserTagScope.photo,
      };
}

class UserTag {
  const UserTag({
    required this.id,
    required this.userId,
    required this.scope,
    required this.name,
    required this.normalizedName,
    this.icon,
    this.color,
    this.sort = 0,
    this.enabled = true,
    this.version = 1,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String userId;
  final UserTagScope scope;
  final String name;
  final String normalizedName;
  final String? icon;
  final String? color;
  final int sort;
  final bool enabled;
  final int version;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  bool get isDeleted => deletedAt != null;

  factory UserTag.fromJson(Map<String, dynamic> json) {
    final createdAt = parseApiTimestamp(json['created_at'] as String);
    final updatedAt = json['updated_at'] as String?;
    final deletedAt = json['deleted_at'] as String?;
    return UserTag(
      id: json['id'].toString(),
      userId: json['user_id']?.toString() ?? '',
      scope: UserTagScope.parse(json['scope']?.toString() ?? 'photo'),
      name: json['name']?.toString() ?? '',
      normalizedName: json['normalized_name']?.toString() ?? '',
      icon: json['icon']?.toString(),
      color: json['color']?.toString(),
      sort: (json['sort'] as num?)?.toInt() ?? 0,
      enabled: json['enabled'] as bool? ?? true,
      version: (json['version'] as num?)?.toInt() ?? 1,
      createdAt: createdAt,
      updatedAt: updatedAt == null ? createdAt : parseApiTimestamp(updatedAt),
      deletedAt: deletedAt == null ? null : parseApiTimestamp(deletedAt),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'user_id': userId,
        'scope': scope.apiValue,
        'name': name,
        'normalized_name': normalizedName,
        'icon': icon,
        'color': color,
        'sort': sort,
        'enabled': enabled,
        'version': version,
        'created_at': createdAt.toUtc().toIso8601String(),
        'updated_at': updatedAt.toUtc().toIso8601String(),
        'deleted_at': deletedAt?.toUtc().toIso8601String(),
      };
}

class UserTagDraft {
  const UserTagDraft(
      {required this.scope,
      required this.name,
      this.icon,
      this.color,
      this.sort = 0,
      this.enabled = true});

  final UserTagScope scope;
  final String name;
  final String? icon;
  final String? color;
  final int sort;
  final bool enabled;

  Map<String, dynamic> toApiJson({String? id}) => {
        if (id != null) 'id': id,
        'scope': scope.apiValue,
        'name': name.trim(),
        'icon': icon,
        'color': color,
        'sort': sort,
        'enabled': enabled,
      };
}
