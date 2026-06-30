import 'package:flutter/material.dart';

import '../models/pet.dart';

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
    'food' => '食品',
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
    'checkup' => '体检',
    'deworming' => '驱虫',
    'illness' => '生病',
    'surgery' => '手术',
    'other' => '其他',
    _ => value,
  };
}

String feedingSummary(Pet pet) {
  final started = pet.contractDate?.trim();
  final age = ageText(pet.contractDate);
  final parts = <String>[];
  if (started != null && started.isNotEmpty) {
    parts.add('开始饲养：$started');
  }
  if (age != null && age.isNotEmpty) {
    parts.add('已饲养 $age');
  }
  return parts.isEmpty ? '饲养时间待补充' : parts.join(' · ');
}

String petSubtitle(Pet pet) {
  final parts = <String>[
    displayPetType(pet.type),
  ];

  final species = displaySpecies(pet.species);
  if (species != '未填写') {
    parts.add(species);
  }

  final color = displayColor(pet.color);
  if (color != '未填写') {
    parts.add(color);
  }

  final age = ageText(pet.birthDate);
  if (age != null && age.isNotEmpty) {
    parts.add(age);
  }

  final text = parts.where((part) => part.trim().isNotEmpty).join(' · ');
  return text.isEmpty ? '档案待补充' : text;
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
  if (years <= 0) return '$months 个月';
  if (months <= 0) return '$years 岁';
  return '$years 岁 $months 个月';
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
