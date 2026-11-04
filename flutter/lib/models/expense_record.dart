import '../utils/api_timestamp.dart';

const _unset = Object();

class ExpenseRecord {
  final String id;
  final String petId;
  final double amount;
  final String category;
  final String date;
  final String? notes;
  final List<String> images;
  final DateTime createdAt;
  final DateTime updatedAt;

  const ExpenseRecord({
    required this.id,
    required this.petId,
    required this.amount,
    required this.category,
    required this.date,
    this.notes,
    this.images = const [],
    required this.createdAt,
    required this.updatedAt,
  });

  ExpenseRecord copyWith({
    String? id,
    String? petId,
    double? amount,
    String? category,
    String? date,
    String? notes,
    bool clearNotes = false,
    List<String>? images,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ExpenseRecord(
      id: id ?? this.id,
      petId: petId ?? this.petId,
      amount: amount ?? this.amount,
      category: category ?? this.category,
      date: date ?? this.date,
      notes: clearNotes ? null : (notes ?? this.notes),
      images: images ?? this.images,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory ExpenseRecord.fromJson(Map<String, dynamic> json) {
    final createdAt = parseApiTimestamp(json['created_at'] as String);
    final updatedAtText = json['updated_at'] as String?;
    final rawImages = json['images'];
    return ExpenseRecord(
      id: json['id'] as String,
      petId: json['pet_id'] as String,
      amount: (json['amount'] as num).toDouble(),
      category: json['category'] as String? ?? 'other',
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

class ExpenseDraft {
  final double amount;
  final String category;
  final String date;
  final String? notes;
  final bool hasNotes;
  final List<String> images;

  const ExpenseDraft({
    required this.amount,
    required this.category,
    required this.date,
    Object? notes = _unset,
    this.images = const [],
  })  : notes = identical(notes, _unset) ? null : notes as String?,
        hasNotes = !identical(notes, _unset);

  Map<String, dynamic> toApiJson() {
    return {
      'amount': amount,
      'category': category,
      'date': date,
      if (hasNotes) 'notes': notes,
      'images': images,
    };
  }
}
