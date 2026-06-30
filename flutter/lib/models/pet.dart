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
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory Pet.fromJson(Map<String, dynamic> json) {
    final createdAt = DateTime.parse(json['created_at'] as String);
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
      createdAt: createdAt,
      updatedAt:
          updatedAtText == null ? createdAt : DateTime.parse(updatedAtText),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'type': type,
      'species': species,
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
  });

  Map<String, dynamic> toApiJson({bool includeMedia = true}) {
    return {
      'name': name,
      'type': type,
      'species': species,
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
    };
  }
}
