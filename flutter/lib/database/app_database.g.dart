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
  static const VerificationMeta _acquisitionPriceMeta =
      const VerificationMeta('acquisitionPrice');
  @override
  late final GeneratedColumn<double> acquisitionPrice = GeneratedColumn<double>(
      'acquisition_price', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _profileFieldOrderJsonMeta =
      const VerificationMeta('profileFieldOrderJson');
  @override
  late final GeneratedColumn<String> profileFieldOrderJson =
      GeneratedColumn<String>('profile_field_order_json', aliasedName, false,
          type: DriftSqlType.string,
          requiredDuringInsert: false,
          defaultValue: const Constant('[]'));
  static const VerificationMeta _hiddenProfileFieldsJsonMeta =
      const VerificationMeta('hiddenProfileFieldsJson');
  @override
  late final GeneratedColumn<String> hiddenProfileFieldsJson =
      GeneratedColumn<String>('hidden_profile_fields_json', aliasedName, false,
          type: DriftSqlType.string,
          requiredDuringInsert: false,
          defaultValue: const Constant('[]'));
  static const VerificationMeta _customProfileFieldsJsonMeta =
      const VerificationMeta('customProfileFieldsJson');
  @override
  late final GeneratedColumn<String> customProfileFieldsJson =
      GeneratedColumn<String>('custom_profile_fields_json', aliasedName, false,
          type: DriftSqlType.string,
          requiredDuringInsert: false,
          defaultValue: const Constant('[]'));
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
  static const VerificationMeta _personalityTagsJsonMeta =
      const VerificationMeta('personalityTagsJson');
  @override
  late final GeneratedColumn<String> personalityTagsJson =
      GeneratedColumn<String>('personality_tags_json', aliasedName, false,
          type: DriftSqlType.string,
          requiredDuringInsert: false,
          defaultValue: const Constant('[]'));
  static const VerificationMeta _habitTagsJsonMeta =
      const VerificationMeta('habitTagsJson');
  @override
  late final GeneratedColumn<String> habitTagsJson = GeneratedColumn<String>(
      'habit_tags_json', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('[]'));
  static const VerificationMeta _neuteredMeta =
      const VerificationMeta('neutered');
  @override
  late final GeneratedColumn<bool> neutered = GeneratedColumn<bool>(
      'neutered', aliasedName, true,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("neutered" IN (0, 1))'));
  static const VerificationMeta _allergiesMeta =
      const VerificationMeta('allergies');
  @override
  late final GeneratedColumn<String> allergies = GeneratedColumn<String>(
      'allergies', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _medicalHistoryMeta =
      const VerificationMeta('medicalHistory');
  @override
  late final GeneratedColumn<String> medicalHistory = GeneratedColumn<String>(
      'medical_history', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> createdAt =
      GeneratedColumn<int>('created_at', aliasedName, false,
              type: DriftSqlType.int, requiredDuringInsert: true)
          .withConverter<DateTime>($PetRowsTable.$convertercreatedAt);
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> updatedAt =
      GeneratedColumn<int>('updated_at', aliasedName, false,
              type: DriftSqlType.int, requiredDuringInsert: true)
          .withConverter<DateTime>($PetRowsTable.$converterupdatedAt);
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
        acquisitionPrice,
        profileFieldOrderJson,
        hiddenProfileFieldsJson,
        customProfileFieldsJson,
        bandNumber,
        birthplace,
        breeder,
        avatarUrl,
        coverUrl,
        notes,
        personalityTagsJson,
        habitTagsJson,
        neutered,
        allergies,
        medicalHistory,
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
    if (data.containsKey('acquisition_price')) {
      context.handle(
          _acquisitionPriceMeta,
          acquisitionPrice.isAcceptableOrUnknown(
              data['acquisition_price']!, _acquisitionPriceMeta));
    }
    if (data.containsKey('profile_field_order_json')) {
      context.handle(
          _profileFieldOrderJsonMeta,
          profileFieldOrderJson.isAcceptableOrUnknown(
              data['profile_field_order_json']!, _profileFieldOrderJsonMeta));
    }
    if (data.containsKey('hidden_profile_fields_json')) {
      context.handle(
          _hiddenProfileFieldsJsonMeta,
          hiddenProfileFieldsJson.isAcceptableOrUnknown(
              data['hidden_profile_fields_json']!,
              _hiddenProfileFieldsJsonMeta));
    }
    if (data.containsKey('custom_profile_fields_json')) {
      context.handle(
          _customProfileFieldsJsonMeta,
          customProfileFieldsJson.isAcceptableOrUnknown(
              data['custom_profile_fields_json']!,
              _customProfileFieldsJsonMeta));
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
    if (data.containsKey('personality_tags_json')) {
      context.handle(
          _personalityTagsJsonMeta,
          personalityTagsJson.isAcceptableOrUnknown(
              data['personality_tags_json']!, _personalityTagsJsonMeta));
    }
    if (data.containsKey('habit_tags_json')) {
      context.handle(
          _habitTagsJsonMeta,
          habitTagsJson.isAcceptableOrUnknown(
              data['habit_tags_json']!, _habitTagsJsonMeta));
    }
    if (data.containsKey('neutered')) {
      context.handle(_neuteredMeta,
          neutered.isAcceptableOrUnknown(data['neutered']!, _neuteredMeta));
    }
    if (data.containsKey('allergies')) {
      context.handle(_allergiesMeta,
          allergies.isAcceptableOrUnknown(data['allergies']!, _allergiesMeta));
    }
    if (data.containsKey('medical_history')) {
      context.handle(
          _medicalHistoryMeta,
          medicalHistory.isAcceptableOrUnknown(
              data['medical_history']!, _medicalHistoryMeta));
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
      acquisitionPrice: attachedDatabase.typeMapping.read(
          DriftSqlType.double, data['${effectivePrefix}acquisition_price']),
      profileFieldOrderJson: attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}profile_field_order_json'])!,
      hiddenProfileFieldsJson: attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}hidden_profile_fields_json'])!,
      customProfileFieldsJson: attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}custom_profile_fields_json'])!,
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
      personalityTagsJson: attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}personality_tags_json'])!,
      habitTagsJson: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}habit_tags_json'])!,
      neutered: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}neutered']),
      allergies: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}allergies']),
      medicalHistory: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}medical_history']),
      createdAt: $PetRowsTable.$convertercreatedAt.fromSql(attachedDatabase
          .typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}created_at'])!),
      updatedAt: $PetRowsTable.$converterupdatedAt.fromSql(attachedDatabase
          .typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}updated_at'])!),
    );
  }

  @override
  $PetRowsTable createAlias(String alias) {
    return $PetRowsTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, int> $convertercreatedAt =
      const MicrosecondDateTimeConverter();
  static TypeConverter<DateTime, int> $converterupdatedAt =
      const MicrosecondDateTimeConverter();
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
  final double? acquisitionPrice;
  final String profileFieldOrderJson;
  final String hiddenProfileFieldsJson;
  final String customProfileFieldsJson;
  final String? bandNumber;
  final String? birthplace;
  final String? breeder;
  final String? avatarUrl;
  final String? coverUrl;
  final String? notes;
  final String personalityTagsJson;
  final String habitTagsJson;
  final bool? neutered;
  final String? allergies;
  final String? medicalHistory;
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
      this.acquisitionPrice,
      required this.profileFieldOrderJson,
      required this.hiddenProfileFieldsJson,
      required this.customProfileFieldsJson,
      this.bandNumber,
      this.birthplace,
      this.breeder,
      this.avatarUrl,
      this.coverUrl,
      this.notes,
      required this.personalityTagsJson,
      required this.habitTagsJson,
      this.neutered,
      this.allergies,
      this.medicalHistory,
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
    if (!nullToAbsent || acquisitionPrice != null) {
      map['acquisition_price'] = Variable<double>(acquisitionPrice);
    }
    map['profile_field_order_json'] = Variable<String>(profileFieldOrderJson);
    map['hidden_profile_fields_json'] =
        Variable<String>(hiddenProfileFieldsJson);
    map['custom_profile_fields_json'] =
        Variable<String>(customProfileFieldsJson);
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
    map['personality_tags_json'] = Variable<String>(personalityTagsJson);
    map['habit_tags_json'] = Variable<String>(habitTagsJson);
    if (!nullToAbsent || neutered != null) {
      map['neutered'] = Variable<bool>(neutered);
    }
    if (!nullToAbsent || allergies != null) {
      map['allergies'] = Variable<String>(allergies);
    }
    if (!nullToAbsent || medicalHistory != null) {
      map['medical_history'] = Variable<String>(medicalHistory);
    }
    {
      map['created_at'] =
          Variable<int>($PetRowsTable.$convertercreatedAt.toSql(createdAt));
    }
    {
      map['updated_at'] =
          Variable<int>($PetRowsTable.$converterupdatedAt.toSql(updatedAt));
    }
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
      acquisitionPrice: acquisitionPrice == null && nullToAbsent
          ? const Value.absent()
          : Value(acquisitionPrice),
      profileFieldOrderJson: Value(profileFieldOrderJson),
      hiddenProfileFieldsJson: Value(hiddenProfileFieldsJson),
      customProfileFieldsJson: Value(customProfileFieldsJson),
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
      personalityTagsJson: Value(personalityTagsJson),
      habitTagsJson: Value(habitTagsJson),
      neutered: neutered == null && nullToAbsent
          ? const Value.absent()
          : Value(neutered),
      allergies: allergies == null && nullToAbsent
          ? const Value.absent()
          : Value(allergies),
      medicalHistory: medicalHistory == null && nullToAbsent
          ? const Value.absent()
          : Value(medicalHistory),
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
      acquisitionPrice: serializer.fromJson<double?>(json['acquisitionPrice']),
      profileFieldOrderJson:
          serializer.fromJson<String>(json['profileFieldOrderJson']),
      hiddenProfileFieldsJson:
          serializer.fromJson<String>(json['hiddenProfileFieldsJson']),
      customProfileFieldsJson:
          serializer.fromJson<String>(json['customProfileFieldsJson']),
      bandNumber: serializer.fromJson<String?>(json['bandNumber']),
      birthplace: serializer.fromJson<String?>(json['birthplace']),
      breeder: serializer.fromJson<String?>(json['breeder']),
      avatarUrl: serializer.fromJson<String?>(json['avatarUrl']),
      coverUrl: serializer.fromJson<String?>(json['coverUrl']),
      notes: serializer.fromJson<String?>(json['notes']),
      personalityTagsJson:
          serializer.fromJson<String>(json['personalityTagsJson']),
      habitTagsJson: serializer.fromJson<String>(json['habitTagsJson']),
      neutered: serializer.fromJson<bool?>(json['neutered']),
      allergies: serializer.fromJson<String?>(json['allergies']),
      medicalHistory: serializer.fromJson<String?>(json['medicalHistory']),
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
      'acquisitionPrice': serializer.toJson<double?>(acquisitionPrice),
      'profileFieldOrderJson': serializer.toJson<String>(profileFieldOrderJson),
      'hiddenProfileFieldsJson':
          serializer.toJson<String>(hiddenProfileFieldsJson),
      'customProfileFieldsJson':
          serializer.toJson<String>(customProfileFieldsJson),
      'bandNumber': serializer.toJson<String?>(bandNumber),
      'birthplace': serializer.toJson<String?>(birthplace),
      'breeder': serializer.toJson<String?>(breeder),
      'avatarUrl': serializer.toJson<String?>(avatarUrl),
      'coverUrl': serializer.toJson<String?>(coverUrl),
      'notes': serializer.toJson<String?>(notes),
      'personalityTagsJson': serializer.toJson<String>(personalityTagsJson),
      'habitTagsJson': serializer.toJson<String>(habitTagsJson),
      'neutered': serializer.toJson<bool?>(neutered),
      'allergies': serializer.toJson<String?>(allergies),
      'medicalHistory': serializer.toJson<String?>(medicalHistory),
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
          Value<double?> acquisitionPrice = const Value.absent(),
          String? profileFieldOrderJson,
          String? hiddenProfileFieldsJson,
          String? customProfileFieldsJson,
          Value<String?> bandNumber = const Value.absent(),
          Value<String?> birthplace = const Value.absent(),
          Value<String?> breeder = const Value.absent(),
          Value<String?> avatarUrl = const Value.absent(),
          Value<String?> coverUrl = const Value.absent(),
          Value<String?> notes = const Value.absent(),
          String? personalityTagsJson,
          String? habitTagsJson,
          Value<bool?> neutered = const Value.absent(),
          Value<String?> allergies = const Value.absent(),
          Value<String?> medicalHistory = const Value.absent(),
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
        acquisitionPrice: acquisitionPrice.present
            ? acquisitionPrice.value
            : this.acquisitionPrice,
        profileFieldOrderJson:
            profileFieldOrderJson ?? this.profileFieldOrderJson,
        hiddenProfileFieldsJson:
            hiddenProfileFieldsJson ?? this.hiddenProfileFieldsJson,
        customProfileFieldsJson:
            customProfileFieldsJson ?? this.customProfileFieldsJson,
        bandNumber: bandNumber.present ? bandNumber.value : this.bandNumber,
        birthplace: birthplace.present ? birthplace.value : this.birthplace,
        breeder: breeder.present ? breeder.value : this.breeder,
        avatarUrl: avatarUrl.present ? avatarUrl.value : this.avatarUrl,
        coverUrl: coverUrl.present ? coverUrl.value : this.coverUrl,
        notes: notes.present ? notes.value : this.notes,
        personalityTagsJson: personalityTagsJson ?? this.personalityTagsJson,
        habitTagsJson: habitTagsJson ?? this.habitTagsJson,
        neutered: neutered.present ? neutered.value : this.neutered,
        allergies: allergies.present ? allergies.value : this.allergies,
        medicalHistory:
            medicalHistory.present ? medicalHistory.value : this.medicalHistory,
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
      acquisitionPrice: data.acquisitionPrice.present
          ? data.acquisitionPrice.value
          : this.acquisitionPrice,
      profileFieldOrderJson: data.profileFieldOrderJson.present
          ? data.profileFieldOrderJson.value
          : this.profileFieldOrderJson,
      hiddenProfileFieldsJson: data.hiddenProfileFieldsJson.present
          ? data.hiddenProfileFieldsJson.value
          : this.hiddenProfileFieldsJson,
      customProfileFieldsJson: data.customProfileFieldsJson.present
          ? data.customProfileFieldsJson.value
          : this.customProfileFieldsJson,
      bandNumber:
          data.bandNumber.present ? data.bandNumber.value : this.bandNumber,
      birthplace:
          data.birthplace.present ? data.birthplace.value : this.birthplace,
      breeder: data.breeder.present ? data.breeder.value : this.breeder,
      avatarUrl: data.avatarUrl.present ? data.avatarUrl.value : this.avatarUrl,
      coverUrl: data.coverUrl.present ? data.coverUrl.value : this.coverUrl,
      notes: data.notes.present ? data.notes.value : this.notes,
      personalityTagsJson: data.personalityTagsJson.present
          ? data.personalityTagsJson.value
          : this.personalityTagsJson,
      habitTagsJson: data.habitTagsJson.present
          ? data.habitTagsJson.value
          : this.habitTagsJson,
      neutered: data.neutered.present ? data.neutered.value : this.neutered,
      allergies: data.allergies.present ? data.allergies.value : this.allergies,
      medicalHistory: data.medicalHistory.present
          ? data.medicalHistory.value
          : this.medicalHistory,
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
          ..write('acquisitionPrice: $acquisitionPrice, ')
          ..write('profileFieldOrderJson: $profileFieldOrderJson, ')
          ..write('hiddenProfileFieldsJson: $hiddenProfileFieldsJson, ')
          ..write('customProfileFieldsJson: $customProfileFieldsJson, ')
          ..write('bandNumber: $bandNumber, ')
          ..write('birthplace: $birthplace, ')
          ..write('breeder: $breeder, ')
          ..write('avatarUrl: $avatarUrl, ')
          ..write('coverUrl: $coverUrl, ')
          ..write('notes: $notes, ')
          ..write('personalityTagsJson: $personalityTagsJson, ')
          ..write('habitTagsJson: $habitTagsJson, ')
          ..write('neutered: $neutered, ')
          ..write('allergies: $allergies, ')
          ..write('medicalHistory: $medicalHistory, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
        id,
        name,
        type,
        species,
        color,
        gender,
        birthDate,
        contractDate,
        acquisitionPrice,
        profileFieldOrderJson,
        hiddenProfileFieldsJson,
        customProfileFieldsJson,
        bandNumber,
        birthplace,
        breeder,
        avatarUrl,
        coverUrl,
        notes,
        personalityTagsJson,
        habitTagsJson,
        neutered,
        allergies,
        medicalHistory,
        createdAt,
        updatedAt
      ]);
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
          other.acquisitionPrice == this.acquisitionPrice &&
          other.profileFieldOrderJson == this.profileFieldOrderJson &&
          other.hiddenProfileFieldsJson == this.hiddenProfileFieldsJson &&
          other.customProfileFieldsJson == this.customProfileFieldsJson &&
          other.bandNumber == this.bandNumber &&
          other.birthplace == this.birthplace &&
          other.breeder == this.breeder &&
          other.avatarUrl == this.avatarUrl &&
          other.coverUrl == this.coverUrl &&
          other.notes == this.notes &&
          other.personalityTagsJson == this.personalityTagsJson &&
          other.habitTagsJson == this.habitTagsJson &&
          other.neutered == this.neutered &&
          other.allergies == this.allergies &&
          other.medicalHistory == this.medicalHistory &&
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
  final Value<double?> acquisitionPrice;
  final Value<String> profileFieldOrderJson;
  final Value<String> hiddenProfileFieldsJson;
  final Value<String> customProfileFieldsJson;
  final Value<String?> bandNumber;
  final Value<String?> birthplace;
  final Value<String?> breeder;
  final Value<String?> avatarUrl;
  final Value<String?> coverUrl;
  final Value<String?> notes;
  final Value<String> personalityTagsJson;
  final Value<String> habitTagsJson;
  final Value<bool?> neutered;
  final Value<String?> allergies;
  final Value<String?> medicalHistory;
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
    this.acquisitionPrice = const Value.absent(),
    this.profileFieldOrderJson = const Value.absent(),
    this.hiddenProfileFieldsJson = const Value.absent(),
    this.customProfileFieldsJson = const Value.absent(),
    this.bandNumber = const Value.absent(),
    this.birthplace = const Value.absent(),
    this.breeder = const Value.absent(),
    this.avatarUrl = const Value.absent(),
    this.coverUrl = const Value.absent(),
    this.notes = const Value.absent(),
    this.personalityTagsJson = const Value.absent(),
    this.habitTagsJson = const Value.absent(),
    this.neutered = const Value.absent(),
    this.allergies = const Value.absent(),
    this.medicalHistory = const Value.absent(),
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
    this.acquisitionPrice = const Value.absent(),
    this.profileFieldOrderJson = const Value.absent(),
    this.hiddenProfileFieldsJson = const Value.absent(),
    this.customProfileFieldsJson = const Value.absent(),
    this.bandNumber = const Value.absent(),
    this.birthplace = const Value.absent(),
    this.breeder = const Value.absent(),
    this.avatarUrl = const Value.absent(),
    this.coverUrl = const Value.absent(),
    this.notes = const Value.absent(),
    this.personalityTagsJson = const Value.absent(),
    this.habitTagsJson = const Value.absent(),
    this.neutered = const Value.absent(),
    this.allergies = const Value.absent(),
    this.medicalHistory = const Value.absent(),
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
    Expression<double>? acquisitionPrice,
    Expression<String>? profileFieldOrderJson,
    Expression<String>? hiddenProfileFieldsJson,
    Expression<String>? customProfileFieldsJson,
    Expression<String>? bandNumber,
    Expression<String>? birthplace,
    Expression<String>? breeder,
    Expression<String>? avatarUrl,
    Expression<String>? coverUrl,
    Expression<String>? notes,
    Expression<String>? personalityTagsJson,
    Expression<String>? habitTagsJson,
    Expression<bool>? neutered,
    Expression<String>? allergies,
    Expression<String>? medicalHistory,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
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
      if (acquisitionPrice != null) 'acquisition_price': acquisitionPrice,
      if (profileFieldOrderJson != null)
        'profile_field_order_json': profileFieldOrderJson,
      if (hiddenProfileFieldsJson != null)
        'hidden_profile_fields_json': hiddenProfileFieldsJson,
      if (customProfileFieldsJson != null)
        'custom_profile_fields_json': customProfileFieldsJson,
      if (bandNumber != null) 'band_number': bandNumber,
      if (birthplace != null) 'birthplace': birthplace,
      if (breeder != null) 'breeder': breeder,
      if (avatarUrl != null) 'avatar_url': avatarUrl,
      if (coverUrl != null) 'cover_url': coverUrl,
      if (notes != null) 'notes': notes,
      if (personalityTagsJson != null)
        'personality_tags_json': personalityTagsJson,
      if (habitTagsJson != null) 'habit_tags_json': habitTagsJson,
      if (neutered != null) 'neutered': neutered,
      if (allergies != null) 'allergies': allergies,
      if (medicalHistory != null) 'medical_history': medicalHistory,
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
      Value<double?>? acquisitionPrice,
      Value<String>? profileFieldOrderJson,
      Value<String>? hiddenProfileFieldsJson,
      Value<String>? customProfileFieldsJson,
      Value<String?>? bandNumber,
      Value<String?>? birthplace,
      Value<String?>? breeder,
      Value<String?>? avatarUrl,
      Value<String?>? coverUrl,
      Value<String?>? notes,
      Value<String>? personalityTagsJson,
      Value<String>? habitTagsJson,
      Value<bool?>? neutered,
      Value<String?>? allergies,
      Value<String?>? medicalHistory,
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
      acquisitionPrice: acquisitionPrice ?? this.acquisitionPrice,
      profileFieldOrderJson:
          profileFieldOrderJson ?? this.profileFieldOrderJson,
      hiddenProfileFieldsJson:
          hiddenProfileFieldsJson ?? this.hiddenProfileFieldsJson,
      customProfileFieldsJson:
          customProfileFieldsJson ?? this.customProfileFieldsJson,
      bandNumber: bandNumber ?? this.bandNumber,
      birthplace: birthplace ?? this.birthplace,
      breeder: breeder ?? this.breeder,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      coverUrl: coverUrl ?? this.coverUrl,
      notes: notes ?? this.notes,
      personalityTagsJson: personalityTagsJson ?? this.personalityTagsJson,
      habitTagsJson: habitTagsJson ?? this.habitTagsJson,
      neutered: neutered ?? this.neutered,
      allergies: allergies ?? this.allergies,
      medicalHistory: medicalHistory ?? this.medicalHistory,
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
    if (acquisitionPrice.present) {
      map['acquisition_price'] = Variable<double>(acquisitionPrice.value);
    }
    if (profileFieldOrderJson.present) {
      map['profile_field_order_json'] =
          Variable<String>(profileFieldOrderJson.value);
    }
    if (hiddenProfileFieldsJson.present) {
      map['hidden_profile_fields_json'] =
          Variable<String>(hiddenProfileFieldsJson.value);
    }
    if (customProfileFieldsJson.present) {
      map['custom_profile_fields_json'] =
          Variable<String>(customProfileFieldsJson.value);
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
    if (personalityTagsJson.present) {
      map['personality_tags_json'] =
          Variable<String>(personalityTagsJson.value);
    }
    if (habitTagsJson.present) {
      map['habit_tags_json'] = Variable<String>(habitTagsJson.value);
    }
    if (neutered.present) {
      map['neutered'] = Variable<bool>(neutered.value);
    }
    if (allergies.present) {
      map['allergies'] = Variable<String>(allergies.value);
    }
    if (medicalHistory.present) {
      map['medical_history'] = Variable<String>(medicalHistory.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(
          $PetRowsTable.$convertercreatedAt.toSql(createdAt.value));
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(
          $PetRowsTable.$converterupdatedAt.toSql(updatedAt.value));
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
          ..write('acquisitionPrice: $acquisitionPrice, ')
          ..write('profileFieldOrderJson: $profileFieldOrderJson, ')
          ..write('hiddenProfileFieldsJson: $hiddenProfileFieldsJson, ')
          ..write('customProfileFieldsJson: $customProfileFieldsJson, ')
          ..write('bandNumber: $bandNumber, ')
          ..write('birthplace: $birthplace, ')
          ..write('breeder: $breeder, ')
          ..write('avatarUrl: $avatarUrl, ')
          ..write('coverUrl: $coverUrl, ')
          ..write('notes: $notes, ')
          ..write('personalityTagsJson: $personalityTagsJson, ')
          ..write('habitTagsJson: $habitTagsJson, ')
          ..write('neutered: $neutered, ')
          ..write('allergies: $allergies, ')
          ..write('medicalHistory: $medicalHistory, ')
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
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> createdAt =
      GeneratedColumn<int>('created_at', aliasedName, false,
              type: DriftSqlType.int, requiredDuringInsert: true)
          .withConverter<DateTime>($WeightRowsTable.$convertercreatedAt);
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> updatedAt =
      GeneratedColumn<int>('updated_at', aliasedName, false,
              type: DriftSqlType.int, requiredDuringInsert: true)
          .withConverter<DateTime>($WeightRowsTable.$converterupdatedAt);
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
      createdAt: $WeightRowsTable.$convertercreatedAt.fromSql(attachedDatabase
          .typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}created_at'])!),
      updatedAt: $WeightRowsTable.$converterupdatedAt.fromSql(attachedDatabase
          .typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}updated_at'])!),
    );
  }

  @override
  $WeightRowsTable createAlias(String alias) {
    return $WeightRowsTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, int> $convertercreatedAt =
      const MicrosecondDateTimeConverter();
  static TypeConverter<DateTime, int> $converterupdatedAt =
      const MicrosecondDateTimeConverter();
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
    {
      map['created_at'] =
          Variable<int>($WeightRowsTable.$convertercreatedAt.toSql(createdAt));
    }
    {
      map['updated_at'] =
          Variable<int>($WeightRowsTable.$converterupdatedAt.toSql(updatedAt));
    }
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
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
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
      map['created_at'] = Variable<int>(
          $WeightRowsTable.$convertercreatedAt.toSql(createdAt.value));
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(
          $WeightRowsTable.$converterupdatedAt.toSql(updatedAt.value));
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

class $ExpenseRowsTable extends ExpenseRows
    with TableInfo<$ExpenseRowsTable, ExpenseRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ExpenseRowsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _amountMeta = const VerificationMeta('amount');
  @override
  late final GeneratedColumn<double> amount = GeneratedColumn<double>(
      'amount', aliasedName, false,
      type: DriftSqlType.double, requiredDuringInsert: true);
  static const VerificationMeta _categoryMeta =
      const VerificationMeta('category');
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
      'category', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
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
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> createdAt =
      GeneratedColumn<int>('created_at', aliasedName, false,
              type: DriftSqlType.int, requiredDuringInsert: true)
          .withConverter<DateTime>($ExpenseRowsTable.$convertercreatedAt);
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> updatedAt =
      GeneratedColumn<int>('updated_at', aliasedName, false,
              type: DriftSqlType.int, requiredDuringInsert: true)
          .withConverter<DateTime>($ExpenseRowsTable.$converterupdatedAt);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        petId,
        amount,
        category,
        date,
        notes,
        imagesJson,
        createdAt,
        updatedAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'expense_rows';
  @override
  VerificationContext validateIntegrity(Insertable<ExpenseRow> instance,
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
    if (data.containsKey('amount')) {
      context.handle(_amountMeta,
          amount.isAcceptableOrUnknown(data['amount']!, _amountMeta));
    } else if (isInserting) {
      context.missing(_amountMeta);
    }
    if (data.containsKey('category')) {
      context.handle(_categoryMeta,
          category.isAcceptableOrUnknown(data['category']!, _categoryMeta));
    } else if (isInserting) {
      context.missing(_categoryMeta);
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
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ExpenseRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ExpenseRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      petId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}pet_id'])!,
      amount: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}amount'])!,
      category: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}category'])!,
      date: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}date'])!,
      notes: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}notes']),
      imagesJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}images_json']),
      createdAt: $ExpenseRowsTable.$convertercreatedAt.fromSql(attachedDatabase
          .typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}created_at'])!),
      updatedAt: $ExpenseRowsTable.$converterupdatedAt.fromSql(attachedDatabase
          .typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}updated_at'])!),
    );
  }

  @override
  $ExpenseRowsTable createAlias(String alias) {
    return $ExpenseRowsTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, int> $convertercreatedAt =
      const MicrosecondDateTimeConverter();
  static TypeConverter<DateTime, int> $converterupdatedAt =
      const MicrosecondDateTimeConverter();
}

class ExpenseRow extends DataClass implements Insertable<ExpenseRow> {
  final String id;
  final String petId;
  final double amount;
  final String category;
  final String date;
  final String? notes;
  final String? imagesJson;
  final DateTime createdAt;
  final DateTime updatedAt;
  const ExpenseRow(
      {required this.id,
      required this.petId,
      required this.amount,
      required this.category,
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
    map['amount'] = Variable<double>(amount);
    map['category'] = Variable<String>(category);
    map['date'] = Variable<String>(date);
    if (!nullToAbsent || notes != null) {
      map['notes'] = Variable<String>(notes);
    }
    if (!nullToAbsent || imagesJson != null) {
      map['images_json'] = Variable<String>(imagesJson);
    }
    {
      map['created_at'] =
          Variable<int>($ExpenseRowsTable.$convertercreatedAt.toSql(createdAt));
    }
    {
      map['updated_at'] =
          Variable<int>($ExpenseRowsTable.$converterupdatedAt.toSql(updatedAt));
    }
    return map;
  }

  ExpenseRowsCompanion toCompanion(bool nullToAbsent) {
    return ExpenseRowsCompanion(
      id: Value(id),
      petId: Value(petId),
      amount: Value(amount),
      category: Value(category),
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

  factory ExpenseRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ExpenseRow(
      id: serializer.fromJson<String>(json['id']),
      petId: serializer.fromJson<String>(json['petId']),
      amount: serializer.fromJson<double>(json['amount']),
      category: serializer.fromJson<String>(json['category']),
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
      'amount': serializer.toJson<double>(amount),
      'category': serializer.toJson<String>(category),
      'date': serializer.toJson<String>(date),
      'notes': serializer.toJson<String?>(notes),
      'imagesJson': serializer.toJson<String?>(imagesJson),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  ExpenseRow copyWith(
          {String? id,
          String? petId,
          double? amount,
          String? category,
          String? date,
          Value<String?> notes = const Value.absent(),
          Value<String?> imagesJson = const Value.absent(),
          DateTime? createdAt,
          DateTime? updatedAt}) =>
      ExpenseRow(
        id: id ?? this.id,
        petId: petId ?? this.petId,
        amount: amount ?? this.amount,
        category: category ?? this.category,
        date: date ?? this.date,
        notes: notes.present ? notes.value : this.notes,
        imagesJson: imagesJson.present ? imagesJson.value : this.imagesJson,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  ExpenseRow copyWithCompanion(ExpenseRowsCompanion data) {
    return ExpenseRow(
      id: data.id.present ? data.id.value : this.id,
      petId: data.petId.present ? data.petId.value : this.petId,
      amount: data.amount.present ? data.amount.value : this.amount,
      category: data.category.present ? data.category.value : this.category,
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
    return (StringBuffer('ExpenseRow(')
          ..write('id: $id, ')
          ..write('petId: $petId, ')
          ..write('amount: $amount, ')
          ..write('category: $category, ')
          ..write('date: $date, ')
          ..write('notes: $notes, ')
          ..write('imagesJson: $imagesJson, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, petId, amount, category, date, notes,
      imagesJson, createdAt, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ExpenseRow &&
          other.id == this.id &&
          other.petId == this.petId &&
          other.amount == this.amount &&
          other.category == this.category &&
          other.date == this.date &&
          other.notes == this.notes &&
          other.imagesJson == this.imagesJson &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class ExpenseRowsCompanion extends UpdateCompanion<ExpenseRow> {
  final Value<String> id;
  final Value<String> petId;
  final Value<double> amount;
  final Value<String> category;
  final Value<String> date;
  final Value<String?> notes;
  final Value<String?> imagesJson;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const ExpenseRowsCompanion({
    this.id = const Value.absent(),
    this.petId = const Value.absent(),
    this.amount = const Value.absent(),
    this.category = const Value.absent(),
    this.date = const Value.absent(),
    this.notes = const Value.absent(),
    this.imagesJson = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ExpenseRowsCompanion.insert({
    required String id,
    required String petId,
    required double amount,
    required String category,
    required String date,
    this.notes = const Value.absent(),
    this.imagesJson = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        petId = Value(petId),
        amount = Value(amount),
        category = Value(category),
        date = Value(date),
        createdAt = Value(createdAt),
        updatedAt = Value(updatedAt);
  static Insertable<ExpenseRow> custom({
    Expression<String>? id,
    Expression<String>? petId,
    Expression<double>? amount,
    Expression<String>? category,
    Expression<String>? date,
    Expression<String>? notes,
    Expression<String>? imagesJson,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (petId != null) 'pet_id': petId,
      if (amount != null) 'amount': amount,
      if (category != null) 'category': category,
      if (date != null) 'date': date,
      if (notes != null) 'notes': notes,
      if (imagesJson != null) 'images_json': imagesJson,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ExpenseRowsCompanion copyWith(
      {Value<String>? id,
      Value<String>? petId,
      Value<double>? amount,
      Value<String>? category,
      Value<String>? date,
      Value<String?>? notes,
      Value<String?>? imagesJson,
      Value<DateTime>? createdAt,
      Value<DateTime>? updatedAt,
      Value<int>? rowid}) {
    return ExpenseRowsCompanion(
      id: id ?? this.id,
      petId: petId ?? this.petId,
      amount: amount ?? this.amount,
      category: category ?? this.category,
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
    if (amount.present) {
      map['amount'] = Variable<double>(amount.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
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
      map['created_at'] = Variable<int>(
          $ExpenseRowsTable.$convertercreatedAt.toSql(createdAt.value));
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(
          $ExpenseRowsTable.$converterupdatedAt.toSql(updatedAt.value));
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ExpenseRowsCompanion(')
          ..write('id: $id, ')
          ..write('petId: $petId, ')
          ..write('amount: $amount, ')
          ..write('category: $category, ')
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

class $EventRowsTable extends EventRows
    with TableInfo<$EventRowsTable, EventRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $EventRowsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _recordTypeMeta =
      const VerificationMeta('recordType');
  @override
  late final GeneratedColumn<String> recordType = GeneratedColumn<String>(
      'record_type', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _descriptionMeta =
      const VerificationMeta('description');
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
      'description', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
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
  static const VerificationMeta _metadataJsonMeta =
      const VerificationMeta('metadataJson');
  @override
  late final GeneratedColumn<String> metadataJson = GeneratedColumn<String>(
      'metadata_json', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _tagIdsJsonMeta =
      const VerificationMeta('tagIdsJson');
  @override
  late final GeneratedColumn<String> tagIdsJson = GeneratedColumn<String>(
      'tag_ids_json', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _eventCategoryMeta =
      const VerificationMeta('eventCategory');
  @override
  late final GeneratedColumn<String> eventCategory = GeneratedColumn<String>(
      'event_category', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('normal'));
  static const VerificationMeta _recurrenceTypeMeta =
      const VerificationMeta('recurrenceType');
  @override
  late final GeneratedColumn<String> recurrenceType = GeneratedColumn<String>(
      'recurrence_type', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('none'));
  static const VerificationMeta _recurrenceIntervalMeta =
      const VerificationMeta('recurrenceInterval');
  @override
  late final GeneratedColumn<int> recurrenceInterval = GeneratedColumn<int>(
      'recurrence_interval', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(1));
  static const VerificationMeta _reminderTimeMeta =
      const VerificationMeta('reminderTime');
  @override
  late final GeneratedColumn<String> reminderTime = GeneratedColumn<String>(
      'reminder_time', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _totalCheckinsMeta =
      const VerificationMeta('totalCheckins');
  @override
  late final GeneratedColumn<int> totalCheckins = GeneratedColumn<int>(
      'total_checkins', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _missedCountMeta =
      const VerificationMeta('missedCount');
  @override
  late final GeneratedColumn<int> missedCount = GeneratedColumn<int>(
      'missed_count', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _streakMeta = const VerificationMeta('streak');
  @override
  late final GeneratedColumn<int> streak = GeneratedColumn<int>(
      'streak', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _lastCheckinDateMeta =
      const VerificationMeta('lastCheckinDate');
  @override
  late final GeneratedColumn<String> lastCheckinDate = GeneratedColumn<String>(
      'last_checkin_date', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _parentTaskIdMeta =
      const VerificationMeta('parentTaskId');
  @override
  late final GeneratedColumn<String> parentTaskId = GeneratedColumn<String>(
      'parent_task_id', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _checkinDateMeta =
      const VerificationMeta('checkinDate');
  @override
  late final GeneratedColumn<String> checkinDate = GeneratedColumn<String>(
      'checkin_date', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _nextDueDateMeta =
      const VerificationMeta('nextDueDate');
  @override
  late final GeneratedColumn<String> nextDueDate = GeneratedColumn<String>(
      'next_due_date', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> createdAt =
      GeneratedColumn<int>('created_at', aliasedName, false,
              type: DriftSqlType.int, requiredDuringInsert: true)
          .withConverter<DateTime>($EventRowsTable.$convertercreatedAt);
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> updatedAt =
      GeneratedColumn<int>('updated_at', aliasedName, false,
              type: DriftSqlType.int, requiredDuringInsert: true)
          .withConverter<DateTime>($EventRowsTable.$converterupdatedAt);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        petId,
        recordType,
        description,
        date,
        notes,
        imagesJson,
        metadataJson,
        tagIdsJson,
        eventCategory,
        recurrenceType,
        recurrenceInterval,
        reminderTime,
        totalCheckins,
        missedCount,
        streak,
        lastCheckinDate,
        parentTaskId,
        checkinDate,
        nextDueDate,
        createdAt,
        updatedAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'event_rows';
  @override
  VerificationContext validateIntegrity(Insertable<EventRow> instance,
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
    if (data.containsKey('record_type')) {
      context.handle(
          _recordTypeMeta,
          recordType.isAcceptableOrUnknown(
              data['record_type']!, _recordTypeMeta));
    } else if (isInserting) {
      context.missing(_recordTypeMeta);
    }
    if (data.containsKey('description')) {
      context.handle(
          _descriptionMeta,
          description.isAcceptableOrUnknown(
              data['description']!, _descriptionMeta));
    } else if (isInserting) {
      context.missing(_descriptionMeta);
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
    if (data.containsKey('metadata_json')) {
      context.handle(
          _metadataJsonMeta,
          metadataJson.isAcceptableOrUnknown(
              data['metadata_json']!, _metadataJsonMeta));
    }
    if (data.containsKey('tag_ids_json')) {
      context.handle(
          _tagIdsJsonMeta,
          tagIdsJson.isAcceptableOrUnknown(
              data['tag_ids_json']!, _tagIdsJsonMeta));
    }
    if (data.containsKey('event_category')) {
      context.handle(
          _eventCategoryMeta,
          eventCategory.isAcceptableOrUnknown(
              data['event_category']!, _eventCategoryMeta));
    }
    if (data.containsKey('recurrence_type')) {
      context.handle(
          _recurrenceTypeMeta,
          recurrenceType.isAcceptableOrUnknown(
              data['recurrence_type']!, _recurrenceTypeMeta));
    }
    if (data.containsKey('recurrence_interval')) {
      context.handle(
          _recurrenceIntervalMeta,
          recurrenceInterval.isAcceptableOrUnknown(
              data['recurrence_interval']!, _recurrenceIntervalMeta));
    }
    if (data.containsKey('reminder_time')) {
      context.handle(
          _reminderTimeMeta,
          reminderTime.isAcceptableOrUnknown(
              data['reminder_time']!, _reminderTimeMeta));
    }
    if (data.containsKey('total_checkins')) {
      context.handle(
          _totalCheckinsMeta,
          totalCheckins.isAcceptableOrUnknown(
              data['total_checkins']!, _totalCheckinsMeta));
    }
    if (data.containsKey('missed_count')) {
      context.handle(
          _missedCountMeta,
          missedCount.isAcceptableOrUnknown(
              data['missed_count']!, _missedCountMeta));
    }
    if (data.containsKey('streak')) {
      context.handle(_streakMeta,
          streak.isAcceptableOrUnknown(data['streak']!, _streakMeta));
    }
    if (data.containsKey('last_checkin_date')) {
      context.handle(
          _lastCheckinDateMeta,
          lastCheckinDate.isAcceptableOrUnknown(
              data['last_checkin_date']!, _lastCheckinDateMeta));
    }
    if (data.containsKey('parent_task_id')) {
      context.handle(
          _parentTaskIdMeta,
          parentTaskId.isAcceptableOrUnknown(
              data['parent_task_id']!, _parentTaskIdMeta));
    }
    if (data.containsKey('checkin_date')) {
      context.handle(
          _checkinDateMeta,
          checkinDate.isAcceptableOrUnknown(
              data['checkin_date']!, _checkinDateMeta));
    }
    if (data.containsKey('next_due_date')) {
      context.handle(
          _nextDueDateMeta,
          nextDueDate.isAcceptableOrUnknown(
              data['next_due_date']!, _nextDueDateMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  EventRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return EventRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      petId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}pet_id'])!,
      recordType: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}record_type'])!,
      description: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}description'])!,
      date: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}date'])!,
      notes: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}notes']),
      imagesJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}images_json']),
      metadataJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}metadata_json']),
      tagIdsJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}tag_ids_json']),
      eventCategory: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}event_category'])!,
      recurrenceType: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}recurrence_type'])!,
      recurrenceInterval: attachedDatabase.typeMapping.read(
          DriftSqlType.int, data['${effectivePrefix}recurrence_interval'])!,
      reminderTime: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}reminder_time']),
      totalCheckins: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}total_checkins'])!,
      missedCount: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}missed_count'])!,
      streak: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}streak'])!,
      lastCheckinDate: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}last_checkin_date']),
      parentTaskId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}parent_task_id']),
      checkinDate: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}checkin_date']),
      nextDueDate: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}next_due_date']),
      createdAt: $EventRowsTable.$convertercreatedAt.fromSql(attachedDatabase
          .typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}created_at'])!),
      updatedAt: $EventRowsTable.$converterupdatedAt.fromSql(attachedDatabase
          .typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}updated_at'])!),
    );
  }

  @override
  $EventRowsTable createAlias(String alias) {
    return $EventRowsTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, int> $convertercreatedAt =
      const MicrosecondDateTimeConverter();
  static TypeConverter<DateTime, int> $converterupdatedAt =
      const MicrosecondDateTimeConverter();
}

class EventRow extends DataClass implements Insertable<EventRow> {
  final String id;
  final String petId;
  final String recordType;
  final String description;
  final String date;
  final String? notes;
  final String? imagesJson;
  final String? metadataJson;
  final String? tagIdsJson;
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
  const EventRow(
      {required this.id,
      required this.petId,
      required this.recordType,
      required this.description,
      required this.date,
      this.notes,
      this.imagesJson,
      this.metadataJson,
      this.tagIdsJson,
      required this.eventCategory,
      required this.recurrenceType,
      required this.recurrenceInterval,
      this.reminderTime,
      required this.totalCheckins,
      required this.missedCount,
      required this.streak,
      this.lastCheckinDate,
      this.parentTaskId,
      this.checkinDate,
      this.nextDueDate,
      required this.createdAt,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['pet_id'] = Variable<String>(petId);
    map['record_type'] = Variable<String>(recordType);
    map['description'] = Variable<String>(description);
    map['date'] = Variable<String>(date);
    if (!nullToAbsent || notes != null) {
      map['notes'] = Variable<String>(notes);
    }
    if (!nullToAbsent || imagesJson != null) {
      map['images_json'] = Variable<String>(imagesJson);
    }
    if (!nullToAbsent || metadataJson != null) {
      map['metadata_json'] = Variable<String>(metadataJson);
    }
    if (!nullToAbsent || tagIdsJson != null) {
      map['tag_ids_json'] = Variable<String>(tagIdsJson);
    }
    map['event_category'] = Variable<String>(eventCategory);
    map['recurrence_type'] = Variable<String>(recurrenceType);
    map['recurrence_interval'] = Variable<int>(recurrenceInterval);
    if (!nullToAbsent || reminderTime != null) {
      map['reminder_time'] = Variable<String>(reminderTime);
    }
    map['total_checkins'] = Variable<int>(totalCheckins);
    map['missed_count'] = Variable<int>(missedCount);
    map['streak'] = Variable<int>(streak);
    if (!nullToAbsent || lastCheckinDate != null) {
      map['last_checkin_date'] = Variable<String>(lastCheckinDate);
    }
    if (!nullToAbsent || parentTaskId != null) {
      map['parent_task_id'] = Variable<String>(parentTaskId);
    }
    if (!nullToAbsent || checkinDate != null) {
      map['checkin_date'] = Variable<String>(checkinDate);
    }
    if (!nullToAbsent || nextDueDate != null) {
      map['next_due_date'] = Variable<String>(nextDueDate);
    }
    {
      map['created_at'] =
          Variable<int>($EventRowsTable.$convertercreatedAt.toSql(createdAt));
    }
    {
      map['updated_at'] =
          Variable<int>($EventRowsTable.$converterupdatedAt.toSql(updatedAt));
    }
    return map;
  }

  EventRowsCompanion toCompanion(bool nullToAbsent) {
    return EventRowsCompanion(
      id: Value(id),
      petId: Value(petId),
      recordType: Value(recordType),
      description: Value(description),
      date: Value(date),
      notes:
          notes == null && nullToAbsent ? const Value.absent() : Value(notes),
      imagesJson: imagesJson == null && nullToAbsent
          ? const Value.absent()
          : Value(imagesJson),
      metadataJson: metadataJson == null && nullToAbsent
          ? const Value.absent()
          : Value(metadataJson),
      tagIdsJson: tagIdsJson == null && nullToAbsent
          ? const Value.absent()
          : Value(tagIdsJson),
      eventCategory: Value(eventCategory),
      recurrenceType: Value(recurrenceType),
      recurrenceInterval: Value(recurrenceInterval),
      reminderTime: reminderTime == null && nullToAbsent
          ? const Value.absent()
          : Value(reminderTime),
      totalCheckins: Value(totalCheckins),
      missedCount: Value(missedCount),
      streak: Value(streak),
      lastCheckinDate: lastCheckinDate == null && nullToAbsent
          ? const Value.absent()
          : Value(lastCheckinDate),
      parentTaskId: parentTaskId == null && nullToAbsent
          ? const Value.absent()
          : Value(parentTaskId),
      checkinDate: checkinDate == null && nullToAbsent
          ? const Value.absent()
          : Value(checkinDate),
      nextDueDate: nextDueDate == null && nullToAbsent
          ? const Value.absent()
          : Value(nextDueDate),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory EventRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return EventRow(
      id: serializer.fromJson<String>(json['id']),
      petId: serializer.fromJson<String>(json['petId']),
      recordType: serializer.fromJson<String>(json['recordType']),
      description: serializer.fromJson<String>(json['description']),
      date: serializer.fromJson<String>(json['date']),
      notes: serializer.fromJson<String?>(json['notes']),
      imagesJson: serializer.fromJson<String?>(json['imagesJson']),
      metadataJson: serializer.fromJson<String?>(json['metadataJson']),
      tagIdsJson: serializer.fromJson<String?>(json['tagIdsJson']),
      eventCategory: serializer.fromJson<String>(json['eventCategory']),
      recurrenceType: serializer.fromJson<String>(json['recurrenceType']),
      recurrenceInterval: serializer.fromJson<int>(json['recurrenceInterval']),
      reminderTime: serializer.fromJson<String?>(json['reminderTime']),
      totalCheckins: serializer.fromJson<int>(json['totalCheckins']),
      missedCount: serializer.fromJson<int>(json['missedCount']),
      streak: serializer.fromJson<int>(json['streak']),
      lastCheckinDate: serializer.fromJson<String?>(json['lastCheckinDate']),
      parentTaskId: serializer.fromJson<String?>(json['parentTaskId']),
      checkinDate: serializer.fromJson<String?>(json['checkinDate']),
      nextDueDate: serializer.fromJson<String?>(json['nextDueDate']),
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
      'recordType': serializer.toJson<String>(recordType),
      'description': serializer.toJson<String>(description),
      'date': serializer.toJson<String>(date),
      'notes': serializer.toJson<String?>(notes),
      'imagesJson': serializer.toJson<String?>(imagesJson),
      'metadataJson': serializer.toJson<String?>(metadataJson),
      'tagIdsJson': serializer.toJson<String?>(tagIdsJson),
      'eventCategory': serializer.toJson<String>(eventCategory),
      'recurrenceType': serializer.toJson<String>(recurrenceType),
      'recurrenceInterval': serializer.toJson<int>(recurrenceInterval),
      'reminderTime': serializer.toJson<String?>(reminderTime),
      'totalCheckins': serializer.toJson<int>(totalCheckins),
      'missedCount': serializer.toJson<int>(missedCount),
      'streak': serializer.toJson<int>(streak),
      'lastCheckinDate': serializer.toJson<String?>(lastCheckinDate),
      'parentTaskId': serializer.toJson<String?>(parentTaskId),
      'checkinDate': serializer.toJson<String?>(checkinDate),
      'nextDueDate': serializer.toJson<String?>(nextDueDate),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  EventRow copyWith(
          {String? id,
          String? petId,
          String? recordType,
          String? description,
          String? date,
          Value<String?> notes = const Value.absent(),
          Value<String?> imagesJson = const Value.absent(),
          Value<String?> metadataJson = const Value.absent(),
          Value<String?> tagIdsJson = const Value.absent(),
          String? eventCategory,
          String? recurrenceType,
          int? recurrenceInterval,
          Value<String?> reminderTime = const Value.absent(),
          int? totalCheckins,
          int? missedCount,
          int? streak,
          Value<String?> lastCheckinDate = const Value.absent(),
          Value<String?> parentTaskId = const Value.absent(),
          Value<String?> checkinDate = const Value.absent(),
          Value<String?> nextDueDate = const Value.absent(),
          DateTime? createdAt,
          DateTime? updatedAt}) =>
      EventRow(
        id: id ?? this.id,
        petId: petId ?? this.petId,
        recordType: recordType ?? this.recordType,
        description: description ?? this.description,
        date: date ?? this.date,
        notes: notes.present ? notes.value : this.notes,
        imagesJson: imagesJson.present ? imagesJson.value : this.imagesJson,
        metadataJson:
            metadataJson.present ? metadataJson.value : this.metadataJson,
        tagIdsJson: tagIdsJson.present ? tagIdsJson.value : this.tagIdsJson,
        eventCategory: eventCategory ?? this.eventCategory,
        recurrenceType: recurrenceType ?? this.recurrenceType,
        recurrenceInterval: recurrenceInterval ?? this.recurrenceInterval,
        reminderTime:
            reminderTime.present ? reminderTime.value : this.reminderTime,
        totalCheckins: totalCheckins ?? this.totalCheckins,
        missedCount: missedCount ?? this.missedCount,
        streak: streak ?? this.streak,
        lastCheckinDate: lastCheckinDate.present
            ? lastCheckinDate.value
            : this.lastCheckinDate,
        parentTaskId:
            parentTaskId.present ? parentTaskId.value : this.parentTaskId,
        checkinDate: checkinDate.present ? checkinDate.value : this.checkinDate,
        nextDueDate: nextDueDate.present ? nextDueDate.value : this.nextDueDate,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  EventRow copyWithCompanion(EventRowsCompanion data) {
    return EventRow(
      id: data.id.present ? data.id.value : this.id,
      petId: data.petId.present ? data.petId.value : this.petId,
      recordType:
          data.recordType.present ? data.recordType.value : this.recordType,
      description:
          data.description.present ? data.description.value : this.description,
      date: data.date.present ? data.date.value : this.date,
      notes: data.notes.present ? data.notes.value : this.notes,
      imagesJson:
          data.imagesJson.present ? data.imagesJson.value : this.imagesJson,
      metadataJson: data.metadataJson.present
          ? data.metadataJson.value
          : this.metadataJson,
      tagIdsJson:
          data.tagIdsJson.present ? data.tagIdsJson.value : this.tagIdsJson,
      eventCategory: data.eventCategory.present
          ? data.eventCategory.value
          : this.eventCategory,
      recurrenceType: data.recurrenceType.present
          ? data.recurrenceType.value
          : this.recurrenceType,
      recurrenceInterval: data.recurrenceInterval.present
          ? data.recurrenceInterval.value
          : this.recurrenceInterval,
      reminderTime: data.reminderTime.present
          ? data.reminderTime.value
          : this.reminderTime,
      totalCheckins: data.totalCheckins.present
          ? data.totalCheckins.value
          : this.totalCheckins,
      missedCount:
          data.missedCount.present ? data.missedCount.value : this.missedCount,
      streak: data.streak.present ? data.streak.value : this.streak,
      lastCheckinDate: data.lastCheckinDate.present
          ? data.lastCheckinDate.value
          : this.lastCheckinDate,
      parentTaskId: data.parentTaskId.present
          ? data.parentTaskId.value
          : this.parentTaskId,
      checkinDate:
          data.checkinDate.present ? data.checkinDate.value : this.checkinDate,
      nextDueDate:
          data.nextDueDate.present ? data.nextDueDate.value : this.nextDueDate,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('EventRow(')
          ..write('id: $id, ')
          ..write('petId: $petId, ')
          ..write('recordType: $recordType, ')
          ..write('description: $description, ')
          ..write('date: $date, ')
          ..write('notes: $notes, ')
          ..write('imagesJson: $imagesJson, ')
          ..write('metadataJson: $metadataJson, ')
          ..write('tagIdsJson: $tagIdsJson, ')
          ..write('eventCategory: $eventCategory, ')
          ..write('recurrenceType: $recurrenceType, ')
          ..write('recurrenceInterval: $recurrenceInterval, ')
          ..write('reminderTime: $reminderTime, ')
          ..write('totalCheckins: $totalCheckins, ')
          ..write('missedCount: $missedCount, ')
          ..write('streak: $streak, ')
          ..write('lastCheckinDate: $lastCheckinDate, ')
          ..write('parentTaskId: $parentTaskId, ')
          ..write('checkinDate: $checkinDate, ')
          ..write('nextDueDate: $nextDueDate, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
        id,
        petId,
        recordType,
        description,
        date,
        notes,
        imagesJson,
        metadataJson,
        tagIdsJson,
        eventCategory,
        recurrenceType,
        recurrenceInterval,
        reminderTime,
        totalCheckins,
        missedCount,
        streak,
        lastCheckinDate,
        parentTaskId,
        checkinDate,
        nextDueDate,
        createdAt,
        updatedAt
      ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is EventRow &&
          other.id == this.id &&
          other.petId == this.petId &&
          other.recordType == this.recordType &&
          other.description == this.description &&
          other.date == this.date &&
          other.notes == this.notes &&
          other.imagesJson == this.imagesJson &&
          other.metadataJson == this.metadataJson &&
          other.tagIdsJson == this.tagIdsJson &&
          other.eventCategory == this.eventCategory &&
          other.recurrenceType == this.recurrenceType &&
          other.recurrenceInterval == this.recurrenceInterval &&
          other.reminderTime == this.reminderTime &&
          other.totalCheckins == this.totalCheckins &&
          other.missedCount == this.missedCount &&
          other.streak == this.streak &&
          other.lastCheckinDate == this.lastCheckinDate &&
          other.parentTaskId == this.parentTaskId &&
          other.checkinDate == this.checkinDate &&
          other.nextDueDate == this.nextDueDate &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class EventRowsCompanion extends UpdateCompanion<EventRow> {
  final Value<String> id;
  final Value<String> petId;
  final Value<String> recordType;
  final Value<String> description;
  final Value<String> date;
  final Value<String?> notes;
  final Value<String?> imagesJson;
  final Value<String?> metadataJson;
  final Value<String?> tagIdsJson;
  final Value<String> eventCategory;
  final Value<String> recurrenceType;
  final Value<int> recurrenceInterval;
  final Value<String?> reminderTime;
  final Value<int> totalCheckins;
  final Value<int> missedCount;
  final Value<int> streak;
  final Value<String?> lastCheckinDate;
  final Value<String?> parentTaskId;
  final Value<String?> checkinDate;
  final Value<String?> nextDueDate;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const EventRowsCompanion({
    this.id = const Value.absent(),
    this.petId = const Value.absent(),
    this.recordType = const Value.absent(),
    this.description = const Value.absent(),
    this.date = const Value.absent(),
    this.notes = const Value.absent(),
    this.imagesJson = const Value.absent(),
    this.metadataJson = const Value.absent(),
    this.tagIdsJson = const Value.absent(),
    this.eventCategory = const Value.absent(),
    this.recurrenceType = const Value.absent(),
    this.recurrenceInterval = const Value.absent(),
    this.reminderTime = const Value.absent(),
    this.totalCheckins = const Value.absent(),
    this.missedCount = const Value.absent(),
    this.streak = const Value.absent(),
    this.lastCheckinDate = const Value.absent(),
    this.parentTaskId = const Value.absent(),
    this.checkinDate = const Value.absent(),
    this.nextDueDate = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  EventRowsCompanion.insert({
    required String id,
    required String petId,
    required String recordType,
    required String description,
    required String date,
    this.notes = const Value.absent(),
    this.imagesJson = const Value.absent(),
    this.metadataJson = const Value.absent(),
    this.tagIdsJson = const Value.absent(),
    this.eventCategory = const Value.absent(),
    this.recurrenceType = const Value.absent(),
    this.recurrenceInterval = const Value.absent(),
    this.reminderTime = const Value.absent(),
    this.totalCheckins = const Value.absent(),
    this.missedCount = const Value.absent(),
    this.streak = const Value.absent(),
    this.lastCheckinDate = const Value.absent(),
    this.parentTaskId = const Value.absent(),
    this.checkinDate = const Value.absent(),
    this.nextDueDate = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        petId = Value(petId),
        recordType = Value(recordType),
        description = Value(description),
        date = Value(date),
        createdAt = Value(createdAt),
        updatedAt = Value(updatedAt);
  static Insertable<EventRow> custom({
    Expression<String>? id,
    Expression<String>? petId,
    Expression<String>? recordType,
    Expression<String>? description,
    Expression<String>? date,
    Expression<String>? notes,
    Expression<String>? imagesJson,
    Expression<String>? metadataJson,
    Expression<String>? tagIdsJson,
    Expression<String>? eventCategory,
    Expression<String>? recurrenceType,
    Expression<int>? recurrenceInterval,
    Expression<String>? reminderTime,
    Expression<int>? totalCheckins,
    Expression<int>? missedCount,
    Expression<int>? streak,
    Expression<String>? lastCheckinDate,
    Expression<String>? parentTaskId,
    Expression<String>? checkinDate,
    Expression<String>? nextDueDate,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (petId != null) 'pet_id': petId,
      if (recordType != null) 'record_type': recordType,
      if (description != null) 'description': description,
      if (date != null) 'date': date,
      if (notes != null) 'notes': notes,
      if (imagesJson != null) 'images_json': imagesJson,
      if (metadataJson != null) 'metadata_json': metadataJson,
      if (tagIdsJson != null) 'tag_ids_json': tagIdsJson,
      if (eventCategory != null) 'event_category': eventCategory,
      if (recurrenceType != null) 'recurrence_type': recurrenceType,
      if (recurrenceInterval != null) 'recurrence_interval': recurrenceInterval,
      if (reminderTime != null) 'reminder_time': reminderTime,
      if (totalCheckins != null) 'total_checkins': totalCheckins,
      if (missedCount != null) 'missed_count': missedCount,
      if (streak != null) 'streak': streak,
      if (lastCheckinDate != null) 'last_checkin_date': lastCheckinDate,
      if (parentTaskId != null) 'parent_task_id': parentTaskId,
      if (checkinDate != null) 'checkin_date': checkinDate,
      if (nextDueDate != null) 'next_due_date': nextDueDate,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  EventRowsCompanion copyWith(
      {Value<String>? id,
      Value<String>? petId,
      Value<String>? recordType,
      Value<String>? description,
      Value<String>? date,
      Value<String?>? notes,
      Value<String?>? imagesJson,
      Value<String?>? metadataJson,
      Value<String?>? tagIdsJson,
      Value<String>? eventCategory,
      Value<String>? recurrenceType,
      Value<int>? recurrenceInterval,
      Value<String?>? reminderTime,
      Value<int>? totalCheckins,
      Value<int>? missedCount,
      Value<int>? streak,
      Value<String?>? lastCheckinDate,
      Value<String?>? parentTaskId,
      Value<String?>? checkinDate,
      Value<String?>? nextDueDate,
      Value<DateTime>? createdAt,
      Value<DateTime>? updatedAt,
      Value<int>? rowid}) {
    return EventRowsCompanion(
      id: id ?? this.id,
      petId: petId ?? this.petId,
      recordType: recordType ?? this.recordType,
      description: description ?? this.description,
      date: date ?? this.date,
      notes: notes ?? this.notes,
      imagesJson: imagesJson ?? this.imagesJson,
      metadataJson: metadataJson ?? this.metadataJson,
      tagIdsJson: tagIdsJson ?? this.tagIdsJson,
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
    if (recordType.present) {
      map['record_type'] = Variable<String>(recordType.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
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
    if (metadataJson.present) {
      map['metadata_json'] = Variable<String>(metadataJson.value);
    }
    if (tagIdsJson.present) {
      map['tag_ids_json'] = Variable<String>(tagIdsJson.value);
    }
    if (eventCategory.present) {
      map['event_category'] = Variable<String>(eventCategory.value);
    }
    if (recurrenceType.present) {
      map['recurrence_type'] = Variable<String>(recurrenceType.value);
    }
    if (recurrenceInterval.present) {
      map['recurrence_interval'] = Variable<int>(recurrenceInterval.value);
    }
    if (reminderTime.present) {
      map['reminder_time'] = Variable<String>(reminderTime.value);
    }
    if (totalCheckins.present) {
      map['total_checkins'] = Variable<int>(totalCheckins.value);
    }
    if (missedCount.present) {
      map['missed_count'] = Variable<int>(missedCount.value);
    }
    if (streak.present) {
      map['streak'] = Variable<int>(streak.value);
    }
    if (lastCheckinDate.present) {
      map['last_checkin_date'] = Variable<String>(lastCheckinDate.value);
    }
    if (parentTaskId.present) {
      map['parent_task_id'] = Variable<String>(parentTaskId.value);
    }
    if (checkinDate.present) {
      map['checkin_date'] = Variable<String>(checkinDate.value);
    }
    if (nextDueDate.present) {
      map['next_due_date'] = Variable<String>(nextDueDate.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(
          $EventRowsTable.$convertercreatedAt.toSql(createdAt.value));
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(
          $EventRowsTable.$converterupdatedAt.toSql(updatedAt.value));
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('EventRowsCompanion(')
          ..write('id: $id, ')
          ..write('petId: $petId, ')
          ..write('recordType: $recordType, ')
          ..write('description: $description, ')
          ..write('date: $date, ')
          ..write('notes: $notes, ')
          ..write('imagesJson: $imagesJson, ')
          ..write('metadataJson: $metadataJson, ')
          ..write('tagIdsJson: $tagIdsJson, ')
          ..write('eventCategory: $eventCategory, ')
          ..write('recurrenceType: $recurrenceType, ')
          ..write('recurrenceInterval: $recurrenceInterval, ')
          ..write('reminderTime: $reminderTime, ')
          ..write('totalCheckins: $totalCheckins, ')
          ..write('missedCount: $missedCount, ')
          ..write('streak: $streak, ')
          ..write('lastCheckinDate: $lastCheckinDate, ')
          ..write('parentTaskId: $parentTaskId, ')
          ..write('checkinDate: $checkinDate, ')
          ..write('nextDueDate: $nextDueDate, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PhotoRowsTable extends PhotoRows
    with TableInfo<$PhotoRowsTable, PhotoRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PhotoRowsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _urlMeta = const VerificationMeta('url');
  @override
  late final GeneratedColumn<String> url = GeneratedColumn<String>(
      'url', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<String> type = GeneratedColumn<String>(
      'type', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('image'));
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
      'source', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('manual'));
  static const VerificationMeta _recordIdMeta =
      const VerificationMeta('recordId');
  @override
  late final GeneratedColumn<String> recordId = GeneratedColumn<String>(
      'record_id', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _recordTypeMeta =
      const VerificationMeta('recordType');
  @override
  late final GeneratedColumn<String> recordType = GeneratedColumn<String>(
      'record_type', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _categoryMeta =
      const VerificationMeta('category');
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
      'category', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _tagsJsonMeta =
      const VerificationMeta('tagsJson');
  @override
  late final GeneratedColumn<String> tagsJson = GeneratedColumn<String>(
      'tags_json', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _mimeTypeMeta =
      const VerificationMeta('mimeType');
  @override
  late final GeneratedColumn<String> mimeType = GeneratedColumn<String>(
      'mime_type', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _sizeBytesMeta =
      const VerificationMeta('sizeBytes');
  @override
  late final GeneratedColumn<int> sizeBytes = GeneratedColumn<int>(
      'size_bytes', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _durationSecondsMeta =
      const VerificationMeta('durationSeconds');
  @override
  late final GeneratedColumn<int> durationSeconds = GeneratedColumn<int>(
      'duration_seconds', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _storageKeyMeta =
      const VerificationMeta('storageKey');
  @override
  late final GeneratedColumn<String> storageKey = GeneratedColumn<String>(
      'storage_key', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _metadataJsonMeta =
      const VerificationMeta('metadataJson');
  @override
  late final GeneratedColumn<String> metadataJson = GeneratedColumn<String>(
      'metadata_json', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _isFavoriteMeta =
      const VerificationMeta('isFavorite');
  @override
  late final GeneratedColumn<bool> isFavorite = GeneratedColumn<bool>(
      'is_favorite', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("is_favorite" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _takenAtMeta =
      const VerificationMeta('takenAt');
  @override
  late final GeneratedColumn<String> takenAt = GeneratedColumn<String>(
      'taken_at', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> createdAt =
      GeneratedColumn<int>('created_at', aliasedName, false,
              type: DriftSqlType.int, requiredDuringInsert: true)
          .withConverter<DateTime>($PhotoRowsTable.$convertercreatedAt);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        petId,
        name,
        url,
        type,
        source,
        recordId,
        recordType,
        category,
        tagsJson,
        mimeType,
        sizeBytes,
        durationSeconds,
        storageKey,
        metadataJson,
        isFavorite,
        takenAt,
        createdAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'photo_rows';
  @override
  VerificationContext validateIntegrity(Insertable<PhotoRow> instance,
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
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('url')) {
      context.handle(
          _urlMeta, url.isAcceptableOrUnknown(data['url']!, _urlMeta));
    } else if (isInserting) {
      context.missing(_urlMeta);
    }
    if (data.containsKey('type')) {
      context.handle(
          _typeMeta, type.isAcceptableOrUnknown(data['type']!, _typeMeta));
    }
    if (data.containsKey('source')) {
      context.handle(_sourceMeta,
          source.isAcceptableOrUnknown(data['source']!, _sourceMeta));
    }
    if (data.containsKey('record_id')) {
      context.handle(_recordIdMeta,
          recordId.isAcceptableOrUnknown(data['record_id']!, _recordIdMeta));
    }
    if (data.containsKey('record_type')) {
      context.handle(
          _recordTypeMeta,
          recordType.isAcceptableOrUnknown(
              data['record_type']!, _recordTypeMeta));
    }
    if (data.containsKey('category')) {
      context.handle(_categoryMeta,
          category.isAcceptableOrUnknown(data['category']!, _categoryMeta));
    }
    if (data.containsKey('tags_json')) {
      context.handle(_tagsJsonMeta,
          tagsJson.isAcceptableOrUnknown(data['tags_json']!, _tagsJsonMeta));
    }
    if (data.containsKey('mime_type')) {
      context.handle(_mimeTypeMeta,
          mimeType.isAcceptableOrUnknown(data['mime_type']!, _mimeTypeMeta));
    }
    if (data.containsKey('size_bytes')) {
      context.handle(_sizeBytesMeta,
          sizeBytes.isAcceptableOrUnknown(data['size_bytes']!, _sizeBytesMeta));
    }
    if (data.containsKey('duration_seconds')) {
      context.handle(
          _durationSecondsMeta,
          durationSeconds.isAcceptableOrUnknown(
              data['duration_seconds']!, _durationSecondsMeta));
    }
    if (data.containsKey('storage_key')) {
      context.handle(
          _storageKeyMeta,
          storageKey.isAcceptableOrUnknown(
              data['storage_key']!, _storageKeyMeta));
    }
    if (data.containsKey('metadata_json')) {
      context.handle(
          _metadataJsonMeta,
          metadataJson.isAcceptableOrUnknown(
              data['metadata_json']!, _metadataJsonMeta));
    }
    if (data.containsKey('is_favorite')) {
      context.handle(
          _isFavoriteMeta,
          isFavorite.isAcceptableOrUnknown(
              data['is_favorite']!, _isFavoriteMeta));
    }
    if (data.containsKey('taken_at')) {
      context.handle(_takenAtMeta,
          takenAt.isAcceptableOrUnknown(data['taken_at']!, _takenAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PhotoRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PhotoRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      petId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}pet_id'])!,
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      url: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}url'])!,
      type: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}type'])!,
      source: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}source'])!,
      recordId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}record_id']),
      recordType: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}record_type']),
      category: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}category']),
      tagsJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}tags_json']),
      mimeType: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}mime_type']),
      sizeBytes: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}size_bytes']),
      durationSeconds: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}duration_seconds']),
      storageKey: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}storage_key']),
      metadataJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}metadata_json']),
      isFavorite: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}is_favorite'])!,
      takenAt: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}taken_at']),
      createdAt: $PhotoRowsTable.$convertercreatedAt.fromSql(attachedDatabase
          .typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}created_at'])!),
    );
  }

  @override
  $PhotoRowsTable createAlias(String alias) {
    return $PhotoRowsTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, int> $convertercreatedAt =
      const MicrosecondDateTimeConverter();
}

class PhotoRow extends DataClass implements Insertable<PhotoRow> {
  final String id;
  final String petId;
  final String name;
  final String url;
  final String type;
  final String source;
  final String? recordId;
  final String? recordType;
  final String? category;
  final String? tagsJson;
  final String? mimeType;
  final int? sizeBytes;
  final int? durationSeconds;
  final String? storageKey;
  final String? metadataJson;
  final bool isFavorite;
  final String? takenAt;
  final DateTime createdAt;
  const PhotoRow(
      {required this.id,
      required this.petId,
      required this.name,
      required this.url,
      required this.type,
      required this.source,
      this.recordId,
      this.recordType,
      this.category,
      this.tagsJson,
      this.mimeType,
      this.sizeBytes,
      this.durationSeconds,
      this.storageKey,
      this.metadataJson,
      required this.isFavorite,
      this.takenAt,
      required this.createdAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['pet_id'] = Variable<String>(petId);
    map['name'] = Variable<String>(name);
    map['url'] = Variable<String>(url);
    map['type'] = Variable<String>(type);
    map['source'] = Variable<String>(source);
    if (!nullToAbsent || recordId != null) {
      map['record_id'] = Variable<String>(recordId);
    }
    if (!nullToAbsent || recordType != null) {
      map['record_type'] = Variable<String>(recordType);
    }
    if (!nullToAbsent || category != null) {
      map['category'] = Variable<String>(category);
    }
    if (!nullToAbsent || tagsJson != null) {
      map['tags_json'] = Variable<String>(tagsJson);
    }
    if (!nullToAbsent || mimeType != null) {
      map['mime_type'] = Variable<String>(mimeType);
    }
    if (!nullToAbsent || sizeBytes != null) {
      map['size_bytes'] = Variable<int>(sizeBytes);
    }
    if (!nullToAbsent || durationSeconds != null) {
      map['duration_seconds'] = Variable<int>(durationSeconds);
    }
    if (!nullToAbsent || storageKey != null) {
      map['storage_key'] = Variable<String>(storageKey);
    }
    if (!nullToAbsent || metadataJson != null) {
      map['metadata_json'] = Variable<String>(metadataJson);
    }
    map['is_favorite'] = Variable<bool>(isFavorite);
    if (!nullToAbsent || takenAt != null) {
      map['taken_at'] = Variable<String>(takenAt);
    }
    {
      map['created_at'] =
          Variable<int>($PhotoRowsTable.$convertercreatedAt.toSql(createdAt));
    }
    return map;
  }

  PhotoRowsCompanion toCompanion(bool nullToAbsent) {
    return PhotoRowsCompanion(
      id: Value(id),
      petId: Value(petId),
      name: Value(name),
      url: Value(url),
      type: Value(type),
      source: Value(source),
      recordId: recordId == null && nullToAbsent
          ? const Value.absent()
          : Value(recordId),
      recordType: recordType == null && nullToAbsent
          ? const Value.absent()
          : Value(recordType),
      category: category == null && nullToAbsent
          ? const Value.absent()
          : Value(category),
      tagsJson: tagsJson == null && nullToAbsent
          ? const Value.absent()
          : Value(tagsJson),
      mimeType: mimeType == null && nullToAbsent
          ? const Value.absent()
          : Value(mimeType),
      sizeBytes: sizeBytes == null && nullToAbsent
          ? const Value.absent()
          : Value(sizeBytes),
      durationSeconds: durationSeconds == null && nullToAbsent
          ? const Value.absent()
          : Value(durationSeconds),
      storageKey: storageKey == null && nullToAbsent
          ? const Value.absent()
          : Value(storageKey),
      metadataJson: metadataJson == null && nullToAbsent
          ? const Value.absent()
          : Value(metadataJson),
      isFavorite: Value(isFavorite),
      takenAt: takenAt == null && nullToAbsent
          ? const Value.absent()
          : Value(takenAt),
      createdAt: Value(createdAt),
    );
  }

  factory PhotoRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PhotoRow(
      id: serializer.fromJson<String>(json['id']),
      petId: serializer.fromJson<String>(json['petId']),
      name: serializer.fromJson<String>(json['name']),
      url: serializer.fromJson<String>(json['url']),
      type: serializer.fromJson<String>(json['type']),
      source: serializer.fromJson<String>(json['source']),
      recordId: serializer.fromJson<String?>(json['recordId']),
      recordType: serializer.fromJson<String?>(json['recordType']),
      category: serializer.fromJson<String?>(json['category']),
      tagsJson: serializer.fromJson<String?>(json['tagsJson']),
      mimeType: serializer.fromJson<String?>(json['mimeType']),
      sizeBytes: serializer.fromJson<int?>(json['sizeBytes']),
      durationSeconds: serializer.fromJson<int?>(json['durationSeconds']),
      storageKey: serializer.fromJson<String?>(json['storageKey']),
      metadataJson: serializer.fromJson<String?>(json['metadataJson']),
      isFavorite: serializer.fromJson<bool>(json['isFavorite']),
      takenAt: serializer.fromJson<String?>(json['takenAt']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'petId': serializer.toJson<String>(petId),
      'name': serializer.toJson<String>(name),
      'url': serializer.toJson<String>(url),
      'type': serializer.toJson<String>(type),
      'source': serializer.toJson<String>(source),
      'recordId': serializer.toJson<String?>(recordId),
      'recordType': serializer.toJson<String?>(recordType),
      'category': serializer.toJson<String?>(category),
      'tagsJson': serializer.toJson<String?>(tagsJson),
      'mimeType': serializer.toJson<String?>(mimeType),
      'sizeBytes': serializer.toJson<int?>(sizeBytes),
      'durationSeconds': serializer.toJson<int?>(durationSeconds),
      'storageKey': serializer.toJson<String?>(storageKey),
      'metadataJson': serializer.toJson<String?>(metadataJson),
      'isFavorite': serializer.toJson<bool>(isFavorite),
      'takenAt': serializer.toJson<String?>(takenAt),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  PhotoRow copyWith(
          {String? id,
          String? petId,
          String? name,
          String? url,
          String? type,
          String? source,
          Value<String?> recordId = const Value.absent(),
          Value<String?> recordType = const Value.absent(),
          Value<String?> category = const Value.absent(),
          Value<String?> tagsJson = const Value.absent(),
          Value<String?> mimeType = const Value.absent(),
          Value<int?> sizeBytes = const Value.absent(),
          Value<int?> durationSeconds = const Value.absent(),
          Value<String?> storageKey = const Value.absent(),
          Value<String?> metadataJson = const Value.absent(),
          bool? isFavorite,
          Value<String?> takenAt = const Value.absent(),
          DateTime? createdAt}) =>
      PhotoRow(
        id: id ?? this.id,
        petId: petId ?? this.petId,
        name: name ?? this.name,
        url: url ?? this.url,
        type: type ?? this.type,
        source: source ?? this.source,
        recordId: recordId.present ? recordId.value : this.recordId,
        recordType: recordType.present ? recordType.value : this.recordType,
        category: category.present ? category.value : this.category,
        tagsJson: tagsJson.present ? tagsJson.value : this.tagsJson,
        mimeType: mimeType.present ? mimeType.value : this.mimeType,
        sizeBytes: sizeBytes.present ? sizeBytes.value : this.sizeBytes,
        durationSeconds: durationSeconds.present
            ? durationSeconds.value
            : this.durationSeconds,
        storageKey: storageKey.present ? storageKey.value : this.storageKey,
        metadataJson:
            metadataJson.present ? metadataJson.value : this.metadataJson,
        isFavorite: isFavorite ?? this.isFavorite,
        takenAt: takenAt.present ? takenAt.value : this.takenAt,
        createdAt: createdAt ?? this.createdAt,
      );
  PhotoRow copyWithCompanion(PhotoRowsCompanion data) {
    return PhotoRow(
      id: data.id.present ? data.id.value : this.id,
      petId: data.petId.present ? data.petId.value : this.petId,
      name: data.name.present ? data.name.value : this.name,
      url: data.url.present ? data.url.value : this.url,
      type: data.type.present ? data.type.value : this.type,
      source: data.source.present ? data.source.value : this.source,
      recordId: data.recordId.present ? data.recordId.value : this.recordId,
      recordType:
          data.recordType.present ? data.recordType.value : this.recordType,
      category: data.category.present ? data.category.value : this.category,
      tagsJson: data.tagsJson.present ? data.tagsJson.value : this.tagsJson,
      mimeType: data.mimeType.present ? data.mimeType.value : this.mimeType,
      sizeBytes: data.sizeBytes.present ? data.sizeBytes.value : this.sizeBytes,
      durationSeconds: data.durationSeconds.present
          ? data.durationSeconds.value
          : this.durationSeconds,
      storageKey:
          data.storageKey.present ? data.storageKey.value : this.storageKey,
      metadataJson: data.metadataJson.present
          ? data.metadataJson.value
          : this.metadataJson,
      isFavorite:
          data.isFavorite.present ? data.isFavorite.value : this.isFavorite,
      takenAt: data.takenAt.present ? data.takenAt.value : this.takenAt,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PhotoRow(')
          ..write('id: $id, ')
          ..write('petId: $petId, ')
          ..write('name: $name, ')
          ..write('url: $url, ')
          ..write('type: $type, ')
          ..write('source: $source, ')
          ..write('recordId: $recordId, ')
          ..write('recordType: $recordType, ')
          ..write('category: $category, ')
          ..write('tagsJson: $tagsJson, ')
          ..write('mimeType: $mimeType, ')
          ..write('sizeBytes: $sizeBytes, ')
          ..write('durationSeconds: $durationSeconds, ')
          ..write('storageKey: $storageKey, ')
          ..write('metadataJson: $metadataJson, ')
          ..write('isFavorite: $isFavorite, ')
          ..write('takenAt: $takenAt, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      petId,
      name,
      url,
      type,
      source,
      recordId,
      recordType,
      category,
      tagsJson,
      mimeType,
      sizeBytes,
      durationSeconds,
      storageKey,
      metadataJson,
      isFavorite,
      takenAt,
      createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PhotoRow &&
          other.id == this.id &&
          other.petId == this.petId &&
          other.name == this.name &&
          other.url == this.url &&
          other.type == this.type &&
          other.source == this.source &&
          other.recordId == this.recordId &&
          other.recordType == this.recordType &&
          other.category == this.category &&
          other.tagsJson == this.tagsJson &&
          other.mimeType == this.mimeType &&
          other.sizeBytes == this.sizeBytes &&
          other.durationSeconds == this.durationSeconds &&
          other.storageKey == this.storageKey &&
          other.metadataJson == this.metadataJson &&
          other.isFavorite == this.isFavorite &&
          other.takenAt == this.takenAt &&
          other.createdAt == this.createdAt);
}

class PhotoRowsCompanion extends UpdateCompanion<PhotoRow> {
  final Value<String> id;
  final Value<String> petId;
  final Value<String> name;
  final Value<String> url;
  final Value<String> type;
  final Value<String> source;
  final Value<String?> recordId;
  final Value<String?> recordType;
  final Value<String?> category;
  final Value<String?> tagsJson;
  final Value<String?> mimeType;
  final Value<int?> sizeBytes;
  final Value<int?> durationSeconds;
  final Value<String?> storageKey;
  final Value<String?> metadataJson;
  final Value<bool> isFavorite;
  final Value<String?> takenAt;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const PhotoRowsCompanion({
    this.id = const Value.absent(),
    this.petId = const Value.absent(),
    this.name = const Value.absent(),
    this.url = const Value.absent(),
    this.type = const Value.absent(),
    this.source = const Value.absent(),
    this.recordId = const Value.absent(),
    this.recordType = const Value.absent(),
    this.category = const Value.absent(),
    this.tagsJson = const Value.absent(),
    this.mimeType = const Value.absent(),
    this.sizeBytes = const Value.absent(),
    this.durationSeconds = const Value.absent(),
    this.storageKey = const Value.absent(),
    this.metadataJson = const Value.absent(),
    this.isFavorite = const Value.absent(),
    this.takenAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PhotoRowsCompanion.insert({
    required String id,
    required String petId,
    required String name,
    required String url,
    this.type = const Value.absent(),
    this.source = const Value.absent(),
    this.recordId = const Value.absent(),
    this.recordType = const Value.absent(),
    this.category = const Value.absent(),
    this.tagsJson = const Value.absent(),
    this.mimeType = const Value.absent(),
    this.sizeBytes = const Value.absent(),
    this.durationSeconds = const Value.absent(),
    this.storageKey = const Value.absent(),
    this.metadataJson = const Value.absent(),
    this.isFavorite = const Value.absent(),
    this.takenAt = const Value.absent(),
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        petId = Value(petId),
        name = Value(name),
        url = Value(url),
        createdAt = Value(createdAt);
  static Insertable<PhotoRow> custom({
    Expression<String>? id,
    Expression<String>? petId,
    Expression<String>? name,
    Expression<String>? url,
    Expression<String>? type,
    Expression<String>? source,
    Expression<String>? recordId,
    Expression<String>? recordType,
    Expression<String>? category,
    Expression<String>? tagsJson,
    Expression<String>? mimeType,
    Expression<int>? sizeBytes,
    Expression<int>? durationSeconds,
    Expression<String>? storageKey,
    Expression<String>? metadataJson,
    Expression<bool>? isFavorite,
    Expression<String>? takenAt,
    Expression<int>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (petId != null) 'pet_id': petId,
      if (name != null) 'name': name,
      if (url != null) 'url': url,
      if (type != null) 'type': type,
      if (source != null) 'source': source,
      if (recordId != null) 'record_id': recordId,
      if (recordType != null) 'record_type': recordType,
      if (category != null) 'category': category,
      if (tagsJson != null) 'tags_json': tagsJson,
      if (mimeType != null) 'mime_type': mimeType,
      if (sizeBytes != null) 'size_bytes': sizeBytes,
      if (durationSeconds != null) 'duration_seconds': durationSeconds,
      if (storageKey != null) 'storage_key': storageKey,
      if (metadataJson != null) 'metadata_json': metadataJson,
      if (isFavorite != null) 'is_favorite': isFavorite,
      if (takenAt != null) 'taken_at': takenAt,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PhotoRowsCompanion copyWith(
      {Value<String>? id,
      Value<String>? petId,
      Value<String>? name,
      Value<String>? url,
      Value<String>? type,
      Value<String>? source,
      Value<String?>? recordId,
      Value<String?>? recordType,
      Value<String?>? category,
      Value<String?>? tagsJson,
      Value<String?>? mimeType,
      Value<int?>? sizeBytes,
      Value<int?>? durationSeconds,
      Value<String?>? storageKey,
      Value<String?>? metadataJson,
      Value<bool>? isFavorite,
      Value<String?>? takenAt,
      Value<DateTime>? createdAt,
      Value<int>? rowid}) {
    return PhotoRowsCompanion(
      id: id ?? this.id,
      petId: petId ?? this.petId,
      name: name ?? this.name,
      url: url ?? this.url,
      type: type ?? this.type,
      source: source ?? this.source,
      recordId: recordId ?? this.recordId,
      recordType: recordType ?? this.recordType,
      category: category ?? this.category,
      tagsJson: tagsJson ?? this.tagsJson,
      mimeType: mimeType ?? this.mimeType,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      storageKey: storageKey ?? this.storageKey,
      metadataJson: metadataJson ?? this.metadataJson,
      isFavorite: isFavorite ?? this.isFavorite,
      takenAt: takenAt ?? this.takenAt,
      createdAt: createdAt ?? this.createdAt,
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
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (url.present) {
      map['url'] = Variable<String>(url.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (recordId.present) {
      map['record_id'] = Variable<String>(recordId.value);
    }
    if (recordType.present) {
      map['record_type'] = Variable<String>(recordType.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (tagsJson.present) {
      map['tags_json'] = Variable<String>(tagsJson.value);
    }
    if (mimeType.present) {
      map['mime_type'] = Variable<String>(mimeType.value);
    }
    if (sizeBytes.present) {
      map['size_bytes'] = Variable<int>(sizeBytes.value);
    }
    if (durationSeconds.present) {
      map['duration_seconds'] = Variable<int>(durationSeconds.value);
    }
    if (storageKey.present) {
      map['storage_key'] = Variable<String>(storageKey.value);
    }
    if (metadataJson.present) {
      map['metadata_json'] = Variable<String>(metadataJson.value);
    }
    if (isFavorite.present) {
      map['is_favorite'] = Variable<bool>(isFavorite.value);
    }
    if (takenAt.present) {
      map['taken_at'] = Variable<String>(takenAt.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(
          $PhotoRowsTable.$convertercreatedAt.toSql(createdAt.value));
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PhotoRowsCompanion(')
          ..write('id: $id, ')
          ..write('petId: $petId, ')
          ..write('name: $name, ')
          ..write('url: $url, ')
          ..write('type: $type, ')
          ..write('source: $source, ')
          ..write('recordId: $recordId, ')
          ..write('recordType: $recordType, ')
          ..write('category: $category, ')
          ..write('tagsJson: $tagsJson, ')
          ..write('mimeType: $mimeType, ')
          ..write('sizeBytes: $sizeBytes, ')
          ..write('durationSeconds: $durationSeconds, ')
          ..write('storageKey: $storageKey, ')
          ..write('metadataJson: $metadataJson, ')
          ..write('isFavorite: $isFavorite, ')
          ..write('takenAt: $takenAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $UserTagRowsTable extends UserTagRows
    with TableInfo<$UserTagRowsTable, UserTagRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $UserTagRowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
      'user_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _scopeMeta = const VerificationMeta('scope');
  @override
  late final GeneratedColumn<String> scope = GeneratedColumn<String>(
      'scope', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _normalizedNameMeta =
      const VerificationMeta('normalizedName');
  @override
  late final GeneratedColumn<String> normalizedName = GeneratedColumn<String>(
      'normalized_name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _iconMeta = const VerificationMeta('icon');
  @override
  late final GeneratedColumn<String> icon = GeneratedColumn<String>(
      'icon', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _colorMeta = const VerificationMeta('color');
  @override
  late final GeneratedColumn<String> color = GeneratedColumn<String>(
      'color', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _sortMeta = const VerificationMeta('sort');
  @override
  late final GeneratedColumn<int> sort = GeneratedColumn<int>(
      'sort', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _enabledMeta =
      const VerificationMeta('enabled');
  @override
  late final GeneratedColumn<bool> enabled = GeneratedColumn<bool>(
      'enabled', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("enabled" IN (0, 1))'),
      defaultValue: const Constant(true));
  static const VerificationMeta _versionMeta =
      const VerificationMeta('version');
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
      'version', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(1));
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> createdAt =
      GeneratedColumn<int>('created_at', aliasedName, false,
              type: DriftSqlType.int, requiredDuringInsert: true)
          .withConverter<DateTime>($UserTagRowsTable.$convertercreatedAt);
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> updatedAt =
      GeneratedColumn<int>('updated_at', aliasedName, false,
              type: DriftSqlType.int, requiredDuringInsert: true)
          .withConverter<DateTime>($UserTagRowsTable.$converterupdatedAt);
  @override
  late final GeneratedColumnWithTypeConverter<DateTime?, int> deletedAt =
      GeneratedColumn<int>('deleted_at', aliasedName, true,
              type: DriftSqlType.int, requiredDuringInsert: false)
          .withConverter<DateTime?>($UserTagRowsTable.$converterdeletedAtn);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        userId,
        scope,
        name,
        normalizedName,
        icon,
        color,
        sort,
        enabled,
        version,
        createdAt,
        updatedAt,
        deletedAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'user_tag_rows';
  @override
  VerificationContext validateIntegrity(Insertable<UserTagRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('user_id')) {
      context.handle(_userIdMeta,
          userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta));
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('scope')) {
      context.handle(
          _scopeMeta, scope.isAcceptableOrUnknown(data['scope']!, _scopeMeta));
    } else if (isInserting) {
      context.missing(_scopeMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('normalized_name')) {
      context.handle(
          _normalizedNameMeta,
          normalizedName.isAcceptableOrUnknown(
              data['normalized_name']!, _normalizedNameMeta));
    } else if (isInserting) {
      context.missing(_normalizedNameMeta);
    }
    if (data.containsKey('icon')) {
      context.handle(
          _iconMeta, icon.isAcceptableOrUnknown(data['icon']!, _iconMeta));
    }
    if (data.containsKey('color')) {
      context.handle(
          _colorMeta, color.isAcceptableOrUnknown(data['color']!, _colorMeta));
    }
    if (data.containsKey('sort')) {
      context.handle(
          _sortMeta, sort.isAcceptableOrUnknown(data['sort']!, _sortMeta));
    }
    if (data.containsKey('enabled')) {
      context.handle(_enabledMeta,
          enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta));
    }
    if (data.containsKey('version')) {
      context.handle(_versionMeta,
          version.isAcceptableOrUnknown(data['version']!, _versionMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  UserTagRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return UserTagRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      userId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}user_id'])!,
      scope: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}scope'])!,
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      normalizedName: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}normalized_name'])!,
      icon: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}icon']),
      color: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}color']),
      sort: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}sort'])!,
      enabled: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}enabled'])!,
      version: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}version'])!,
      createdAt: $UserTagRowsTable.$convertercreatedAt.fromSql(attachedDatabase
          .typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}created_at'])!),
      updatedAt: $UserTagRowsTable.$converterupdatedAt.fromSql(attachedDatabase
          .typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}updated_at'])!),
      deletedAt: $UserTagRowsTable.$converterdeletedAtn.fromSql(attachedDatabase
          .typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}deleted_at'])),
    );
  }

  @override
  $UserTagRowsTable createAlias(String alias) {
    return $UserTagRowsTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, int> $convertercreatedAt =
      const MicrosecondDateTimeConverter();
  static TypeConverter<DateTime, int> $converterupdatedAt =
      const MicrosecondDateTimeConverter();
  static TypeConverter<DateTime, int> $converterdeletedAt =
      const MicrosecondDateTimeConverter();
  static TypeConverter<DateTime?, int?> $converterdeletedAtn =
      NullAwareTypeConverter.wrap($converterdeletedAt);
}

class UserTagRow extends DataClass implements Insertable<UserTagRow> {
  final String id;
  final String userId;
  final String scope;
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
  const UserTagRow(
      {required this.id,
      required this.userId,
      required this.scope,
      required this.name,
      required this.normalizedName,
      this.icon,
      this.color,
      required this.sort,
      required this.enabled,
      required this.version,
      required this.createdAt,
      required this.updatedAt,
      this.deletedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['user_id'] = Variable<String>(userId);
    map['scope'] = Variable<String>(scope);
    map['name'] = Variable<String>(name);
    map['normalized_name'] = Variable<String>(normalizedName);
    if (!nullToAbsent || icon != null) {
      map['icon'] = Variable<String>(icon);
    }
    if (!nullToAbsent || color != null) {
      map['color'] = Variable<String>(color);
    }
    map['sort'] = Variable<int>(sort);
    map['enabled'] = Variable<bool>(enabled);
    map['version'] = Variable<int>(version);
    {
      map['created_at'] =
          Variable<int>($UserTagRowsTable.$convertercreatedAt.toSql(createdAt));
    }
    {
      map['updated_at'] =
          Variable<int>($UserTagRowsTable.$converterupdatedAt.toSql(updatedAt));
    }
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<int>(
          $UserTagRowsTable.$converterdeletedAtn.toSql(deletedAt));
    }
    return map;
  }

  UserTagRowsCompanion toCompanion(bool nullToAbsent) {
    return UserTagRowsCompanion(
      id: Value(id),
      userId: Value(userId),
      scope: Value(scope),
      name: Value(name),
      normalizedName: Value(normalizedName),
      icon: icon == null && nullToAbsent ? const Value.absent() : Value(icon),
      color:
          color == null && nullToAbsent ? const Value.absent() : Value(color),
      sort: Value(sort),
      enabled: Value(enabled),
      version: Value(version),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
    );
  }

  factory UserTagRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return UserTagRow(
      id: serializer.fromJson<String>(json['id']),
      userId: serializer.fromJson<String>(json['userId']),
      scope: serializer.fromJson<String>(json['scope']),
      name: serializer.fromJson<String>(json['name']),
      normalizedName: serializer.fromJson<String>(json['normalizedName']),
      icon: serializer.fromJson<String?>(json['icon']),
      color: serializer.fromJson<String?>(json['color']),
      sort: serializer.fromJson<int>(json['sort']),
      enabled: serializer.fromJson<bool>(json['enabled']),
      version: serializer.fromJson<int>(json['version']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'userId': serializer.toJson<String>(userId),
      'scope': serializer.toJson<String>(scope),
      'name': serializer.toJson<String>(name),
      'normalizedName': serializer.toJson<String>(normalizedName),
      'icon': serializer.toJson<String?>(icon),
      'color': serializer.toJson<String?>(color),
      'sort': serializer.toJson<int>(sort),
      'enabled': serializer.toJson<bool>(enabled),
      'version': serializer.toJson<int>(version),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
    };
  }

  UserTagRow copyWith(
          {String? id,
          String? userId,
          String? scope,
          String? name,
          String? normalizedName,
          Value<String?> icon = const Value.absent(),
          Value<String?> color = const Value.absent(),
          int? sort,
          bool? enabled,
          int? version,
          DateTime? createdAt,
          DateTime? updatedAt,
          Value<DateTime?> deletedAt = const Value.absent()}) =>
      UserTagRow(
        id: id ?? this.id,
        userId: userId ?? this.userId,
        scope: scope ?? this.scope,
        name: name ?? this.name,
        normalizedName: normalizedName ?? this.normalizedName,
        icon: icon.present ? icon.value : this.icon,
        color: color.present ? color.value : this.color,
        sort: sort ?? this.sort,
        enabled: enabled ?? this.enabled,
        version: version ?? this.version,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
      );
  UserTagRow copyWithCompanion(UserTagRowsCompanion data) {
    return UserTagRow(
      id: data.id.present ? data.id.value : this.id,
      userId: data.userId.present ? data.userId.value : this.userId,
      scope: data.scope.present ? data.scope.value : this.scope,
      name: data.name.present ? data.name.value : this.name,
      normalizedName: data.normalizedName.present
          ? data.normalizedName.value
          : this.normalizedName,
      icon: data.icon.present ? data.icon.value : this.icon,
      color: data.color.present ? data.color.value : this.color,
      sort: data.sort.present ? data.sort.value : this.sort,
      enabled: data.enabled.present ? data.enabled.value : this.enabled,
      version: data.version.present ? data.version.value : this.version,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('UserTagRow(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('scope: $scope, ')
          ..write('name: $name, ')
          ..write('normalizedName: $normalizedName, ')
          ..write('icon: $icon, ')
          ..write('color: $color, ')
          ..write('sort: $sort, ')
          ..write('enabled: $enabled, ')
          ..write('version: $version, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, userId, scope, name, normalizedName, icon,
      color, sort, enabled, version, createdAt, updatedAt, deletedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is UserTagRow &&
          other.id == this.id &&
          other.userId == this.userId &&
          other.scope == this.scope &&
          other.name == this.name &&
          other.normalizedName == this.normalizedName &&
          other.icon == this.icon &&
          other.color == this.color &&
          other.sort == this.sort &&
          other.enabled == this.enabled &&
          other.version == this.version &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt);
}

class UserTagRowsCompanion extends UpdateCompanion<UserTagRow> {
  final Value<String> id;
  final Value<String> userId;
  final Value<String> scope;
  final Value<String> name;
  final Value<String> normalizedName;
  final Value<String?> icon;
  final Value<String?> color;
  final Value<int> sort;
  final Value<bool> enabled;
  final Value<int> version;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<DateTime?> deletedAt;
  final Value<int> rowid;
  const UserTagRowsCompanion({
    this.id = const Value.absent(),
    this.userId = const Value.absent(),
    this.scope = const Value.absent(),
    this.name = const Value.absent(),
    this.normalizedName = const Value.absent(),
    this.icon = const Value.absent(),
    this.color = const Value.absent(),
    this.sort = const Value.absent(),
    this.enabled = const Value.absent(),
    this.version = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  UserTagRowsCompanion.insert({
    required String id,
    required String userId,
    required String scope,
    required String name,
    required String normalizedName,
    this.icon = const Value.absent(),
    this.color = const Value.absent(),
    this.sort = const Value.absent(),
    this.enabled = const Value.absent(),
    this.version = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        userId = Value(userId),
        scope = Value(scope),
        name = Value(name),
        normalizedName = Value(normalizedName),
        createdAt = Value(createdAt),
        updatedAt = Value(updatedAt);
  static Insertable<UserTagRow> custom({
    Expression<String>? id,
    Expression<String>? userId,
    Expression<String>? scope,
    Expression<String>? name,
    Expression<String>? normalizedName,
    Expression<String>? icon,
    Expression<String>? color,
    Expression<int>? sort,
    Expression<bool>? enabled,
    Expression<int>? version,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? deletedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (userId != null) 'user_id': userId,
      if (scope != null) 'scope': scope,
      if (name != null) 'name': name,
      if (normalizedName != null) 'normalized_name': normalizedName,
      if (icon != null) 'icon': icon,
      if (color != null) 'color': color,
      if (sort != null) 'sort': sort,
      if (enabled != null) 'enabled': enabled,
      if (version != null) 'version': version,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  UserTagRowsCompanion copyWith(
      {Value<String>? id,
      Value<String>? userId,
      Value<String>? scope,
      Value<String>? name,
      Value<String>? normalizedName,
      Value<String?>? icon,
      Value<String?>? color,
      Value<int>? sort,
      Value<bool>? enabled,
      Value<int>? version,
      Value<DateTime>? createdAt,
      Value<DateTime>? updatedAt,
      Value<DateTime?>? deletedAt,
      Value<int>? rowid}) {
    return UserTagRowsCompanion(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      scope: scope ?? this.scope,
      name: name ?? this.name,
      normalizedName: normalizedName ?? this.normalizedName,
      icon: icon ?? this.icon,
      color: color ?? this.color,
      sort: sort ?? this.sort,
      enabled: enabled ?? this.enabled,
      version: version ?? this.version,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (scope.present) {
      map['scope'] = Variable<String>(scope.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (normalizedName.present) {
      map['normalized_name'] = Variable<String>(normalizedName.value);
    }
    if (icon.present) {
      map['icon'] = Variable<String>(icon.value);
    }
    if (color.present) {
      map['color'] = Variable<String>(color.value);
    }
    if (sort.present) {
      map['sort'] = Variable<int>(sort.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<bool>(enabled.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(
          $UserTagRowsTable.$convertercreatedAt.toSql(createdAt.value));
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(
          $UserTagRowsTable.$converterupdatedAt.toSql(updatedAt.value));
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<int>(
          $UserTagRowsTable.$converterdeletedAtn.toSql(deletedAt.value));
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('UserTagRowsCompanion(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('scope: $scope, ')
          ..write('name: $name, ')
          ..write('normalizedName: $normalizedName, ')
          ..write('icon: $icon, ')
          ..write('color: $color, ')
          ..write('sort: $sort, ')
          ..write('enabled: $enabled, ')
          ..write('version: $version, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SyncOutboxRowsTable extends SyncOutboxRows
    with TableInfo<$SyncOutboxRowsTable, SyncOutboxRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncOutboxRowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _sequenceMeta =
      const VerificationMeta('sequence');
  @override
  late final GeneratedColumn<int> sequence = GeneratedColumn<int>(
      'sequence', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _localIdMeta =
      const VerificationMeta('localId');
  @override
  late final GeneratedColumn<String> localId = GeneratedColumn<String>(
      'local_id', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'));
  static const VerificationMeta _entityTypeMeta =
      const VerificationMeta('entityType');
  @override
  late final GeneratedColumn<String> entityType = GeneratedColumn<String>(
      'entity_type', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _entityIdMeta =
      const VerificationMeta('entityId');
  @override
  late final GeneratedColumn<String> entityId = GeneratedColumn<String>(
      'entity_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _snapshotJsonMeta =
      const VerificationMeta('snapshotJson');
  @override
  late final GeneratedColumn<String> snapshotJson = GeneratedColumn<String>(
      'snapshot_json', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns =>
      [sequence, localId, entityType, entityId, snapshotJson];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_outbox_rows';
  @override
  VerificationContext validateIntegrity(Insertable<SyncOutboxRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('sequence')) {
      context.handle(_sequenceMeta,
          sequence.isAcceptableOrUnknown(data['sequence']!, _sequenceMeta));
    }
    if (data.containsKey('local_id')) {
      context.handle(_localIdMeta,
          localId.isAcceptableOrUnknown(data['local_id']!, _localIdMeta));
    } else if (isInserting) {
      context.missing(_localIdMeta);
    }
    if (data.containsKey('entity_type')) {
      context.handle(
          _entityTypeMeta,
          entityType.isAcceptableOrUnknown(
              data['entity_type']!, _entityTypeMeta));
    } else if (isInserting) {
      context.missing(_entityTypeMeta);
    }
    if (data.containsKey('entity_id')) {
      context.handle(_entityIdMeta,
          entityId.isAcceptableOrUnknown(data['entity_id']!, _entityIdMeta));
    } else if (isInserting) {
      context.missing(_entityIdMeta);
    }
    if (data.containsKey('snapshot_json')) {
      context.handle(
          _snapshotJsonMeta,
          snapshotJson.isAcceptableOrUnknown(
              data['snapshot_json']!, _snapshotJsonMeta));
    } else if (isInserting) {
      context.missing(_snapshotJsonMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {sequence};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
        {entityType, entityId},
      ];
  @override
  SyncOutboxRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncOutboxRow(
      sequence: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}sequence'])!,
      localId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}local_id'])!,
      entityType: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}entity_type'])!,
      entityId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}entity_id'])!,
      snapshotJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}snapshot_json'])!,
    );
  }

  @override
  $SyncOutboxRowsTable createAlias(String alias) {
    return $SyncOutboxRowsTable(attachedDatabase, alias);
  }
}

class SyncOutboxRow extends DataClass implements Insertable<SyncOutboxRow> {
  final int sequence;
  final String localId;
  final String entityType;
  final String entityId;
  final String snapshotJson;
  const SyncOutboxRow(
      {required this.sequence,
      required this.localId,
      required this.entityType,
      required this.entityId,
      required this.snapshotJson});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['sequence'] = Variable<int>(sequence);
    map['local_id'] = Variable<String>(localId);
    map['entity_type'] = Variable<String>(entityType);
    map['entity_id'] = Variable<String>(entityId);
    map['snapshot_json'] = Variable<String>(snapshotJson);
    return map;
  }

  SyncOutboxRowsCompanion toCompanion(bool nullToAbsent) {
    return SyncOutboxRowsCompanion(
      sequence: Value(sequence),
      localId: Value(localId),
      entityType: Value(entityType),
      entityId: Value(entityId),
      snapshotJson: Value(snapshotJson),
    );
  }

  factory SyncOutboxRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncOutboxRow(
      sequence: serializer.fromJson<int>(json['sequence']),
      localId: serializer.fromJson<String>(json['localId']),
      entityType: serializer.fromJson<String>(json['entityType']),
      entityId: serializer.fromJson<String>(json['entityId']),
      snapshotJson: serializer.fromJson<String>(json['snapshotJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'sequence': serializer.toJson<int>(sequence),
      'localId': serializer.toJson<String>(localId),
      'entityType': serializer.toJson<String>(entityType),
      'entityId': serializer.toJson<String>(entityId),
      'snapshotJson': serializer.toJson<String>(snapshotJson),
    };
  }

  SyncOutboxRow copyWith(
          {int? sequence,
          String? localId,
          String? entityType,
          String? entityId,
          String? snapshotJson}) =>
      SyncOutboxRow(
        sequence: sequence ?? this.sequence,
        localId: localId ?? this.localId,
        entityType: entityType ?? this.entityType,
        entityId: entityId ?? this.entityId,
        snapshotJson: snapshotJson ?? this.snapshotJson,
      );
  SyncOutboxRow copyWithCompanion(SyncOutboxRowsCompanion data) {
    return SyncOutboxRow(
      sequence: data.sequence.present ? data.sequence.value : this.sequence,
      localId: data.localId.present ? data.localId.value : this.localId,
      entityType:
          data.entityType.present ? data.entityType.value : this.entityType,
      entityId: data.entityId.present ? data.entityId.value : this.entityId,
      snapshotJson: data.snapshotJson.present
          ? data.snapshotJson.value
          : this.snapshotJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncOutboxRow(')
          ..write('sequence: $sequence, ')
          ..write('localId: $localId, ')
          ..write('entityType: $entityType, ')
          ..write('entityId: $entityId, ')
          ..write('snapshotJson: $snapshotJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(sequence, localId, entityType, entityId, snapshotJson);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncOutboxRow &&
          other.sequence == this.sequence &&
          other.localId == this.localId &&
          other.entityType == this.entityType &&
          other.entityId == this.entityId &&
          other.snapshotJson == this.snapshotJson);
}

class SyncOutboxRowsCompanion extends UpdateCompanion<SyncOutboxRow> {
  final Value<int> sequence;
  final Value<String> localId;
  final Value<String> entityType;
  final Value<String> entityId;
  final Value<String> snapshotJson;
  const SyncOutboxRowsCompanion({
    this.sequence = const Value.absent(),
    this.localId = const Value.absent(),
    this.entityType = const Value.absent(),
    this.entityId = const Value.absent(),
    this.snapshotJson = const Value.absent(),
  });
  SyncOutboxRowsCompanion.insert({
    this.sequence = const Value.absent(),
    required String localId,
    required String entityType,
    required String entityId,
    required String snapshotJson,
  })  : localId = Value(localId),
        entityType = Value(entityType),
        entityId = Value(entityId),
        snapshotJson = Value(snapshotJson);
  static Insertable<SyncOutboxRow> custom({
    Expression<int>? sequence,
    Expression<String>? localId,
    Expression<String>? entityType,
    Expression<String>? entityId,
    Expression<String>? snapshotJson,
  }) {
    return RawValuesInsertable({
      if (sequence != null) 'sequence': sequence,
      if (localId != null) 'local_id': localId,
      if (entityType != null) 'entity_type': entityType,
      if (entityId != null) 'entity_id': entityId,
      if (snapshotJson != null) 'snapshot_json': snapshotJson,
    });
  }

  SyncOutboxRowsCompanion copyWith(
      {Value<int>? sequence,
      Value<String>? localId,
      Value<String>? entityType,
      Value<String>? entityId,
      Value<String>? snapshotJson}) {
    return SyncOutboxRowsCompanion(
      sequence: sequence ?? this.sequence,
      localId: localId ?? this.localId,
      entityType: entityType ?? this.entityType,
      entityId: entityId ?? this.entityId,
      snapshotJson: snapshotJson ?? this.snapshotJson,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (sequence.present) {
      map['sequence'] = Variable<int>(sequence.value);
    }
    if (localId.present) {
      map['local_id'] = Variable<String>(localId.value);
    }
    if (entityType.present) {
      map['entity_type'] = Variable<String>(entityType.value);
    }
    if (entityId.present) {
      map['entity_id'] = Variable<String>(entityId.value);
    }
    if (snapshotJson.present) {
      map['snapshot_json'] = Variable<String>(snapshotJson.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncOutboxRowsCompanion(')
          ..write('sequence: $sequence, ')
          ..write('localId: $localId, ')
          ..write('entityType: $entityType, ')
          ..write('entityId: $entityId, ')
          ..write('snapshotJson: $snapshotJson')
          ..write(')'))
        .toString();
  }
}

class $SyncOutboxStatesTable extends SyncOutboxStates
    with TableInfo<$SyncOutboxStatesTable, SyncOutboxState> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncOutboxStatesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(1));
  static const VerificationMeta _namespaceMeta =
      const VerificationMeta('namespace');
  @override
  late final GeneratedColumn<String> namespace = GeneratedColumn<String>(
      'namespace', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _legacyQueueJsonMeta =
      const VerificationMeta('legacyQueueJson');
  @override
  late final GeneratedColumn<String> legacyQueueJson = GeneratedColumn<String>(
      'legacy_queue_json', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _legacyCountMeta =
      const VerificationMeta('legacyCount');
  @override
  late final GeneratedColumn<int> legacyCount = GeneratedColumn<int>(
      'legacy_count', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns =>
      [id, namespace, legacyQueueJson, legacyCount];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_outbox_states';
  @override
  VerificationContext validateIntegrity(Insertable<SyncOutboxState> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('namespace')) {
      context.handle(_namespaceMeta,
          namespace.isAcceptableOrUnknown(data['namespace']!, _namespaceMeta));
    } else if (isInserting) {
      context.missing(_namespaceMeta);
    }
    if (data.containsKey('legacy_queue_json')) {
      context.handle(
          _legacyQueueJsonMeta,
          legacyQueueJson.isAcceptableOrUnknown(
              data['legacy_queue_json']!, _legacyQueueJsonMeta));
    }
    if (data.containsKey('legacy_count')) {
      context.handle(
          _legacyCountMeta,
          legacyCount.isAcceptableOrUnknown(
              data['legacy_count']!, _legacyCountMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SyncOutboxState map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncOutboxState(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      namespace: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}namespace'])!,
      legacyQueueJson: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}legacy_queue_json']),
      legacyCount: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}legacy_count']),
    );
  }

  @override
  $SyncOutboxStatesTable createAlias(String alias) {
    return $SyncOutboxStatesTable(attachedDatabase, alias);
  }
}

class SyncOutboxState extends DataClass implements Insertable<SyncOutboxState> {
  final int id;
  final String namespace;
  final String? legacyQueueJson;
  final int? legacyCount;
  const SyncOutboxState(
      {required this.id,
      required this.namespace,
      this.legacyQueueJson,
      this.legacyCount});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['namespace'] = Variable<String>(namespace);
    if (!nullToAbsent || legacyQueueJson != null) {
      map['legacy_queue_json'] = Variable<String>(legacyQueueJson);
    }
    if (!nullToAbsent || legacyCount != null) {
      map['legacy_count'] = Variable<int>(legacyCount);
    }
    return map;
  }

  SyncOutboxStatesCompanion toCompanion(bool nullToAbsent) {
    return SyncOutboxStatesCompanion(
      id: Value(id),
      namespace: Value(namespace),
      legacyQueueJson: legacyQueueJson == null && nullToAbsent
          ? const Value.absent()
          : Value(legacyQueueJson),
      legacyCount: legacyCount == null && nullToAbsent
          ? const Value.absent()
          : Value(legacyCount),
    );
  }

  factory SyncOutboxState.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncOutboxState(
      id: serializer.fromJson<int>(json['id']),
      namespace: serializer.fromJson<String>(json['namespace']),
      legacyQueueJson: serializer.fromJson<String?>(json['legacyQueueJson']),
      legacyCount: serializer.fromJson<int?>(json['legacyCount']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'namespace': serializer.toJson<String>(namespace),
      'legacyQueueJson': serializer.toJson<String?>(legacyQueueJson),
      'legacyCount': serializer.toJson<int?>(legacyCount),
    };
  }

  SyncOutboxState copyWith(
          {int? id,
          String? namespace,
          Value<String?> legacyQueueJson = const Value.absent(),
          Value<int?> legacyCount = const Value.absent()}) =>
      SyncOutboxState(
        id: id ?? this.id,
        namespace: namespace ?? this.namespace,
        legacyQueueJson: legacyQueueJson.present
            ? legacyQueueJson.value
            : this.legacyQueueJson,
        legacyCount: legacyCount.present ? legacyCount.value : this.legacyCount,
      );
  SyncOutboxState copyWithCompanion(SyncOutboxStatesCompanion data) {
    return SyncOutboxState(
      id: data.id.present ? data.id.value : this.id,
      namespace: data.namespace.present ? data.namespace.value : this.namespace,
      legacyQueueJson: data.legacyQueueJson.present
          ? data.legacyQueueJson.value
          : this.legacyQueueJson,
      legacyCount:
          data.legacyCount.present ? data.legacyCount.value : this.legacyCount,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncOutboxState(')
          ..write('id: $id, ')
          ..write('namespace: $namespace, ')
          ..write('legacyQueueJson: $legacyQueueJson, ')
          ..write('legacyCount: $legacyCount')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, namespace, legacyQueueJson, legacyCount);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncOutboxState &&
          other.id == this.id &&
          other.namespace == this.namespace &&
          other.legacyQueueJson == this.legacyQueueJson &&
          other.legacyCount == this.legacyCount);
}

class SyncOutboxStatesCompanion extends UpdateCompanion<SyncOutboxState> {
  final Value<int> id;
  final Value<String> namespace;
  final Value<String?> legacyQueueJson;
  final Value<int?> legacyCount;
  const SyncOutboxStatesCompanion({
    this.id = const Value.absent(),
    this.namespace = const Value.absent(),
    this.legacyQueueJson = const Value.absent(),
    this.legacyCount = const Value.absent(),
  });
  SyncOutboxStatesCompanion.insert({
    this.id = const Value.absent(),
    required String namespace,
    this.legacyQueueJson = const Value.absent(),
    this.legacyCount = const Value.absent(),
  }) : namespace = Value(namespace);
  static Insertable<SyncOutboxState> custom({
    Expression<int>? id,
    Expression<String>? namespace,
    Expression<String>? legacyQueueJson,
    Expression<int>? legacyCount,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (namespace != null) 'namespace': namespace,
      if (legacyQueueJson != null) 'legacy_queue_json': legacyQueueJson,
      if (legacyCount != null) 'legacy_count': legacyCount,
    });
  }

  SyncOutboxStatesCompanion copyWith(
      {Value<int>? id,
      Value<String>? namespace,
      Value<String?>? legacyQueueJson,
      Value<int?>? legacyCount}) {
    return SyncOutboxStatesCompanion(
      id: id ?? this.id,
      namespace: namespace ?? this.namespace,
      legacyQueueJson: legacyQueueJson ?? this.legacyQueueJson,
      legacyCount: legacyCount ?? this.legacyCount,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (namespace.present) {
      map['namespace'] = Variable<String>(namespace.value);
    }
    if (legacyQueueJson.present) {
      map['legacy_queue_json'] = Variable<String>(legacyQueueJson.value);
    }
    if (legacyCount.present) {
      map['legacy_count'] = Variable<int>(legacyCount.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncOutboxStatesCompanion(')
          ..write('id: $id, ')
          ..write('namespace: $namespace, ')
          ..write('legacyQueueJson: $legacyQueueJson, ')
          ..write('legacyCount: $legacyCount')
          ..write(')'))
        .toString();
  }
}

class $AccountSettingsRowsTable extends AccountSettingsRows
    with TableInfo<$AccountSettingsRowsTable, AccountSettingsRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AccountSettingsRowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(1));
  static const VerificationMeta _namespaceMeta =
      const VerificationMeta('namespace');
  @override
  late final GeneratedColumn<String> namespace = GeneratedColumn<String>(
      'namespace', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _snapshotJsonMeta =
      const VerificationMeta('snapshotJson');
  @override
  late final GeneratedColumn<String> snapshotJson = GeneratedColumn<String>(
      'snapshot_json', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _legacyJsonMeta =
      const VerificationMeta('legacyJson');
  @override
  late final GeneratedColumn<String> legacyJson = GeneratedColumn<String>(
      'legacy_json', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _versionMicrosMeta =
      const VerificationMeta('versionMicros');
  @override
  late final GeneratedColumn<int> versionMicros = GeneratedColumn<int>(
      'version_micros', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _fieldVersionsJsonMeta =
      const VerificationMeta('fieldVersionsJson');
  @override
  late final GeneratedColumn<String> fieldVersionsJson =
      GeneratedColumn<String>('field_versions_json', aliasedName, true,
          type: DriftSqlType.string, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        namespace,
        snapshotJson,
        legacyJson,
        versionMicros,
        fieldVersionsJson
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'account_settings_rows';
  @override
  VerificationContext validateIntegrity(Insertable<AccountSettingsRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('namespace')) {
      context.handle(_namespaceMeta,
          namespace.isAcceptableOrUnknown(data['namespace']!, _namespaceMeta));
    } else if (isInserting) {
      context.missing(_namespaceMeta);
    }
    if (data.containsKey('snapshot_json')) {
      context.handle(
          _snapshotJsonMeta,
          snapshotJson.isAcceptableOrUnknown(
              data['snapshot_json']!, _snapshotJsonMeta));
    } else if (isInserting) {
      context.missing(_snapshotJsonMeta);
    }
    if (data.containsKey('legacy_json')) {
      context.handle(
          _legacyJsonMeta,
          legacyJson.isAcceptableOrUnknown(
              data['legacy_json']!, _legacyJsonMeta));
    }
    if (data.containsKey('version_micros')) {
      context.handle(
          _versionMicrosMeta,
          versionMicros.isAcceptableOrUnknown(
              data['version_micros']!, _versionMicrosMeta));
    }
    if (data.containsKey('field_versions_json')) {
      context.handle(
          _fieldVersionsJsonMeta,
          fieldVersionsJson.isAcceptableOrUnknown(
              data['field_versions_json']!, _fieldVersionsJsonMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  AccountSettingsRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AccountSettingsRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      namespace: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}namespace'])!,
      snapshotJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}snapshot_json'])!,
      legacyJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}legacy_json']),
      versionMicros: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}version_micros']),
      fieldVersionsJson: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}field_versions_json']),
    );
  }

  @override
  $AccountSettingsRowsTable createAlias(String alias) {
    return $AccountSettingsRowsTable(attachedDatabase, alias);
  }
}

class AccountSettingsRow extends DataClass
    implements Insertable<AccountSettingsRow> {
  final int id;
  final String namespace;
  final String snapshotJson;
  final String? legacyJson;
  final int? versionMicros;
  final String? fieldVersionsJson;
  const AccountSettingsRow(
      {required this.id,
      required this.namespace,
      required this.snapshotJson,
      this.legacyJson,
      this.versionMicros,
      this.fieldVersionsJson});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['namespace'] = Variable<String>(namespace);
    map['snapshot_json'] = Variable<String>(snapshotJson);
    if (!nullToAbsent || legacyJson != null) {
      map['legacy_json'] = Variable<String>(legacyJson);
    }
    if (!nullToAbsent || versionMicros != null) {
      map['version_micros'] = Variable<int>(versionMicros);
    }
    if (!nullToAbsent || fieldVersionsJson != null) {
      map['field_versions_json'] = Variable<String>(fieldVersionsJson);
    }
    return map;
  }

  AccountSettingsRowsCompanion toCompanion(bool nullToAbsent) {
    return AccountSettingsRowsCompanion(
      id: Value(id),
      namespace: Value(namespace),
      snapshotJson: Value(snapshotJson),
      legacyJson: legacyJson == null && nullToAbsent
          ? const Value.absent()
          : Value(legacyJson),
      versionMicros: versionMicros == null && nullToAbsent
          ? const Value.absent()
          : Value(versionMicros),
      fieldVersionsJson: fieldVersionsJson == null && nullToAbsent
          ? const Value.absent()
          : Value(fieldVersionsJson),
    );
  }

  factory AccountSettingsRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AccountSettingsRow(
      id: serializer.fromJson<int>(json['id']),
      namespace: serializer.fromJson<String>(json['namespace']),
      snapshotJson: serializer.fromJson<String>(json['snapshotJson']),
      legacyJson: serializer.fromJson<String?>(json['legacyJson']),
      versionMicros: serializer.fromJson<int?>(json['versionMicros']),
      fieldVersionsJson:
          serializer.fromJson<String?>(json['fieldVersionsJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'namespace': serializer.toJson<String>(namespace),
      'snapshotJson': serializer.toJson<String>(snapshotJson),
      'legacyJson': serializer.toJson<String?>(legacyJson),
      'versionMicros': serializer.toJson<int?>(versionMicros),
      'fieldVersionsJson': serializer.toJson<String?>(fieldVersionsJson),
    };
  }

  AccountSettingsRow copyWith(
          {int? id,
          String? namespace,
          String? snapshotJson,
          Value<String?> legacyJson = const Value.absent(),
          Value<int?> versionMicros = const Value.absent(),
          Value<String?> fieldVersionsJson = const Value.absent()}) =>
      AccountSettingsRow(
        id: id ?? this.id,
        namespace: namespace ?? this.namespace,
        snapshotJson: snapshotJson ?? this.snapshotJson,
        legacyJson: legacyJson.present ? legacyJson.value : this.legacyJson,
        versionMicros:
            versionMicros.present ? versionMicros.value : this.versionMicros,
        fieldVersionsJson: fieldVersionsJson.present
            ? fieldVersionsJson.value
            : this.fieldVersionsJson,
      );
  AccountSettingsRow copyWithCompanion(AccountSettingsRowsCompanion data) {
    return AccountSettingsRow(
      id: data.id.present ? data.id.value : this.id,
      namespace: data.namespace.present ? data.namespace.value : this.namespace,
      snapshotJson: data.snapshotJson.present
          ? data.snapshotJson.value
          : this.snapshotJson,
      legacyJson:
          data.legacyJson.present ? data.legacyJson.value : this.legacyJson,
      versionMicros: data.versionMicros.present
          ? data.versionMicros.value
          : this.versionMicros,
      fieldVersionsJson: data.fieldVersionsJson.present
          ? data.fieldVersionsJson.value
          : this.fieldVersionsJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AccountSettingsRow(')
          ..write('id: $id, ')
          ..write('namespace: $namespace, ')
          ..write('snapshotJson: $snapshotJson, ')
          ..write('legacyJson: $legacyJson, ')
          ..write('versionMicros: $versionMicros, ')
          ..write('fieldVersionsJson: $fieldVersionsJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, namespace, snapshotJson, legacyJson,
      versionMicros, fieldVersionsJson);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AccountSettingsRow &&
          other.id == this.id &&
          other.namespace == this.namespace &&
          other.snapshotJson == this.snapshotJson &&
          other.legacyJson == this.legacyJson &&
          other.versionMicros == this.versionMicros &&
          other.fieldVersionsJson == this.fieldVersionsJson);
}

class AccountSettingsRowsCompanion extends UpdateCompanion<AccountSettingsRow> {
  final Value<int> id;
  final Value<String> namespace;
  final Value<String> snapshotJson;
  final Value<String?> legacyJson;
  final Value<int?> versionMicros;
  final Value<String?> fieldVersionsJson;
  const AccountSettingsRowsCompanion({
    this.id = const Value.absent(),
    this.namespace = const Value.absent(),
    this.snapshotJson = const Value.absent(),
    this.legacyJson = const Value.absent(),
    this.versionMicros = const Value.absent(),
    this.fieldVersionsJson = const Value.absent(),
  });
  AccountSettingsRowsCompanion.insert({
    this.id = const Value.absent(),
    required String namespace,
    required String snapshotJson,
    this.legacyJson = const Value.absent(),
    this.versionMicros = const Value.absent(),
    this.fieldVersionsJson = const Value.absent(),
  })  : namespace = Value(namespace),
        snapshotJson = Value(snapshotJson);
  static Insertable<AccountSettingsRow> custom({
    Expression<int>? id,
    Expression<String>? namespace,
    Expression<String>? snapshotJson,
    Expression<String>? legacyJson,
    Expression<int>? versionMicros,
    Expression<String>? fieldVersionsJson,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (namespace != null) 'namespace': namespace,
      if (snapshotJson != null) 'snapshot_json': snapshotJson,
      if (legacyJson != null) 'legacy_json': legacyJson,
      if (versionMicros != null) 'version_micros': versionMicros,
      if (fieldVersionsJson != null) 'field_versions_json': fieldVersionsJson,
    });
  }

  AccountSettingsRowsCompanion copyWith(
      {Value<int>? id,
      Value<String>? namespace,
      Value<String>? snapshotJson,
      Value<String?>? legacyJson,
      Value<int?>? versionMicros,
      Value<String?>? fieldVersionsJson}) {
    return AccountSettingsRowsCompanion(
      id: id ?? this.id,
      namespace: namespace ?? this.namespace,
      snapshotJson: snapshotJson ?? this.snapshotJson,
      legacyJson: legacyJson ?? this.legacyJson,
      versionMicros: versionMicros ?? this.versionMicros,
      fieldVersionsJson: fieldVersionsJson ?? this.fieldVersionsJson,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (namespace.present) {
      map['namespace'] = Variable<String>(namespace.value);
    }
    if (snapshotJson.present) {
      map['snapshot_json'] = Variable<String>(snapshotJson.value);
    }
    if (legacyJson.present) {
      map['legacy_json'] = Variable<String>(legacyJson.value);
    }
    if (versionMicros.present) {
      map['version_micros'] = Variable<int>(versionMicros.value);
    }
    if (fieldVersionsJson.present) {
      map['field_versions_json'] = Variable<String>(fieldVersionsJson.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AccountSettingsRowsCompanion(')
          ..write('id: $id, ')
          ..write('namespace: $namespace, ')
          ..write('snapshotJson: $snapshotJson, ')
          ..write('legacyJson: $legacyJson, ')
          ..write('versionMicros: $versionMicros, ')
          ..write('fieldVersionsJson: $fieldVersionsJson')
          ..write(')'))
        .toString();
  }
}

class $PetDeletionRowsTable extends PetDeletionRows
    with TableInfo<$PetDeletionRowsTable, PetDeletionRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PetDeletionRowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _petIdMeta = const VerificationMeta('petId');
  @override
  late final GeneratedColumn<String> petId = GeneratedColumn<String>(
      'pet_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _namespaceMeta =
      const VerificationMeta('namespace');
  @override
  late final GeneratedColumn<String> namespace = GeneratedColumn<String>(
      'namespace', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _requestJsonMeta =
      const VerificationMeta('requestJson');
  @override
  late final GeneratedColumn<String> requestJson = GeneratedColumn<String>(
      'request_json', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _snapshotJsonMeta =
      const VerificationMeta('snapshotJson');
  @override
  late final GeneratedColumn<String> snapshotJson = GeneratedColumn<String>(
      'snapshot_json', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _childIdsJsonMeta =
      const VerificationMeta('childIdsJson');
  @override
  late final GeneratedColumn<String> childIdsJson = GeneratedColumn<String>(
      'child_ids_json', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _confirmedMeta =
      const VerificationMeta('confirmed');
  @override
  late final GeneratedColumn<bool> confirmed = GeneratedColumn<bool>(
      'confirmed', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("confirmed" IN (0, 1))'),
      defaultValue: const Constant(false));
  @override
  List<GeneratedColumn> get $columns =>
      [petId, namespace, requestJson, snapshotJson, childIdsJson, confirmed];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'pet_deletion_rows';
  @override
  VerificationContext validateIntegrity(Insertable<PetDeletionRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('pet_id')) {
      context.handle(
          _petIdMeta, petId.isAcceptableOrUnknown(data['pet_id']!, _petIdMeta));
    } else if (isInserting) {
      context.missing(_petIdMeta);
    }
    if (data.containsKey('namespace')) {
      context.handle(_namespaceMeta,
          namespace.isAcceptableOrUnknown(data['namespace']!, _namespaceMeta));
    } else if (isInserting) {
      context.missing(_namespaceMeta);
    }
    if (data.containsKey('request_json')) {
      context.handle(
          _requestJsonMeta,
          requestJson.isAcceptableOrUnknown(
              data['request_json']!, _requestJsonMeta));
    } else if (isInserting) {
      context.missing(_requestJsonMeta);
    }
    if (data.containsKey('snapshot_json')) {
      context.handle(
          _snapshotJsonMeta,
          snapshotJson.isAcceptableOrUnknown(
              data['snapshot_json']!, _snapshotJsonMeta));
    }
    if (data.containsKey('child_ids_json')) {
      context.handle(
          _childIdsJsonMeta,
          childIdsJson.isAcceptableOrUnknown(
              data['child_ids_json']!, _childIdsJsonMeta));
    } else if (isInserting) {
      context.missing(_childIdsJsonMeta);
    }
    if (data.containsKey('confirmed')) {
      context.handle(_confirmedMeta,
          confirmed.isAcceptableOrUnknown(data['confirmed']!, _confirmedMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {petId};
  @override
  PetDeletionRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PetDeletionRow(
      petId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}pet_id'])!,
      namespace: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}namespace'])!,
      requestJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}request_json'])!,
      snapshotJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}snapshot_json']),
      childIdsJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}child_ids_json'])!,
      confirmed: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}confirmed'])!,
    );
  }

  @override
  $PetDeletionRowsTable createAlias(String alias) {
    return $PetDeletionRowsTable(attachedDatabase, alias);
  }
}

class PetDeletionRow extends DataClass implements Insertable<PetDeletionRow> {
  final String petId;
  final String namespace;
  final String requestJson;
  final String? snapshotJson;
  final String childIdsJson;
  final bool confirmed;
  const PetDeletionRow(
      {required this.petId,
      required this.namespace,
      required this.requestJson,
      this.snapshotJson,
      required this.childIdsJson,
      required this.confirmed});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['pet_id'] = Variable<String>(petId);
    map['namespace'] = Variable<String>(namespace);
    map['request_json'] = Variable<String>(requestJson);
    if (!nullToAbsent || snapshotJson != null) {
      map['snapshot_json'] = Variable<String>(snapshotJson);
    }
    map['child_ids_json'] = Variable<String>(childIdsJson);
    map['confirmed'] = Variable<bool>(confirmed);
    return map;
  }

  PetDeletionRowsCompanion toCompanion(bool nullToAbsent) {
    return PetDeletionRowsCompanion(
      petId: Value(petId),
      namespace: Value(namespace),
      requestJson: Value(requestJson),
      snapshotJson: snapshotJson == null && nullToAbsent
          ? const Value.absent()
          : Value(snapshotJson),
      childIdsJson: Value(childIdsJson),
      confirmed: Value(confirmed),
    );
  }

  factory PetDeletionRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PetDeletionRow(
      petId: serializer.fromJson<String>(json['petId']),
      namespace: serializer.fromJson<String>(json['namespace']),
      requestJson: serializer.fromJson<String>(json['requestJson']),
      snapshotJson: serializer.fromJson<String?>(json['snapshotJson']),
      childIdsJson: serializer.fromJson<String>(json['childIdsJson']),
      confirmed: serializer.fromJson<bool>(json['confirmed']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'petId': serializer.toJson<String>(petId),
      'namespace': serializer.toJson<String>(namespace),
      'requestJson': serializer.toJson<String>(requestJson),
      'snapshotJson': serializer.toJson<String?>(snapshotJson),
      'childIdsJson': serializer.toJson<String>(childIdsJson),
      'confirmed': serializer.toJson<bool>(confirmed),
    };
  }

  PetDeletionRow copyWith(
          {String? petId,
          String? namespace,
          String? requestJson,
          Value<String?> snapshotJson = const Value.absent(),
          String? childIdsJson,
          bool? confirmed}) =>
      PetDeletionRow(
        petId: petId ?? this.petId,
        namespace: namespace ?? this.namespace,
        requestJson: requestJson ?? this.requestJson,
        snapshotJson:
            snapshotJson.present ? snapshotJson.value : this.snapshotJson,
        childIdsJson: childIdsJson ?? this.childIdsJson,
        confirmed: confirmed ?? this.confirmed,
      );
  PetDeletionRow copyWithCompanion(PetDeletionRowsCompanion data) {
    return PetDeletionRow(
      petId: data.petId.present ? data.petId.value : this.petId,
      namespace: data.namespace.present ? data.namespace.value : this.namespace,
      requestJson:
          data.requestJson.present ? data.requestJson.value : this.requestJson,
      snapshotJson: data.snapshotJson.present
          ? data.snapshotJson.value
          : this.snapshotJson,
      childIdsJson: data.childIdsJson.present
          ? data.childIdsJson.value
          : this.childIdsJson,
      confirmed: data.confirmed.present ? data.confirmed.value : this.confirmed,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PetDeletionRow(')
          ..write('petId: $petId, ')
          ..write('namespace: $namespace, ')
          ..write('requestJson: $requestJson, ')
          ..write('snapshotJson: $snapshotJson, ')
          ..write('childIdsJson: $childIdsJson, ')
          ..write('confirmed: $confirmed')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      petId, namespace, requestJson, snapshotJson, childIdsJson, confirmed);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PetDeletionRow &&
          other.petId == this.petId &&
          other.namespace == this.namespace &&
          other.requestJson == this.requestJson &&
          other.snapshotJson == this.snapshotJson &&
          other.childIdsJson == this.childIdsJson &&
          other.confirmed == this.confirmed);
}

class PetDeletionRowsCompanion extends UpdateCompanion<PetDeletionRow> {
  final Value<String> petId;
  final Value<String> namespace;
  final Value<String> requestJson;
  final Value<String?> snapshotJson;
  final Value<String> childIdsJson;
  final Value<bool> confirmed;
  final Value<int> rowid;
  const PetDeletionRowsCompanion({
    this.petId = const Value.absent(),
    this.namespace = const Value.absent(),
    this.requestJson = const Value.absent(),
    this.snapshotJson = const Value.absent(),
    this.childIdsJson = const Value.absent(),
    this.confirmed = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PetDeletionRowsCompanion.insert({
    required String petId,
    required String namespace,
    required String requestJson,
    this.snapshotJson = const Value.absent(),
    required String childIdsJson,
    this.confirmed = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : petId = Value(petId),
        namespace = Value(namespace),
        requestJson = Value(requestJson),
        childIdsJson = Value(childIdsJson);
  static Insertable<PetDeletionRow> custom({
    Expression<String>? petId,
    Expression<String>? namespace,
    Expression<String>? requestJson,
    Expression<String>? snapshotJson,
    Expression<String>? childIdsJson,
    Expression<bool>? confirmed,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (petId != null) 'pet_id': petId,
      if (namespace != null) 'namespace': namespace,
      if (requestJson != null) 'request_json': requestJson,
      if (snapshotJson != null) 'snapshot_json': snapshotJson,
      if (childIdsJson != null) 'child_ids_json': childIdsJson,
      if (confirmed != null) 'confirmed': confirmed,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PetDeletionRowsCompanion copyWith(
      {Value<String>? petId,
      Value<String>? namespace,
      Value<String>? requestJson,
      Value<String?>? snapshotJson,
      Value<String>? childIdsJson,
      Value<bool>? confirmed,
      Value<int>? rowid}) {
    return PetDeletionRowsCompanion(
      petId: petId ?? this.petId,
      namespace: namespace ?? this.namespace,
      requestJson: requestJson ?? this.requestJson,
      snapshotJson: snapshotJson ?? this.snapshotJson,
      childIdsJson: childIdsJson ?? this.childIdsJson,
      confirmed: confirmed ?? this.confirmed,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (petId.present) {
      map['pet_id'] = Variable<String>(petId.value);
    }
    if (namespace.present) {
      map['namespace'] = Variable<String>(namespace.value);
    }
    if (requestJson.present) {
      map['request_json'] = Variable<String>(requestJson.value);
    }
    if (snapshotJson.present) {
      map['snapshot_json'] = Variable<String>(snapshotJson.value);
    }
    if (childIdsJson.present) {
      map['child_ids_json'] = Variable<String>(childIdsJson.value);
    }
    if (confirmed.present) {
      map['confirmed'] = Variable<bool>(confirmed.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PetDeletionRowsCompanion(')
          ..write('petId: $petId, ')
          ..write('namespace: $namespace, ')
          ..write('requestJson: $requestJson, ')
          ..write('snapshotJson: $snapshotJson, ')
          ..write('childIdsJson: $childIdsJson, ')
          ..write('confirmed: $confirmed, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RemotePetDeletionRowsTable extends RemotePetDeletionRows
    with TableInfo<$RemotePetDeletionRowsTable, RemotePetDeletionRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RemotePetDeletionRowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _petIdMeta = const VerificationMeta('petId');
  @override
  late final GeneratedColumn<String> petId = GeneratedColumn<String>(
      'pet_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _namespaceMeta =
      const VerificationMeta('namespace');
  @override
  late final GeneratedColumn<String> namespace = GeneratedColumn<String>(
      'namespace', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _proofJsonMeta =
      const VerificationMeta('proofJson');
  @override
  late final GeneratedColumn<String> proofJson = GeneratedColumn<String>(
      'proof_json', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _snapshotJsonMeta =
      const VerificationMeta('snapshotJson');
  @override
  late final GeneratedColumn<String> snapshotJson = GeneratedColumn<String>(
      'snapshot_json', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _restorationJsonMeta =
      const VerificationMeta('restorationJson');
  @override
  late final GeneratedColumn<String> restorationJson = GeneratedColumn<String>(
      'restoration_json', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _childIdsJsonMeta =
      const VerificationMeta('childIdsJson');
  @override
  late final GeneratedColumn<String> childIdsJson = GeneratedColumn<String>(
      'child_ids_json', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> discoveredAt =
      GeneratedColumn<int>('discovered_at', aliasedName, false,
              type: DriftSqlType.int, requiredDuringInsert: true)
          .withConverter<DateTime>(
              $RemotePetDeletionRowsTable.$converterdiscoveredAt);
  @override
  late final GeneratedColumnWithTypeConverter<DateTime?, int> resolvedAt =
      GeneratedColumn<int>('resolved_at', aliasedName, true,
              type: DriftSqlType.int, requiredDuringInsert: false)
          .withConverter<DateTime?>(
              $RemotePetDeletionRowsTable.$converterresolvedAtn);
  @override
  List<GeneratedColumn> get $columns => [
        petId,
        namespace,
        proofJson,
        snapshotJson,
        restorationJson,
        childIdsJson,
        discoveredAt,
        resolvedAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'remote_pet_deletion_rows';
  @override
  VerificationContext validateIntegrity(
      Insertable<RemotePetDeletionRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('pet_id')) {
      context.handle(
          _petIdMeta, petId.isAcceptableOrUnknown(data['pet_id']!, _petIdMeta));
    } else if (isInserting) {
      context.missing(_petIdMeta);
    }
    if (data.containsKey('namespace')) {
      context.handle(_namespaceMeta,
          namespace.isAcceptableOrUnknown(data['namespace']!, _namespaceMeta));
    } else if (isInserting) {
      context.missing(_namespaceMeta);
    }
    if (data.containsKey('proof_json')) {
      context.handle(_proofJsonMeta,
          proofJson.isAcceptableOrUnknown(data['proof_json']!, _proofJsonMeta));
    } else if (isInserting) {
      context.missing(_proofJsonMeta);
    }
    if (data.containsKey('snapshot_json')) {
      context.handle(
          _snapshotJsonMeta,
          snapshotJson.isAcceptableOrUnknown(
              data['snapshot_json']!, _snapshotJsonMeta));
    }
    if (data.containsKey('restoration_json')) {
      context.handle(
          _restorationJsonMeta,
          restorationJson.isAcceptableOrUnknown(
              data['restoration_json']!, _restorationJsonMeta));
    }
    if (data.containsKey('child_ids_json')) {
      context.handle(
          _childIdsJsonMeta,
          childIdsJson.isAcceptableOrUnknown(
              data['child_ids_json']!, _childIdsJsonMeta));
    } else if (isInserting) {
      context.missing(_childIdsJsonMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {petId};
  @override
  RemotePetDeletionRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RemotePetDeletionRow(
      petId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}pet_id'])!,
      namespace: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}namespace'])!,
      proofJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}proof_json'])!,
      snapshotJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}snapshot_json']),
      restorationJson: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}restoration_json']),
      childIdsJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}child_ids_json'])!,
      discoveredAt: $RemotePetDeletionRowsTable.$converterdiscoveredAt.fromSql(
          attachedDatabase.typeMapping.read(
              DriftSqlType.int, data['${effectivePrefix}discovered_at'])!),
      resolvedAt: $RemotePetDeletionRowsTable.$converterresolvedAtn.fromSql(
          attachedDatabase.typeMapping
              .read(DriftSqlType.int, data['${effectivePrefix}resolved_at'])),
    );
  }

  @override
  $RemotePetDeletionRowsTable createAlias(String alias) {
    return $RemotePetDeletionRowsTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, int> $converterdiscoveredAt =
      const MicrosecondDateTimeConverter();
  static TypeConverter<DateTime, int> $converterresolvedAt =
      const MicrosecondDateTimeConverter();
  static TypeConverter<DateTime?, int?> $converterresolvedAtn =
      NullAwareTypeConverter.wrap($converterresolvedAt);
}

class RemotePetDeletionRow extends DataClass
    implements Insertable<RemotePetDeletionRow> {
  final String petId;
  final String namespace;
  final String proofJson;
  final String? snapshotJson;
  final String? restorationJson;
  final String childIdsJson;
  final DateTime discoveredAt;
  final DateTime? resolvedAt;
  const RemotePetDeletionRow(
      {required this.petId,
      required this.namespace,
      required this.proofJson,
      this.snapshotJson,
      this.restorationJson,
      required this.childIdsJson,
      required this.discoveredAt,
      this.resolvedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['pet_id'] = Variable<String>(petId);
    map['namespace'] = Variable<String>(namespace);
    map['proof_json'] = Variable<String>(proofJson);
    if (!nullToAbsent || snapshotJson != null) {
      map['snapshot_json'] = Variable<String>(snapshotJson);
    }
    if (!nullToAbsent || restorationJson != null) {
      map['restoration_json'] = Variable<String>(restorationJson);
    }
    map['child_ids_json'] = Variable<String>(childIdsJson);
    {
      map['discovered_at'] = Variable<int>($RemotePetDeletionRowsTable
          .$converterdiscoveredAt
          .toSql(discoveredAt));
    }
    if (!nullToAbsent || resolvedAt != null) {
      map['resolved_at'] = Variable<int>(
          $RemotePetDeletionRowsTable.$converterresolvedAtn.toSql(resolvedAt));
    }
    return map;
  }

  RemotePetDeletionRowsCompanion toCompanion(bool nullToAbsent) {
    return RemotePetDeletionRowsCompanion(
      petId: Value(petId),
      namespace: Value(namespace),
      proofJson: Value(proofJson),
      snapshotJson: snapshotJson == null && nullToAbsent
          ? const Value.absent()
          : Value(snapshotJson),
      restorationJson: restorationJson == null && nullToAbsent
          ? const Value.absent()
          : Value(restorationJson),
      childIdsJson: Value(childIdsJson),
      discoveredAt: Value(discoveredAt),
      resolvedAt: resolvedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(resolvedAt),
    );
  }

  factory RemotePetDeletionRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RemotePetDeletionRow(
      petId: serializer.fromJson<String>(json['petId']),
      namespace: serializer.fromJson<String>(json['namespace']),
      proofJson: serializer.fromJson<String>(json['proofJson']),
      snapshotJson: serializer.fromJson<String?>(json['snapshotJson']),
      restorationJson: serializer.fromJson<String?>(json['restorationJson']),
      childIdsJson: serializer.fromJson<String>(json['childIdsJson']),
      discoveredAt: serializer.fromJson<DateTime>(json['discoveredAt']),
      resolvedAt: serializer.fromJson<DateTime?>(json['resolvedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'petId': serializer.toJson<String>(petId),
      'namespace': serializer.toJson<String>(namespace),
      'proofJson': serializer.toJson<String>(proofJson),
      'snapshotJson': serializer.toJson<String?>(snapshotJson),
      'restorationJson': serializer.toJson<String?>(restorationJson),
      'childIdsJson': serializer.toJson<String>(childIdsJson),
      'discoveredAt': serializer.toJson<DateTime>(discoveredAt),
      'resolvedAt': serializer.toJson<DateTime?>(resolvedAt),
    };
  }

  RemotePetDeletionRow copyWith(
          {String? petId,
          String? namespace,
          String? proofJson,
          Value<String?> snapshotJson = const Value.absent(),
          Value<String?> restorationJson = const Value.absent(),
          String? childIdsJson,
          DateTime? discoveredAt,
          Value<DateTime?> resolvedAt = const Value.absent()}) =>
      RemotePetDeletionRow(
        petId: petId ?? this.petId,
        namespace: namespace ?? this.namespace,
        proofJson: proofJson ?? this.proofJson,
        snapshotJson:
            snapshotJson.present ? snapshotJson.value : this.snapshotJson,
        restorationJson: restorationJson.present
            ? restorationJson.value
            : this.restorationJson,
        childIdsJson: childIdsJson ?? this.childIdsJson,
        discoveredAt: discoveredAt ?? this.discoveredAt,
        resolvedAt: resolvedAt.present ? resolvedAt.value : this.resolvedAt,
      );
  RemotePetDeletionRow copyWithCompanion(RemotePetDeletionRowsCompanion data) {
    return RemotePetDeletionRow(
      petId: data.petId.present ? data.petId.value : this.petId,
      namespace: data.namespace.present ? data.namespace.value : this.namespace,
      proofJson: data.proofJson.present ? data.proofJson.value : this.proofJson,
      snapshotJson: data.snapshotJson.present
          ? data.snapshotJson.value
          : this.snapshotJson,
      restorationJson: data.restorationJson.present
          ? data.restorationJson.value
          : this.restorationJson,
      childIdsJson: data.childIdsJson.present
          ? data.childIdsJson.value
          : this.childIdsJson,
      discoveredAt: data.discoveredAt.present
          ? data.discoveredAt.value
          : this.discoveredAt,
      resolvedAt:
          data.resolvedAt.present ? data.resolvedAt.value : this.resolvedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RemotePetDeletionRow(')
          ..write('petId: $petId, ')
          ..write('namespace: $namespace, ')
          ..write('proofJson: $proofJson, ')
          ..write('snapshotJson: $snapshotJson, ')
          ..write('restorationJson: $restorationJson, ')
          ..write('childIdsJson: $childIdsJson, ')
          ..write('discoveredAt: $discoveredAt, ')
          ..write('resolvedAt: $resolvedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(petId, namespace, proofJson, snapshotJson,
      restorationJson, childIdsJson, discoveredAt, resolvedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RemotePetDeletionRow &&
          other.petId == this.petId &&
          other.namespace == this.namespace &&
          other.proofJson == this.proofJson &&
          other.snapshotJson == this.snapshotJson &&
          other.restorationJson == this.restorationJson &&
          other.childIdsJson == this.childIdsJson &&
          other.discoveredAt == this.discoveredAt &&
          other.resolvedAt == this.resolvedAt);
}

class RemotePetDeletionRowsCompanion
    extends UpdateCompanion<RemotePetDeletionRow> {
  final Value<String> petId;
  final Value<String> namespace;
  final Value<String> proofJson;
  final Value<String?> snapshotJson;
  final Value<String?> restorationJson;
  final Value<String> childIdsJson;
  final Value<DateTime> discoveredAt;
  final Value<DateTime?> resolvedAt;
  final Value<int> rowid;
  const RemotePetDeletionRowsCompanion({
    this.petId = const Value.absent(),
    this.namespace = const Value.absent(),
    this.proofJson = const Value.absent(),
    this.snapshotJson = const Value.absent(),
    this.restorationJson = const Value.absent(),
    this.childIdsJson = const Value.absent(),
    this.discoveredAt = const Value.absent(),
    this.resolvedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RemotePetDeletionRowsCompanion.insert({
    required String petId,
    required String namespace,
    required String proofJson,
    this.snapshotJson = const Value.absent(),
    this.restorationJson = const Value.absent(),
    required String childIdsJson,
    required DateTime discoveredAt,
    this.resolvedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : petId = Value(petId),
        namespace = Value(namespace),
        proofJson = Value(proofJson),
        childIdsJson = Value(childIdsJson),
        discoveredAt = Value(discoveredAt);
  static Insertable<RemotePetDeletionRow> custom({
    Expression<String>? petId,
    Expression<String>? namespace,
    Expression<String>? proofJson,
    Expression<String>? snapshotJson,
    Expression<String>? restorationJson,
    Expression<String>? childIdsJson,
    Expression<int>? discoveredAt,
    Expression<int>? resolvedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (petId != null) 'pet_id': petId,
      if (namespace != null) 'namespace': namespace,
      if (proofJson != null) 'proof_json': proofJson,
      if (snapshotJson != null) 'snapshot_json': snapshotJson,
      if (restorationJson != null) 'restoration_json': restorationJson,
      if (childIdsJson != null) 'child_ids_json': childIdsJson,
      if (discoveredAt != null) 'discovered_at': discoveredAt,
      if (resolvedAt != null) 'resolved_at': resolvedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RemotePetDeletionRowsCompanion copyWith(
      {Value<String>? petId,
      Value<String>? namespace,
      Value<String>? proofJson,
      Value<String?>? snapshotJson,
      Value<String?>? restorationJson,
      Value<String>? childIdsJson,
      Value<DateTime>? discoveredAt,
      Value<DateTime?>? resolvedAt,
      Value<int>? rowid}) {
    return RemotePetDeletionRowsCompanion(
      petId: petId ?? this.petId,
      namespace: namespace ?? this.namespace,
      proofJson: proofJson ?? this.proofJson,
      snapshotJson: snapshotJson ?? this.snapshotJson,
      restorationJson: restorationJson ?? this.restorationJson,
      childIdsJson: childIdsJson ?? this.childIdsJson,
      discoveredAt: discoveredAt ?? this.discoveredAt,
      resolvedAt: resolvedAt ?? this.resolvedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (petId.present) {
      map['pet_id'] = Variable<String>(petId.value);
    }
    if (namespace.present) {
      map['namespace'] = Variable<String>(namespace.value);
    }
    if (proofJson.present) {
      map['proof_json'] = Variable<String>(proofJson.value);
    }
    if (snapshotJson.present) {
      map['snapshot_json'] = Variable<String>(snapshotJson.value);
    }
    if (restorationJson.present) {
      map['restoration_json'] = Variable<String>(restorationJson.value);
    }
    if (childIdsJson.present) {
      map['child_ids_json'] = Variable<String>(childIdsJson.value);
    }
    if (discoveredAt.present) {
      map['discovered_at'] = Variable<int>($RemotePetDeletionRowsTable
          .$converterdiscoveredAt
          .toSql(discoveredAt.value));
    }
    if (resolvedAt.present) {
      map['resolved_at'] = Variable<int>($RemotePetDeletionRowsTable
          .$converterresolvedAtn
          .toSql(resolvedAt.value));
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RemotePetDeletionRowsCompanion(')
          ..write('petId: $petId, ')
          ..write('namespace: $namespace, ')
          ..write('proofJson: $proofJson, ')
          ..write('snapshotJson: $snapshotJson, ')
          ..write('restorationJson: $restorationJson, ')
          ..write('childIdsJson: $childIdsJson, ')
          ..write('discoveredAt: $discoveredAt, ')
          ..write('resolvedAt: $resolvedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $NativeMediaStatesTable extends NativeMediaStates
    with TableInfo<$NativeMediaStatesTable, NativeMediaState> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $NativeMediaStatesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(1));
  static const VerificationMeta _namespaceMeta =
      const VerificationMeta('namespace');
  @override
  late final GeneratedColumn<String> namespace = GeneratedColumn<String>(
      'namespace', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [id, namespace];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'native_media_states';
  @override
  VerificationContext validateIntegrity(Insertable<NativeMediaState> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('namespace')) {
      context.handle(_namespaceMeta,
          namespace.isAcceptableOrUnknown(data['namespace']!, _namespaceMeta));
    } else if (isInserting) {
      context.missing(_namespaceMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  NativeMediaState map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return NativeMediaState(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      namespace: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}namespace'])!,
    );
  }

  @override
  $NativeMediaStatesTable createAlias(String alias) {
    return $NativeMediaStatesTable(attachedDatabase, alias);
  }
}

class NativeMediaState extends DataClass
    implements Insertable<NativeMediaState> {
  final int id;
  final String namespace;
  const NativeMediaState({required this.id, required this.namespace});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['namespace'] = Variable<String>(namespace);
    return map;
  }

  NativeMediaStatesCompanion toCompanion(bool nullToAbsent) {
    return NativeMediaStatesCompanion(
      id: Value(id),
      namespace: Value(namespace),
    );
  }

  factory NativeMediaState.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return NativeMediaState(
      id: serializer.fromJson<int>(json['id']),
      namespace: serializer.fromJson<String>(json['namespace']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'namespace': serializer.toJson<String>(namespace),
    };
  }

  NativeMediaState copyWith({int? id, String? namespace}) => NativeMediaState(
        id: id ?? this.id,
        namespace: namespace ?? this.namespace,
      );
  NativeMediaState copyWithCompanion(NativeMediaStatesCompanion data) {
    return NativeMediaState(
      id: data.id.present ? data.id.value : this.id,
      namespace: data.namespace.present ? data.namespace.value : this.namespace,
    );
  }

  @override
  String toString() {
    return (StringBuffer('NativeMediaState(')
          ..write('id: $id, ')
          ..write('namespace: $namespace')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, namespace);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NativeMediaState &&
          other.id == this.id &&
          other.namespace == this.namespace);
}

class NativeMediaStatesCompanion extends UpdateCompanion<NativeMediaState> {
  final Value<int> id;
  final Value<String> namespace;
  const NativeMediaStatesCompanion({
    this.id = const Value.absent(),
    this.namespace = const Value.absent(),
  });
  NativeMediaStatesCompanion.insert({
    this.id = const Value.absent(),
    required String namespace,
  }) : namespace = Value(namespace);
  static Insertable<NativeMediaState> custom({
    Expression<int>? id,
    Expression<String>? namespace,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (namespace != null) 'namespace': namespace,
    });
  }

  NativeMediaStatesCompanion copyWith(
      {Value<int>? id, Value<String>? namespace}) {
    return NativeMediaStatesCompanion(
      id: id ?? this.id,
      namespace: namespace ?? this.namespace,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (namespace.present) {
      map['namespace'] = Variable<String>(namespace.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('NativeMediaStatesCompanion(')
          ..write('id: $id, ')
          ..write('namespace: $namespace')
          ..write(')'))
        .toString();
  }
}

class $NativeMediaRowsTable extends NativeMediaRows
    with TableInfo<$NativeMediaRowsTable, NativeMediaRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $NativeMediaRowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _namespaceMeta =
      const VerificationMeta('namespace');
  @override
  late final GeneratedColumn<String> namespace = GeneratedColumn<String>(
      'namespace', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _petIdMeta = const VerificationMeta('petId');
  @override
  late final GeneratedColumn<String> petId = GeneratedColumn<String>(
      'pet_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _originalNameMeta =
      const VerificationMeta('originalName');
  @override
  late final GeneratedColumn<String> originalName = GeneratedColumn<String>(
      'original_name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _extensionMeta =
      const VerificationMeta('extension');
  @override
  late final GeneratedColumn<String> extension = GeneratedColumn<String>(
      'extension', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _mediaTypeMeta =
      const VerificationMeta('mediaType');
  @override
  late final GeneratedColumn<String> mediaType = GeneratedColumn<String>(
      'media_type', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _mimeTypeMeta =
      const VerificationMeta('mimeType');
  @override
  late final GeneratedColumn<String> mimeType = GeneratedColumn<String>(
      'mime_type', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _sizeBytesMeta =
      const VerificationMeta('sizeBytes');
  @override
  late final GeneratedColumn<int> sizeBytes = GeneratedColumn<int>(
      'size_bytes', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _inputSha256Meta =
      const VerificationMeta('inputSha256');
  @override
  late final GeneratedColumn<String> inputSha256 = GeneratedColumn<String>(
      'input_sha256', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _uploadKeyMeta =
      const VerificationMeta('uploadKey');
  @override
  late final GeneratedColumn<String> uploadKey = GeneratedColumn<String>(
      'upload_key', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'));
  static const VerificationMeta _receiptJsonMeta =
      const VerificationMeta('receiptJson');
  @override
  late final GeneratedColumn<String> receiptJson = GeneratedColumn<String>(
      'receipt_json', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _remoteUrlMeta =
      const VerificationMeta('remoteUrl');
  @override
  late final GeneratedColumn<String> remoteUrl = GeneratedColumn<String>(
      'remote_url', aliasedName, true,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'));
  static const VerificationMeta _cachedSourceMeta =
      const VerificationMeta('cachedSource');
  @override
  late final GeneratedColumn<String> cachedSource = GeneratedColumn<String>(
      'cached_source', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _producerUseIdMeta =
      const VerificationMeta('producerUseId');
  @override
  late final GeneratedColumn<String> producerUseId = GeneratedColumn<String>(
      'producer_use_id', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> createdAt =
      GeneratedColumn<int>('created_at', aliasedName, false,
              type: DriftSqlType.int, requiredDuringInsert: true)
          .withConverter<DateTime>($NativeMediaRowsTable.$convertercreatedAt);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        namespace,
        petId,
        originalName,
        extension,
        mediaType,
        mimeType,
        sizeBytes,
        inputSha256,
        uploadKey,
        receiptJson,
        remoteUrl,
        cachedSource,
        producerUseId,
        createdAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'native_media_rows';
  @override
  VerificationContext validateIntegrity(Insertable<NativeMediaRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('namespace')) {
      context.handle(_namespaceMeta,
          namespace.isAcceptableOrUnknown(data['namespace']!, _namespaceMeta));
    } else if (isInserting) {
      context.missing(_namespaceMeta);
    }
    if (data.containsKey('pet_id')) {
      context.handle(
          _petIdMeta, petId.isAcceptableOrUnknown(data['pet_id']!, _petIdMeta));
    } else if (isInserting) {
      context.missing(_petIdMeta);
    }
    if (data.containsKey('original_name')) {
      context.handle(
          _originalNameMeta,
          originalName.isAcceptableOrUnknown(
              data['original_name']!, _originalNameMeta));
    } else if (isInserting) {
      context.missing(_originalNameMeta);
    }
    if (data.containsKey('extension')) {
      context.handle(_extensionMeta,
          extension.isAcceptableOrUnknown(data['extension']!, _extensionMeta));
    } else if (isInserting) {
      context.missing(_extensionMeta);
    }
    if (data.containsKey('media_type')) {
      context.handle(_mediaTypeMeta,
          mediaType.isAcceptableOrUnknown(data['media_type']!, _mediaTypeMeta));
    } else if (isInserting) {
      context.missing(_mediaTypeMeta);
    }
    if (data.containsKey('mime_type')) {
      context.handle(_mimeTypeMeta,
          mimeType.isAcceptableOrUnknown(data['mime_type']!, _mimeTypeMeta));
    } else if (isInserting) {
      context.missing(_mimeTypeMeta);
    }
    if (data.containsKey('size_bytes')) {
      context.handle(_sizeBytesMeta,
          sizeBytes.isAcceptableOrUnknown(data['size_bytes']!, _sizeBytesMeta));
    } else if (isInserting) {
      context.missing(_sizeBytesMeta);
    }
    if (data.containsKey('input_sha256')) {
      context.handle(
          _inputSha256Meta,
          inputSha256.isAcceptableOrUnknown(
              data['input_sha256']!, _inputSha256Meta));
    } else if (isInserting) {
      context.missing(_inputSha256Meta);
    }
    if (data.containsKey('upload_key')) {
      context.handle(_uploadKeyMeta,
          uploadKey.isAcceptableOrUnknown(data['upload_key']!, _uploadKeyMeta));
    } else if (isInserting) {
      context.missing(_uploadKeyMeta);
    }
    if (data.containsKey('receipt_json')) {
      context.handle(
          _receiptJsonMeta,
          receiptJson.isAcceptableOrUnknown(
              data['receipt_json']!, _receiptJsonMeta));
    }
    if (data.containsKey('remote_url')) {
      context.handle(_remoteUrlMeta,
          remoteUrl.isAcceptableOrUnknown(data['remote_url']!, _remoteUrlMeta));
    }
    if (data.containsKey('cached_source')) {
      context.handle(
          _cachedSourceMeta,
          cachedSource.isAcceptableOrUnknown(
              data['cached_source']!, _cachedSourceMeta));
    }
    if (data.containsKey('producer_use_id')) {
      context.handle(
          _producerUseIdMeta,
          producerUseId.isAcceptableOrUnknown(
              data['producer_use_id']!, _producerUseIdMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  NativeMediaRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return NativeMediaRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      namespace: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}namespace'])!,
      petId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}pet_id'])!,
      originalName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}original_name'])!,
      extension: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}extension'])!,
      mediaType: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}media_type'])!,
      mimeType: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}mime_type'])!,
      sizeBytes: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}size_bytes'])!,
      inputSha256: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}input_sha256'])!,
      uploadKey: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}upload_key'])!,
      receiptJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}receipt_json']),
      remoteUrl: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}remote_url']),
      cachedSource: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}cached_source']),
      producerUseId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}producer_use_id']),
      createdAt: $NativeMediaRowsTable.$convertercreatedAt.fromSql(
          attachedDatabase.typeMapping
              .read(DriftSqlType.int, data['${effectivePrefix}created_at'])!),
    );
  }

  @override
  $NativeMediaRowsTable createAlias(String alias) {
    return $NativeMediaRowsTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, int> $convertercreatedAt =
      const MicrosecondDateTimeConverter();
}

class NativeMediaRow extends DataClass implements Insertable<NativeMediaRow> {
  final String id;
  final String namespace;
  final String petId;
  final String originalName;
  final String extension;
  final String mediaType;
  final String mimeType;
  final int sizeBytes;
  final String inputSha256;
  final String uploadKey;
  final String? receiptJson;
  final String? remoteUrl;
  final String? cachedSource;
  final String? producerUseId;
  final DateTime createdAt;
  const NativeMediaRow(
      {required this.id,
      required this.namespace,
      required this.petId,
      required this.originalName,
      required this.extension,
      required this.mediaType,
      required this.mimeType,
      required this.sizeBytes,
      required this.inputSha256,
      required this.uploadKey,
      this.receiptJson,
      this.remoteUrl,
      this.cachedSource,
      this.producerUseId,
      required this.createdAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['namespace'] = Variable<String>(namespace);
    map['pet_id'] = Variable<String>(petId);
    map['original_name'] = Variable<String>(originalName);
    map['extension'] = Variable<String>(extension);
    map['media_type'] = Variable<String>(mediaType);
    map['mime_type'] = Variable<String>(mimeType);
    map['size_bytes'] = Variable<int>(sizeBytes);
    map['input_sha256'] = Variable<String>(inputSha256);
    map['upload_key'] = Variable<String>(uploadKey);
    if (!nullToAbsent || receiptJson != null) {
      map['receipt_json'] = Variable<String>(receiptJson);
    }
    if (!nullToAbsent || remoteUrl != null) {
      map['remote_url'] = Variable<String>(remoteUrl);
    }
    if (!nullToAbsent || cachedSource != null) {
      map['cached_source'] = Variable<String>(cachedSource);
    }
    if (!nullToAbsent || producerUseId != null) {
      map['producer_use_id'] = Variable<String>(producerUseId);
    }
    {
      map['created_at'] = Variable<int>(
          $NativeMediaRowsTable.$convertercreatedAt.toSql(createdAt));
    }
    return map;
  }

  NativeMediaRowsCompanion toCompanion(bool nullToAbsent) {
    return NativeMediaRowsCompanion(
      id: Value(id),
      namespace: Value(namespace),
      petId: Value(petId),
      originalName: Value(originalName),
      extension: Value(extension),
      mediaType: Value(mediaType),
      mimeType: Value(mimeType),
      sizeBytes: Value(sizeBytes),
      inputSha256: Value(inputSha256),
      uploadKey: Value(uploadKey),
      receiptJson: receiptJson == null && nullToAbsent
          ? const Value.absent()
          : Value(receiptJson),
      remoteUrl: remoteUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(remoteUrl),
      cachedSource: cachedSource == null && nullToAbsent
          ? const Value.absent()
          : Value(cachedSource),
      producerUseId: producerUseId == null && nullToAbsent
          ? const Value.absent()
          : Value(producerUseId),
      createdAt: Value(createdAt),
    );
  }

  factory NativeMediaRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return NativeMediaRow(
      id: serializer.fromJson<String>(json['id']),
      namespace: serializer.fromJson<String>(json['namespace']),
      petId: serializer.fromJson<String>(json['petId']),
      originalName: serializer.fromJson<String>(json['originalName']),
      extension: serializer.fromJson<String>(json['extension']),
      mediaType: serializer.fromJson<String>(json['mediaType']),
      mimeType: serializer.fromJson<String>(json['mimeType']),
      sizeBytes: serializer.fromJson<int>(json['sizeBytes']),
      inputSha256: serializer.fromJson<String>(json['inputSha256']),
      uploadKey: serializer.fromJson<String>(json['uploadKey']),
      receiptJson: serializer.fromJson<String?>(json['receiptJson']),
      remoteUrl: serializer.fromJson<String?>(json['remoteUrl']),
      cachedSource: serializer.fromJson<String?>(json['cachedSource']),
      producerUseId: serializer.fromJson<String?>(json['producerUseId']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'namespace': serializer.toJson<String>(namespace),
      'petId': serializer.toJson<String>(petId),
      'originalName': serializer.toJson<String>(originalName),
      'extension': serializer.toJson<String>(extension),
      'mediaType': serializer.toJson<String>(mediaType),
      'mimeType': serializer.toJson<String>(mimeType),
      'sizeBytes': serializer.toJson<int>(sizeBytes),
      'inputSha256': serializer.toJson<String>(inputSha256),
      'uploadKey': serializer.toJson<String>(uploadKey),
      'receiptJson': serializer.toJson<String?>(receiptJson),
      'remoteUrl': serializer.toJson<String?>(remoteUrl),
      'cachedSource': serializer.toJson<String?>(cachedSource),
      'producerUseId': serializer.toJson<String?>(producerUseId),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  NativeMediaRow copyWith(
          {String? id,
          String? namespace,
          String? petId,
          String? originalName,
          String? extension,
          String? mediaType,
          String? mimeType,
          int? sizeBytes,
          String? inputSha256,
          String? uploadKey,
          Value<String?> receiptJson = const Value.absent(),
          Value<String?> remoteUrl = const Value.absent(),
          Value<String?> cachedSource = const Value.absent(),
          Value<String?> producerUseId = const Value.absent(),
          DateTime? createdAt}) =>
      NativeMediaRow(
        id: id ?? this.id,
        namespace: namespace ?? this.namespace,
        petId: petId ?? this.petId,
        originalName: originalName ?? this.originalName,
        extension: extension ?? this.extension,
        mediaType: mediaType ?? this.mediaType,
        mimeType: mimeType ?? this.mimeType,
        sizeBytes: sizeBytes ?? this.sizeBytes,
        inputSha256: inputSha256 ?? this.inputSha256,
        uploadKey: uploadKey ?? this.uploadKey,
        receiptJson: receiptJson.present ? receiptJson.value : this.receiptJson,
        remoteUrl: remoteUrl.present ? remoteUrl.value : this.remoteUrl,
        cachedSource:
            cachedSource.present ? cachedSource.value : this.cachedSource,
        producerUseId:
            producerUseId.present ? producerUseId.value : this.producerUseId,
        createdAt: createdAt ?? this.createdAt,
      );
  NativeMediaRow copyWithCompanion(NativeMediaRowsCompanion data) {
    return NativeMediaRow(
      id: data.id.present ? data.id.value : this.id,
      namespace: data.namespace.present ? data.namespace.value : this.namespace,
      petId: data.petId.present ? data.petId.value : this.petId,
      originalName: data.originalName.present
          ? data.originalName.value
          : this.originalName,
      extension: data.extension.present ? data.extension.value : this.extension,
      mediaType: data.mediaType.present ? data.mediaType.value : this.mediaType,
      mimeType: data.mimeType.present ? data.mimeType.value : this.mimeType,
      sizeBytes: data.sizeBytes.present ? data.sizeBytes.value : this.sizeBytes,
      inputSha256:
          data.inputSha256.present ? data.inputSha256.value : this.inputSha256,
      uploadKey: data.uploadKey.present ? data.uploadKey.value : this.uploadKey,
      receiptJson:
          data.receiptJson.present ? data.receiptJson.value : this.receiptJson,
      remoteUrl: data.remoteUrl.present ? data.remoteUrl.value : this.remoteUrl,
      cachedSource: data.cachedSource.present
          ? data.cachedSource.value
          : this.cachedSource,
      producerUseId: data.producerUseId.present
          ? data.producerUseId.value
          : this.producerUseId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('NativeMediaRow(')
          ..write('id: $id, ')
          ..write('namespace: $namespace, ')
          ..write('petId: $petId, ')
          ..write('originalName: $originalName, ')
          ..write('extension: $extension, ')
          ..write('mediaType: $mediaType, ')
          ..write('mimeType: $mimeType, ')
          ..write('sizeBytes: $sizeBytes, ')
          ..write('inputSha256: $inputSha256, ')
          ..write('uploadKey: $uploadKey, ')
          ..write('receiptJson: $receiptJson, ')
          ..write('remoteUrl: $remoteUrl, ')
          ..write('cachedSource: $cachedSource, ')
          ..write('producerUseId: $producerUseId, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      namespace,
      petId,
      originalName,
      extension,
      mediaType,
      mimeType,
      sizeBytes,
      inputSha256,
      uploadKey,
      receiptJson,
      remoteUrl,
      cachedSource,
      producerUseId,
      createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NativeMediaRow &&
          other.id == this.id &&
          other.namespace == this.namespace &&
          other.petId == this.petId &&
          other.originalName == this.originalName &&
          other.extension == this.extension &&
          other.mediaType == this.mediaType &&
          other.mimeType == this.mimeType &&
          other.sizeBytes == this.sizeBytes &&
          other.inputSha256 == this.inputSha256 &&
          other.uploadKey == this.uploadKey &&
          other.receiptJson == this.receiptJson &&
          other.remoteUrl == this.remoteUrl &&
          other.cachedSource == this.cachedSource &&
          other.producerUseId == this.producerUseId &&
          other.createdAt == this.createdAt);
}

class NativeMediaRowsCompanion extends UpdateCompanion<NativeMediaRow> {
  final Value<String> id;
  final Value<String> namespace;
  final Value<String> petId;
  final Value<String> originalName;
  final Value<String> extension;
  final Value<String> mediaType;
  final Value<String> mimeType;
  final Value<int> sizeBytes;
  final Value<String> inputSha256;
  final Value<String> uploadKey;
  final Value<String?> receiptJson;
  final Value<String?> remoteUrl;
  final Value<String?> cachedSource;
  final Value<String?> producerUseId;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const NativeMediaRowsCompanion({
    this.id = const Value.absent(),
    this.namespace = const Value.absent(),
    this.petId = const Value.absent(),
    this.originalName = const Value.absent(),
    this.extension = const Value.absent(),
    this.mediaType = const Value.absent(),
    this.mimeType = const Value.absent(),
    this.sizeBytes = const Value.absent(),
    this.inputSha256 = const Value.absent(),
    this.uploadKey = const Value.absent(),
    this.receiptJson = const Value.absent(),
    this.remoteUrl = const Value.absent(),
    this.cachedSource = const Value.absent(),
    this.producerUseId = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  NativeMediaRowsCompanion.insert({
    required String id,
    required String namespace,
    required String petId,
    required String originalName,
    required String extension,
    required String mediaType,
    required String mimeType,
    required int sizeBytes,
    required String inputSha256,
    required String uploadKey,
    this.receiptJson = const Value.absent(),
    this.remoteUrl = const Value.absent(),
    this.cachedSource = const Value.absent(),
    this.producerUseId = const Value.absent(),
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        namespace = Value(namespace),
        petId = Value(petId),
        originalName = Value(originalName),
        extension = Value(extension),
        mediaType = Value(mediaType),
        mimeType = Value(mimeType),
        sizeBytes = Value(sizeBytes),
        inputSha256 = Value(inputSha256),
        uploadKey = Value(uploadKey),
        createdAt = Value(createdAt);
  static Insertable<NativeMediaRow> custom({
    Expression<String>? id,
    Expression<String>? namespace,
    Expression<String>? petId,
    Expression<String>? originalName,
    Expression<String>? extension,
    Expression<String>? mediaType,
    Expression<String>? mimeType,
    Expression<int>? sizeBytes,
    Expression<String>? inputSha256,
    Expression<String>? uploadKey,
    Expression<String>? receiptJson,
    Expression<String>? remoteUrl,
    Expression<String>? cachedSource,
    Expression<String>? producerUseId,
    Expression<int>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (namespace != null) 'namespace': namespace,
      if (petId != null) 'pet_id': petId,
      if (originalName != null) 'original_name': originalName,
      if (extension != null) 'extension': extension,
      if (mediaType != null) 'media_type': mediaType,
      if (mimeType != null) 'mime_type': mimeType,
      if (sizeBytes != null) 'size_bytes': sizeBytes,
      if (inputSha256 != null) 'input_sha256': inputSha256,
      if (uploadKey != null) 'upload_key': uploadKey,
      if (receiptJson != null) 'receipt_json': receiptJson,
      if (remoteUrl != null) 'remote_url': remoteUrl,
      if (cachedSource != null) 'cached_source': cachedSource,
      if (producerUseId != null) 'producer_use_id': producerUseId,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  NativeMediaRowsCompanion copyWith(
      {Value<String>? id,
      Value<String>? namespace,
      Value<String>? petId,
      Value<String>? originalName,
      Value<String>? extension,
      Value<String>? mediaType,
      Value<String>? mimeType,
      Value<int>? sizeBytes,
      Value<String>? inputSha256,
      Value<String>? uploadKey,
      Value<String?>? receiptJson,
      Value<String?>? remoteUrl,
      Value<String?>? cachedSource,
      Value<String?>? producerUseId,
      Value<DateTime>? createdAt,
      Value<int>? rowid}) {
    return NativeMediaRowsCompanion(
      id: id ?? this.id,
      namespace: namespace ?? this.namespace,
      petId: petId ?? this.petId,
      originalName: originalName ?? this.originalName,
      extension: extension ?? this.extension,
      mediaType: mediaType ?? this.mediaType,
      mimeType: mimeType ?? this.mimeType,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      inputSha256: inputSha256 ?? this.inputSha256,
      uploadKey: uploadKey ?? this.uploadKey,
      receiptJson: receiptJson ?? this.receiptJson,
      remoteUrl: remoteUrl ?? this.remoteUrl,
      cachedSource: cachedSource ?? this.cachedSource,
      producerUseId: producerUseId ?? this.producerUseId,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (namespace.present) {
      map['namespace'] = Variable<String>(namespace.value);
    }
    if (petId.present) {
      map['pet_id'] = Variable<String>(petId.value);
    }
    if (originalName.present) {
      map['original_name'] = Variable<String>(originalName.value);
    }
    if (extension.present) {
      map['extension'] = Variable<String>(extension.value);
    }
    if (mediaType.present) {
      map['media_type'] = Variable<String>(mediaType.value);
    }
    if (mimeType.present) {
      map['mime_type'] = Variable<String>(mimeType.value);
    }
    if (sizeBytes.present) {
      map['size_bytes'] = Variable<int>(sizeBytes.value);
    }
    if (inputSha256.present) {
      map['input_sha256'] = Variable<String>(inputSha256.value);
    }
    if (uploadKey.present) {
      map['upload_key'] = Variable<String>(uploadKey.value);
    }
    if (receiptJson.present) {
      map['receipt_json'] = Variable<String>(receiptJson.value);
    }
    if (remoteUrl.present) {
      map['remote_url'] = Variable<String>(remoteUrl.value);
    }
    if (cachedSource.present) {
      map['cached_source'] = Variable<String>(cachedSource.value);
    }
    if (producerUseId.present) {
      map['producer_use_id'] = Variable<String>(producerUseId.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(
          $NativeMediaRowsTable.$convertercreatedAt.toSql(createdAt.value));
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('NativeMediaRowsCompanion(')
          ..write('id: $id, ')
          ..write('namespace: $namespace, ')
          ..write('petId: $petId, ')
          ..write('originalName: $originalName, ')
          ..write('extension: $extension, ')
          ..write('mediaType: $mediaType, ')
          ..write('mimeType: $mimeType, ')
          ..write('sizeBytes: $sizeBytes, ')
          ..write('inputSha256: $inputSha256, ')
          ..write('uploadKey: $uploadKey, ')
          ..write('receiptJson: $receiptJson, ')
          ..write('remoteUrl: $remoteUrl, ')
          ..write('cachedSource: $cachedSource, ')
          ..write('producerUseId: $producerUseId, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $NativeMediaUseRowsTable extends NativeMediaUseRows
    with TableInfo<$NativeMediaUseRowsTable, NativeMediaUseRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $NativeMediaUseRowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _namespaceMeta =
      const VerificationMeta('namespace');
  @override
  late final GeneratedColumn<String> namespace = GeneratedColumn<String>(
      'namespace', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
      'kind', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _closedMeta = const VerificationMeta('closed');
  @override
  late final GeneratedColumn<bool> closed = GeneratedColumn<bool>(
      'closed', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("closed" IN (0, 1))'),
      defaultValue: const Constant(false));
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> createdAt =
      GeneratedColumn<int>('created_at', aliasedName, false,
              type: DriftSqlType.int, requiredDuringInsert: true)
          .withConverter<DateTime>(
              $NativeMediaUseRowsTable.$convertercreatedAt);
  @override
  List<GeneratedColumn> get $columns =>
      [id, namespace, kind, closed, createdAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'native_media_use_rows';
  @override
  VerificationContext validateIntegrity(Insertable<NativeMediaUseRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('namespace')) {
      context.handle(_namespaceMeta,
          namespace.isAcceptableOrUnknown(data['namespace']!, _namespaceMeta));
    } else if (isInserting) {
      context.missing(_namespaceMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
          _kindMeta, kind.isAcceptableOrUnknown(data['kind']!, _kindMeta));
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('closed')) {
      context.handle(_closedMeta,
          closed.isAcceptableOrUnknown(data['closed']!, _closedMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  NativeMediaUseRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return NativeMediaUseRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      namespace: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}namespace'])!,
      kind: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}kind'])!,
      closed: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}closed'])!,
      createdAt: $NativeMediaUseRowsTable.$convertercreatedAt.fromSql(
          attachedDatabase.typeMapping
              .read(DriftSqlType.int, data['${effectivePrefix}created_at'])!),
    );
  }

  @override
  $NativeMediaUseRowsTable createAlias(String alias) {
    return $NativeMediaUseRowsTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, int> $convertercreatedAt =
      const MicrosecondDateTimeConverter();
}

class NativeMediaUseRow extends DataClass
    implements Insertable<NativeMediaUseRow> {
  final String id;
  final String namespace;
  final String kind;
  final bool closed;
  final DateTime createdAt;
  const NativeMediaUseRow(
      {required this.id,
      required this.namespace,
      required this.kind,
      required this.closed,
      required this.createdAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['namespace'] = Variable<String>(namespace);
    map['kind'] = Variable<String>(kind);
    map['closed'] = Variable<bool>(closed);
    {
      map['created_at'] = Variable<int>(
          $NativeMediaUseRowsTable.$convertercreatedAt.toSql(createdAt));
    }
    return map;
  }

  NativeMediaUseRowsCompanion toCompanion(bool nullToAbsent) {
    return NativeMediaUseRowsCompanion(
      id: Value(id),
      namespace: Value(namespace),
      kind: Value(kind),
      closed: Value(closed),
      createdAt: Value(createdAt),
    );
  }

  factory NativeMediaUseRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return NativeMediaUseRow(
      id: serializer.fromJson<String>(json['id']),
      namespace: serializer.fromJson<String>(json['namespace']),
      kind: serializer.fromJson<String>(json['kind']),
      closed: serializer.fromJson<bool>(json['closed']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'namespace': serializer.toJson<String>(namespace),
      'kind': serializer.toJson<String>(kind),
      'closed': serializer.toJson<bool>(closed),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  NativeMediaUseRow copyWith(
          {String? id,
          String? namespace,
          String? kind,
          bool? closed,
          DateTime? createdAt}) =>
      NativeMediaUseRow(
        id: id ?? this.id,
        namespace: namespace ?? this.namespace,
        kind: kind ?? this.kind,
        closed: closed ?? this.closed,
        createdAt: createdAt ?? this.createdAt,
      );
  NativeMediaUseRow copyWithCompanion(NativeMediaUseRowsCompanion data) {
    return NativeMediaUseRow(
      id: data.id.present ? data.id.value : this.id,
      namespace: data.namespace.present ? data.namespace.value : this.namespace,
      kind: data.kind.present ? data.kind.value : this.kind,
      closed: data.closed.present ? data.closed.value : this.closed,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('NativeMediaUseRow(')
          ..write('id: $id, ')
          ..write('namespace: $namespace, ')
          ..write('kind: $kind, ')
          ..write('closed: $closed, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, namespace, kind, closed, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NativeMediaUseRow &&
          other.id == this.id &&
          other.namespace == this.namespace &&
          other.kind == this.kind &&
          other.closed == this.closed &&
          other.createdAt == this.createdAt);
}

class NativeMediaUseRowsCompanion extends UpdateCompanion<NativeMediaUseRow> {
  final Value<String> id;
  final Value<String> namespace;
  final Value<String> kind;
  final Value<bool> closed;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const NativeMediaUseRowsCompanion({
    this.id = const Value.absent(),
    this.namespace = const Value.absent(),
    this.kind = const Value.absent(),
    this.closed = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  NativeMediaUseRowsCompanion.insert({
    required String id,
    required String namespace,
    required String kind,
    this.closed = const Value.absent(),
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        namespace = Value(namespace),
        kind = Value(kind),
        createdAt = Value(createdAt);
  static Insertable<NativeMediaUseRow> custom({
    Expression<String>? id,
    Expression<String>? namespace,
    Expression<String>? kind,
    Expression<bool>? closed,
    Expression<int>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (namespace != null) 'namespace': namespace,
      if (kind != null) 'kind': kind,
      if (closed != null) 'closed': closed,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  NativeMediaUseRowsCompanion copyWith(
      {Value<String>? id,
      Value<String>? namespace,
      Value<String>? kind,
      Value<bool>? closed,
      Value<DateTime>? createdAt,
      Value<int>? rowid}) {
    return NativeMediaUseRowsCompanion(
      id: id ?? this.id,
      namespace: namespace ?? this.namespace,
      kind: kind ?? this.kind,
      closed: closed ?? this.closed,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (namespace.present) {
      map['namespace'] = Variable<String>(namespace.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (closed.present) {
      map['closed'] = Variable<bool>(closed.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(
          $NativeMediaUseRowsTable.$convertercreatedAt.toSql(createdAt.value));
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('NativeMediaUseRowsCompanion(')
          ..write('id: $id, ')
          ..write('namespace: $namespace, ')
          ..write('kind: $kind, ')
          ..write('closed: $closed, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $NativeMediaUseReferencesTable extends NativeMediaUseReferences
    with TableInfo<$NativeMediaUseReferencesTable, NativeMediaUseReference> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $NativeMediaUseReferencesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _useIdMeta = const VerificationMeta('useId');
  @override
  late final GeneratedColumn<String> useId = GeneratedColumn<String>(
      'use_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _mediaIdMeta =
      const VerificationMeta('mediaId');
  @override
  late final GeneratedColumn<String> mediaId = GeneratedColumn<String>(
      'media_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [useId, mediaId];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'native_media_use_references';
  @override
  VerificationContext validateIntegrity(
      Insertable<NativeMediaUseReference> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('use_id')) {
      context.handle(
          _useIdMeta, useId.isAcceptableOrUnknown(data['use_id']!, _useIdMeta));
    } else if (isInserting) {
      context.missing(_useIdMeta);
    }
    if (data.containsKey('media_id')) {
      context.handle(_mediaIdMeta,
          mediaId.isAcceptableOrUnknown(data['media_id']!, _mediaIdMeta));
    } else if (isInserting) {
      context.missing(_mediaIdMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {useId, mediaId};
  @override
  NativeMediaUseReference map(Map<String, dynamic> data,
      {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return NativeMediaUseReference(
      useId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}use_id'])!,
      mediaId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}media_id'])!,
    );
  }

  @override
  $NativeMediaUseReferencesTable createAlias(String alias) {
    return $NativeMediaUseReferencesTable(attachedDatabase, alias);
  }
}

class NativeMediaUseReference extends DataClass
    implements Insertable<NativeMediaUseReference> {
  final String useId;
  final String mediaId;
  const NativeMediaUseReference({required this.useId, required this.mediaId});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['use_id'] = Variable<String>(useId);
    map['media_id'] = Variable<String>(mediaId);
    return map;
  }

  NativeMediaUseReferencesCompanion toCompanion(bool nullToAbsent) {
    return NativeMediaUseReferencesCompanion(
      useId: Value(useId),
      mediaId: Value(mediaId),
    );
  }

  factory NativeMediaUseReference.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return NativeMediaUseReference(
      useId: serializer.fromJson<String>(json['useId']),
      mediaId: serializer.fromJson<String>(json['mediaId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'useId': serializer.toJson<String>(useId),
      'mediaId': serializer.toJson<String>(mediaId),
    };
  }

  NativeMediaUseReference copyWith({String? useId, String? mediaId}) =>
      NativeMediaUseReference(
        useId: useId ?? this.useId,
        mediaId: mediaId ?? this.mediaId,
      );
  NativeMediaUseReference copyWithCompanion(
      NativeMediaUseReferencesCompanion data) {
    return NativeMediaUseReference(
      useId: data.useId.present ? data.useId.value : this.useId,
      mediaId: data.mediaId.present ? data.mediaId.value : this.mediaId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('NativeMediaUseReference(')
          ..write('useId: $useId, ')
          ..write('mediaId: $mediaId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(useId, mediaId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NativeMediaUseReference &&
          other.useId == this.useId &&
          other.mediaId == this.mediaId);
}

class NativeMediaUseReferencesCompanion
    extends UpdateCompanion<NativeMediaUseReference> {
  final Value<String> useId;
  final Value<String> mediaId;
  final Value<int> rowid;
  const NativeMediaUseReferencesCompanion({
    this.useId = const Value.absent(),
    this.mediaId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  NativeMediaUseReferencesCompanion.insert({
    required String useId,
    required String mediaId,
    this.rowid = const Value.absent(),
  })  : useId = Value(useId),
        mediaId = Value(mediaId);
  static Insertable<NativeMediaUseReference> custom({
    Expression<String>? useId,
    Expression<String>? mediaId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (useId != null) 'use_id': useId,
      if (mediaId != null) 'media_id': mediaId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  NativeMediaUseReferencesCompanion copyWith(
      {Value<String>? useId, Value<String>? mediaId, Value<int>? rowid}) {
    return NativeMediaUseReferencesCompanion(
      useId: useId ?? this.useId,
      mediaId: mediaId ?? this.mediaId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (useId.present) {
      map['use_id'] = Variable<String>(useId.value);
    }
    if (mediaId.present) {
      map['media_id'] = Variable<String>(mediaId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('NativeMediaUseReferencesCompanion(')
          ..write('useId: $useId, ')
          ..write('mediaId: $mediaId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $NativeMediaRetirementRowsTable extends NativeMediaRetirementRows
    with TableInfo<$NativeMediaRetirementRowsTable, NativeMediaRetirementRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $NativeMediaRetirementRowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _mediaIdMeta =
      const VerificationMeta('mediaId');
  @override
  late final GeneratedColumn<String> mediaId = GeneratedColumn<String>(
      'media_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _namespaceMeta =
      const VerificationMeta('namespace');
  @override
  late final GeneratedColumn<String> namespace = GeneratedColumn<String>(
      'namespace', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _snapshotJsonMeta =
      const VerificationMeta('snapshotJson');
  @override
  late final GeneratedColumn<String> snapshotJson = GeneratedColumn<String>(
      'snapshot_json', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _phaseMeta = const VerificationMeta('phase');
  @override
  late final GeneratedColumn<String> phase = GeneratedColumn<String>(
      'phase', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns =>
      [mediaId, namespace, snapshotJson, phase];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'native_media_retirement_rows';
  @override
  VerificationContext validateIntegrity(
      Insertable<NativeMediaRetirementRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('media_id')) {
      context.handle(_mediaIdMeta,
          mediaId.isAcceptableOrUnknown(data['media_id']!, _mediaIdMeta));
    } else if (isInserting) {
      context.missing(_mediaIdMeta);
    }
    if (data.containsKey('namespace')) {
      context.handle(_namespaceMeta,
          namespace.isAcceptableOrUnknown(data['namespace']!, _namespaceMeta));
    } else if (isInserting) {
      context.missing(_namespaceMeta);
    }
    if (data.containsKey('snapshot_json')) {
      context.handle(
          _snapshotJsonMeta,
          snapshotJson.isAcceptableOrUnknown(
              data['snapshot_json']!, _snapshotJsonMeta));
    } else if (isInserting) {
      context.missing(_snapshotJsonMeta);
    }
    if (data.containsKey('phase')) {
      context.handle(
          _phaseMeta, phase.isAcceptableOrUnknown(data['phase']!, _phaseMeta));
    } else if (isInserting) {
      context.missing(_phaseMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {mediaId};
  @override
  NativeMediaRetirementRow map(Map<String, dynamic> data,
      {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return NativeMediaRetirementRow(
      mediaId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}media_id'])!,
      namespace: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}namespace'])!,
      snapshotJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}snapshot_json'])!,
      phase: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}phase'])!,
    );
  }

  @override
  $NativeMediaRetirementRowsTable createAlias(String alias) {
    return $NativeMediaRetirementRowsTable(attachedDatabase, alias);
  }
}

class NativeMediaRetirementRow extends DataClass
    implements Insertable<NativeMediaRetirementRow> {
  final String mediaId;
  final String namespace;
  final String snapshotJson;
  final String phase;
  const NativeMediaRetirementRow(
      {required this.mediaId,
      required this.namespace,
      required this.snapshotJson,
      required this.phase});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['media_id'] = Variable<String>(mediaId);
    map['namespace'] = Variable<String>(namespace);
    map['snapshot_json'] = Variable<String>(snapshotJson);
    map['phase'] = Variable<String>(phase);
    return map;
  }

  NativeMediaRetirementRowsCompanion toCompanion(bool nullToAbsent) {
    return NativeMediaRetirementRowsCompanion(
      mediaId: Value(mediaId),
      namespace: Value(namespace),
      snapshotJson: Value(snapshotJson),
      phase: Value(phase),
    );
  }

  factory NativeMediaRetirementRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return NativeMediaRetirementRow(
      mediaId: serializer.fromJson<String>(json['mediaId']),
      namespace: serializer.fromJson<String>(json['namespace']),
      snapshotJson: serializer.fromJson<String>(json['snapshotJson']),
      phase: serializer.fromJson<String>(json['phase']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'mediaId': serializer.toJson<String>(mediaId),
      'namespace': serializer.toJson<String>(namespace),
      'snapshotJson': serializer.toJson<String>(snapshotJson),
      'phase': serializer.toJson<String>(phase),
    };
  }

  NativeMediaRetirementRow copyWith(
          {String? mediaId,
          String? namespace,
          String? snapshotJson,
          String? phase}) =>
      NativeMediaRetirementRow(
        mediaId: mediaId ?? this.mediaId,
        namespace: namespace ?? this.namespace,
        snapshotJson: snapshotJson ?? this.snapshotJson,
        phase: phase ?? this.phase,
      );
  NativeMediaRetirementRow copyWithCompanion(
      NativeMediaRetirementRowsCompanion data) {
    return NativeMediaRetirementRow(
      mediaId: data.mediaId.present ? data.mediaId.value : this.mediaId,
      namespace: data.namespace.present ? data.namespace.value : this.namespace,
      snapshotJson: data.snapshotJson.present
          ? data.snapshotJson.value
          : this.snapshotJson,
      phase: data.phase.present ? data.phase.value : this.phase,
    );
  }

  @override
  String toString() {
    return (StringBuffer('NativeMediaRetirementRow(')
          ..write('mediaId: $mediaId, ')
          ..write('namespace: $namespace, ')
          ..write('snapshotJson: $snapshotJson, ')
          ..write('phase: $phase')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(mediaId, namespace, snapshotJson, phase);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NativeMediaRetirementRow &&
          other.mediaId == this.mediaId &&
          other.namespace == this.namespace &&
          other.snapshotJson == this.snapshotJson &&
          other.phase == this.phase);
}

class NativeMediaRetirementRowsCompanion
    extends UpdateCompanion<NativeMediaRetirementRow> {
  final Value<String> mediaId;
  final Value<String> namespace;
  final Value<String> snapshotJson;
  final Value<String> phase;
  final Value<int> rowid;
  const NativeMediaRetirementRowsCompanion({
    this.mediaId = const Value.absent(),
    this.namespace = const Value.absent(),
    this.snapshotJson = const Value.absent(),
    this.phase = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  NativeMediaRetirementRowsCompanion.insert({
    required String mediaId,
    required String namespace,
    required String snapshotJson,
    required String phase,
    this.rowid = const Value.absent(),
  })  : mediaId = Value(mediaId),
        namespace = Value(namespace),
        snapshotJson = Value(snapshotJson),
        phase = Value(phase);
  static Insertable<NativeMediaRetirementRow> custom({
    Expression<String>? mediaId,
    Expression<String>? namespace,
    Expression<String>? snapshotJson,
    Expression<String>? phase,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (mediaId != null) 'media_id': mediaId,
      if (namespace != null) 'namespace': namespace,
      if (snapshotJson != null) 'snapshot_json': snapshotJson,
      if (phase != null) 'phase': phase,
      if (rowid != null) 'rowid': rowid,
    });
  }

  NativeMediaRetirementRowsCompanion copyWith(
      {Value<String>? mediaId,
      Value<String>? namespace,
      Value<String>? snapshotJson,
      Value<String>? phase,
      Value<int>? rowid}) {
    return NativeMediaRetirementRowsCompanion(
      mediaId: mediaId ?? this.mediaId,
      namespace: namespace ?? this.namespace,
      snapshotJson: snapshotJson ?? this.snapshotJson,
      phase: phase ?? this.phase,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (mediaId.present) {
      map['media_id'] = Variable<String>(mediaId.value);
    }
    if (namespace.present) {
      map['namespace'] = Variable<String>(namespace.value);
    }
    if (snapshotJson.present) {
      map['snapshot_json'] = Variable<String>(snapshotJson.value);
    }
    if (phase.present) {
      map['phase'] = Variable<String>(phase.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('NativeMediaRetirementRowsCompanion(')
          ..write('mediaId: $mediaId, ')
          ..write('namespace: $namespace, ')
          ..write('snapshotJson: $snapshotJson, ')
          ..write('phase: $phase, ')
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
  late final $ExpenseRowsTable expenseRows = $ExpenseRowsTable(this);
  late final $EventRowsTable eventRows = $EventRowsTable(this);
  late final $PhotoRowsTable photoRows = $PhotoRowsTable(this);
  late final $UserTagRowsTable userTagRows = $UserTagRowsTable(this);
  late final $SyncOutboxRowsTable syncOutboxRows = $SyncOutboxRowsTable(this);
  late final $SyncOutboxStatesTable syncOutboxStates =
      $SyncOutboxStatesTable(this);
  late final $AccountSettingsRowsTable accountSettingsRows =
      $AccountSettingsRowsTable(this);
  late final $PetDeletionRowsTable petDeletionRows =
      $PetDeletionRowsTable(this);
  late final $RemotePetDeletionRowsTable remotePetDeletionRows =
      $RemotePetDeletionRowsTable(this);
  late final $NativeMediaStatesTable nativeMediaStates =
      $NativeMediaStatesTable(this);
  late final $NativeMediaRowsTable nativeMediaRows =
      $NativeMediaRowsTable(this);
  late final $NativeMediaUseRowsTable nativeMediaUseRows =
      $NativeMediaUseRowsTable(this);
  late final $NativeMediaUseReferencesTable nativeMediaUseReferences =
      $NativeMediaUseReferencesTable(this);
  late final $NativeMediaRetirementRowsTable nativeMediaRetirementRows =
      $NativeMediaRetirementRowsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
        petRows,
        weightRows,
        expenseRows,
        eventRows,
        photoRows,
        userTagRows,
        syncOutboxRows,
        syncOutboxStates,
        accountSettingsRows,
        petDeletionRows,
        remotePetDeletionRows,
        nativeMediaStates,
        nativeMediaRows,
        nativeMediaUseRows,
        nativeMediaUseReferences,
        nativeMediaRetirementRows
      ];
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
  Value<double?> acquisitionPrice,
  Value<String> profileFieldOrderJson,
  Value<String> hiddenProfileFieldsJson,
  Value<String> customProfileFieldsJson,
  Value<String?> bandNumber,
  Value<String?> birthplace,
  Value<String?> breeder,
  Value<String?> avatarUrl,
  Value<String?> coverUrl,
  Value<String?> notes,
  Value<String> personalityTagsJson,
  Value<String> habitTagsJson,
  Value<bool?> neutered,
  Value<String?> allergies,
  Value<String?> medicalHistory,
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
  Value<double?> acquisitionPrice,
  Value<String> profileFieldOrderJson,
  Value<String> hiddenProfileFieldsJson,
  Value<String> customProfileFieldsJson,
  Value<String?> bandNumber,
  Value<String?> birthplace,
  Value<String?> breeder,
  Value<String?> avatarUrl,
  Value<String?> coverUrl,
  Value<String?> notes,
  Value<String> personalityTagsJson,
  Value<String> habitTagsJson,
  Value<bool?> neutered,
  Value<String?> allergies,
  Value<String?> medicalHistory,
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

  ColumnFilters<double> get acquisitionPrice => $composableBuilder(
      column: $table.acquisitionPrice,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get profileFieldOrderJson => $composableBuilder(
      column: $table.profileFieldOrderJson,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get hiddenProfileFieldsJson => $composableBuilder(
      column: $table.hiddenProfileFieldsJson,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get customProfileFieldsJson => $composableBuilder(
      column: $table.customProfileFieldsJson,
      builder: (column) => ColumnFilters(column));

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

  ColumnFilters<String> get personalityTagsJson => $composableBuilder(
      column: $table.personalityTagsJson,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get habitTagsJson => $composableBuilder(
      column: $table.habitTagsJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get neutered => $composableBuilder(
      column: $table.neutered, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get allergies => $composableBuilder(
      column: $table.allergies, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get medicalHistory => $composableBuilder(
      column: $table.medicalHistory,
      builder: (column) => ColumnFilters(column));

  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get createdAt =>
      $composableBuilder(
          column: $table.createdAt,
          builder: (column) => ColumnWithTypeConverterFilters(column));

  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get updatedAt =>
      $composableBuilder(
          column: $table.updatedAt,
          builder: (column) => ColumnWithTypeConverterFilters(column));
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

  ColumnOrderings<double> get acquisitionPrice => $composableBuilder(
      column: $table.acquisitionPrice,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get profileFieldOrderJson => $composableBuilder(
      column: $table.profileFieldOrderJson,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get hiddenProfileFieldsJson => $composableBuilder(
      column: $table.hiddenProfileFieldsJson,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get customProfileFieldsJson => $composableBuilder(
      column: $table.customProfileFieldsJson,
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

  ColumnOrderings<String> get personalityTagsJson => $composableBuilder(
      column: $table.personalityTagsJson,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get habitTagsJson => $composableBuilder(
      column: $table.habitTagsJson,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get neutered => $composableBuilder(
      column: $table.neutered, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get allergies => $composableBuilder(
      column: $table.allergies, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get medicalHistory => $composableBuilder(
      column: $table.medicalHistory,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get updatedAt => $composableBuilder(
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

  GeneratedColumn<double> get acquisitionPrice => $composableBuilder(
      column: $table.acquisitionPrice, builder: (column) => column);

  GeneratedColumn<String> get profileFieldOrderJson => $composableBuilder(
      column: $table.profileFieldOrderJson, builder: (column) => column);

  GeneratedColumn<String> get hiddenProfileFieldsJson => $composableBuilder(
      column: $table.hiddenProfileFieldsJson, builder: (column) => column);

  GeneratedColumn<String> get customProfileFieldsJson => $composableBuilder(
      column: $table.customProfileFieldsJson, builder: (column) => column);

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

  GeneratedColumn<String> get personalityTagsJson => $composableBuilder(
      column: $table.personalityTagsJson, builder: (column) => column);

  GeneratedColumn<String> get habitTagsJson => $composableBuilder(
      column: $table.habitTagsJson, builder: (column) => column);

  GeneratedColumn<bool> get neutered =>
      $composableBuilder(column: $table.neutered, builder: (column) => column);

  GeneratedColumn<String> get allergies =>
      $composableBuilder(column: $table.allergies, builder: (column) => column);

  GeneratedColumn<String> get medicalHistory => $composableBuilder(
      column: $table.medicalHistory, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, int> get updatedAt =>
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
            Value<double?> acquisitionPrice = const Value.absent(),
            Value<String> profileFieldOrderJson = const Value.absent(),
            Value<String> hiddenProfileFieldsJson = const Value.absent(),
            Value<String> customProfileFieldsJson = const Value.absent(),
            Value<String?> bandNumber = const Value.absent(),
            Value<String?> birthplace = const Value.absent(),
            Value<String?> breeder = const Value.absent(),
            Value<String?> avatarUrl = const Value.absent(),
            Value<String?> coverUrl = const Value.absent(),
            Value<String?> notes = const Value.absent(),
            Value<String> personalityTagsJson = const Value.absent(),
            Value<String> habitTagsJson = const Value.absent(),
            Value<bool?> neutered = const Value.absent(),
            Value<String?> allergies = const Value.absent(),
            Value<String?> medicalHistory = const Value.absent(),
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
            acquisitionPrice: acquisitionPrice,
            profileFieldOrderJson: profileFieldOrderJson,
            hiddenProfileFieldsJson: hiddenProfileFieldsJson,
            customProfileFieldsJson: customProfileFieldsJson,
            bandNumber: bandNumber,
            birthplace: birthplace,
            breeder: breeder,
            avatarUrl: avatarUrl,
            coverUrl: coverUrl,
            notes: notes,
            personalityTagsJson: personalityTagsJson,
            habitTagsJson: habitTagsJson,
            neutered: neutered,
            allergies: allergies,
            medicalHistory: medicalHistory,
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
            Value<double?> acquisitionPrice = const Value.absent(),
            Value<String> profileFieldOrderJson = const Value.absent(),
            Value<String> hiddenProfileFieldsJson = const Value.absent(),
            Value<String> customProfileFieldsJson = const Value.absent(),
            Value<String?> bandNumber = const Value.absent(),
            Value<String?> birthplace = const Value.absent(),
            Value<String?> breeder = const Value.absent(),
            Value<String?> avatarUrl = const Value.absent(),
            Value<String?> coverUrl = const Value.absent(),
            Value<String?> notes = const Value.absent(),
            Value<String> personalityTagsJson = const Value.absent(),
            Value<String> habitTagsJson = const Value.absent(),
            Value<bool?> neutered = const Value.absent(),
            Value<String?> allergies = const Value.absent(),
            Value<String?> medicalHistory = const Value.absent(),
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
            acquisitionPrice: acquisitionPrice,
            profileFieldOrderJson: profileFieldOrderJson,
            hiddenProfileFieldsJson: hiddenProfileFieldsJson,
            customProfileFieldsJson: customProfileFieldsJson,
            bandNumber: bandNumber,
            birthplace: birthplace,
            breeder: breeder,
            avatarUrl: avatarUrl,
            coverUrl: coverUrl,
            notes: notes,
            personalityTagsJson: personalityTagsJson,
            habitTagsJson: habitTagsJson,
            neutered: neutered,
            allergies: allergies,
            medicalHistory: medicalHistory,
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

  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get createdAt =>
      $composableBuilder(
          column: $table.createdAt,
          builder: (column) => ColumnWithTypeConverterFilters(column));

  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get updatedAt =>
      $composableBuilder(
          column: $table.updatedAt,
          builder: (column) => ColumnWithTypeConverterFilters(column));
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

  ColumnOrderings<int> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get updatedAt => $composableBuilder(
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

  GeneratedColumnWithTypeConverter<DateTime, int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, int> get updatedAt =>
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
typedef $$ExpenseRowsTableCreateCompanionBuilder = ExpenseRowsCompanion
    Function({
  required String id,
  required String petId,
  required double amount,
  required String category,
  required String date,
  Value<String?> notes,
  Value<String?> imagesJson,
  required DateTime createdAt,
  required DateTime updatedAt,
  Value<int> rowid,
});
typedef $$ExpenseRowsTableUpdateCompanionBuilder = ExpenseRowsCompanion
    Function({
  Value<String> id,
  Value<String> petId,
  Value<double> amount,
  Value<String> category,
  Value<String> date,
  Value<String?> notes,
  Value<String?> imagesJson,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$ExpenseRowsTableFilterComposer
    extends Composer<_$AppDatabase, $ExpenseRowsTable> {
  $$ExpenseRowsTableFilterComposer({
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

  ColumnFilters<double> get amount => $composableBuilder(
      column: $table.amount, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get category => $composableBuilder(
      column: $table.category, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get date => $composableBuilder(
      column: $table.date, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get notes => $composableBuilder(
      column: $table.notes, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get imagesJson => $composableBuilder(
      column: $table.imagesJson, builder: (column) => ColumnFilters(column));

  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get createdAt =>
      $composableBuilder(
          column: $table.createdAt,
          builder: (column) => ColumnWithTypeConverterFilters(column));

  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get updatedAt =>
      $composableBuilder(
          column: $table.updatedAt,
          builder: (column) => ColumnWithTypeConverterFilters(column));
}

class $$ExpenseRowsTableOrderingComposer
    extends Composer<_$AppDatabase, $ExpenseRowsTable> {
  $$ExpenseRowsTableOrderingComposer({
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

  ColumnOrderings<double> get amount => $composableBuilder(
      column: $table.amount, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get category => $composableBuilder(
      column: $table.category, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get date => $composableBuilder(
      column: $table.date, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get notes => $composableBuilder(
      column: $table.notes, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get imagesJson => $composableBuilder(
      column: $table.imagesJson, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));
}

class $$ExpenseRowsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ExpenseRowsTable> {
  $$ExpenseRowsTableAnnotationComposer({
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

  GeneratedColumn<double> get amount =>
      $composableBuilder(column: $table.amount, builder: (column) => column);

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<String> get date =>
      $composableBuilder(column: $table.date, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<String> get imagesJson => $composableBuilder(
      column: $table.imagesJson, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$ExpenseRowsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $ExpenseRowsTable,
    ExpenseRow,
    $$ExpenseRowsTableFilterComposer,
    $$ExpenseRowsTableOrderingComposer,
    $$ExpenseRowsTableAnnotationComposer,
    $$ExpenseRowsTableCreateCompanionBuilder,
    $$ExpenseRowsTableUpdateCompanionBuilder,
    (ExpenseRow, BaseReferences<_$AppDatabase, $ExpenseRowsTable, ExpenseRow>),
    ExpenseRow,
    PrefetchHooks Function()> {
  $$ExpenseRowsTableTableManager(_$AppDatabase db, $ExpenseRowsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ExpenseRowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ExpenseRowsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ExpenseRowsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> petId = const Value.absent(),
            Value<double> amount = const Value.absent(),
            Value<String> category = const Value.absent(),
            Value<String> date = const Value.absent(),
            Value<String?> notes = const Value.absent(),
            Value<String?> imagesJson = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              ExpenseRowsCompanion(
            id: id,
            petId: petId,
            amount: amount,
            category: category,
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
            required double amount,
            required String category,
            required String date,
            Value<String?> notes = const Value.absent(),
            Value<String?> imagesJson = const Value.absent(),
            required DateTime createdAt,
            required DateTime updatedAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              ExpenseRowsCompanion.insert(
            id: id,
            petId: petId,
            amount: amount,
            category: category,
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

typedef $$ExpenseRowsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $ExpenseRowsTable,
    ExpenseRow,
    $$ExpenseRowsTableFilterComposer,
    $$ExpenseRowsTableOrderingComposer,
    $$ExpenseRowsTableAnnotationComposer,
    $$ExpenseRowsTableCreateCompanionBuilder,
    $$ExpenseRowsTableUpdateCompanionBuilder,
    (ExpenseRow, BaseReferences<_$AppDatabase, $ExpenseRowsTable, ExpenseRow>),
    ExpenseRow,
    PrefetchHooks Function()>;
typedef $$EventRowsTableCreateCompanionBuilder = EventRowsCompanion Function({
  required String id,
  required String petId,
  required String recordType,
  required String description,
  required String date,
  Value<String?> notes,
  Value<String?> imagesJson,
  Value<String?> metadataJson,
  Value<String?> tagIdsJson,
  Value<String> eventCategory,
  Value<String> recurrenceType,
  Value<int> recurrenceInterval,
  Value<String?> reminderTime,
  Value<int> totalCheckins,
  Value<int> missedCount,
  Value<int> streak,
  Value<String?> lastCheckinDate,
  Value<String?> parentTaskId,
  Value<String?> checkinDate,
  Value<String?> nextDueDate,
  required DateTime createdAt,
  required DateTime updatedAt,
  Value<int> rowid,
});
typedef $$EventRowsTableUpdateCompanionBuilder = EventRowsCompanion Function({
  Value<String> id,
  Value<String> petId,
  Value<String> recordType,
  Value<String> description,
  Value<String> date,
  Value<String?> notes,
  Value<String?> imagesJson,
  Value<String?> metadataJson,
  Value<String?> tagIdsJson,
  Value<String> eventCategory,
  Value<String> recurrenceType,
  Value<int> recurrenceInterval,
  Value<String?> reminderTime,
  Value<int> totalCheckins,
  Value<int> missedCount,
  Value<int> streak,
  Value<String?> lastCheckinDate,
  Value<String?> parentTaskId,
  Value<String?> checkinDate,
  Value<String?> nextDueDate,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$EventRowsTableFilterComposer
    extends Composer<_$AppDatabase, $EventRowsTable> {
  $$EventRowsTableFilterComposer({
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

  ColumnFilters<String> get recordType => $composableBuilder(
      column: $table.recordType, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get description => $composableBuilder(
      column: $table.description, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get date => $composableBuilder(
      column: $table.date, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get notes => $composableBuilder(
      column: $table.notes, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get imagesJson => $composableBuilder(
      column: $table.imagesJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get metadataJson => $composableBuilder(
      column: $table.metadataJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get tagIdsJson => $composableBuilder(
      column: $table.tagIdsJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get eventCategory => $composableBuilder(
      column: $table.eventCategory, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get recurrenceType => $composableBuilder(
      column: $table.recurrenceType,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get recurrenceInterval => $composableBuilder(
      column: $table.recurrenceInterval,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get reminderTime => $composableBuilder(
      column: $table.reminderTime, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get totalCheckins => $composableBuilder(
      column: $table.totalCheckins, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get missedCount => $composableBuilder(
      column: $table.missedCount, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get streak => $composableBuilder(
      column: $table.streak, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get lastCheckinDate => $composableBuilder(
      column: $table.lastCheckinDate,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get parentTaskId => $composableBuilder(
      column: $table.parentTaskId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get checkinDate => $composableBuilder(
      column: $table.checkinDate, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get nextDueDate => $composableBuilder(
      column: $table.nextDueDate, builder: (column) => ColumnFilters(column));

  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get createdAt =>
      $composableBuilder(
          column: $table.createdAt,
          builder: (column) => ColumnWithTypeConverterFilters(column));

  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get updatedAt =>
      $composableBuilder(
          column: $table.updatedAt,
          builder: (column) => ColumnWithTypeConverterFilters(column));
}

class $$EventRowsTableOrderingComposer
    extends Composer<_$AppDatabase, $EventRowsTable> {
  $$EventRowsTableOrderingComposer({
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

  ColumnOrderings<String> get recordType => $composableBuilder(
      column: $table.recordType, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get description => $composableBuilder(
      column: $table.description, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get date => $composableBuilder(
      column: $table.date, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get notes => $composableBuilder(
      column: $table.notes, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get imagesJson => $composableBuilder(
      column: $table.imagesJson, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get metadataJson => $composableBuilder(
      column: $table.metadataJson,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get tagIdsJson => $composableBuilder(
      column: $table.tagIdsJson, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get eventCategory => $composableBuilder(
      column: $table.eventCategory,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get recurrenceType => $composableBuilder(
      column: $table.recurrenceType,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get recurrenceInterval => $composableBuilder(
      column: $table.recurrenceInterval,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get reminderTime => $composableBuilder(
      column: $table.reminderTime,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get totalCheckins => $composableBuilder(
      column: $table.totalCheckins,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get missedCount => $composableBuilder(
      column: $table.missedCount, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get streak => $composableBuilder(
      column: $table.streak, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get lastCheckinDate => $composableBuilder(
      column: $table.lastCheckinDate,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get parentTaskId => $composableBuilder(
      column: $table.parentTaskId,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get checkinDate => $composableBuilder(
      column: $table.checkinDate, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get nextDueDate => $composableBuilder(
      column: $table.nextDueDate, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));
}

class $$EventRowsTableAnnotationComposer
    extends Composer<_$AppDatabase, $EventRowsTable> {
  $$EventRowsTableAnnotationComposer({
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

  GeneratedColumn<String> get recordType => $composableBuilder(
      column: $table.recordType, builder: (column) => column);

  GeneratedColumn<String> get description => $composableBuilder(
      column: $table.description, builder: (column) => column);

  GeneratedColumn<String> get date =>
      $composableBuilder(column: $table.date, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<String> get imagesJson => $composableBuilder(
      column: $table.imagesJson, builder: (column) => column);

  GeneratedColumn<String> get metadataJson => $composableBuilder(
      column: $table.metadataJson, builder: (column) => column);

  GeneratedColumn<String> get tagIdsJson => $composableBuilder(
      column: $table.tagIdsJson, builder: (column) => column);

  GeneratedColumn<String> get eventCategory => $composableBuilder(
      column: $table.eventCategory, builder: (column) => column);

  GeneratedColumn<String> get recurrenceType => $composableBuilder(
      column: $table.recurrenceType, builder: (column) => column);

  GeneratedColumn<int> get recurrenceInterval => $composableBuilder(
      column: $table.recurrenceInterval, builder: (column) => column);

  GeneratedColumn<String> get reminderTime => $composableBuilder(
      column: $table.reminderTime, builder: (column) => column);

  GeneratedColumn<int> get totalCheckins => $composableBuilder(
      column: $table.totalCheckins, builder: (column) => column);

  GeneratedColumn<int> get missedCount => $composableBuilder(
      column: $table.missedCount, builder: (column) => column);

  GeneratedColumn<int> get streak =>
      $composableBuilder(column: $table.streak, builder: (column) => column);

  GeneratedColumn<String> get lastCheckinDate => $composableBuilder(
      column: $table.lastCheckinDate, builder: (column) => column);

  GeneratedColumn<String> get parentTaskId => $composableBuilder(
      column: $table.parentTaskId, builder: (column) => column);

  GeneratedColumn<String> get checkinDate => $composableBuilder(
      column: $table.checkinDate, builder: (column) => column);

  GeneratedColumn<String> get nextDueDate => $composableBuilder(
      column: $table.nextDueDate, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$EventRowsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $EventRowsTable,
    EventRow,
    $$EventRowsTableFilterComposer,
    $$EventRowsTableOrderingComposer,
    $$EventRowsTableAnnotationComposer,
    $$EventRowsTableCreateCompanionBuilder,
    $$EventRowsTableUpdateCompanionBuilder,
    (EventRow, BaseReferences<_$AppDatabase, $EventRowsTable, EventRow>),
    EventRow,
    PrefetchHooks Function()> {
  $$EventRowsTableTableManager(_$AppDatabase db, $EventRowsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$EventRowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$EventRowsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$EventRowsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> petId = const Value.absent(),
            Value<String> recordType = const Value.absent(),
            Value<String> description = const Value.absent(),
            Value<String> date = const Value.absent(),
            Value<String?> notes = const Value.absent(),
            Value<String?> imagesJson = const Value.absent(),
            Value<String?> metadataJson = const Value.absent(),
            Value<String?> tagIdsJson = const Value.absent(),
            Value<String> eventCategory = const Value.absent(),
            Value<String> recurrenceType = const Value.absent(),
            Value<int> recurrenceInterval = const Value.absent(),
            Value<String?> reminderTime = const Value.absent(),
            Value<int> totalCheckins = const Value.absent(),
            Value<int> missedCount = const Value.absent(),
            Value<int> streak = const Value.absent(),
            Value<String?> lastCheckinDate = const Value.absent(),
            Value<String?> parentTaskId = const Value.absent(),
            Value<String?> checkinDate = const Value.absent(),
            Value<String?> nextDueDate = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              EventRowsCompanion(
            id: id,
            petId: petId,
            recordType: recordType,
            description: description,
            date: date,
            notes: notes,
            imagesJson: imagesJson,
            metadataJson: metadataJson,
            tagIdsJson: tagIdsJson,
            eventCategory: eventCategory,
            recurrenceType: recurrenceType,
            recurrenceInterval: recurrenceInterval,
            reminderTime: reminderTime,
            totalCheckins: totalCheckins,
            missedCount: missedCount,
            streak: streak,
            lastCheckinDate: lastCheckinDate,
            parentTaskId: parentTaskId,
            checkinDate: checkinDate,
            nextDueDate: nextDueDate,
            createdAt: createdAt,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String petId,
            required String recordType,
            required String description,
            required String date,
            Value<String?> notes = const Value.absent(),
            Value<String?> imagesJson = const Value.absent(),
            Value<String?> metadataJson = const Value.absent(),
            Value<String?> tagIdsJson = const Value.absent(),
            Value<String> eventCategory = const Value.absent(),
            Value<String> recurrenceType = const Value.absent(),
            Value<int> recurrenceInterval = const Value.absent(),
            Value<String?> reminderTime = const Value.absent(),
            Value<int> totalCheckins = const Value.absent(),
            Value<int> missedCount = const Value.absent(),
            Value<int> streak = const Value.absent(),
            Value<String?> lastCheckinDate = const Value.absent(),
            Value<String?> parentTaskId = const Value.absent(),
            Value<String?> checkinDate = const Value.absent(),
            Value<String?> nextDueDate = const Value.absent(),
            required DateTime createdAt,
            required DateTime updatedAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              EventRowsCompanion.insert(
            id: id,
            petId: petId,
            recordType: recordType,
            description: description,
            date: date,
            notes: notes,
            imagesJson: imagesJson,
            metadataJson: metadataJson,
            tagIdsJson: tagIdsJson,
            eventCategory: eventCategory,
            recurrenceType: recurrenceType,
            recurrenceInterval: recurrenceInterval,
            reminderTime: reminderTime,
            totalCheckins: totalCheckins,
            missedCount: missedCount,
            streak: streak,
            lastCheckinDate: lastCheckinDate,
            parentTaskId: parentTaskId,
            checkinDate: checkinDate,
            nextDueDate: nextDueDate,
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

typedef $$EventRowsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $EventRowsTable,
    EventRow,
    $$EventRowsTableFilterComposer,
    $$EventRowsTableOrderingComposer,
    $$EventRowsTableAnnotationComposer,
    $$EventRowsTableCreateCompanionBuilder,
    $$EventRowsTableUpdateCompanionBuilder,
    (EventRow, BaseReferences<_$AppDatabase, $EventRowsTable, EventRow>),
    EventRow,
    PrefetchHooks Function()>;
typedef $$PhotoRowsTableCreateCompanionBuilder = PhotoRowsCompanion Function({
  required String id,
  required String petId,
  required String name,
  required String url,
  Value<String> type,
  Value<String> source,
  Value<String?> recordId,
  Value<String?> recordType,
  Value<String?> category,
  Value<String?> tagsJson,
  Value<String?> mimeType,
  Value<int?> sizeBytes,
  Value<int?> durationSeconds,
  Value<String?> storageKey,
  Value<String?> metadataJson,
  Value<bool> isFavorite,
  Value<String?> takenAt,
  required DateTime createdAt,
  Value<int> rowid,
});
typedef $$PhotoRowsTableUpdateCompanionBuilder = PhotoRowsCompanion Function({
  Value<String> id,
  Value<String> petId,
  Value<String> name,
  Value<String> url,
  Value<String> type,
  Value<String> source,
  Value<String?> recordId,
  Value<String?> recordType,
  Value<String?> category,
  Value<String?> tagsJson,
  Value<String?> mimeType,
  Value<int?> sizeBytes,
  Value<int?> durationSeconds,
  Value<String?> storageKey,
  Value<String?> metadataJson,
  Value<bool> isFavorite,
  Value<String?> takenAt,
  Value<DateTime> createdAt,
  Value<int> rowid,
});

class $$PhotoRowsTableFilterComposer
    extends Composer<_$AppDatabase, $PhotoRowsTable> {
  $$PhotoRowsTableFilterComposer({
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

  ColumnFilters<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get url => $composableBuilder(
      column: $table.url, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get type => $composableBuilder(
      column: $table.type, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get source => $composableBuilder(
      column: $table.source, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get recordId => $composableBuilder(
      column: $table.recordId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get recordType => $composableBuilder(
      column: $table.recordType, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get category => $composableBuilder(
      column: $table.category, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get tagsJson => $composableBuilder(
      column: $table.tagsJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get mimeType => $composableBuilder(
      column: $table.mimeType, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get sizeBytes => $composableBuilder(
      column: $table.sizeBytes, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get durationSeconds => $composableBuilder(
      column: $table.durationSeconds,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get storageKey => $composableBuilder(
      column: $table.storageKey, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get metadataJson => $composableBuilder(
      column: $table.metadataJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isFavorite => $composableBuilder(
      column: $table.isFavorite, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get takenAt => $composableBuilder(
      column: $table.takenAt, builder: (column) => ColumnFilters(column));

  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get createdAt =>
      $composableBuilder(
          column: $table.createdAt,
          builder: (column) => ColumnWithTypeConverterFilters(column));
}

class $$PhotoRowsTableOrderingComposer
    extends Composer<_$AppDatabase, $PhotoRowsTable> {
  $$PhotoRowsTableOrderingComposer({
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

  ColumnOrderings<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get url => $composableBuilder(
      column: $table.url, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get type => $composableBuilder(
      column: $table.type, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get source => $composableBuilder(
      column: $table.source, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get recordId => $composableBuilder(
      column: $table.recordId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get recordType => $composableBuilder(
      column: $table.recordType, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get category => $composableBuilder(
      column: $table.category, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get tagsJson => $composableBuilder(
      column: $table.tagsJson, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get mimeType => $composableBuilder(
      column: $table.mimeType, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get sizeBytes => $composableBuilder(
      column: $table.sizeBytes, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get durationSeconds => $composableBuilder(
      column: $table.durationSeconds,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get storageKey => $composableBuilder(
      column: $table.storageKey, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get metadataJson => $composableBuilder(
      column: $table.metadataJson,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isFavorite => $composableBuilder(
      column: $table.isFavorite, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get takenAt => $composableBuilder(
      column: $table.takenAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));
}

class $$PhotoRowsTableAnnotationComposer
    extends Composer<_$AppDatabase, $PhotoRowsTable> {
  $$PhotoRowsTableAnnotationComposer({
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

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get url =>
      $composableBuilder(column: $table.url, builder: (column) => column);

  GeneratedColumn<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<String> get recordId =>
      $composableBuilder(column: $table.recordId, builder: (column) => column);

  GeneratedColumn<String> get recordType => $composableBuilder(
      column: $table.recordType, builder: (column) => column);

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<String> get tagsJson =>
      $composableBuilder(column: $table.tagsJson, builder: (column) => column);

  GeneratedColumn<String> get mimeType =>
      $composableBuilder(column: $table.mimeType, builder: (column) => column);

  GeneratedColumn<int> get sizeBytes =>
      $composableBuilder(column: $table.sizeBytes, builder: (column) => column);

  GeneratedColumn<int> get durationSeconds => $composableBuilder(
      column: $table.durationSeconds, builder: (column) => column);

  GeneratedColumn<String> get storageKey => $composableBuilder(
      column: $table.storageKey, builder: (column) => column);

  GeneratedColumn<String> get metadataJson => $composableBuilder(
      column: $table.metadataJson, builder: (column) => column);

  GeneratedColumn<bool> get isFavorite => $composableBuilder(
      column: $table.isFavorite, builder: (column) => column);

  GeneratedColumn<String> get takenAt =>
      $composableBuilder(column: $table.takenAt, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$PhotoRowsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $PhotoRowsTable,
    PhotoRow,
    $$PhotoRowsTableFilterComposer,
    $$PhotoRowsTableOrderingComposer,
    $$PhotoRowsTableAnnotationComposer,
    $$PhotoRowsTableCreateCompanionBuilder,
    $$PhotoRowsTableUpdateCompanionBuilder,
    (PhotoRow, BaseReferences<_$AppDatabase, $PhotoRowsTable, PhotoRow>),
    PhotoRow,
    PrefetchHooks Function()> {
  $$PhotoRowsTableTableManager(_$AppDatabase db, $PhotoRowsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PhotoRowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PhotoRowsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PhotoRowsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> petId = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<String> url = const Value.absent(),
            Value<String> type = const Value.absent(),
            Value<String> source = const Value.absent(),
            Value<String?> recordId = const Value.absent(),
            Value<String?> recordType = const Value.absent(),
            Value<String?> category = const Value.absent(),
            Value<String?> tagsJson = const Value.absent(),
            Value<String?> mimeType = const Value.absent(),
            Value<int?> sizeBytes = const Value.absent(),
            Value<int?> durationSeconds = const Value.absent(),
            Value<String?> storageKey = const Value.absent(),
            Value<String?> metadataJson = const Value.absent(),
            Value<bool> isFavorite = const Value.absent(),
            Value<String?> takenAt = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              PhotoRowsCompanion(
            id: id,
            petId: petId,
            name: name,
            url: url,
            type: type,
            source: source,
            recordId: recordId,
            recordType: recordType,
            category: category,
            tagsJson: tagsJson,
            mimeType: mimeType,
            sizeBytes: sizeBytes,
            durationSeconds: durationSeconds,
            storageKey: storageKey,
            metadataJson: metadataJson,
            isFavorite: isFavorite,
            takenAt: takenAt,
            createdAt: createdAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String petId,
            required String name,
            required String url,
            Value<String> type = const Value.absent(),
            Value<String> source = const Value.absent(),
            Value<String?> recordId = const Value.absent(),
            Value<String?> recordType = const Value.absent(),
            Value<String?> category = const Value.absent(),
            Value<String?> tagsJson = const Value.absent(),
            Value<String?> mimeType = const Value.absent(),
            Value<int?> sizeBytes = const Value.absent(),
            Value<int?> durationSeconds = const Value.absent(),
            Value<String?> storageKey = const Value.absent(),
            Value<String?> metadataJson = const Value.absent(),
            Value<bool> isFavorite = const Value.absent(),
            Value<String?> takenAt = const Value.absent(),
            required DateTime createdAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              PhotoRowsCompanion.insert(
            id: id,
            petId: petId,
            name: name,
            url: url,
            type: type,
            source: source,
            recordId: recordId,
            recordType: recordType,
            category: category,
            tagsJson: tagsJson,
            mimeType: mimeType,
            sizeBytes: sizeBytes,
            durationSeconds: durationSeconds,
            storageKey: storageKey,
            metadataJson: metadataJson,
            isFavorite: isFavorite,
            takenAt: takenAt,
            createdAt: createdAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$PhotoRowsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $PhotoRowsTable,
    PhotoRow,
    $$PhotoRowsTableFilterComposer,
    $$PhotoRowsTableOrderingComposer,
    $$PhotoRowsTableAnnotationComposer,
    $$PhotoRowsTableCreateCompanionBuilder,
    $$PhotoRowsTableUpdateCompanionBuilder,
    (PhotoRow, BaseReferences<_$AppDatabase, $PhotoRowsTable, PhotoRow>),
    PhotoRow,
    PrefetchHooks Function()>;
typedef $$UserTagRowsTableCreateCompanionBuilder = UserTagRowsCompanion
    Function({
  required String id,
  required String userId,
  required String scope,
  required String name,
  required String normalizedName,
  Value<String?> icon,
  Value<String?> color,
  Value<int> sort,
  Value<bool> enabled,
  Value<int> version,
  required DateTime createdAt,
  required DateTime updatedAt,
  Value<DateTime?> deletedAt,
  Value<int> rowid,
});
typedef $$UserTagRowsTableUpdateCompanionBuilder = UserTagRowsCompanion
    Function({
  Value<String> id,
  Value<String> userId,
  Value<String> scope,
  Value<String> name,
  Value<String> normalizedName,
  Value<String?> icon,
  Value<String?> color,
  Value<int> sort,
  Value<bool> enabled,
  Value<int> version,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<DateTime?> deletedAt,
  Value<int> rowid,
});

class $$UserTagRowsTableFilterComposer
    extends Composer<_$AppDatabase, $UserTagRowsTable> {
  $$UserTagRowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get userId => $composableBuilder(
      column: $table.userId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get scope => $composableBuilder(
      column: $table.scope, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get normalizedName => $composableBuilder(
      column: $table.normalizedName,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get icon => $composableBuilder(
      column: $table.icon, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get color => $composableBuilder(
      column: $table.color, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get sort => $composableBuilder(
      column: $table.sort, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get enabled => $composableBuilder(
      column: $table.enabled, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get version => $composableBuilder(
      column: $table.version, builder: (column) => ColumnFilters(column));

  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get createdAt =>
      $composableBuilder(
          column: $table.createdAt,
          builder: (column) => ColumnWithTypeConverterFilters(column));

  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get updatedAt =>
      $composableBuilder(
          column: $table.updatedAt,
          builder: (column) => ColumnWithTypeConverterFilters(column));

  ColumnWithTypeConverterFilters<DateTime?, DateTime, int> get deletedAt =>
      $composableBuilder(
          column: $table.deletedAt,
          builder: (column) => ColumnWithTypeConverterFilters(column));
}

class $$UserTagRowsTableOrderingComposer
    extends Composer<_$AppDatabase, $UserTagRowsTable> {
  $$UserTagRowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get userId => $composableBuilder(
      column: $table.userId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get scope => $composableBuilder(
      column: $table.scope, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get normalizedName => $composableBuilder(
      column: $table.normalizedName,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get icon => $composableBuilder(
      column: $table.icon, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get color => $composableBuilder(
      column: $table.color, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get sort => $composableBuilder(
      column: $table.sort, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get enabled => $composableBuilder(
      column: $table.enabled, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get version => $composableBuilder(
      column: $table.version, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get deletedAt => $composableBuilder(
      column: $table.deletedAt, builder: (column) => ColumnOrderings(column));
}

class $$UserTagRowsTableAnnotationComposer
    extends Composer<_$AppDatabase, $UserTagRowsTable> {
  $$UserTagRowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get scope =>
      $composableBuilder(column: $table.scope, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get normalizedName => $composableBuilder(
      column: $table.normalizedName, builder: (column) => column);

  GeneratedColumn<String> get icon =>
      $composableBuilder(column: $table.icon, builder: (column) => column);

  GeneratedColumn<String> get color =>
      $composableBuilder(column: $table.color, builder: (column) => column);

  GeneratedColumn<int> get sort =>
      $composableBuilder(column: $table.sort, builder: (column) => column);

  GeneratedColumn<bool> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime?, int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);
}

class $$UserTagRowsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $UserTagRowsTable,
    UserTagRow,
    $$UserTagRowsTableFilterComposer,
    $$UserTagRowsTableOrderingComposer,
    $$UserTagRowsTableAnnotationComposer,
    $$UserTagRowsTableCreateCompanionBuilder,
    $$UserTagRowsTableUpdateCompanionBuilder,
    (UserTagRow, BaseReferences<_$AppDatabase, $UserTagRowsTable, UserTagRow>),
    UserTagRow,
    PrefetchHooks Function()> {
  $$UserTagRowsTableTableManager(_$AppDatabase db, $UserTagRowsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$UserTagRowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$UserTagRowsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$UserTagRowsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> userId = const Value.absent(),
            Value<String> scope = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<String> normalizedName = const Value.absent(),
            Value<String?> icon = const Value.absent(),
            Value<String?> color = const Value.absent(),
            Value<int> sort = const Value.absent(),
            Value<bool> enabled = const Value.absent(),
            Value<int> version = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<DateTime?> deletedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              UserTagRowsCompanion(
            id: id,
            userId: userId,
            scope: scope,
            name: name,
            normalizedName: normalizedName,
            icon: icon,
            color: color,
            sort: sort,
            enabled: enabled,
            version: version,
            createdAt: createdAt,
            updatedAt: updatedAt,
            deletedAt: deletedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String userId,
            required String scope,
            required String name,
            required String normalizedName,
            Value<String?> icon = const Value.absent(),
            Value<String?> color = const Value.absent(),
            Value<int> sort = const Value.absent(),
            Value<bool> enabled = const Value.absent(),
            Value<int> version = const Value.absent(),
            required DateTime createdAt,
            required DateTime updatedAt,
            Value<DateTime?> deletedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              UserTagRowsCompanion.insert(
            id: id,
            userId: userId,
            scope: scope,
            name: name,
            normalizedName: normalizedName,
            icon: icon,
            color: color,
            sort: sort,
            enabled: enabled,
            version: version,
            createdAt: createdAt,
            updatedAt: updatedAt,
            deletedAt: deletedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$UserTagRowsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $UserTagRowsTable,
    UserTagRow,
    $$UserTagRowsTableFilterComposer,
    $$UserTagRowsTableOrderingComposer,
    $$UserTagRowsTableAnnotationComposer,
    $$UserTagRowsTableCreateCompanionBuilder,
    $$UserTagRowsTableUpdateCompanionBuilder,
    (UserTagRow, BaseReferences<_$AppDatabase, $UserTagRowsTable, UserTagRow>),
    UserTagRow,
    PrefetchHooks Function()>;
typedef $$SyncOutboxRowsTableCreateCompanionBuilder = SyncOutboxRowsCompanion
    Function({
  Value<int> sequence,
  required String localId,
  required String entityType,
  required String entityId,
  required String snapshotJson,
});
typedef $$SyncOutboxRowsTableUpdateCompanionBuilder = SyncOutboxRowsCompanion
    Function({
  Value<int> sequence,
  Value<String> localId,
  Value<String> entityType,
  Value<String> entityId,
  Value<String> snapshotJson,
});

class $$SyncOutboxRowsTableFilterComposer
    extends Composer<_$AppDatabase, $SyncOutboxRowsTable> {
  $$SyncOutboxRowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get sequence => $composableBuilder(
      column: $table.sequence, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get localId => $composableBuilder(
      column: $table.localId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get entityType => $composableBuilder(
      column: $table.entityType, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get entityId => $composableBuilder(
      column: $table.entityId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get snapshotJson => $composableBuilder(
      column: $table.snapshotJson, builder: (column) => ColumnFilters(column));
}

class $$SyncOutboxRowsTableOrderingComposer
    extends Composer<_$AppDatabase, $SyncOutboxRowsTable> {
  $$SyncOutboxRowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get sequence => $composableBuilder(
      column: $table.sequence, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get localId => $composableBuilder(
      column: $table.localId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get entityType => $composableBuilder(
      column: $table.entityType, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get entityId => $composableBuilder(
      column: $table.entityId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get snapshotJson => $composableBuilder(
      column: $table.snapshotJson,
      builder: (column) => ColumnOrderings(column));
}

class $$SyncOutboxRowsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SyncOutboxRowsTable> {
  $$SyncOutboxRowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get sequence =>
      $composableBuilder(column: $table.sequence, builder: (column) => column);

  GeneratedColumn<String> get localId =>
      $composableBuilder(column: $table.localId, builder: (column) => column);

  GeneratedColumn<String> get entityType => $composableBuilder(
      column: $table.entityType, builder: (column) => column);

  GeneratedColumn<String> get entityId =>
      $composableBuilder(column: $table.entityId, builder: (column) => column);

  GeneratedColumn<String> get snapshotJson => $composableBuilder(
      column: $table.snapshotJson, builder: (column) => column);
}

class $$SyncOutboxRowsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $SyncOutboxRowsTable,
    SyncOutboxRow,
    $$SyncOutboxRowsTableFilterComposer,
    $$SyncOutboxRowsTableOrderingComposer,
    $$SyncOutboxRowsTableAnnotationComposer,
    $$SyncOutboxRowsTableCreateCompanionBuilder,
    $$SyncOutboxRowsTableUpdateCompanionBuilder,
    (
      SyncOutboxRow,
      BaseReferences<_$AppDatabase, $SyncOutboxRowsTable, SyncOutboxRow>
    ),
    SyncOutboxRow,
    PrefetchHooks Function()> {
  $$SyncOutboxRowsTableTableManager(
      _$AppDatabase db, $SyncOutboxRowsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncOutboxRowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncOutboxRowsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncOutboxRowsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> sequence = const Value.absent(),
            Value<String> localId = const Value.absent(),
            Value<String> entityType = const Value.absent(),
            Value<String> entityId = const Value.absent(),
            Value<String> snapshotJson = const Value.absent(),
          }) =>
              SyncOutboxRowsCompanion(
            sequence: sequence,
            localId: localId,
            entityType: entityType,
            entityId: entityId,
            snapshotJson: snapshotJson,
          ),
          createCompanionCallback: ({
            Value<int> sequence = const Value.absent(),
            required String localId,
            required String entityType,
            required String entityId,
            required String snapshotJson,
          }) =>
              SyncOutboxRowsCompanion.insert(
            sequence: sequence,
            localId: localId,
            entityType: entityType,
            entityId: entityId,
            snapshotJson: snapshotJson,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$SyncOutboxRowsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $SyncOutboxRowsTable,
    SyncOutboxRow,
    $$SyncOutboxRowsTableFilterComposer,
    $$SyncOutboxRowsTableOrderingComposer,
    $$SyncOutboxRowsTableAnnotationComposer,
    $$SyncOutboxRowsTableCreateCompanionBuilder,
    $$SyncOutboxRowsTableUpdateCompanionBuilder,
    (
      SyncOutboxRow,
      BaseReferences<_$AppDatabase, $SyncOutboxRowsTable, SyncOutboxRow>
    ),
    SyncOutboxRow,
    PrefetchHooks Function()>;
typedef $$SyncOutboxStatesTableCreateCompanionBuilder
    = SyncOutboxStatesCompanion Function({
  Value<int> id,
  required String namespace,
  Value<String?> legacyQueueJson,
  Value<int?> legacyCount,
});
typedef $$SyncOutboxStatesTableUpdateCompanionBuilder
    = SyncOutboxStatesCompanion Function({
  Value<int> id,
  Value<String> namespace,
  Value<String?> legacyQueueJson,
  Value<int?> legacyCount,
});

class $$SyncOutboxStatesTableFilterComposer
    extends Composer<_$AppDatabase, $SyncOutboxStatesTable> {
  $$SyncOutboxStatesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get namespace => $composableBuilder(
      column: $table.namespace, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get legacyQueueJson => $composableBuilder(
      column: $table.legacyQueueJson,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get legacyCount => $composableBuilder(
      column: $table.legacyCount, builder: (column) => ColumnFilters(column));
}

class $$SyncOutboxStatesTableOrderingComposer
    extends Composer<_$AppDatabase, $SyncOutboxStatesTable> {
  $$SyncOutboxStatesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get namespace => $composableBuilder(
      column: $table.namespace, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get legacyQueueJson => $composableBuilder(
      column: $table.legacyQueueJson,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get legacyCount => $composableBuilder(
      column: $table.legacyCount, builder: (column) => ColumnOrderings(column));
}

class $$SyncOutboxStatesTableAnnotationComposer
    extends Composer<_$AppDatabase, $SyncOutboxStatesTable> {
  $$SyncOutboxStatesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get namespace =>
      $composableBuilder(column: $table.namespace, builder: (column) => column);

  GeneratedColumn<String> get legacyQueueJson => $composableBuilder(
      column: $table.legacyQueueJson, builder: (column) => column);

  GeneratedColumn<int> get legacyCount => $composableBuilder(
      column: $table.legacyCount, builder: (column) => column);
}

class $$SyncOutboxStatesTableTableManager extends RootTableManager<
    _$AppDatabase,
    $SyncOutboxStatesTable,
    SyncOutboxState,
    $$SyncOutboxStatesTableFilterComposer,
    $$SyncOutboxStatesTableOrderingComposer,
    $$SyncOutboxStatesTableAnnotationComposer,
    $$SyncOutboxStatesTableCreateCompanionBuilder,
    $$SyncOutboxStatesTableUpdateCompanionBuilder,
    (
      SyncOutboxState,
      BaseReferences<_$AppDatabase, $SyncOutboxStatesTable, SyncOutboxState>
    ),
    SyncOutboxState,
    PrefetchHooks Function()> {
  $$SyncOutboxStatesTableTableManager(
      _$AppDatabase db, $SyncOutboxStatesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncOutboxStatesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncOutboxStatesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncOutboxStatesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> namespace = const Value.absent(),
            Value<String?> legacyQueueJson = const Value.absent(),
            Value<int?> legacyCount = const Value.absent(),
          }) =>
              SyncOutboxStatesCompanion(
            id: id,
            namespace: namespace,
            legacyQueueJson: legacyQueueJson,
            legacyCount: legacyCount,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String namespace,
            Value<String?> legacyQueueJson = const Value.absent(),
            Value<int?> legacyCount = const Value.absent(),
          }) =>
              SyncOutboxStatesCompanion.insert(
            id: id,
            namespace: namespace,
            legacyQueueJson: legacyQueueJson,
            legacyCount: legacyCount,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$SyncOutboxStatesTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $SyncOutboxStatesTable,
    SyncOutboxState,
    $$SyncOutboxStatesTableFilterComposer,
    $$SyncOutboxStatesTableOrderingComposer,
    $$SyncOutboxStatesTableAnnotationComposer,
    $$SyncOutboxStatesTableCreateCompanionBuilder,
    $$SyncOutboxStatesTableUpdateCompanionBuilder,
    (
      SyncOutboxState,
      BaseReferences<_$AppDatabase, $SyncOutboxStatesTable, SyncOutboxState>
    ),
    SyncOutboxState,
    PrefetchHooks Function()>;
typedef $$AccountSettingsRowsTableCreateCompanionBuilder
    = AccountSettingsRowsCompanion Function({
  Value<int> id,
  required String namespace,
  required String snapshotJson,
  Value<String?> legacyJson,
  Value<int?> versionMicros,
  Value<String?> fieldVersionsJson,
});
typedef $$AccountSettingsRowsTableUpdateCompanionBuilder
    = AccountSettingsRowsCompanion Function({
  Value<int> id,
  Value<String> namespace,
  Value<String> snapshotJson,
  Value<String?> legacyJson,
  Value<int?> versionMicros,
  Value<String?> fieldVersionsJson,
});

class $$AccountSettingsRowsTableFilterComposer
    extends Composer<_$AppDatabase, $AccountSettingsRowsTable> {
  $$AccountSettingsRowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get namespace => $composableBuilder(
      column: $table.namespace, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get snapshotJson => $composableBuilder(
      column: $table.snapshotJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get legacyJson => $composableBuilder(
      column: $table.legacyJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get versionMicros => $composableBuilder(
      column: $table.versionMicros, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get fieldVersionsJson => $composableBuilder(
      column: $table.fieldVersionsJson,
      builder: (column) => ColumnFilters(column));
}

class $$AccountSettingsRowsTableOrderingComposer
    extends Composer<_$AppDatabase, $AccountSettingsRowsTable> {
  $$AccountSettingsRowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get namespace => $composableBuilder(
      column: $table.namespace, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get snapshotJson => $composableBuilder(
      column: $table.snapshotJson,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get legacyJson => $composableBuilder(
      column: $table.legacyJson, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get versionMicros => $composableBuilder(
      column: $table.versionMicros,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get fieldVersionsJson => $composableBuilder(
      column: $table.fieldVersionsJson,
      builder: (column) => ColumnOrderings(column));
}

class $$AccountSettingsRowsTableAnnotationComposer
    extends Composer<_$AppDatabase, $AccountSettingsRowsTable> {
  $$AccountSettingsRowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get namespace =>
      $composableBuilder(column: $table.namespace, builder: (column) => column);

  GeneratedColumn<String> get snapshotJson => $composableBuilder(
      column: $table.snapshotJson, builder: (column) => column);

  GeneratedColumn<String> get legacyJson => $composableBuilder(
      column: $table.legacyJson, builder: (column) => column);

  GeneratedColumn<int> get versionMicros => $composableBuilder(
      column: $table.versionMicros, builder: (column) => column);

  GeneratedColumn<String> get fieldVersionsJson => $composableBuilder(
      column: $table.fieldVersionsJson, builder: (column) => column);
}

class $$AccountSettingsRowsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $AccountSettingsRowsTable,
    AccountSettingsRow,
    $$AccountSettingsRowsTableFilterComposer,
    $$AccountSettingsRowsTableOrderingComposer,
    $$AccountSettingsRowsTableAnnotationComposer,
    $$AccountSettingsRowsTableCreateCompanionBuilder,
    $$AccountSettingsRowsTableUpdateCompanionBuilder,
    (
      AccountSettingsRow,
      BaseReferences<_$AppDatabase, $AccountSettingsRowsTable,
          AccountSettingsRow>
    ),
    AccountSettingsRow,
    PrefetchHooks Function()> {
  $$AccountSettingsRowsTableTableManager(
      _$AppDatabase db, $AccountSettingsRowsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AccountSettingsRowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AccountSettingsRowsTableOrderingComposer(
                  $db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AccountSettingsRowsTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> namespace = const Value.absent(),
            Value<String> snapshotJson = const Value.absent(),
            Value<String?> legacyJson = const Value.absent(),
            Value<int?> versionMicros = const Value.absent(),
            Value<String?> fieldVersionsJson = const Value.absent(),
          }) =>
              AccountSettingsRowsCompanion(
            id: id,
            namespace: namespace,
            snapshotJson: snapshotJson,
            legacyJson: legacyJson,
            versionMicros: versionMicros,
            fieldVersionsJson: fieldVersionsJson,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String namespace,
            required String snapshotJson,
            Value<String?> legacyJson = const Value.absent(),
            Value<int?> versionMicros = const Value.absent(),
            Value<String?> fieldVersionsJson = const Value.absent(),
          }) =>
              AccountSettingsRowsCompanion.insert(
            id: id,
            namespace: namespace,
            snapshotJson: snapshotJson,
            legacyJson: legacyJson,
            versionMicros: versionMicros,
            fieldVersionsJson: fieldVersionsJson,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$AccountSettingsRowsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $AccountSettingsRowsTable,
    AccountSettingsRow,
    $$AccountSettingsRowsTableFilterComposer,
    $$AccountSettingsRowsTableOrderingComposer,
    $$AccountSettingsRowsTableAnnotationComposer,
    $$AccountSettingsRowsTableCreateCompanionBuilder,
    $$AccountSettingsRowsTableUpdateCompanionBuilder,
    (
      AccountSettingsRow,
      BaseReferences<_$AppDatabase, $AccountSettingsRowsTable,
          AccountSettingsRow>
    ),
    AccountSettingsRow,
    PrefetchHooks Function()>;
typedef $$PetDeletionRowsTableCreateCompanionBuilder = PetDeletionRowsCompanion
    Function({
  required String petId,
  required String namespace,
  required String requestJson,
  Value<String?> snapshotJson,
  required String childIdsJson,
  Value<bool> confirmed,
  Value<int> rowid,
});
typedef $$PetDeletionRowsTableUpdateCompanionBuilder = PetDeletionRowsCompanion
    Function({
  Value<String> petId,
  Value<String> namespace,
  Value<String> requestJson,
  Value<String?> snapshotJson,
  Value<String> childIdsJson,
  Value<bool> confirmed,
  Value<int> rowid,
});

class $$PetDeletionRowsTableFilterComposer
    extends Composer<_$AppDatabase, $PetDeletionRowsTable> {
  $$PetDeletionRowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get petId => $composableBuilder(
      column: $table.petId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get namespace => $composableBuilder(
      column: $table.namespace, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get requestJson => $composableBuilder(
      column: $table.requestJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get snapshotJson => $composableBuilder(
      column: $table.snapshotJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get childIdsJson => $composableBuilder(
      column: $table.childIdsJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get confirmed => $composableBuilder(
      column: $table.confirmed, builder: (column) => ColumnFilters(column));
}

class $$PetDeletionRowsTableOrderingComposer
    extends Composer<_$AppDatabase, $PetDeletionRowsTable> {
  $$PetDeletionRowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get petId => $composableBuilder(
      column: $table.petId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get namespace => $composableBuilder(
      column: $table.namespace, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get requestJson => $composableBuilder(
      column: $table.requestJson, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get snapshotJson => $composableBuilder(
      column: $table.snapshotJson,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get childIdsJson => $composableBuilder(
      column: $table.childIdsJson,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get confirmed => $composableBuilder(
      column: $table.confirmed, builder: (column) => ColumnOrderings(column));
}

class $$PetDeletionRowsTableAnnotationComposer
    extends Composer<_$AppDatabase, $PetDeletionRowsTable> {
  $$PetDeletionRowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get petId =>
      $composableBuilder(column: $table.petId, builder: (column) => column);

  GeneratedColumn<String> get namespace =>
      $composableBuilder(column: $table.namespace, builder: (column) => column);

  GeneratedColumn<String> get requestJson => $composableBuilder(
      column: $table.requestJson, builder: (column) => column);

  GeneratedColumn<String> get snapshotJson => $composableBuilder(
      column: $table.snapshotJson, builder: (column) => column);

  GeneratedColumn<String> get childIdsJson => $composableBuilder(
      column: $table.childIdsJson, builder: (column) => column);

  GeneratedColumn<bool> get confirmed =>
      $composableBuilder(column: $table.confirmed, builder: (column) => column);
}

class $$PetDeletionRowsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $PetDeletionRowsTable,
    PetDeletionRow,
    $$PetDeletionRowsTableFilterComposer,
    $$PetDeletionRowsTableOrderingComposer,
    $$PetDeletionRowsTableAnnotationComposer,
    $$PetDeletionRowsTableCreateCompanionBuilder,
    $$PetDeletionRowsTableUpdateCompanionBuilder,
    (
      PetDeletionRow,
      BaseReferences<_$AppDatabase, $PetDeletionRowsTable, PetDeletionRow>
    ),
    PetDeletionRow,
    PrefetchHooks Function()> {
  $$PetDeletionRowsTableTableManager(
      _$AppDatabase db, $PetDeletionRowsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PetDeletionRowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PetDeletionRowsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PetDeletionRowsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> petId = const Value.absent(),
            Value<String> namespace = const Value.absent(),
            Value<String> requestJson = const Value.absent(),
            Value<String?> snapshotJson = const Value.absent(),
            Value<String> childIdsJson = const Value.absent(),
            Value<bool> confirmed = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              PetDeletionRowsCompanion(
            petId: petId,
            namespace: namespace,
            requestJson: requestJson,
            snapshotJson: snapshotJson,
            childIdsJson: childIdsJson,
            confirmed: confirmed,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String petId,
            required String namespace,
            required String requestJson,
            Value<String?> snapshotJson = const Value.absent(),
            required String childIdsJson,
            Value<bool> confirmed = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              PetDeletionRowsCompanion.insert(
            petId: petId,
            namespace: namespace,
            requestJson: requestJson,
            snapshotJson: snapshotJson,
            childIdsJson: childIdsJson,
            confirmed: confirmed,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$PetDeletionRowsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $PetDeletionRowsTable,
    PetDeletionRow,
    $$PetDeletionRowsTableFilterComposer,
    $$PetDeletionRowsTableOrderingComposer,
    $$PetDeletionRowsTableAnnotationComposer,
    $$PetDeletionRowsTableCreateCompanionBuilder,
    $$PetDeletionRowsTableUpdateCompanionBuilder,
    (
      PetDeletionRow,
      BaseReferences<_$AppDatabase, $PetDeletionRowsTable, PetDeletionRow>
    ),
    PetDeletionRow,
    PrefetchHooks Function()>;
typedef $$RemotePetDeletionRowsTableCreateCompanionBuilder
    = RemotePetDeletionRowsCompanion Function({
  required String petId,
  required String namespace,
  required String proofJson,
  Value<String?> snapshotJson,
  Value<String?> restorationJson,
  required String childIdsJson,
  required DateTime discoveredAt,
  Value<DateTime?> resolvedAt,
  Value<int> rowid,
});
typedef $$RemotePetDeletionRowsTableUpdateCompanionBuilder
    = RemotePetDeletionRowsCompanion Function({
  Value<String> petId,
  Value<String> namespace,
  Value<String> proofJson,
  Value<String?> snapshotJson,
  Value<String?> restorationJson,
  Value<String> childIdsJson,
  Value<DateTime> discoveredAt,
  Value<DateTime?> resolvedAt,
  Value<int> rowid,
});

class $$RemotePetDeletionRowsTableFilterComposer
    extends Composer<_$AppDatabase, $RemotePetDeletionRowsTable> {
  $$RemotePetDeletionRowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get petId => $composableBuilder(
      column: $table.petId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get namespace => $composableBuilder(
      column: $table.namespace, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get proofJson => $composableBuilder(
      column: $table.proofJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get snapshotJson => $composableBuilder(
      column: $table.snapshotJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get restorationJson => $composableBuilder(
      column: $table.restorationJson,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get childIdsJson => $composableBuilder(
      column: $table.childIdsJson, builder: (column) => ColumnFilters(column));

  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get discoveredAt =>
      $composableBuilder(
          column: $table.discoveredAt,
          builder: (column) => ColumnWithTypeConverterFilters(column));

  ColumnWithTypeConverterFilters<DateTime?, DateTime, int> get resolvedAt =>
      $composableBuilder(
          column: $table.resolvedAt,
          builder: (column) => ColumnWithTypeConverterFilters(column));
}

class $$RemotePetDeletionRowsTableOrderingComposer
    extends Composer<_$AppDatabase, $RemotePetDeletionRowsTable> {
  $$RemotePetDeletionRowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get petId => $composableBuilder(
      column: $table.petId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get namespace => $composableBuilder(
      column: $table.namespace, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get proofJson => $composableBuilder(
      column: $table.proofJson, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get snapshotJson => $composableBuilder(
      column: $table.snapshotJson,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get restorationJson => $composableBuilder(
      column: $table.restorationJson,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get childIdsJson => $composableBuilder(
      column: $table.childIdsJson,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get discoveredAt => $composableBuilder(
      column: $table.discoveredAt,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get resolvedAt => $composableBuilder(
      column: $table.resolvedAt, builder: (column) => ColumnOrderings(column));
}

class $$RemotePetDeletionRowsTableAnnotationComposer
    extends Composer<_$AppDatabase, $RemotePetDeletionRowsTable> {
  $$RemotePetDeletionRowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get petId =>
      $composableBuilder(column: $table.petId, builder: (column) => column);

  GeneratedColumn<String> get namespace =>
      $composableBuilder(column: $table.namespace, builder: (column) => column);

  GeneratedColumn<String> get proofJson =>
      $composableBuilder(column: $table.proofJson, builder: (column) => column);

  GeneratedColumn<String> get snapshotJson => $composableBuilder(
      column: $table.snapshotJson, builder: (column) => column);

  GeneratedColumn<String> get restorationJson => $composableBuilder(
      column: $table.restorationJson, builder: (column) => column);

  GeneratedColumn<String> get childIdsJson => $composableBuilder(
      column: $table.childIdsJson, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, int> get discoveredAt =>
      $composableBuilder(
          column: $table.discoveredAt, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime?, int> get resolvedAt =>
      $composableBuilder(
          column: $table.resolvedAt, builder: (column) => column);
}

class $$RemotePetDeletionRowsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $RemotePetDeletionRowsTable,
    RemotePetDeletionRow,
    $$RemotePetDeletionRowsTableFilterComposer,
    $$RemotePetDeletionRowsTableOrderingComposer,
    $$RemotePetDeletionRowsTableAnnotationComposer,
    $$RemotePetDeletionRowsTableCreateCompanionBuilder,
    $$RemotePetDeletionRowsTableUpdateCompanionBuilder,
    (
      RemotePetDeletionRow,
      BaseReferences<_$AppDatabase, $RemotePetDeletionRowsTable,
          RemotePetDeletionRow>
    ),
    RemotePetDeletionRow,
    PrefetchHooks Function()> {
  $$RemotePetDeletionRowsTableTableManager(
      _$AppDatabase db, $RemotePetDeletionRowsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RemotePetDeletionRowsTableFilterComposer(
                  $db: db, $table: table),
          createOrderingComposer: () =>
              $$RemotePetDeletionRowsTableOrderingComposer(
                  $db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RemotePetDeletionRowsTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> petId = const Value.absent(),
            Value<String> namespace = const Value.absent(),
            Value<String> proofJson = const Value.absent(),
            Value<String?> snapshotJson = const Value.absent(),
            Value<String?> restorationJson = const Value.absent(),
            Value<String> childIdsJson = const Value.absent(),
            Value<DateTime> discoveredAt = const Value.absent(),
            Value<DateTime?> resolvedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              RemotePetDeletionRowsCompanion(
            petId: petId,
            namespace: namespace,
            proofJson: proofJson,
            snapshotJson: snapshotJson,
            restorationJson: restorationJson,
            childIdsJson: childIdsJson,
            discoveredAt: discoveredAt,
            resolvedAt: resolvedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String petId,
            required String namespace,
            required String proofJson,
            Value<String?> snapshotJson = const Value.absent(),
            Value<String?> restorationJson = const Value.absent(),
            required String childIdsJson,
            required DateTime discoveredAt,
            Value<DateTime?> resolvedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              RemotePetDeletionRowsCompanion.insert(
            petId: petId,
            namespace: namespace,
            proofJson: proofJson,
            snapshotJson: snapshotJson,
            restorationJson: restorationJson,
            childIdsJson: childIdsJson,
            discoveredAt: discoveredAt,
            resolvedAt: resolvedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$RemotePetDeletionRowsTableProcessedTableManager
    = ProcessedTableManager<
        _$AppDatabase,
        $RemotePetDeletionRowsTable,
        RemotePetDeletionRow,
        $$RemotePetDeletionRowsTableFilterComposer,
        $$RemotePetDeletionRowsTableOrderingComposer,
        $$RemotePetDeletionRowsTableAnnotationComposer,
        $$RemotePetDeletionRowsTableCreateCompanionBuilder,
        $$RemotePetDeletionRowsTableUpdateCompanionBuilder,
        (
          RemotePetDeletionRow,
          BaseReferences<_$AppDatabase, $RemotePetDeletionRowsTable,
              RemotePetDeletionRow>
        ),
        RemotePetDeletionRow,
        PrefetchHooks Function()>;
typedef $$NativeMediaStatesTableCreateCompanionBuilder
    = NativeMediaStatesCompanion Function({
  Value<int> id,
  required String namespace,
});
typedef $$NativeMediaStatesTableUpdateCompanionBuilder
    = NativeMediaStatesCompanion Function({
  Value<int> id,
  Value<String> namespace,
});

class $$NativeMediaStatesTableFilterComposer
    extends Composer<_$AppDatabase, $NativeMediaStatesTable> {
  $$NativeMediaStatesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get namespace => $composableBuilder(
      column: $table.namespace, builder: (column) => ColumnFilters(column));
}

class $$NativeMediaStatesTableOrderingComposer
    extends Composer<_$AppDatabase, $NativeMediaStatesTable> {
  $$NativeMediaStatesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get namespace => $composableBuilder(
      column: $table.namespace, builder: (column) => ColumnOrderings(column));
}

class $$NativeMediaStatesTableAnnotationComposer
    extends Composer<_$AppDatabase, $NativeMediaStatesTable> {
  $$NativeMediaStatesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get namespace =>
      $composableBuilder(column: $table.namespace, builder: (column) => column);
}

class $$NativeMediaStatesTableTableManager extends RootTableManager<
    _$AppDatabase,
    $NativeMediaStatesTable,
    NativeMediaState,
    $$NativeMediaStatesTableFilterComposer,
    $$NativeMediaStatesTableOrderingComposer,
    $$NativeMediaStatesTableAnnotationComposer,
    $$NativeMediaStatesTableCreateCompanionBuilder,
    $$NativeMediaStatesTableUpdateCompanionBuilder,
    (
      NativeMediaState,
      BaseReferences<_$AppDatabase, $NativeMediaStatesTable, NativeMediaState>
    ),
    NativeMediaState,
    PrefetchHooks Function()> {
  $$NativeMediaStatesTableTableManager(
      _$AppDatabase db, $NativeMediaStatesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$NativeMediaStatesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$NativeMediaStatesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$NativeMediaStatesTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> namespace = const Value.absent(),
          }) =>
              NativeMediaStatesCompanion(
            id: id,
            namespace: namespace,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String namespace,
          }) =>
              NativeMediaStatesCompanion.insert(
            id: id,
            namespace: namespace,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$NativeMediaStatesTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $NativeMediaStatesTable,
    NativeMediaState,
    $$NativeMediaStatesTableFilterComposer,
    $$NativeMediaStatesTableOrderingComposer,
    $$NativeMediaStatesTableAnnotationComposer,
    $$NativeMediaStatesTableCreateCompanionBuilder,
    $$NativeMediaStatesTableUpdateCompanionBuilder,
    (
      NativeMediaState,
      BaseReferences<_$AppDatabase, $NativeMediaStatesTable, NativeMediaState>
    ),
    NativeMediaState,
    PrefetchHooks Function()>;
typedef $$NativeMediaRowsTableCreateCompanionBuilder = NativeMediaRowsCompanion
    Function({
  required String id,
  required String namespace,
  required String petId,
  required String originalName,
  required String extension,
  required String mediaType,
  required String mimeType,
  required int sizeBytes,
  required String inputSha256,
  required String uploadKey,
  Value<String?> receiptJson,
  Value<String?> remoteUrl,
  Value<String?> cachedSource,
  Value<String?> producerUseId,
  required DateTime createdAt,
  Value<int> rowid,
});
typedef $$NativeMediaRowsTableUpdateCompanionBuilder = NativeMediaRowsCompanion
    Function({
  Value<String> id,
  Value<String> namespace,
  Value<String> petId,
  Value<String> originalName,
  Value<String> extension,
  Value<String> mediaType,
  Value<String> mimeType,
  Value<int> sizeBytes,
  Value<String> inputSha256,
  Value<String> uploadKey,
  Value<String?> receiptJson,
  Value<String?> remoteUrl,
  Value<String?> cachedSource,
  Value<String?> producerUseId,
  Value<DateTime> createdAt,
  Value<int> rowid,
});

class $$NativeMediaRowsTableFilterComposer
    extends Composer<_$AppDatabase, $NativeMediaRowsTable> {
  $$NativeMediaRowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get namespace => $composableBuilder(
      column: $table.namespace, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get petId => $composableBuilder(
      column: $table.petId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get originalName => $composableBuilder(
      column: $table.originalName, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get extension => $composableBuilder(
      column: $table.extension, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get mediaType => $composableBuilder(
      column: $table.mediaType, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get mimeType => $composableBuilder(
      column: $table.mimeType, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get sizeBytes => $composableBuilder(
      column: $table.sizeBytes, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get inputSha256 => $composableBuilder(
      column: $table.inputSha256, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get uploadKey => $composableBuilder(
      column: $table.uploadKey, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get receiptJson => $composableBuilder(
      column: $table.receiptJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get remoteUrl => $composableBuilder(
      column: $table.remoteUrl, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get cachedSource => $composableBuilder(
      column: $table.cachedSource, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get producerUseId => $composableBuilder(
      column: $table.producerUseId, builder: (column) => ColumnFilters(column));

  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get createdAt =>
      $composableBuilder(
          column: $table.createdAt,
          builder: (column) => ColumnWithTypeConverterFilters(column));
}

class $$NativeMediaRowsTableOrderingComposer
    extends Composer<_$AppDatabase, $NativeMediaRowsTable> {
  $$NativeMediaRowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get namespace => $composableBuilder(
      column: $table.namespace, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get petId => $composableBuilder(
      column: $table.petId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get originalName => $composableBuilder(
      column: $table.originalName,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get extension => $composableBuilder(
      column: $table.extension, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get mediaType => $composableBuilder(
      column: $table.mediaType, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get mimeType => $composableBuilder(
      column: $table.mimeType, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get sizeBytes => $composableBuilder(
      column: $table.sizeBytes, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get inputSha256 => $composableBuilder(
      column: $table.inputSha256, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get uploadKey => $composableBuilder(
      column: $table.uploadKey, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get receiptJson => $composableBuilder(
      column: $table.receiptJson, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get remoteUrl => $composableBuilder(
      column: $table.remoteUrl, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get cachedSource => $composableBuilder(
      column: $table.cachedSource,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get producerUseId => $composableBuilder(
      column: $table.producerUseId,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));
}

class $$NativeMediaRowsTableAnnotationComposer
    extends Composer<_$AppDatabase, $NativeMediaRowsTable> {
  $$NativeMediaRowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get namespace =>
      $composableBuilder(column: $table.namespace, builder: (column) => column);

  GeneratedColumn<String> get petId =>
      $composableBuilder(column: $table.petId, builder: (column) => column);

  GeneratedColumn<String> get originalName => $composableBuilder(
      column: $table.originalName, builder: (column) => column);

  GeneratedColumn<String> get extension =>
      $composableBuilder(column: $table.extension, builder: (column) => column);

  GeneratedColumn<String> get mediaType =>
      $composableBuilder(column: $table.mediaType, builder: (column) => column);

  GeneratedColumn<String> get mimeType =>
      $composableBuilder(column: $table.mimeType, builder: (column) => column);

  GeneratedColumn<int> get sizeBytes =>
      $composableBuilder(column: $table.sizeBytes, builder: (column) => column);

  GeneratedColumn<String> get inputSha256 => $composableBuilder(
      column: $table.inputSha256, builder: (column) => column);

  GeneratedColumn<String> get uploadKey =>
      $composableBuilder(column: $table.uploadKey, builder: (column) => column);

  GeneratedColumn<String> get receiptJson => $composableBuilder(
      column: $table.receiptJson, builder: (column) => column);

  GeneratedColumn<String> get remoteUrl =>
      $composableBuilder(column: $table.remoteUrl, builder: (column) => column);

  GeneratedColumn<String> get cachedSource => $composableBuilder(
      column: $table.cachedSource, builder: (column) => column);

  GeneratedColumn<String> get producerUseId => $composableBuilder(
      column: $table.producerUseId, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$NativeMediaRowsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $NativeMediaRowsTable,
    NativeMediaRow,
    $$NativeMediaRowsTableFilterComposer,
    $$NativeMediaRowsTableOrderingComposer,
    $$NativeMediaRowsTableAnnotationComposer,
    $$NativeMediaRowsTableCreateCompanionBuilder,
    $$NativeMediaRowsTableUpdateCompanionBuilder,
    (
      NativeMediaRow,
      BaseReferences<_$AppDatabase, $NativeMediaRowsTable, NativeMediaRow>
    ),
    NativeMediaRow,
    PrefetchHooks Function()> {
  $$NativeMediaRowsTableTableManager(
      _$AppDatabase db, $NativeMediaRowsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$NativeMediaRowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$NativeMediaRowsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$NativeMediaRowsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> namespace = const Value.absent(),
            Value<String> petId = const Value.absent(),
            Value<String> originalName = const Value.absent(),
            Value<String> extension = const Value.absent(),
            Value<String> mediaType = const Value.absent(),
            Value<String> mimeType = const Value.absent(),
            Value<int> sizeBytes = const Value.absent(),
            Value<String> inputSha256 = const Value.absent(),
            Value<String> uploadKey = const Value.absent(),
            Value<String?> receiptJson = const Value.absent(),
            Value<String?> remoteUrl = const Value.absent(),
            Value<String?> cachedSource = const Value.absent(),
            Value<String?> producerUseId = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              NativeMediaRowsCompanion(
            id: id,
            namespace: namespace,
            petId: petId,
            originalName: originalName,
            extension: extension,
            mediaType: mediaType,
            mimeType: mimeType,
            sizeBytes: sizeBytes,
            inputSha256: inputSha256,
            uploadKey: uploadKey,
            receiptJson: receiptJson,
            remoteUrl: remoteUrl,
            cachedSource: cachedSource,
            producerUseId: producerUseId,
            createdAt: createdAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String namespace,
            required String petId,
            required String originalName,
            required String extension,
            required String mediaType,
            required String mimeType,
            required int sizeBytes,
            required String inputSha256,
            required String uploadKey,
            Value<String?> receiptJson = const Value.absent(),
            Value<String?> remoteUrl = const Value.absent(),
            Value<String?> cachedSource = const Value.absent(),
            Value<String?> producerUseId = const Value.absent(),
            required DateTime createdAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              NativeMediaRowsCompanion.insert(
            id: id,
            namespace: namespace,
            petId: petId,
            originalName: originalName,
            extension: extension,
            mediaType: mediaType,
            mimeType: mimeType,
            sizeBytes: sizeBytes,
            inputSha256: inputSha256,
            uploadKey: uploadKey,
            receiptJson: receiptJson,
            remoteUrl: remoteUrl,
            cachedSource: cachedSource,
            producerUseId: producerUseId,
            createdAt: createdAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$NativeMediaRowsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $NativeMediaRowsTable,
    NativeMediaRow,
    $$NativeMediaRowsTableFilterComposer,
    $$NativeMediaRowsTableOrderingComposer,
    $$NativeMediaRowsTableAnnotationComposer,
    $$NativeMediaRowsTableCreateCompanionBuilder,
    $$NativeMediaRowsTableUpdateCompanionBuilder,
    (
      NativeMediaRow,
      BaseReferences<_$AppDatabase, $NativeMediaRowsTable, NativeMediaRow>
    ),
    NativeMediaRow,
    PrefetchHooks Function()>;
typedef $$NativeMediaUseRowsTableCreateCompanionBuilder
    = NativeMediaUseRowsCompanion Function({
  required String id,
  required String namespace,
  required String kind,
  Value<bool> closed,
  required DateTime createdAt,
  Value<int> rowid,
});
typedef $$NativeMediaUseRowsTableUpdateCompanionBuilder
    = NativeMediaUseRowsCompanion Function({
  Value<String> id,
  Value<String> namespace,
  Value<String> kind,
  Value<bool> closed,
  Value<DateTime> createdAt,
  Value<int> rowid,
});

class $$NativeMediaUseRowsTableFilterComposer
    extends Composer<_$AppDatabase, $NativeMediaUseRowsTable> {
  $$NativeMediaUseRowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get namespace => $composableBuilder(
      column: $table.namespace, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get kind => $composableBuilder(
      column: $table.kind, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get closed => $composableBuilder(
      column: $table.closed, builder: (column) => ColumnFilters(column));

  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get createdAt =>
      $composableBuilder(
          column: $table.createdAt,
          builder: (column) => ColumnWithTypeConverterFilters(column));
}

class $$NativeMediaUseRowsTableOrderingComposer
    extends Composer<_$AppDatabase, $NativeMediaUseRowsTable> {
  $$NativeMediaUseRowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get namespace => $composableBuilder(
      column: $table.namespace, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get kind => $composableBuilder(
      column: $table.kind, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get closed => $composableBuilder(
      column: $table.closed, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));
}

class $$NativeMediaUseRowsTableAnnotationComposer
    extends Composer<_$AppDatabase, $NativeMediaUseRowsTable> {
  $$NativeMediaUseRowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get namespace =>
      $composableBuilder(column: $table.namespace, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<bool> get closed =>
      $composableBuilder(column: $table.closed, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$NativeMediaUseRowsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $NativeMediaUseRowsTable,
    NativeMediaUseRow,
    $$NativeMediaUseRowsTableFilterComposer,
    $$NativeMediaUseRowsTableOrderingComposer,
    $$NativeMediaUseRowsTableAnnotationComposer,
    $$NativeMediaUseRowsTableCreateCompanionBuilder,
    $$NativeMediaUseRowsTableUpdateCompanionBuilder,
    (
      NativeMediaUseRow,
      BaseReferences<_$AppDatabase, $NativeMediaUseRowsTable, NativeMediaUseRow>
    ),
    NativeMediaUseRow,
    PrefetchHooks Function()> {
  $$NativeMediaUseRowsTableTableManager(
      _$AppDatabase db, $NativeMediaUseRowsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$NativeMediaUseRowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$NativeMediaUseRowsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$NativeMediaUseRowsTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> namespace = const Value.absent(),
            Value<String> kind = const Value.absent(),
            Value<bool> closed = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              NativeMediaUseRowsCompanion(
            id: id,
            namespace: namespace,
            kind: kind,
            closed: closed,
            createdAt: createdAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String namespace,
            required String kind,
            Value<bool> closed = const Value.absent(),
            required DateTime createdAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              NativeMediaUseRowsCompanion.insert(
            id: id,
            namespace: namespace,
            kind: kind,
            closed: closed,
            createdAt: createdAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$NativeMediaUseRowsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $NativeMediaUseRowsTable,
    NativeMediaUseRow,
    $$NativeMediaUseRowsTableFilterComposer,
    $$NativeMediaUseRowsTableOrderingComposer,
    $$NativeMediaUseRowsTableAnnotationComposer,
    $$NativeMediaUseRowsTableCreateCompanionBuilder,
    $$NativeMediaUseRowsTableUpdateCompanionBuilder,
    (
      NativeMediaUseRow,
      BaseReferences<_$AppDatabase, $NativeMediaUseRowsTable, NativeMediaUseRow>
    ),
    NativeMediaUseRow,
    PrefetchHooks Function()>;
typedef $$NativeMediaUseReferencesTableCreateCompanionBuilder
    = NativeMediaUseReferencesCompanion Function({
  required String useId,
  required String mediaId,
  Value<int> rowid,
});
typedef $$NativeMediaUseReferencesTableUpdateCompanionBuilder
    = NativeMediaUseReferencesCompanion Function({
  Value<String> useId,
  Value<String> mediaId,
  Value<int> rowid,
});

class $$NativeMediaUseReferencesTableFilterComposer
    extends Composer<_$AppDatabase, $NativeMediaUseReferencesTable> {
  $$NativeMediaUseReferencesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get useId => $composableBuilder(
      column: $table.useId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get mediaId => $composableBuilder(
      column: $table.mediaId, builder: (column) => ColumnFilters(column));
}

class $$NativeMediaUseReferencesTableOrderingComposer
    extends Composer<_$AppDatabase, $NativeMediaUseReferencesTable> {
  $$NativeMediaUseReferencesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get useId => $composableBuilder(
      column: $table.useId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get mediaId => $composableBuilder(
      column: $table.mediaId, builder: (column) => ColumnOrderings(column));
}

class $$NativeMediaUseReferencesTableAnnotationComposer
    extends Composer<_$AppDatabase, $NativeMediaUseReferencesTable> {
  $$NativeMediaUseReferencesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get useId =>
      $composableBuilder(column: $table.useId, builder: (column) => column);

  GeneratedColumn<String> get mediaId =>
      $composableBuilder(column: $table.mediaId, builder: (column) => column);
}

class $$NativeMediaUseReferencesTableTableManager extends RootTableManager<
    _$AppDatabase,
    $NativeMediaUseReferencesTable,
    NativeMediaUseReference,
    $$NativeMediaUseReferencesTableFilterComposer,
    $$NativeMediaUseReferencesTableOrderingComposer,
    $$NativeMediaUseReferencesTableAnnotationComposer,
    $$NativeMediaUseReferencesTableCreateCompanionBuilder,
    $$NativeMediaUseReferencesTableUpdateCompanionBuilder,
    (
      NativeMediaUseReference,
      BaseReferences<_$AppDatabase, $NativeMediaUseReferencesTable,
          NativeMediaUseReference>
    ),
    NativeMediaUseReference,
    PrefetchHooks Function()> {
  $$NativeMediaUseReferencesTableTableManager(
      _$AppDatabase db, $NativeMediaUseReferencesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$NativeMediaUseReferencesTableFilterComposer(
                  $db: db, $table: table),
          createOrderingComposer: () =>
              $$NativeMediaUseReferencesTableOrderingComposer(
                  $db: db, $table: table),
          createComputedFieldComposer: () =>
              $$NativeMediaUseReferencesTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> useId = const Value.absent(),
            Value<String> mediaId = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              NativeMediaUseReferencesCompanion(
            useId: useId,
            mediaId: mediaId,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String useId,
            required String mediaId,
            Value<int> rowid = const Value.absent(),
          }) =>
              NativeMediaUseReferencesCompanion.insert(
            useId: useId,
            mediaId: mediaId,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$NativeMediaUseReferencesTableProcessedTableManager
    = ProcessedTableManager<
        _$AppDatabase,
        $NativeMediaUseReferencesTable,
        NativeMediaUseReference,
        $$NativeMediaUseReferencesTableFilterComposer,
        $$NativeMediaUseReferencesTableOrderingComposer,
        $$NativeMediaUseReferencesTableAnnotationComposer,
        $$NativeMediaUseReferencesTableCreateCompanionBuilder,
        $$NativeMediaUseReferencesTableUpdateCompanionBuilder,
        (
          NativeMediaUseReference,
          BaseReferences<_$AppDatabase, $NativeMediaUseReferencesTable,
              NativeMediaUseReference>
        ),
        NativeMediaUseReference,
        PrefetchHooks Function()>;
typedef $$NativeMediaRetirementRowsTableCreateCompanionBuilder
    = NativeMediaRetirementRowsCompanion Function({
  required String mediaId,
  required String namespace,
  required String snapshotJson,
  required String phase,
  Value<int> rowid,
});
typedef $$NativeMediaRetirementRowsTableUpdateCompanionBuilder
    = NativeMediaRetirementRowsCompanion Function({
  Value<String> mediaId,
  Value<String> namespace,
  Value<String> snapshotJson,
  Value<String> phase,
  Value<int> rowid,
});

class $$NativeMediaRetirementRowsTableFilterComposer
    extends Composer<_$AppDatabase, $NativeMediaRetirementRowsTable> {
  $$NativeMediaRetirementRowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get mediaId => $composableBuilder(
      column: $table.mediaId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get namespace => $composableBuilder(
      column: $table.namespace, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get snapshotJson => $composableBuilder(
      column: $table.snapshotJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get phase => $composableBuilder(
      column: $table.phase, builder: (column) => ColumnFilters(column));
}

class $$NativeMediaRetirementRowsTableOrderingComposer
    extends Composer<_$AppDatabase, $NativeMediaRetirementRowsTable> {
  $$NativeMediaRetirementRowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get mediaId => $composableBuilder(
      column: $table.mediaId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get namespace => $composableBuilder(
      column: $table.namespace, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get snapshotJson => $composableBuilder(
      column: $table.snapshotJson,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get phase => $composableBuilder(
      column: $table.phase, builder: (column) => ColumnOrderings(column));
}

class $$NativeMediaRetirementRowsTableAnnotationComposer
    extends Composer<_$AppDatabase, $NativeMediaRetirementRowsTable> {
  $$NativeMediaRetirementRowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get mediaId =>
      $composableBuilder(column: $table.mediaId, builder: (column) => column);

  GeneratedColumn<String> get namespace =>
      $composableBuilder(column: $table.namespace, builder: (column) => column);

  GeneratedColumn<String> get snapshotJson => $composableBuilder(
      column: $table.snapshotJson, builder: (column) => column);

  GeneratedColumn<String> get phase =>
      $composableBuilder(column: $table.phase, builder: (column) => column);
}

class $$NativeMediaRetirementRowsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $NativeMediaRetirementRowsTable,
    NativeMediaRetirementRow,
    $$NativeMediaRetirementRowsTableFilterComposer,
    $$NativeMediaRetirementRowsTableOrderingComposer,
    $$NativeMediaRetirementRowsTableAnnotationComposer,
    $$NativeMediaRetirementRowsTableCreateCompanionBuilder,
    $$NativeMediaRetirementRowsTableUpdateCompanionBuilder,
    (
      NativeMediaRetirementRow,
      BaseReferences<_$AppDatabase, $NativeMediaRetirementRowsTable,
          NativeMediaRetirementRow>
    ),
    NativeMediaRetirementRow,
    PrefetchHooks Function()> {
  $$NativeMediaRetirementRowsTableTableManager(
      _$AppDatabase db, $NativeMediaRetirementRowsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$NativeMediaRetirementRowsTableFilterComposer(
                  $db: db, $table: table),
          createOrderingComposer: () =>
              $$NativeMediaRetirementRowsTableOrderingComposer(
                  $db: db, $table: table),
          createComputedFieldComposer: () =>
              $$NativeMediaRetirementRowsTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> mediaId = const Value.absent(),
            Value<String> namespace = const Value.absent(),
            Value<String> snapshotJson = const Value.absent(),
            Value<String> phase = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              NativeMediaRetirementRowsCompanion(
            mediaId: mediaId,
            namespace: namespace,
            snapshotJson: snapshotJson,
            phase: phase,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String mediaId,
            required String namespace,
            required String snapshotJson,
            required String phase,
            Value<int> rowid = const Value.absent(),
          }) =>
              NativeMediaRetirementRowsCompanion.insert(
            mediaId: mediaId,
            namespace: namespace,
            snapshotJson: snapshotJson,
            phase: phase,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$NativeMediaRetirementRowsTableProcessedTableManager
    = ProcessedTableManager<
        _$AppDatabase,
        $NativeMediaRetirementRowsTable,
        NativeMediaRetirementRow,
        $$NativeMediaRetirementRowsTableFilterComposer,
        $$NativeMediaRetirementRowsTableOrderingComposer,
        $$NativeMediaRetirementRowsTableAnnotationComposer,
        $$NativeMediaRetirementRowsTableCreateCompanionBuilder,
        $$NativeMediaRetirementRowsTableUpdateCompanionBuilder,
        (
          NativeMediaRetirementRow,
          BaseReferences<_$AppDatabase, $NativeMediaRetirementRowsTable,
              NativeMediaRetirementRow>
        ),
        NativeMediaRetirementRow,
        PrefetchHooks Function()>;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$PetRowsTableTableManager get petRows =>
      $$PetRowsTableTableManager(_db, _db.petRows);
  $$WeightRowsTableTableManager get weightRows =>
      $$WeightRowsTableTableManager(_db, _db.weightRows);
  $$ExpenseRowsTableTableManager get expenseRows =>
      $$ExpenseRowsTableTableManager(_db, _db.expenseRows);
  $$EventRowsTableTableManager get eventRows =>
      $$EventRowsTableTableManager(_db, _db.eventRows);
  $$PhotoRowsTableTableManager get photoRows =>
      $$PhotoRowsTableTableManager(_db, _db.photoRows);
  $$UserTagRowsTableTableManager get userTagRows =>
      $$UserTagRowsTableTableManager(_db, _db.userTagRows);
  $$SyncOutboxRowsTableTableManager get syncOutboxRows =>
      $$SyncOutboxRowsTableTableManager(_db, _db.syncOutboxRows);
  $$SyncOutboxStatesTableTableManager get syncOutboxStates =>
      $$SyncOutboxStatesTableTableManager(_db, _db.syncOutboxStates);
  $$AccountSettingsRowsTableTableManager get accountSettingsRows =>
      $$AccountSettingsRowsTableTableManager(_db, _db.accountSettingsRows);
  $$PetDeletionRowsTableTableManager get petDeletionRows =>
      $$PetDeletionRowsTableTableManager(_db, _db.petDeletionRows);
  $$RemotePetDeletionRowsTableTableManager get remotePetDeletionRows =>
      $$RemotePetDeletionRowsTableTableManager(_db, _db.remotePetDeletionRows);
  $$NativeMediaStatesTableTableManager get nativeMediaStates =>
      $$NativeMediaStatesTableTableManager(_db, _db.nativeMediaStates);
  $$NativeMediaRowsTableTableManager get nativeMediaRows =>
      $$NativeMediaRowsTableTableManager(_db, _db.nativeMediaRows);
  $$NativeMediaUseRowsTableTableManager get nativeMediaUseRows =>
      $$NativeMediaUseRowsTableTableManager(_db, _db.nativeMediaUseRows);
  $$NativeMediaUseReferencesTableTableManager get nativeMediaUseReferences =>
      $$NativeMediaUseReferencesTableTableManager(
          _db, _db.nativeMediaUseReferences);
  $$NativeMediaRetirementRowsTableTableManager get nativeMediaRetirementRows =>
      $$NativeMediaRetirementRowsTableTableManager(
          _db, _db.nativeMediaRetirementRows);
}
