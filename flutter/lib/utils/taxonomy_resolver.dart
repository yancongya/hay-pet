import 'package:flutter/material.dart';

import '../models/pet_config.dart';
import '../models/user_tag.dart';
import '../repositories/default_pet_config.dart';
import 'pet_utils.dart';

class TaxonomyResolver {
  const TaxonomyResolver(this.config, {this.userTags = const []});

  final PetConfig config;
  final List<UserTag> userTags;

  List<TaxonomyItemConfig> items(String group) {
    final configured = config.taxonomyItems(group);
    if (configured.isNotEmpty) return configured;
    return defaultPetConfig.taxonomyItems(group);
  }

  TaxonomyItemConfig? item(String group, String? id) {
    final value = id?.trim();
    if (value == null || value.isEmpty) return null;
    return config.taxonomyItemById(group, value) ??
        defaultPetConfig.taxonomyItemById(group, value);
  }

  String label(String group, String? id, {String emptyLabel = '未填写'}) {
    final value = id?.trim();
    if (value == null || value.isEmpty) return emptyLabel;
    return item(group, value)?.label ?? value;
  }

  String expenseLabel(String? id) {
    final value = id?.trim();
    if (value == null || value.isEmpty) return '未填写';
    return item('expense', value)?.label ?? displayExpenseCategory(value);
  }

  String eventLabel(String? id) {
    final value = id?.trim();
    if (value == null || value.isEmpty) return '未填写';
    return item('event', value)?.label ?? displayEventType(value);
  }

  String photoTagLabel(String? idOrLabel) {
    final value = idOrLabel?.trim();
    if (value == null || value.isEmpty) return '';
    return _photoUserTag(value)?.name ?? _photoTagItem(value)?.label ?? value;
  }

  String photoTagId(String? idOrLabel) {
    final value = idOrLabel?.trim();
    if (value == null || value.isEmpty) return '';
    return _photoUserTag(value)?.id ?? _photoTagItem(value)?.id ?? value;
  }

  bool isFixedPhotoTag(String value) =>
      _photoUserTag(value) == null && (_photoTagItem(value)?.fixed ?? false);

  Color photoTagColor(String value, {Color fallback = Colors.grey}) =>
      parseTaxonomyColor(
        _photoUserTag(value)?.color ?? _photoTagItem(value)?.color,
        fallback: fallback,
      );

  UserTag? _photoUserTag(String value) {
    final normalized = value.trim().toLowerCase();
    final tags = userTags
        .where((tag) => tag.scope == UserTagScope.photo && !tag.isDeleted);
    for (final tag in tags) {
      if (tag.id == value) return tag;
    }
    for (final tag in tags) {
      if (tag.name.trim().toLowerCase() == normalized ||
          tag.normalizedName == normalized) {
        return tag;
      }
    }
    return null;
  }

  List<TaxonomyItemConfig> get fixedPhotoTags {
    return items('photo_tags').where((item) => item.fixed).toList();
  }

  Color colorOf(String group, String? id, {Color fallback = Colors.grey}) {
    final color = item(group, id)?.color;
    return parseTaxonomyColor(color, fallback: fallback);
  }

  TaxonomyItemConfig? _photoTagItem(String value) {
    final found = item('photo_tags', value);
    if (found != null) return found;
    for (final candidate in items('photo_tags')) {
      if (candidate.label == value) return candidate;
    }
    return null;
  }
}

Color parseTaxonomyColor(String? value, {Color fallback = Colors.grey}) {
  final normalized = value?.trim().replaceFirst('#', '');
  if (normalized == null || normalized.isEmpty) return fallback;
  final parsed = int.tryParse(
    normalized.length == 6 ? 'ff$normalized' : normalized,
    radix: 16,
  );
  if (parsed == null) return fallback;
  return Color(parsed);
}
