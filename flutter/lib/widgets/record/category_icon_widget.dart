import 'package:flutter/material.dart';
import '../../theme/theme.dart';
import '../../utils/lucide_icons.dart';

class CategoryIconWidget extends StatelessWidget {
  const CategoryIconWidget({
    super.key,
    required this.iconName,
    this.color = const Color(0xFF6b7280),
    this.selected = false,
    this.size = 52,
  });

  final String iconName;
  final Color color;
  final bool selected;
  final double size;

  @override
  Widget build(BuildContext context) {
    final iconData = resolveIcon(iconName);
    final iconSize = size * 0.42;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? color.withValues(alpha: 0.1) : HayPetColors.bgSecondary,
        border: selected
            ? Border.all(color: color, width: 2)
            : null,
        boxShadow: selected
            ? [BoxShadow(color: color.withValues(alpha: 0.3), blurRadius: 4, spreadRadius: 0)]
            : null,
      ),
      child: Icon(
        iconData,
        size: iconSize,
        color: selected ? color : HayPetColors.textSecondary,
      ),
    );
  }
}
