import 'package:flutter/material.dart';

import '../../models/pet.dart';
import 'media_image.dart';

class PetAvatar extends StatelessWidget {
  const PetAvatar({
    super.key,
    required this.pet,
    this.size = 40,
  }) : imageUrl = null;

  const PetAvatar.image({
    super.key,
    required this.imageUrl,
    this.size = 40,
  }) : pet = null;

  final Pet? pet;
  final String? imageUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final avatarUrl = (imageUrl ?? pet?.avatarUrl)?.trim();
    final fallback = pet != null && (avatarUrl == null || avatarUrl.isEmpty)
        ? Text(
            pet!.name.isNotEmpty ? pet!.name[0] : '?',
            style: TextStyle(
              color: scheme.onPrimaryContainer,
              fontWeight: FontWeight.w800,
              fontSize: size * 0.38,
            ),
          )
        : Icon(
            pet == null ? Icons.pets : iconForPet(pet!.type),
            color: scheme.onPrimaryContainer,
            size: size * 0.5,
          );
    Widget content = Center(child: fallback);
    Widget onError(
            BuildContext context, Object error, StackTrace? stackTrace) =>
        Center(child: fallback);
    if (avatarUrl != null && avatarUrl.isNotEmpty) {
      content = MediaImage(avatarUrl, fit: BoxFit.cover, errorBuilder: onError);
    }
    return SizedBox(
      width: size,
      height: size,
      child: CircleAvatar(
        backgroundColor: scheme.primaryContainer,
        radius: size / 2,
        child: ClipOval(child: SizedBox.expand(child: content)),
      ),
    );
  }
}

IconData iconForPet(String type) {
  return switch (type) {
    'cat' => Icons.cruelty_free,
    'dog' => Icons.pets,
    'parrot' || 'bird' => Icons.flutter_dash,
    _ => Icons.pets,
  };
}

String typeLabel(String type) {
  return switch (type) {
    'parrot' => '鹦鹉',
    'cat' => '猫',
    'dog' => '狗',
    'bird' => '鸟类',
    _ => '其他',
  };
}

String genderLabel(String gender) {
  return switch (gender) {
    'male' => '公',
    'female' => '母',
    _ => '未知',
  };
}

String displayValue(String? value) {
  if (value == null || value.trim().isEmpty) return '未填写';
  return value;
}
