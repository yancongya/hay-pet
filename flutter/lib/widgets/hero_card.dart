import 'package:flutter/material.dart';

import '../models/pet.dart';
import '../theme/tokens.dart';
import '../utils/pet_utils.dart';
import 'common/pet_avatar.dart';
import 'common/media_image.dart';

class HeroCard extends StatelessWidget {
  const HeroCard({
    super.key,
    required this.pet,
    this.onTap,
  });

  final Pet? pet;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasCover = pet?.coverUrl != null && pet!.coverUrl!.isNotEmpty;
    final primary = Theme.of(context).colorScheme.primary;
    final subtitle =
        pet == null ? '先选择一只宠物，首页会自动显示封面、标签和饲养信息。' : petSubtitle(pet!);
    final feedSummary = pet == null ? '饲养时间待补充' : feedingSummary(pet!);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(HayPetRadius.xl),
        child: Ink(
          height: 224,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(HayPetRadius.xl),
            boxShadow: isDark ? null : HayPetShadows.card,
            color: isDark ? HayPetSurface.card(context) : Colors.white,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(HayPetRadius.xl),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (hasCover)
                  MediaImage(
                    pet!.coverUrl!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => _FallbackBackground(
                      isDark: isDark,
                      primary: primary,
                    ),
                  )
                else
                  _FallbackBackground(isDark: isDark, primary: primary),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.black.withValues(alpha: hasCover ? 0.68 : 0.20),
                        Colors.black.withValues(alpha: hasCover ? 0.28 : 0.06),
                      ],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(HayPetSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          PetAvatar(pet: pet, size: 58),
                          const SizedBox(width: HayPetSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  pet?.name ?? '请选择宠物',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleLarge
                                      ?.copyWith(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w900,
                                      ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  subtitle,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.9),
                                    fontSize: 13,
                                    height: 1.25,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _MetaChip(
                            label:
                                '类型 ${pet == null ? '未填写' : displayPetType(pet!.type)}',
                          ),
                          _MetaChip(
                            label:
                                '品种 ${pet == null ? '未填写' : displaySpecies(pet!.species)}',
                          ),
                          _MetaChip(
                            label:
                                '性别 ${pet == null ? '未知' : displayPetGender(pet!.gender)}',
                          ),
                          _MetaChip(label: feedSummary),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '点击可查看完整档案',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.78),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FallbackBackground extends StatelessWidget {
  const _FallbackBackground({
    required this.isDark,
    required this.primary,
  });

  final bool isDark;
  final Color primary;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? [const Color(0xFF2A2520), const Color(0xFF1E1A16)]
              : [
                  primary,
                  Color.lerp(primary, const Color(0xFFFFF4E8), 0.35)!,
                ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Align(
        alignment: Alignment.centerRight,
        child: Padding(
          padding: const EdgeInsets.only(right: 16),
          child: Icon(
            Icons.pets,
            size: 88,
            color: Colors.white.withValues(alpha: 0.14),
          ),
        ),
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({
    required this.label,
  });

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(HayPetRadius.full),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
