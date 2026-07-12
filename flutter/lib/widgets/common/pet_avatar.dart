import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../models/pet.dart';
import '../../theme/theme.dart';
import '../../utils/media_resolver.dart';

class PetAvatar extends StatelessWidget {
  const PetAvatar({
    super.key,
    required this.pet,
    this.size = 40,
  });

  final Pet? pet;
  final double size;

  @override
  Widget build(BuildContext context) {
    final avatarUrl = pet?.avatarUrl?.trim();
    final defaultAsset = resolveDefaultAsset(avatarUrl);
    final svgAsset = defaultAsset?.toLowerCase().endsWith('.svg') == true
        ? defaultAsset
        : null;
    ImageProvider? imageProvider;
    if (defaultAsset != null && !defaultAsset.toLowerCase().endsWith('.svg')) {
      imageProvider = AssetImage(defaultAsset);
    } else if (defaultAsset == null &&
        avatarUrl != null &&
        shouldLoadAsNetworkImage(avatarUrl)) {
      imageProvider = NetworkImage(avatarUrl);
    }
    final hasImage = imageProvider != null || svgAsset != null;
    return SizedBox(
      width: size,
      height: size,
      child: CircleAvatar(
        backgroundColor: HayPetColors.primaryBg,
        radius: size / 2,
        foregroundImage: imageProvider,
        child: svgAsset != null
            ? ClipOval(
                child: SvgPicture.asset(
                  svgAsset,
                  width: size,
                  height: size,
                  fit: BoxFit.cover,
                ),
              )
            : pet == null || hasImage
                ? Icon(
                    pet == null ? Icons.pets : iconForPet(pet!.type),
                    color: HayPetColors.primary,
                    size: size * 0.5,
                  )
                : Text(
                    pet!.name.isNotEmpty ? pet!.name[0] : '?',
                    style: TextStyle(
                      color: HayPetColors.primary,
                      fontWeight: FontWeight.w800,
                      fontSize: size * 0.38,
                    ),
                  ),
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
