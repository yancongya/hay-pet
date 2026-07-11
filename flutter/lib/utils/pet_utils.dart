import '../models/pet.dart';

const List<String> _petTagPalette = [
  '#FF5722',
  '#E91E63',
  '#9C27B0',
  '#673AB7',
  '#3F51B5',
  '#2196F3',
  '#03A9F4',
  '#00BCD4',
  '#009688',
  '#4CAF50',
  '#8BC34A',
  '#CDDC39',
  '#FFC107',
  '#FF9800',
  '#795548',
  '#607D8B',
  '#F44336',
  '#00E676',
  '#FF4081',
  '#536DFE',
];

String petTagColor(String tag) {
  final normalized = tag.trim().toLowerCase();
  if (normalized.isEmpty) return _petTagPalette.first;
  var hash = 0;
  for (final codeUnit in normalized.codeUnits) {
    hash = 0x1fffffff & (hash + codeUnit);
    hash = 0x1fffffff & (hash + ((0x0007ffff & hash) << 10));
    hash ^= (hash >> 6);
  }
  hash = 0x1fffffff & (hash + ((0x03ffffff & hash) << 3));
  hash ^= (hash >> 11);
  hash = 0x1fffffff & (hash + ((0x00003fff & hash) << 15));
  return _petTagPalette[hash % _petTagPalette.length];
}

String displayPetType(String type) {
  return switch (type) {
    'parrot' => '鹦鹉',
    'cat' => '猫',
    'dog' => '狗',
    'bird' => '鸟类',
    _ => '其他',
  };
}

String displayPetGender(String gender) {
  return switch (gender) {
    'male' => '公',
    'female' => '母',
    _ => '未知',
  };
}

String displaySpecies(String? species) {
  final value = species?.trim();
  if (value == null || value.isEmpty) return '未填写';
  return switch (value) {
    'budgerigar' => '虎皮鹦鹉',
    'cockatiel' => '玄凤鹦鹉',
    'lovebird' => '牡丹鹦鹉',
    'parrot' => '鹦鹉',
    'british_shorthair' => '英国短毛猫',
    'american_shorthair' => '美国短毛猫',
    'ragdoll' => '布偶猫',
    'maine_coon' => '缅因猫',
    'tabby' => '虎斑',
    'persian' => '波斯猫',
    _ => value.replaceAll('_', ' '),
  };
}

String displayColor(String? color) {
  final value = color?.trim();
  if (value == null || value.isEmpty) return '未填写';
  return switch (value) {
    'green' => '绿色',
    'blue' => '蓝色',
    'white' => '白色',
    'black' => '黑色',
    'yellow' => '黄色',
    'gray' => '灰色',
    'orange' => '橙色',
    _ => value.replaceAll('_', ' '),
  };
}

String displayExpenseCategory(String? category) {
  final value = category?.trim();
  if (value == null || value.isEmpty) return '未填写';
  return switch (value) {
    'food' => '食物',
    'medical' => '医疗',
    'grooming' => '美容',
    'toys' => '玩具',
    'supplies' => '用品',
    'other' => '其他',
    _ => value,
  };
}

String displayEventType(String? type) {
  final value = type?.trim();
  if (value == null || value.isEmpty) return '未填写';
  return switch (value) {
    'vaccination' => '疫苗',
    'vaccine' => '疫苗',
    'checkup' => '体检',
    'deworming' => '驱虫',
    'bathing' => '洗澡',
    'training' => '训练',
    'grooming' => '美容',
    'illness' => '生病',
    'surgery' => '手术',
    'checkin' => '打卡',
    'profile_change' => '档案更新',
    'settings_change' => '设置更新',
    'system' => '系统日志',
    'other' => '其他',
    _ => value,
  };
}

String feedingSummary(Pet pet) {
  final started = pet.contractDate?.trim();
  final duration = contractDurationText(pet.contractDate);
  final parts = <String>[];
  if (started != null && started.isNotEmpty) {
    parts.add('开始饲养：$started');
  }
  if (duration != null && duration.isNotEmpty) {
    parts.add('已饲养 $duration');
  }
  return parts.isEmpty ? '饲养时间待补充' : parts.join(' · ');
}

String petSubtitle(Pet pet) {
  final age = ageText(pet.birthDate);
  final color = displayColor(pet.color);
  final species = displaySpecies(pet.species);
  final contract = contractDurationText(pet.contractDate);

  final breedText = [color, species]
      .where((part) => part != '未填写' && part.trim().isNotEmpty)
      .join('');

  final parts = <String>[];
  if (age != null && age.isNotEmpty) {
    parts.add(age);
  }
  if (breedText.isNotEmpty) {
    parts.add('的$breedText一枚');
  }

  final sentence = parts.join('');
  if (contract == null || contract.isEmpty) {
    return sentence.isEmpty ? '档案待补充' : sentence;
  }
  if (sentence.isEmpty) {
    return '已签订契约$contract';
  }
  return '$sentence，已签订契约$contract';
}

String? ageText(String? dateText) {
  if (dateText == null || dateText.isEmpty) return null;

  final date = DateTime.tryParse(dateText);
  if (date == null) return dateText;

  final now = DateTime.now();
  var years = now.year - date.year;
  var months = now.month - date.month;
  if (now.day < date.day) {
    months -= 1;
  }
  if (months < 0) {
    years -= 1;
    months += 12;
  }

  if (years <= 0 && months <= 0) return '不足1个月';
  if (years <= 0) return '$months个月';
  if (months <= 0) return '$years岁';
  return '$years岁$months个月';
}

String? contractDurationText(String? dateText) {
  if (dateText == null || dateText.isEmpty) return null;

  final date = DateTime.tryParse(dateText);
  if (date == null) return dateText;

  final now = DateTime.now();
  var years = now.year - date.year;
  var months = now.month - date.month;
  if (now.day < date.day) {
    months -= 1;
  }
  if (months < 0) {
    years -= 1;
    months += 12;
  }

  if (years <= 0 && months <= 0) return '不足1个月';
  if (years <= 0) return '$months个月';
  if (months <= 0) return '$years年';
  return '$years年$months个月';
}

List<String> petPersonalityTags(Pet pet) {
  final source = pet.notes?.trim();
  if (source == null || source.isEmpty) return const [];

  final tags = source
      .split(RegExp(r'[，。；;、,\n\r\t ]+'))
      .map((part) => part.trim())
      .where((part) => part.isNotEmpty)
      .toList();

  if (tags.isEmpty) return const [];
  return tags.take(3).toList();
}

String recordSubtitle(String dateText, String? notes) {
  final date = DateTime.tryParse(dateText);
  final dateLabel = date == null
      ? dateText
      : '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  if (notes != null && notes.trim().isNotEmpty) {
    return '$dateLabel · ${notes.trim()}';
  }
  return dateLabel;
}
