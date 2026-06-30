import 'package:flutter/material.dart';

import '../models/pet.dart';
import '../theme/theme.dart';
import '../theme/tokens.dart';
import '../utils/pet_utils.dart';
import 'common/pet_avatar.dart';

class ProfileCard extends StatelessWidget {
  const ProfileCard({
    super.key,
    required this.pet,
    this.onTap,
  });

  final Pet pet;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(HayPetRadius.xl),
        child: Ink(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: isDark ? HayPetSurface.card(context) : Colors.white,
            borderRadius: BorderRadius.circular(HayPetRadius.xl),
            border: Border.all(
              color: isDark ? HayPetBorder.card(context) : HayPetColors.border,
              width: 1.5,
            ),
            boxShadow: isDark ? null : HayPetShadows.card,
          ),
          child: Row(
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [
                      primary,
                      Color.lerp(primary, const Color(0xFFFFF5EB), 0.6)!,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                padding: const EdgeInsets.all(3),
                child: PetAvatar(pet: pet, size: 66),
              ),
              const SizedBox(width: HayPetSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            pet.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _Tag(
                          text: displayPetType(pet.type),
                          background: HayPetSemantic.info(context)
                              .withValues(alpha: 0.12),
                          foreground: HayPetSemantic.info(context),
                        ),
                        const SizedBox(width: 6),
                        _Tag(
                          text: displayPetGender(pet.gender),
                          background: HayPetSemantic.warning(context)
                              .withValues(alpha: 0.12),
                          foreground: HayPetSemantic.warning(context),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      petSubtitle(pet),
                      style: TextStyle(
                        fontSize: 14,
                        color: HayPetText.secondary(context),
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '点击查看完整档案',
                      style: TextStyle(
                        fontSize: 12,
                        color: HayPetText.tertiary(context),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right,
                color: HayPetText.tertiary(context),
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({
    required this.text,
    required this.background,
    required this.foreground,
  });

  final String text;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: foreground,
        ),
      ),
    );
  }
}
