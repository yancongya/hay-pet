import '../utils/api_timestamp.dart';

class Pet {
  final String id;
  final String name;
  final String type;
  final String? species;
  final String? color;
  final String gender;
  final String? birthDate;
  final String? contractDate;
  final String? bandNumber;
  final String? birthplace;
  final String? breeder;
  final String? avatarUrl;
  final String? coverUrl;
  final String? notes;
  final List<String> personalityTags;
  final List<String> habitTags;
  final bool? neutered;
  final String? allergies;
  final String? medicalHistory;
  final DateTime createdAt;
  final DateTime updatedAt;

  Pet({
    required this.id,
    required this.name,
    required this.type,
    this.species,
    this.color,
    this.gender = 'unknown',
    this.birthDate,
    this.contractDate,
    this.bandNumber,
    this.birthplace,
    this.breeder,
    this.avatarUrl,
    this.coverUrl,
    this.notes,
    this.personalityTags = const [],
    this.habitTags = const [],
    this.neutered,
    this.allergies,
    this.medicalHistory,
    required this.createdAt,
    required this.updatedAt,
  });

  Pet copyWith({
    String? id,
    String? name,
    String? type,
    String? species,
    String? color,
    String? gender,
    String? birthDate,
    String? contractDate,
    String? bandNumber,
    String? birthplace,
    String? breeder,
    String? avatarUrl,
    String? coverUrl,
    String? notes,
    List<String>? personalityTags,
    List<String>? habitTags,
    bool? neutered,
    String? allergies,
    String? medicalHistory,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Pet(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      species: species ?? this.species,
      color: color ?? this.color,
      gender: gender ?? this.gender,
      birthDate: birthDate ?? this.birthDate,
      contractDate: contractDate ?? this.contractDate,
      bandNumber: bandNumber ?? this.bandNumber,
      birthplace: birthplace ?? this.birthplace,
      breeder: breeder ?? this.breeder,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      coverUrl: coverUrl ?? this.coverUrl,
      notes: notes ?? this.notes,
      personalityTags: personalityTags ?? this.personalityTags,
      habitTags: habitTags ?? this.habitTags,
      neutered: neutered ?? this.neutered,
      allergies: allergies ?? this.allergies,
      medicalHistory: medicalHistory ?? this.medicalHistory,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory Pet.fromJson(Map<String, dynamic> json) {
    final createdAt = parseApiTimestamp(json['created_at'] as String);
    final updatedAtText = json['updated_at'] as String?;
    return Pet(
      id: json['id'],
      name: json['name'],
      type: json['type'],
      species: json['species'],
      color: json['color'],
      gender: json['gender'] ?? 'unknown',
      birthDate: json['birth_date'],
      contractDate: json['contract_date'],
      bandNumber: json['band_number'],
      birthplace: json['birthplace'],
      breeder: json['breeder'],
      avatarUrl: json['avatar_url'],
      coverUrl: json['cover_url'],
      notes: json['notes'],
      personalityTags: _stringList(json['personality_tags']),
      habitTags: _stringList(json['habit_tags']),
      neutered: json['neutered'] as bool?,
      allergies: json['allergies'] as String?,
      medicalHistory: json['medical_history'] as String?,
      createdAt: createdAt,
      updatedAt:
          updatedAtText == null ? createdAt : parseApiTimestamp(updatedAtText),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'type': type,
      'species': species ?? '',
      'color': color,
      'gender': gender,
      'birth_date': birthDate,
      'contract_date': contractDate,
      'band_number': bandNumber,
      'birthplace': birthplace,
      'breeder': breeder,
      'avatar_url': avatarUrl,
      'cover_url': coverUrl,
      'notes': notes,
      'personality_tags': personalityTags,
      'habit_tags': habitTags,
      'neutered': neutered,
      'allergies': allergies,
      'medical_history': medicalHistory,
    };
  }
}

class PetDraft {
  final String name;
  final String type;
  final String? species;
  final String? color;
  final String gender;
  final String? birthDate;
  final String? contractDate;
  final String? bandNumber;
  final String? birthplace;
  final String? breeder;
  final String? avatarUrl;
  final String? coverUrl;
  final String? notes;
  final List<String> personalityTags;
  final List<String> habitTags;
  final bool? neutered;
  final String? allergies;
  final String? medicalHistory;

  const PetDraft({
    required this.name,
    this.type = 'parrot',
    this.species,
    this.color,
    this.gender = 'unknown',
    this.birthDate,
    this.contractDate,
    this.bandNumber,
    this.birthplace,
    this.breeder,
    this.avatarUrl,
    this.coverUrl,
    this.notes,
    this.personalityTags = const [],
    this.habitTags = const [],
    this.neutered,
    this.allergies,
    this.medicalHistory,
  });

  Map<String, dynamic> toApiJson({bool includeMedia = true}) {
    return {
      'name': name,
      'type': type,
      'species': species ?? '',
      'color': color,
      'gender': gender,
      'birth_date': birthDate,
      'contract_date': contractDate,
      'band_number': bandNumber,
      'birthplace': birthplace,
      'breeder': breeder,
      if (includeMedia) 'avatar_url': avatarUrl,
      if (includeMedia) 'cover_url': coverUrl,
      'notes': notes,
      'personality_tags': personalityTags,
      'habit_tags': habitTags,
      'neutered': neutered,
      'allergies': allergies,
      'medical_history': medicalHistory,
    };
  }
}

List<String> _stringList(Object? value) => value is List
    ? value.whereType<Object>().map((item) => item.toString()).toList()
    : const [];
