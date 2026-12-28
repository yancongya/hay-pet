import '../utils/api_timestamp.dart';

class PetCustomField {
  const PetCustomField(
      {required this.id, required this.title, required this.content});
  final String id;
  final String title;
  final String content;
  factory PetCustomField.fromJson(Map<String, dynamic> json) => PetCustomField(
        id: json['id'] as String,
        title: json['title'] as String,
        content: json['content'] as String,
      );
  Map<String, String> toJson() =>
      {'id': id, 'title': title, 'content': content};
}

class Pet {
  final String id;
  final String name;
  final String type;
  final String? species;
  final String? color;
  final String gender;
  final String? birthDate;
  final String? contractDate;
  final double? acquisitionPrice;
  final List<String> profileFieldOrder;
  final List<String> hiddenProfileFields;
  final List<PetCustomField> customProfileFields;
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
    this.acquisitionPrice,
    this.profileFieldOrder = const [],
    this.hiddenProfileFields = const [],
    this.customProfileFields = const [],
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
    double? acquisitionPrice,
    bool clearAcquisitionPrice = false,
    List<String>? profileFieldOrder,
    List<String>? hiddenProfileFields,
    List<PetCustomField>? customProfileFields,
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
      acquisitionPrice: clearAcquisitionPrice
          ? null
          : acquisitionPrice ?? this.acquisitionPrice,
      profileFieldOrder: profileFieldOrder ?? this.profileFieldOrder,
      hiddenProfileFields: hiddenProfileFields ?? this.hiddenProfileFields,
      customProfileFields: customProfileFields ?? this.customProfileFields,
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
      acquisitionPrice: (json['acquisition_price'] as num?)?.toDouble(),
      profileFieldOrder: _stringList(json['profile_field_order']),
      hiddenProfileFields: _stringList(json['hidden_profile_fields']),
      customProfileFields: decodeCustomFields(json['custom_profile_fields']),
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
      'acquisition_price': acquisitionPrice,
      'profile_field_order': profileFieldOrder,
      'hidden_profile_fields': hiddenProfileFields,
      'custom_profile_fields':
          customProfileFields.map((f) => f.toJson()).toList(),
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
  final double? acquisitionPrice;
  final bool clearAcquisitionPrice;
  final List<String>? profileFieldOrder;
  final List<String>? hiddenProfileFields;
  final List<PetCustomField>? customProfileFields;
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
    this.acquisitionPrice,
    this.clearAcquisitionPrice = false,
    this.profileFieldOrder,
    this.hiddenProfileFields,
    this.customProfileFields,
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
    validatePetDraftFields(this);
    return {
      'name': name,
      'type': type,
      'species': species ?? '',
      'color': color,
      'gender': gender,
      'birth_date': birthDate,
      'contract_date': contractDate,
      if (acquisitionPrice != null || clearAcquisitionPrice)
        'acquisition_price': clearAcquisitionPrice ? null : acquisitionPrice,
      if (profileFieldOrder != null) 'profile_field_order': profileFieldOrder,
      if (hiddenProfileFields != null)
        'hidden_profile_fields': hiddenProfileFields,
      if (customProfileFields != null)
        'custom_profile_fields':
            customProfileFields!.map((f) => f.toJson()).toList(),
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

List<PetCustomField> decodeCustomFields(Object? value) => value is List
    ? value
        .map((item) =>
            PetCustomField.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList()
    : const [];

void validatePetDraftFields(PetDraft draft) {
  final amount = draft.acquisitionPrice;
  if (amount != null && (!validAcquisitionPrice(amount))) {
    throw ArgumentError.value(amount, 'acquisitionPrice');
  }
  for (final fields in [draft.profileFieldOrder, draft.hiddenProfileFields]) {
    if (fields != null &&
        (fields.length > 256 ||
            fields.any((f) => f.trim().isEmpty || f.length > 256) ||
            fields.toSet().length != fields.length)) {
      throw ArgumentError('Invalid profile field keys');
    }
  }
  final custom = draft.customProfileFields;
  if (custom != null &&
      (custom.length > 128 ||
          custom.any((f) =>
              f.id.trim().isEmpty ||
              f.id.length > 128 ||
              f.title.trim().isEmpty ||
              f.title.runes.length > 80 ||
              f.content.runes.length > 2000) ||
          custom.map((f) => f.id).toSet().length != custom.length)) {
    throw ArgumentError('Invalid custom profile fields');
  }
}

bool validAcquisitionPrice(num amount) =>
    amount.isFinite &&
    amount >= 0 &&
    amount <= 999999999 &&
    ((amount * 100) - (amount * 100).round()).abs() <= 0.0001;
