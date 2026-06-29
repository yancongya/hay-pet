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

  factory Pet.fromJson(Map<String, dynamic> json) {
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
      createdAt: DateTime.parse(json['created_at']),
      updatedAt: DateTime.parse(json['updated_at']),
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
