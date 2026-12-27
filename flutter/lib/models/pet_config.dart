class PetConfig {
  const PetConfig({
    required this.schemaVersion,
    required this.version,
    required this.updatedAt,
    required this.units,
    required this.types,
    required this.breeds,
    required this.colors,
    required this.avatarPresets,
    this.catalogRevision = 1,
    this.accountOverrideVersion = 0,
    this.ageStages = const [],
    this.recordCategories = const {},
  });

  final String schemaVersion;
  final int version;
  final String? updatedAt;
  final int catalogRevision;
  final int accountOverrideVersion;
  final List<PetAgeStageConfig> ageStages;
  final PetConfigUnits units;
  final List<PetTypeConfig> types;
  final List<PetBreedConfig> breeds;
  final List<PetColorConfig> colors;
  final List<PetAvatarPreset> avatarPresets;
  final Map<String, List<TaxonomyItemConfig>> recordCategories;

  factory PetConfig.fromJson(Map<String, dynamic> json) {
    return PetConfig(
      schemaVersion: json['schema_version']?.toString() ?? '1.0.0',
      version: (json['version'] as num?)?.toInt() ?? 1,
      updatedAt: json['updated_at']?.toString(),
      catalogRevision: (json['catalog_revision'] as num?)?.toInt() ?? 1,
      accountOverrideVersion:
          (json['account_override_version'] as num?)?.toInt() ?? 0,
      ageStages:
          _list(json['age_stages']).map(PetAgeStageConfig.fromJson).toList(),
      units: PetConfigUnits.fromJson(_map(json['units'])),
      types: _list(json['types']).map(PetTypeConfig.fromJson).toList(),
      breeds: _list(json['breeds']).map(PetBreedConfig.fromJson).toList(),
      colors: _list(json['colors']).map(PetColorConfig.fromJson).toList(),
      avatarPresets:
          _list(json['avatar_presets']).map(PetAvatarPreset.fromJson).toList(),
      recordCategories: _taxonomyMap(json['record_categories']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'schema_version': schemaVersion,
      'version': version,
      'updated_at': updatedAt,
      'catalog_revision': catalogRevision,
      'account_override_version': accountOverrideVersion,
      'age_stages': ageStages.map((item) => item.toJson()).toList(),
      'units': units.toJson(),
      'types': types.map((item) => item.toJson()).toList(),
      'breeds': breeds.map((item) => item.toJson()).toList(),
      'colors': colors.map((item) => item.toJson()).toList(),
      'avatar_presets': avatarPresets.map((item) => item.toJson()).toList(),
      'record_categories': recordCategories.map(
        (key, value) =>
            MapEntry(key, value.map((item) => item.toJson()).toList()),
      ),
    };
  }

  List<PetTypeConfig> get enabledTypes =>
      types.where((item) => item.enabled).toList();

  List<PetBreedConfig> breedsForType(String type) {
    return breeds
        .where((item) => item.enabled && item.type == type)
        .toList(growable: false);
  }

  List<PetColorConfig> colorsForBreed(PetBreedConfig? breed) {
    if (breed == null || breed.colors.isEmpty) return colors;
    final allowed = breed.colors.toSet();
    return colors.where((item) => allowed.contains(item.id)).toList();
  }

  PetTypeConfig? typeById(String id) {
    for (final item in types) {
      if (item.id == id) return item;
    }
    return null;
  }

  PetBreedConfig? breedById(String? id) {
    if (id == null || id.isEmpty) return null;
    for (final item in breeds) {
      if (item.id == id) return item;
    }
    for (final item in breeds) {
      if (item.aliases.contains(id) || item.label == id) return item;
    }
    return null;
  }

  PetColorConfig? colorById(String? id) {
    if (id == null || id.isEmpty) return null;
    for (final item in colors) {
      if (item.id == id) return item;
    }
    return null;
  }

  List<TaxonomyItemConfig> taxonomyItems(String group,
      {bool includeDisabled = false}) {
    final items = recordCategories[group] ?? const <TaxonomyItemConfig>[];
    final filtered = includeDisabled
        ? items
        : items.where((item) => item.enabled).toList(growable: false);
    return [...filtered]..sort((a, b) {
        final sortCompare = a.sort.compareTo(b.sort);
        if (sortCompare != 0) return sortCompare;
        return a.label.compareTo(b.label);
      });
  }

  TaxonomyItemConfig? taxonomyItemById(String group, String? id) {
    if (id == null || id.isEmpty) return null;
    for (final item in taxonomyItems(group, includeDisabled: true)) {
      if (item.id == id || item.aliases.contains(id)) return item;
    }
    return null;
  }

  String taxonomyLabel(String group, String? id) {
    return taxonomyItemById(group, id)?.label ?? id ?? '';
  }
}

class PetAgeStageConfig {
  const PetAgeStageConfig(
      {required this.id, required this.label, this.maxMonths});
  final String id;
  final String label;
  final int? maxMonths;

  factory PetAgeStageConfig.fromJson(Map<String, dynamic> json) =>
      PetAgeStageConfig(
        id: json['id']?.toString() ?? '',
        label: json['label']?.toString() ?? '',
        maxMonths: (json['max_months'] as num?)?.toInt(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'max_months': maxMonths,
      };
}

class PetConfigUnits {
  const PetConfigUnits({
    this.weight = 'g',
    this.length = 'cm',
    this.currency = 'CNY',
  });

  final String weight;
  final String length;
  final String currency;

  factory PetConfigUnits.fromJson(Map<String, dynamic> json) {
    return PetConfigUnits(
      weight: json['weight']?.toString() ?? 'g',
      length: json['length']?.toString() ?? 'cm',
      currency: json['currency']?.toString() ?? 'CNY',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'weight': weight,
      'length': length,
      'currency': currency,
    };
  }
}

class PetTypeConfig {
  const PetTypeConfig({
    required this.id,
    required this.label,
    this.icon,
    this.enabled = true,
  });

  final String id;
  final String label;
  final String? icon;
  final bool enabled;

  factory PetTypeConfig.fromJson(Map<String, dynamic> json) {
    return PetTypeConfig(
      id: json['id']?.toString() ?? '',
      label: json['label']?.toString() ?? json['id']?.toString() ?? '',
      icon: json['icon']?.toString(),
      enabled: json['enabled'] != false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'label': label,
      if (icon != null) 'icon': icon,
      'enabled': enabled,
    };
  }
}

class PetBreedConfig {
  const PetBreedConfig({
    required this.id,
    required this.type,
    required this.label,
    this.size,
    this.enabled = true,
    this.weightRanges = const {},
    this.monthlyExpense = const {},
    this.commonEvents = const [],
    this.colors = const [],
    this.aliases = const [],
    this.lifespanYears = const {},
  });

  final String id;
  final String type;
  final String label;
  final String? size;
  final bool enabled;
  final Map<String, WeightRange> weightRanges;
  final Map<String, num> monthlyExpense;
  final List<String> commonEvents;
  final List<String> colors;
  final List<String> aliases;
  final Map<String, num> lifespanYears;

  WeightRange? get adultWeightRange => weightRanges['adult'];

  factory PetBreedConfig.fromJson(Map<String, dynamic> json) {
    final ranges = <String, WeightRange>{};
    for (final entry in _map(json['weight_ranges']).entries) {
      ranges[entry.key] = WeightRange.fromJson(_map(entry.value));
    }
    final expense = <String, num>{};
    for (final entry in _map(json['monthly_expense']).entries) {
      final value = entry.value;
      if (value is num) expense[entry.key] = value;
    }
    return PetBreedConfig(
      id: json['id']?.toString() ?? '',
      type: json['type']?.toString() ?? '',
      label: json['label']?.toString() ?? json['id']?.toString() ?? '',
      size: json['size']?.toString(),
      enabled: json['enabled'] != false,
      weightRanges: ranges,
      monthlyExpense: expense,
      commonEvents: _stringList(json['common_events']),
      colors: _stringList(json['colors']),
      aliases: _stringList(json['aliases']),
      lifespanYears: _map(json['lifespan_years'])
          .map((key, value) => MapEntry(key, value is num ? value : 0))
        ..removeWhere((key, value) => value <= 0),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type,
      'label': label,
      if (size != null) 'size': size,
      'enabled': enabled,
      'weight_ranges':
          weightRanges.map((key, value) => MapEntry(key, value.toJson())),
      'monthly_expense': monthlyExpense,
      'common_events': commonEvents,
      'colors': colors,
      if (aliases.isNotEmpty) 'aliases': aliases,
      if (lifespanYears.isNotEmpty) 'lifespan_years': lifespanYears,
    };
  }
}

class WeightRange {
  const WeightRange({
    required this.min,
    required this.max,
    required this.average,
  });

  final num min;
  final num max;
  final num average;

  factory WeightRange.fromJson(Map<String, dynamic> json) {
    return WeightRange(
      min: json['min'] is num ? json['min'] as num : 0,
      max: json['max'] is num ? json['max'] as num : 0,
      average: json['average'] is num ? json['average'] as num : 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {'min': min, 'max': max, 'average': average};
  }
}

class PetColorConfig {
  const PetColorConfig({
    required this.id,
    required this.label,
    this.hex,
  });

  final String id;
  final String label;
  final String? hex;

  factory PetColorConfig.fromJson(Map<String, dynamic> json) {
    return PetColorConfig(
      id: json['id']?.toString() ?? '',
      label: json['label']?.toString() ?? json['id']?.toString() ?? '',
      hex: json['hex']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'label': label,
      if (hex != null) 'hex': hex,
    };
  }
}

class PetAvatarPreset {
  const PetAvatarPreset({
    required this.id,
    required this.name,
    required this.asset,
  });

  final String id;
  final String name;
  final String asset;

  factory PetAvatarPreset.fromJson(Map<String, dynamic> json) {
    return PetAvatarPreset(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? json['label']?.toString() ?? '',
      asset: json['asset']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'asset': asset,
    };
  }
}

class TaxonomyItemConfig {
  const TaxonomyItemConfig({
    required this.id,
    required this.label,
    required this.icon,
    required this.color,
    required this.sort,
    this.enabled = true,
    this.aliases = const [],
    this.system = false,
    this.fixed = false,
  });

  final String id;
  final String label;
  final String icon;
  final String color;
  final int sort;
  final bool enabled;
  final List<String> aliases;
  final bool system;
  final bool fixed;

  factory TaxonomyItemConfig.fromJson(Map<String, dynamic> json) {
    return TaxonomyItemConfig(
      id: json['id']?.toString() ?? '',
      label: json['label']?.toString() ?? json['id']?.toString() ?? '',
      icon: json['icon']?.toString() ?? 'MoreHorizontal',
      color: json['color']?.toString() ?? '#64748b',
      sort: (json['sort'] as num?)?.toInt() ?? 999,
      enabled: json['enabled'] != false,
      aliases: _stringList(json['aliases']),
      system: json['system'] == true,
      fixed: json['fixed'] == true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'label': label,
      'icon': icon,
      'color': color,
      'sort': sort,
      'enabled': enabled,
      if (aliases.isNotEmpty) 'aliases': aliases,
      if (system) 'system': system,
      if (fixed) 'fixed': fixed,
    };
  }
}

Map<String, List<TaxonomyItemConfig>> _taxonomyMap(Object? value) {
  final raw = _map(value);
  return raw.map(
    (key, value) => MapEntry(
      key,
      _list(value).map(TaxonomyItemConfig.fromJson).toList(growable: false),
    ),
  );
}

Map<String, dynamic> _map(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) {
    return value.map((key, value) => MapEntry(key.toString(), value));
  }
  return {};
}

List<Map<String, dynamic>> _list(Object? value) {
  if (value is! List) return const [];
  return value.map((item) => _map(item)).toList(growable: false);
}

List<String> _stringList(Object? value) {
  if (value is! List) return const [];
  return value.map((item) => item.toString()).toList(growable: false);
}
