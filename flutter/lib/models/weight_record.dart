import '../utils/api_timestamp.dart';
import '../utils/weight_units.dart';

const _unset = Object();

class WeightRecord {
  final String id;
  final String petId;
  final double weight;
  final String unit;
  final String date;
  final String? notes;
  final List<String> images;
  final DateTime createdAt;
  final DateTime updatedAt;

  // Keep the wire value and unit intact for sync and metadata-only edits.
  double get grams => weightToGrams(weight, unit);

  const WeightRecord({
    required this.id,
    required this.petId,
    required this.weight,
    this.unit = 'g',
    required this.date,
    this.notes,
    this.images = const [],
    required this.createdAt,
    required this.updatedAt,
  });

  WeightRecord copyWith({
    String? id,
    String? petId,
    double? weight,
    String? unit,
    String? date,
    String? notes,
    bool clearNotes = false,
    List<String>? images,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return WeightRecord(
      id: id ?? this.id,
      petId: petId ?? this.petId,
      weight: weight ?? this.weight,
      unit: unit ?? this.unit,
      date: date ?? this.date,
      notes: clearNotes ? null : (notes ?? this.notes),
      images: images ?? this.images,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory WeightRecord.fromJson(Map<String, dynamic> json) {
    final createdAt = parseApiTimestamp(json['created_at'] as String);
    final updatedAtText = json['updated_at'] as String?;
    final rawImages = json['images'];
    return WeightRecord(
      id: json['id'] as String,
      petId: json['pet_id'] as String,
      weight: (json['weight'] as num).toDouble(),
      unit: json['unit'] as String? ?? 'g',
      date: json['date'] as String,
      notes: json['notes'] as String?,
      images: rawImages is List
          ? rawImages.map((image) => image.toString()).toList()
          : const [],
      createdAt: createdAt,
      updatedAt:
          updatedAtText == null ? createdAt : parseApiTimestamp(updatedAtText),
    );
  }
}

class WeightDraft {
  final double weight;
  final String unit;
  final String date;
  final String? notes;
  final bool hasNotes;
  final List<String> images;

  const WeightDraft({
    required this.weight,
    this.unit = 'g',
    required this.date,
    Object? notes = _unset,
    this.images = const [],
  })  : notes = identical(notes, _unset) ? null : notes as String?,
        hasNotes = !identical(notes, _unset);

  Map<String, dynamic> toApiJson() {
    return {
      'weight': weight,
      'unit': unit,
      'date': date,
      if (hasNotes) 'notes': notes,
      'images': images,
    };
  }
}
