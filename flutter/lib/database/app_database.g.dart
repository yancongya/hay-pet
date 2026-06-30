// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $PetRowsTable extends PetRows with TableInfo<$PetRowsTable, PetRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PetRowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<String> type = GeneratedColumn<String>(
      'type', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('parrot'));
  static const VerificationMeta _speciesMeta =
      const VerificationMeta('species');
  @override
  late final GeneratedColumn<String> species = GeneratedColumn<String>(
      'species', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _colorMeta = const VerificationMeta('color');
  @override
  late final GeneratedColumn<String> color = GeneratedColumn<String>(
      'color', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _genderMeta = const VerificationMeta('gender');
  @override
  late final GeneratedColumn<String> gender = GeneratedColumn<String>(
      'gender', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('unknown'));
  static const VerificationMeta _birthDateMeta =
      const VerificationMeta('birthDate');
  @override
  late final GeneratedColumn<String> birthDate = GeneratedColumn<String>(
      'birth_date', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _contractDateMeta =
      const VerificationMeta('contractDate');
  @override
  late final GeneratedColumn<String> contractDate = GeneratedColumn<String>(
      'contract_date', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _bandNumberMeta =
      const VerificationMeta('bandNumber');
  @override
  late final GeneratedColumn<String> bandNumber = GeneratedColumn<String>(
      'band_number', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _birthplaceMeta =
      const VerificationMeta('birthplace');
  @override
  late final GeneratedColumn<String> birthplace = GeneratedColumn<String>(
      'birthplace', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _breederMeta =
      const VerificationMeta('breeder');
  @override
  late final GeneratedColumn<String> breeder = GeneratedColumn<String>(
      'breeder', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _avatarUrlMeta =
      const VerificationMeta('avatarUrl');
  @override
  late final GeneratedColumn<String> avatarUrl = GeneratedColumn<String>(
      'avatar_url', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _coverUrlMeta =
      const VerificationMeta('coverUrl');
  @override
  late final GeneratedColumn<String> coverUrl = GeneratedColumn<String>(
      'cover_url', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
      'notes', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        name,
        type,
        species,
        color,
        gender,
        birthDate,
        contractDate,
        bandNumber,
        birthplace,
        breeder,
        avatarUrl,
        coverUrl,
        notes,
        createdAt,
        updatedAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'pet_rows';
  @override
  VerificationContext validateIntegrity(Insertable<PetRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('type')) {
      context.handle(
          _typeMeta, type.isAcceptableOrUnknown(data['type']!, _typeMeta));
    }
    if (data.containsKey('species')) {
      context.handle(_speciesMeta,
          species.isAcceptableOrUnknown(data['species']!, _speciesMeta));
    }
    if (data.containsKey('color')) {
      context.handle(
          _colorMeta, color.isAcceptableOrUnknown(data['color']!, _colorMeta));
    }
    if (data.containsKey('gender')) {
      context.handle(_genderMeta,
          gender.isAcceptableOrUnknown(data['gender']!, _genderMeta));
    }
    if (data.containsKey('birth_date')) {
      context.handle(_birthDateMeta,
          birthDate.isAcceptableOrUnknown(data['birth_date']!, _birthDateMeta));
    }
    if (data.containsKey('contract_date')) {
      context.handle(
          _contractDateMeta,
          contractDate.isAcceptableOrUnknown(
              data['contract_date']!, _contractDateMeta));
    }
    if (data.containsKey('band_number')) {
      context.handle(
          _bandNumberMeta,
          bandNumber.isAcceptableOrUnknown(
              data['band_number']!, _bandNumberMeta));
    }
    if (data.containsKey('birthplace')) {
      context.handle(
          _birthplaceMeta,
          birthplace.isAcceptableOrUnknown(
              data['birthplace']!, _birthplaceMeta));
    }
    if (data.containsKey('breeder')) {
      context.handle(_breederMeta,
          breeder.isAcceptableOrUnknown(data['breeder']!, _breederMeta));
    }
    if (data.containsKey('avatar_url')) {
      context.handle(_avatarUrlMeta,
          avatarUrl.isAcceptableOrUnknown(data['avatar_url']!, _avatarUrlMeta));
    }
    if (data.containsKey('cover_url')) {
      context.handle(_coverUrlMeta,
          coverUrl.isAcceptableOrUnknown(data['cover_url']!, _coverUrlMeta));
    }
    if (data.containsKey('notes')) {
      context.handle(
          _notesMeta, notes.isAcceptableOrUnknown(data['notes']!, _notesMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PetRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PetRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      type: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}type'])!,
      species: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}species']),
      color: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}color']),
      gender: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}gender'])!,
      birthDate: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}birth_date']),
      contractDate: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}contract_date']),
      bandNumber: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}band_number']),
      birthplace: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}birthplace']),
      breeder: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}breeder']),
      avatarUrl: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}avatar_url']),
      coverUrl: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}cover_url']),
      notes: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}notes']),
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $PetRowsTable createAlias(String alias) {
    return $PetRowsTable(attachedDatabase, alias);
  }
}

class PetRow extends DataClass implements Insertable<PetRow> {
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
  const PetRow(
      {required this.id,
      required this.name,
      required this.type,
      this.species,
      this.color,
      required this.gender,
      this.birthDate,
      this.contractDate,
      this.bandNumber,
      this.birthplace,
      this.breeder,
      this.avatarUrl,
      this.coverUrl,
      this.notes,
      required this.createdAt,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['type'] = Variable<String>(type);
    if (!nullToAbsent || species != null) {
      map['species'] = Variable<String>(species);
    }
    if (!nullToAbsent || color != null) {
      map['color'] = Variable<String>(color);
    }
    map['gender'] = Variable<String>(gender);
    if (!nullToAbsent || birthDate != null) {
      map['birth_date'] = Variable<String>(birthDate);
    }
    if (!nullToAbsent || contractDate != null) {
      map['contract_date'] = Variable<String>(contractDate);
    }
    if (!nullToAbsent || bandNumber != null) {
      map['band_number'] = Variable<String>(bandNumber);
    }
    if (!nullToAbsent || birthplace != null) {
      map['birthplace'] = Variable<String>(birthplace);
    }
    if (!nullToAbsent || breeder != null) {
      map['breeder'] = Variable<String>(breeder);
    }
    if (!nullToAbsent || avatarUrl != null) {
      map['avatar_url'] = Variable<String>(avatarUrl);
    }
    if (!nullToAbsent || coverUrl != null) {
      map['cover_url'] = Variable<String>(coverUrl);
    }
    if (!nullToAbsent || notes != null) {
      map['notes'] = Variable<String>(notes);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  PetRowsCompanion toCompanion(bool nullToAbsent) {
    return PetRowsCompanion(
      id: Value(id),
      name: Value(name),
      type: Value(type),
      species: species == null && nullToAbsent
          ? const Value.absent()
          : Value(species),
      color:
          color == null && nullToAbsent ? const Value.absent() : Value(color),
      gender: Value(gender),
      birthDate: birthDate == null && nullToAbsent
          ? const Value.absent()
          : Value(birthDate),
      contractDate: contractDate == null && nullToAbsent
          ? const Value.absent()
          : Value(contractDate),
      bandNumber: bandNumber == null && nullToAbsent
          ? const Value.absent()
          : Value(bandNumber),
      birthplace: birthplace == null && nullToAbsent
          ? const Value.absent()
          : Value(birthplace),
      breeder: breeder == null && nullToAbsent
          ? const Value.absent()
          : Value(breeder),
      avatarUrl: avatarUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(avatarUrl),
      coverUrl: coverUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(coverUrl),
      notes:
          notes == null && nullToAbsent ? const Value.absent() : Value(notes),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory PetRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PetRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      type: serializer.fromJson<String>(json['type']),
      species: serializer.fromJson<String?>(json['species']),
      color: serializer.fromJson<String?>(json['color']),
      gender: serializer.fromJson<String>(json['gender']),
      birthDate: serializer.fromJson<String?>(json['birthDate']),
      contractDate: serializer.fromJson<String?>(json['contractDate']),
      bandNumber: serializer.fromJson<String?>(json['bandNumber']),
      birthplace: serializer.fromJson<String?>(json['birthplace']),
      breeder: serializer.fromJson<String?>(json['breeder']),
      avatarUrl: serializer.fromJson<String?>(json['avatarUrl']),
      coverUrl: serializer.fromJson<String?>(json['coverUrl']),
      notes: serializer.fromJson<String?>(json['notes']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'type': serializer.toJson<String>(type),
      'species': serializer.toJson<String?>(species),
      'color': serializer.toJson<String?>(color),
      'gender': serializer.toJson<String>(gender),
      'birthDate': serializer.toJson<String?>(birthDate),
      'contractDate': serializer.toJson<String?>(contractDate),
      'bandNumber': serializer.toJson<String?>(bandNumber),
      'birthplace': serializer.toJson<String?>(birthplace),
      'breeder': serializer.toJson<String?>(breeder),
      'avatarUrl': serializer.toJson<String?>(avatarUrl),
      'coverUrl': serializer.toJson<String?>(coverUrl),
      'notes': serializer.toJson<String?>(notes),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  PetRow copyWith(
          {String? id,
          String? name,
          String? type,
          Value<String?> species = const Value.absent(),
          Value<String?> color = const Value.absent(),
          String? gender,
          Value<String?> birthDate = const Value.absent(),
          Value<String?> contractDate = const Value.absent(),
          Value<String?> bandNumber = const Value.absent(),
          Value<String?> birthplace = const Value.absent(),
          Value<String?> breeder = const Value.absent(),
          Value<String?> avatarUrl = const Value.absent(),
          Value<String?> coverUrl = const Value.absent(),
          Value<String?> notes = const Value.absent(),
          DateTime? createdAt,
          DateTime? updatedAt}) =>
      PetRow(
        id: id ?? this.id,
        name: name ?? this.name,
        type: type ?? this.type,
        species: species.present ? species.value : this.species,
        color: color.present ? color.value : this.color,
        gender: gender ?? this.gender,
        birthDate: birthDate.present ? birthDate.value : this.birthDate,
        contractDate:
            contractDate.present ? contractDate.value : this.contractDate,
        bandNumber: bandNumber.present ? bandNumber.value : this.bandNumber,
        birthplace: birthplace.present ? birthplace.value : this.birthplace,
        breeder: breeder.present ? breeder.value : this.breeder,
        avatarUrl: avatarUrl.present ? avatarUrl.value : this.avatarUrl,
        coverUrl: coverUrl.present ? coverUrl.value : this.coverUrl,
        notes: notes.present ? notes.value : this.notes,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  PetRow copyWithCompanion(PetRowsCompanion data) {
    return PetRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      type: data.type.present ? data.type.value : this.type,
      species: data.species.present ? data.species.value : this.species,
      color: data.color.present ? data.color.value : this.color,
      gender: data.gender.present ? data.gender.value : this.gender,
      birthDate: data.birthDate.present ? data.birthDate.value : this.birthDate,
      contractDate: data.contractDate.present
          ? data.contractDate.value
          : this.contractDate,
      bandNumber:
          data.bandNumber.present ? data.bandNumber.value : this.bandNumber,
      birthplace:
          data.birthplace.present ? data.birthplace.value : this.birthplace,
      breeder: data.breeder.present ? data.breeder.value : this.breeder,
      avatarUrl: data.avatarUrl.present ? data.avatarUrl.value : this.avatarUrl,
      coverUrl: data.coverUrl.present ? data.coverUrl.value : this.coverUrl,
      notes: data.notes.present ? data.notes.value : this.notes,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PetRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('type: $type, ')
          ..write('species: $species, ')
          ..write('color: $color, ')
          ..write('gender: $gender, ')
          ..write('birthDate: $birthDate, ')
          ..write('contractDate: $contractDate, ')
          ..write('bandNumber: $bandNumber, ')
          ..write('birthplace: $birthplace, ')
          ..write('breeder: $breeder, ')
          ..write('avatarUrl: $avatarUrl, ')
          ..write('coverUrl: $coverUrl, ')
          ..write('notes: $notes, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      name,
      type,
      species,
      color,
      gender,
      birthDate,
      contractDate,
      bandNumber,
      birthplace,
      breeder,
      avatarUrl,
      coverUrl,
      notes,
      createdAt,
      updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PetRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.type == this.type &&
          other.species == this.species &&
          other.color == this.color &&
          other.gender == this.gender &&
          other.birthDate == this.birthDate &&
          other.contractDate == this.contractDate &&
          other.bandNumber == this.bandNumber &&
          other.birthplace == this.birthplace &&
          other.breeder == this.breeder &&
          other.avatarUrl == this.avatarUrl &&
          other.coverUrl == this.coverUrl &&
          other.notes == this.notes &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class PetRowsCompanion extends UpdateCompanion<PetRow> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> type;
  final Value<String?> species;
  final Value<String?> color;
  final Value<String> gender;
  final Value<String?> birthDate;
  final Value<String?> contractDate;
  final Value<String?> bandNumber;
  final Value<String?> birthplace;
  final Value<String?> breeder;
  final Value<String?> avatarUrl;
  final Value<String?> coverUrl;
  final Value<String?> notes;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const PetRowsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.type = const Value.absent(),
    this.species = const Value.absent(),
    this.color = const Value.absent(),
    this.gender = const Value.absent(),
    this.birthDate = const Value.absent(),
    this.contractDate = const Value.absent(),
    this.bandNumber = const Value.absent(),
    this.birthplace = const Value.absent(),
    this.breeder = const Value.absent(),
    this.avatarUrl = const Value.absent(),
    this.coverUrl = const Value.absent(),
    this.notes = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PetRowsCompanion.insert({
    required String id,
    required String name,
    this.type = const Value.absent(),
    this.species = const Value.absent(),
    this.color = const Value.absent(),
    this.gender = const Value.absent(),
    this.birthDate = const Value.absent(),
    this.contractDate = const Value.absent(),
    this.bandNumber = const Value.absent(),
    this.birthplace = const Value.absent(),
    this.breeder = const Value.absent(),
    this.avatarUrl = const Value.absent(),
    this.coverUrl = const Value.absent(),
    this.notes = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        name = Value(name),
        createdAt = Value(createdAt),
        updatedAt = Value(updatedAt);
  static Insertable<PetRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? type,
    Expression<String>? species,
    Expression<String>? color,
    Expression<String>? gender,
    Expression<String>? birthDate,
    Expression<String>? contractDate,
    Expression<String>? bandNumber,
    Expression<String>? birthplace,
    Expression<String>? breeder,
    Expression<String>? avatarUrl,
    Expression<String>? coverUrl,
    Expression<String>? notes,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (type != null) 'type': type,
      if (species != null) 'species': species,
      if (color != null) 'color': color,
      if (gender != null) 'gender': gender,
      if (birthDate != null) 'birth_date': birthDate,
      if (contractDate != null) 'contract_date': contractDate,
      if (bandNumber != null) 'band_number': bandNumber,
      if (birthplace != null) 'birthplace': birthplace,
      if (breeder != null) 'breeder': breeder,
      if (avatarUrl != null) 'avatar_url': avatarUrl,
      if (coverUrl != null) 'cover_url': coverUrl,
      if (notes != null) 'notes': notes,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PetRowsCompanion copyWith(
      {Value<String>? id,
      Value<String>? name,
      Value<String>? type,
      Value<String?>? species,
      Value<String?>? color,
      Value<String>? gender,
      Value<String?>? birthDate,
      Value<String?>? contractDate,
      Value<String?>? bandNumber,
      Value<String?>? birthplace,
      Value<String?>? breeder,
      Value<String?>? avatarUrl,
      Value<String?>? coverUrl,
      Value<String?>? notes,
      Value<DateTime>? createdAt,
      Value<DateTime>? updatedAt,
      Value<int>? rowid}) {
    return PetRowsCompanion(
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
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (species.present) {
      map['species'] = Variable<String>(species.value);
    }
    if (color.present) {
      map['color'] = Variable<String>(color.value);
    }
    if (gender.present) {
      map['gender'] = Variable<String>(gender.value);
    }
    if (birthDate.present) {
      map['birth_date'] = Variable<String>(birthDate.value);
    }
    if (contractDate.present) {
      map['contract_date'] = Variable<String>(contractDate.value);
    }
    if (bandNumber.present) {
      map['band_number'] = Variable<String>(bandNumber.value);
    }
    if (birthplace.present) {
      map['birthplace'] = Variable<String>(birthplace.value);
    }
    if (breeder.present) {
      map['breeder'] = Variable<String>(breeder.value);
    }
    if (avatarUrl.present) {
      map['avatar_url'] = Variable<String>(avatarUrl.value);
    }
    if (coverUrl.present) {
      map['cover_url'] = Variable<String>(coverUrl.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PetRowsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('type: $type, ')
          ..write('species: $species, ')
          ..write('color: $color, ')
          ..write('gender: $gender, ')
          ..write('birthDate: $birthDate, ')
          ..write('contractDate: $contractDate, ')
          ..write('bandNumber: $bandNumber, ')
          ..write('birthplace: $birthplace, ')
          ..write('breeder: $breeder, ')
          ..write('avatarUrl: $avatarUrl, ')
          ..write('coverUrl: $coverUrl, ')
          ..write('notes: $notes, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $WeightRowsTable extends WeightRows
    with TableInfo<$WeightRowsTable, WeightRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WeightRowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _petIdMeta = const VerificationMeta('petId');
  @override
  late final GeneratedColumn<String> petId = GeneratedColumn<String>(
      'pet_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _weightMeta = const VerificationMeta('weight');
  @override
  late final GeneratedColumn<double> weight = GeneratedColumn<double>(
      'weight', aliasedName, false,
      type: DriftSqlType.double, requiredDuringInsert: true);
  static const VerificationMeta _unitMeta = const VerificationMeta('unit');
  @override
  late final GeneratedColumn<String> unit = GeneratedColumn<String>(
      'unit', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('g'));
  static const VerificationMeta _dateMeta = const VerificationMeta('date');
  @override
  late final GeneratedColumn<String> date = GeneratedColumn<String>(
      'date', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
      'notes', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _imagesJsonMeta =
      const VerificationMeta('imagesJson');
  @override
  late final GeneratedColumn<String> imagesJson = GeneratedColumn<String>(
      'images_json', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns =>
      [id, petId, weight, unit, date, notes, imagesJson, createdAt, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'weight_rows';
  @override
  VerificationContext validateIntegrity(Insertable<WeightRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('pet_id')) {
      context.handle(
          _petIdMeta, petId.isAcceptableOrUnknown(data['pet_id']!, _petIdMeta));
    } else if (isInserting) {
      context.missing(_petIdMeta);
    }
    if (data.containsKey('weight')) {
      context.handle(_weightMeta,
          weight.isAcceptableOrUnknown(data['weight']!, _weightMeta));
    } else if (isInserting) {
      context.missing(_weightMeta);
    }
    if (data.containsKey('unit')) {
      context.handle(
          _unitMeta, unit.isAcceptableOrUnknown(data['unit']!, _unitMeta));
    }
    if (data.containsKey('date')) {
      context.handle(
          _dateMeta, date.isAcceptableOrUnknown(data['date']!, _dateMeta));
    } else if (isInserting) {
      context.missing(_dateMeta);
    }
    if (data.containsKey('notes')) {
      context.handle(
          _notesMeta, notes.isAcceptableOrUnknown(data['notes']!, _notesMeta));
    }
    if (data.containsKey('images_json')) {
      context.handle(
          _imagesJsonMeta,
          imagesJson.isAcceptableOrUnknown(
              data['images_json']!, _imagesJsonMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  WeightRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return WeightRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      petId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}pet_id'])!,
      weight: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}weight'])!,
      unit: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}unit'])!,
      date: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}date'])!,
      notes: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}notes']),
      imagesJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}images_json']),
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $WeightRowsTable createAlias(String alias) {
    return $WeightRowsTable(attachedDatabase, alias);
  }
}

class WeightRow extends DataClass implements Insertable<WeightRow> {
  final String id;
  final String petId;
  final double weight;
  final String unit;
  final String date;
  final String? notes;
  final String? imagesJson;
  final DateTime createdAt;
  final DateTime updatedAt;
  const WeightRow(
      {required this.id,
      required this.petId,
      required this.weight,
      required this.unit,
      required this.date,
      this.notes,
      this.imagesJson,
      required this.createdAt,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['pet_id'] = Variable<String>(petId);
    map['weight'] = Variable<double>(weight);
    map['unit'] = Variable<String>(unit);
    map['date'] = Variable<String>(date);
    if (!nullToAbsent || notes != null) {
      map['notes'] = Variable<String>(notes);
    }
    if (!nullToAbsent || imagesJson != null) {
      map['images_json'] = Variable<String>(imagesJson);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  WeightRowsCompanion toCompanion(bool nullToAbsent) {
    return WeightRowsCompanion(
      id: Value(id),
      petId: Value(petId),
      weight: Value(weight),
      unit: Value(unit),
      date: Value(date),
      notes:
          notes == null && nullToAbsent ? const Value.absent() : Value(notes),
      imagesJson: imagesJson == null && nullToAbsent
          ? const Value.absent()
          : Value(imagesJson),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory WeightRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return WeightRow(
      id: serializer.fromJson<String>(json['id']),
      petId: serializer.fromJson<String>(json['petId']),
      weight: serializer.fromJson<double>(json['weight']),
      unit: serializer.fromJson<String>(json['unit']),
      date: serializer.fromJson<String>(json['date']),
      notes: serializer.fromJson<String?>(json['notes']),
      imagesJson: serializer.fromJson<String?>(json['imagesJson']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'petId': serializer.toJson<String>(petId),
      'weight': serializer.toJson<double>(weight),
      'unit': serializer.toJson<String>(unit),
      'date': serializer.toJson<String>(date),
      'notes': serializer.toJson<String?>(notes),
      'imagesJson': serializer.toJson<String?>(imagesJson),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  WeightRow copyWith(
          {String? id,
          String? petId,
          double? weight,
          String? unit,
          String? date,
          Value<String?> notes = const Value.absent(),
          Value<String?> imagesJson = const Value.absent(),
          DateTime? createdAt,
          DateTime? updatedAt}) =>
      WeightRow(
        id: id ?? this.id,
        petId: petId ?? this.petId,
        weight: weight ?? this.weight,
        unit: unit ?? this.unit,
        date: date ?? this.date,
        notes: notes.present ? notes.value : this.notes,
        imagesJson: imagesJson.present ? imagesJson.value : this.imagesJson,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  WeightRow copyWithCompanion(WeightRowsCompanion data) {
    return WeightRow(
      id: data.id.present ? data.id.value : this.id,
      petId: data.petId.present ? data.petId.value : this.petId,
      weight: data.weight.present ? data.weight.value : this.weight,
      unit: data.unit.present ? data.unit.value : this.unit,
      date: data.date.present ? data.date.value : this.date,
      notes: data.notes.present ? data.notes.value : this.notes,
      imagesJson:
          data.imagesJson.present ? data.imagesJson.value : this.imagesJson,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('WeightRow(')
          ..write('id: $id, ')
          ..write('petId: $petId, ')
          ..write('weight: $weight, ')
          ..write('unit: $unit, ')
          ..write('date: $date, ')
          ..write('notes: $notes, ')
          ..write('imagesJson: $imagesJson, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id, petId, weight, unit, date, notes, imagesJson, createdAt, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WeightRow &&
          other.id == this.id &&
          other.petId == this.petId &&
          other.weight == this.weight &&
          other.unit == this.unit &&
          other.date == this.date &&
          other.notes == this.notes &&
          other.imagesJson == this.imagesJson &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class WeightRowsCompanion extends UpdateCompanion<WeightRow> {
  final Value<String> id;
  final Value<String> petId;
  final Value<double> weight;
  final Value<String> unit;
  final Value<String> date;
  final Value<String?> notes;
  final Value<String?> imagesJson;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const WeightRowsCompanion({
    this.id = const Value.absent(),
    this.petId = const Value.absent(),
    this.weight = const Value.absent(),
    this.unit = const Value.absent(),
    this.date = const Value.absent(),
    this.notes = const Value.absent(),
    this.imagesJson = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  WeightRowsCompanion.insert({
    required String id,
    required String petId,
    required double weight,
    this.unit = const Value.absent(),
    required String date,
    this.notes = const Value.absent(),
    this.imagesJson = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        petId = Value(petId),
        weight = Value(weight),
        date = Value(date),
        createdAt = Value(createdAt),
        updatedAt = Value(updatedAt);
  static Insertable<WeightRow> custom({
    Expression<String>? id,
    Expression<String>? petId,
    Expression<double>? weight,
    Expression<String>? unit,
    Expression<String>? date,
    Expression<String>? notes,
    Expression<String>? imagesJson,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (petId != null) 'pet_id': petId,
      if (weight != null) 'weight': weight,
      if (unit != null) 'unit': unit,
      if (date != null) 'date': date,
      if (notes != null) 'notes': notes,
      if (imagesJson != null) 'images_json': imagesJson,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  WeightRowsCompanion copyWith(
      {Value<String>? id,
      Value<String>? petId,
      Value<double>? weight,
      Value<String>? unit,
      Value<String>? date,
      Value<String?>? notes,
      Value<String?>? imagesJson,
      Value<DateTime>? createdAt,
      Value<DateTime>? updatedAt,
      Value<int>? rowid}) {
    return WeightRowsCompanion(
      id: id ?? this.id,
      petId: petId ?? this.petId,
      weight: weight ?? this.weight,
      unit: unit ?? this.unit,
      date: date ?? this.date,
      notes: notes ?? this.notes,
      imagesJson: imagesJson ?? this.imagesJson,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (petId.present) {
      map['pet_id'] = Variable<String>(petId.value);
    }
    if (weight.present) {
      map['weight'] = Variable<double>(weight.value);
    }
    if (unit.present) {
      map['unit'] = Variable<String>(unit.value);
    }
    if (date.present) {
      map['date'] = Variable<String>(date.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (imagesJson.present) {
      map['images_json'] = Variable<String>(imagesJson.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WeightRowsCompanion(')
          ..write('id: $id, ')
          ..write('petId: $petId, ')
          ..write('weight: $weight, ')
          ..write('unit: $unit, ')
          ..write('date: $date, ')
          ..write('notes: $notes, ')
          ..write('imagesJson: $imagesJson, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $PetRowsTable petRows = $PetRowsTable(this);
  late final $WeightRowsTable weightRows = $WeightRowsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [petRows, weightRows];
}

typedef $$PetRowsTableCreateCompanionBuilder = PetRowsCompanion Function({
  required String id,
  required String name,
  Value<String> type,
  Value<String?> species,
  Value<String?> color,
  Value<String> gender,
  Value<String?> birthDate,
  Value<String?> contractDate,
  Value<String?> bandNumber,
  Value<String?> birthplace,
  Value<String?> breeder,
  Value<String?> avatarUrl,
  Value<String?> coverUrl,
  Value<String?> notes,
  required DateTime createdAt,
  required DateTime updatedAt,
  Value<int> rowid,
});
typedef $$PetRowsTableUpdateCompanionBuilder = PetRowsCompanion Function({
  Value<String> id,
  Value<String> name,
  Value<String> type,
  Value<String?> species,
  Value<String?> color,
  Value<String> gender,
  Value<String?> birthDate,
  Value<String?> contractDate,
  Value<String?> bandNumber,
  Value<String?> birthplace,
  Value<String?> breeder,
  Value<String?> avatarUrl,
  Value<String?> coverUrl,
  Value<String?> notes,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$PetRowsTableFilterComposer
    extends Composer<_$AppDatabase, $PetRowsTable> {
  $$PetRowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get type => $composableBuilder(
      column: $table.type, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get species => $composableBuilder(
      column: $table.species, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get color => $composableBuilder(
      column: $table.color, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get gender => $composableBuilder(
      column: $table.gender, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get birthDate => $composableBuilder(
      column: $table.birthDate, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get contractDate => $composableBuilder(
      column: $table.contractDate, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get bandNumber => $composableBuilder(
      column: $table.bandNumber, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get birthplace => $composableBuilder(
      column: $table.birthplace, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get breeder => $composableBuilder(
      column: $table.breeder, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get avatarUrl => $composableBuilder(
      column: $table.avatarUrl, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get coverUrl => $composableBuilder(
      column: $table.coverUrl, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get notes => $composableBuilder(
      column: $table.notes, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));
}

class $$PetRowsTableOrderingComposer
    extends Composer<_$AppDatabase, $PetRowsTable> {
  $$PetRowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get type => $composableBuilder(
      column: $table.type, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get species => $composableBuilder(
      column: $table.species, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get color => $composableBuilder(
      column: $table.color, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get gender => $composableBuilder(
      column: $table.gender, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get birthDate => $composableBuilder(
      column: $table.birthDate, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get contractDate => $composableBuilder(
      column: $table.contractDate,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get bandNumber => $composableBuilder(
      column: $table.bandNumber, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get birthplace => $composableBuilder(
      column: $table.birthplace, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get breeder => $composableBuilder(
      column: $table.breeder, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get avatarUrl => $composableBuilder(
      column: $table.avatarUrl, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get coverUrl => $composableBuilder(
      column: $table.coverUrl, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get notes => $composableBuilder(
      column: $table.notes, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));
}

class $$PetRowsTableAnnotationComposer
    extends Composer<_$AppDatabase, $PetRowsTable> {
  $$PetRowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<String> get species =>
      $composableBuilder(column: $table.species, builder: (column) => column);

  GeneratedColumn<String> get color =>
      $composableBuilder(column: $table.color, builder: (column) => column);

  GeneratedColumn<String> get gender =>
      $composableBuilder(column: $table.gender, builder: (column) => column);

  GeneratedColumn<String> get birthDate =>
      $composableBuilder(column: $table.birthDate, builder: (column) => column);

  GeneratedColumn<String> get contractDate => $composableBuilder(
      column: $table.contractDate, builder: (column) => column);

  GeneratedColumn<String> get bandNumber => $composableBuilder(
      column: $table.bandNumber, builder: (column) => column);

  GeneratedColumn<String> get birthplace => $composableBuilder(
      column: $table.birthplace, builder: (column) => column);

  GeneratedColumn<String> get breeder =>
      $composableBuilder(column: $table.breeder, builder: (column) => column);

  GeneratedColumn<String> get avatarUrl =>
      $composableBuilder(column: $table.avatarUrl, builder: (column) => column);

  GeneratedColumn<String> get coverUrl =>
      $composableBuilder(column: $table.coverUrl, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$PetRowsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $PetRowsTable,
    PetRow,
    $$PetRowsTableFilterComposer,
    $$PetRowsTableOrderingComposer,
    $$PetRowsTableAnnotationComposer,
    $$PetRowsTableCreateCompanionBuilder,
    $$PetRowsTableUpdateCompanionBuilder,
    (PetRow, BaseReferences<_$AppDatabase, $PetRowsTable, PetRow>),
    PetRow,
    PrefetchHooks Function()> {
  $$PetRowsTableTableManager(_$AppDatabase db, $PetRowsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PetRowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PetRowsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PetRowsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<String> type = const Value.absent(),
            Value<String?> species = const Value.absent(),
            Value<String?> color = const Value.absent(),
            Value<String> gender = const Value.absent(),
            Value<String?> birthDate = const Value.absent(),
            Value<String?> contractDate = const Value.absent(),
            Value<String?> bandNumber = const Value.absent(),
            Value<String?> birthplace = const Value.absent(),
            Value<String?> breeder = const Value.absent(),
            Value<String?> avatarUrl = const Value.absent(),
            Value<String?> coverUrl = const Value.absent(),
            Value<String?> notes = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              PetRowsCompanion(
            id: id,
            name: name,
            type: type,
            species: species,
            color: color,
            gender: gender,
            birthDate: birthDate,
            contractDate: contractDate,
            bandNumber: bandNumber,
            birthplace: birthplace,
            breeder: breeder,
            avatarUrl: avatarUrl,
            coverUrl: coverUrl,
            notes: notes,
            createdAt: createdAt,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String name,
            Value<String> type = const Value.absent(),
            Value<String?> species = const Value.absent(),
            Value<String?> color = const Value.absent(),
            Value<String> gender = const Value.absent(),
            Value<String?> birthDate = const Value.absent(),
            Value<String?> contractDate = const Value.absent(),
            Value<String?> bandNumber = const Value.absent(),
            Value<String?> birthplace = const Value.absent(),
            Value<String?> breeder = const Value.absent(),
            Value<String?> avatarUrl = const Value.absent(),
            Value<String?> coverUrl = const Value.absent(),
            Value<String?> notes = const Value.absent(),
            required DateTime createdAt,
            required DateTime updatedAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              PetRowsCompanion.insert(
            id: id,
            name: name,
            type: type,
            species: species,
            color: color,
            gender: gender,
            birthDate: birthDate,
            contractDate: contractDate,
            bandNumber: bandNumber,
            birthplace: birthplace,
            breeder: breeder,
            avatarUrl: avatarUrl,
            coverUrl: coverUrl,
            notes: notes,
            createdAt: createdAt,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$PetRowsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $PetRowsTable,
    PetRow,
    $$PetRowsTableFilterComposer,
    $$PetRowsTableOrderingComposer,
    $$PetRowsTableAnnotationComposer,
    $$PetRowsTableCreateCompanionBuilder,
    $$PetRowsTableUpdateCompanionBuilder,
    (PetRow, BaseReferences<_$AppDatabase, $PetRowsTable, PetRow>),
    PetRow,
    PrefetchHooks Function()>;
typedef $$WeightRowsTableCreateCompanionBuilder = WeightRowsCompanion Function({
  required String id,
  required String petId,
  required double weight,
  Value<String> unit,
  required String date,
  Value<String?> notes,
  Value<String?> imagesJson,
  required DateTime createdAt,
  required DateTime updatedAt,
  Value<int> rowid,
});
typedef $$WeightRowsTableUpdateCompanionBuilder = WeightRowsCompanion Function({
  Value<String> id,
  Value<String> petId,
  Value<double> weight,
  Value<String> unit,
  Value<String> date,
  Value<String?> notes,
  Value<String?> imagesJson,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$WeightRowsTableFilterComposer
    extends Composer<_$AppDatabase, $WeightRowsTable> {
  $$WeightRowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get petId => $composableBuilder(
      column: $table.petId, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get weight => $composableBuilder(
      column: $table.weight, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get unit => $composableBuilder(
      column: $table.unit, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get date => $composableBuilder(
      column: $table.date, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get notes => $composableBuilder(
      column: $table.notes, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get imagesJson => $composableBuilder(
      column: $table.imagesJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));
}

class $$WeightRowsTableOrderingComposer
    extends Composer<_$AppDatabase, $WeightRowsTable> {
  $$WeightRowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get petId => $composableBuilder(
      column: $table.petId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get weight => $composableBuilder(
      column: $table.weight, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get unit => $composableBuilder(
      column: $table.unit, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get date => $composableBuilder(
      column: $table.date, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get notes => $composableBuilder(
      column: $table.notes, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get imagesJson => $composableBuilder(
      column: $table.imagesJson, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));
}

class $$WeightRowsTableAnnotationComposer
    extends Composer<_$AppDatabase, $WeightRowsTable> {
  $$WeightRowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get petId =>
      $composableBuilder(column: $table.petId, builder: (column) => column);

  GeneratedColumn<double> get weight =>
      $composableBuilder(column: $table.weight, builder: (column) => column);

  GeneratedColumn<String> get unit =>
      $composableBuilder(column: $table.unit, builder: (column) => column);

  GeneratedColumn<String> get date =>
      $composableBuilder(column: $table.date, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<String> get imagesJson => $composableBuilder(
      column: $table.imagesJson, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$WeightRowsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $WeightRowsTable,
    WeightRow,
    $$WeightRowsTableFilterComposer,
    $$WeightRowsTableOrderingComposer,
    $$WeightRowsTableAnnotationComposer,
    $$WeightRowsTableCreateCompanionBuilder,
    $$WeightRowsTableUpdateCompanionBuilder,
    (WeightRow, BaseReferences<_$AppDatabase, $WeightRowsTable, WeightRow>),
    WeightRow,
    PrefetchHooks Function()> {
  $$WeightRowsTableTableManager(_$AppDatabase db, $WeightRowsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$WeightRowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$WeightRowsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$WeightRowsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> petId = const Value.absent(),
            Value<double> weight = const Value.absent(),
            Value<String> unit = const Value.absent(),
            Value<String> date = const Value.absent(),
            Value<String?> notes = const Value.absent(),
            Value<String?> imagesJson = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              WeightRowsCompanion(
            id: id,
            petId: petId,
            weight: weight,
            unit: unit,
            date: date,
            notes: notes,
            imagesJson: imagesJson,
            createdAt: createdAt,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String petId,
            required double weight,
            Value<String> unit = const Value.absent(),
            required String date,
            Value<String?> notes = const Value.absent(),
            Value<String?> imagesJson = const Value.absent(),
            required DateTime createdAt,
            required DateTime updatedAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              WeightRowsCompanion.insert(
            id: id,
            petId: petId,
            weight: weight,
            unit: unit,
            date: date,
            notes: notes,
            imagesJson: imagesJson,
            createdAt: createdAt,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$WeightRowsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $WeightRowsTable,
    WeightRow,
    $$WeightRowsTableFilterComposer,
    $$WeightRowsTableOrderingComposer,
    $$WeightRowsTableAnnotationComposer,
    $$WeightRowsTableCreateCompanionBuilder,
    $$WeightRowsTableUpdateCompanionBuilder,
    (WeightRow, BaseReferences<_$AppDatabase, $WeightRowsTable, WeightRow>),
    WeightRow,
    PrefetchHooks Function()>;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$PetRowsTableTableManager get petRows =>
      $$PetRowsTableTableManager(_db, _db.petRows);
  $$WeightRowsTableTableManager get weightRows =>
      $$WeightRowsTableTableManager(_db, _db.weightRows);
}
