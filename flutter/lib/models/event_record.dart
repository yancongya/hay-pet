import 'dart:convert';

class EventRecord {
  final String id;
  final String petId;
  final String recordType;
  final String description;
  final String date;
  final String? notes;
  final List<String> images;
  final Map<String, dynamic> metadata;
  final List<String> tagIds;
  final String eventCategory;
  final String recurrenceType;
  final int recurrenceInterval;
  final String? reminderTime;
  final int totalCheckins;
  final int missedCount;
  final int streak;
  final String? lastCheckinDate;
  final String? parentTaskId;
  final String? checkinDate;
  final String? nextDueDate;
  final DateTime createdAt;
  final DateTime updatedAt;

  const EventRecord({
    required this.id,
    required this.petId,
    required this.recordType,
    required this.description,
    required this.date,
    this.notes,
    this.images = const [],
    this.metadata = const {},
    this.tagIds = const [],
    this.eventCategory = 'normal',
    this.recurrenceType = 'none',
    this.recurrenceInterval = 1,
    this.reminderTime,
    this.totalCheckins = 0,
    this.missedCount = 0,
    this.streak = 0,
    this.lastCheckinDate,
    this.parentTaskId,
    this.checkinDate,
    this.nextDueDate,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isCheckinTask => eventCategory == 'checkin_task';
  bool get isCheckinRecord => eventCategory == 'checkin_record';
  bool get isSystem => eventCategory == 'system';
  bool get isRecurring => recurrenceType != 'none';

  EventRecord copyWith({
    String? id,
    String? petId,
    String? recordType,
    String? description,
    String? date,
    String? notes,
    List<String>? images,
    Map<String, dynamic>? metadata,
    List<String>? tagIds,
    String? eventCategory,
    String? recurrenceType,
    int? recurrenceInterval,
    String? reminderTime,
    int? totalCheckins,
    int? missedCount,
    int? streak,
    String? lastCheckinDate,
    String? parentTaskId,
    String? checkinDate,
    String? nextDueDate,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return EventRecord(
      id: id ?? this.id,
      petId: petId ?? this.petId,
      recordType: recordType ?? this.recordType,
      description: description ?? this.description,
      date: date ?? this.date,
      notes: notes ?? this.notes,
      images: images ?? this.images,
      metadata: metadata ?? this.metadata,
      tagIds: tagIds ?? this.tagIds,
      eventCategory: eventCategory ?? this.eventCategory,
      recurrenceType: recurrenceType ?? this.recurrenceType,
      recurrenceInterval: recurrenceInterval ?? this.recurrenceInterval,
      reminderTime: reminderTime ?? this.reminderTime,
      totalCheckins: totalCheckins ?? this.totalCheckins,
      missedCount: missedCount ?? this.missedCount,
      streak: streak ?? this.streak,
      lastCheckinDate: lastCheckinDate ?? this.lastCheckinDate,
      parentTaskId: parentTaskId ?? this.parentTaskId,
      checkinDate: checkinDate ?? this.checkinDate,
      nextDueDate: nextDueDate ?? this.nextDueDate,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory EventRecord.fromJson(Map<String, dynamic> json) {
    final createdAt = DateTime.parse(json['created_at'] as String);
    final updatedAtText = json['updated_at'] as String?;
    final rawImages = json['images'];
    return EventRecord(
      id: json['id'] as String,
      petId: json['pet_id'] as String,
      recordType: json['record_type'] as String,
      description: json['description'] as String? ?? '',
      date: json['date'] as String,
      notes: json['notes'] as String?,
      images: rawImages is List
          ? rawImages.map((image) => image.toString()).toList()
          : const [],
      metadata: _parseMetadata(json['metadata']),
      tagIds: _parseStringList(json['tag_ids']),
      eventCategory: json['event_category'] as String? ?? 'normal',
      recurrenceType: json['recurrence_type'] as String? ?? 'none',
      recurrenceInterval: json['recurrence_interval'] as int? ?? 1,
      reminderTime: json['reminder_time'] as String?,
      totalCheckins: json['total_checkins'] as int? ?? 0,
      missedCount: json['missed_count'] as int? ?? 0,
      streak: json['streak'] as int? ?? 0,
      lastCheckinDate: json['last_checkin_date'] as String?,
      parentTaskId: json['parent_task_id'] as String?,
      checkinDate: json['checkin_date'] as String?,
      nextDueDate: json['next_due_date'] as String?,
      createdAt: createdAt,
      updatedAt:
          updatedAtText == null ? createdAt : DateTime.parse(updatedAtText),
    );
  }
}

class EventDraft {
  final String recordType;
  final String description;
  final String date;
  final String? notes;
  final List<String> images;
  final Map<String, dynamic> metadata;
  final List<String> tagIds;
  final String eventCategory;
  final String recurrenceType;
  final int recurrenceInterval;
  final String? reminderTime;
  final String? nextDueDate;
  final int? totalCheckins;
  final int? missedCount;
  final int? streak;
  final String? lastCheckinDate;
  final String? parentTaskId;
  final String? checkinDate;

  const EventDraft({
    required this.recordType,
    this.description = '',
    required this.date,
    this.notes,
    this.images = const [],
    this.metadata = const {},
    this.tagIds = const [],
    this.eventCategory = 'normal',
    this.recurrenceType = 'none',
    this.recurrenceInterval = 1,
    this.reminderTime,
    this.nextDueDate,
    this.totalCheckins,
    this.missedCount,
    this.streak,
    this.lastCheckinDate,
    this.parentTaskId,
    this.checkinDate,
  });

  bool get isCheckinTask => eventCategory == 'checkin_task';
  bool get isRecurring => recurrenceType != 'none';

  Map<String, dynamic> toApiJson() {
    return {
      'record_type': recordType,
      'description': description,
      'date': date,
      'notes': notes,
      'images': images,
      'metadata': metadata,
      'tag_ids': tagIds,
      'event_category': eventCategory,
      'recurrence_type': recurrenceType,
      'recurrence_interval': recurrenceInterval,
      'reminder_time': reminderTime,
      'next_due_date': nextDueDate,
      'total_checkins': totalCheckins,
      'missed_count': missedCount,
      'streak': streak,
      'last_checkin_date': lastCheckinDate,
      'parent_task_id': parentTaskId,
      'checkin_date': checkinDate,
    };
  }
}

List<String> _parseStringList(dynamic value) =>
    value is List ? value.map((item) => item.toString()).toList() : const [];

Map<String, dynamic> _parseMetadata(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is String && value.trim().isNotEmpty) {
    try {
      final parsed = jsonDecode(value);
      if (parsed is Map<String, dynamic>) return parsed;
    } catch (_) {
      return const {};
    }
  }
  return const {};
}
