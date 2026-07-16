import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/pet.dart';
import '../providers/pet_config_provider.dart';
import '../theme/theme.dart';
import '../theme/tokens.dart';
import '../utils/pet_utils.dart';
import 'common/pet_avatar.dart';

class ProfileCard extends ConsumerWidget {
  const ProfileCard({
    super.key,
    required this.pet,
    this.onTap,
  });

  final Pet pet;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;
    final tags = petPersonalityTags(pet);
    final visibleTags = tags.take(3).toList();
    final moreCount = tags.length - visibleTags.length;
    final age = ageText(pet.birthDate);
    final config = ref.watch(petConfigProvider).config;
    final color = config.colorById(pet.color)?.label ?? displayColor(pet.color);
    final species =
        config.breedById(pet.species)?.label ?? displaySpecies(pet.species);
    final contract = contractDurationText(pet.contractDate);
    final breedText = [color, species]
        .where((part) => part != '未填写' && part.trim().isNotEmpty)
        .join('');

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
                          text: displayPetGender(pet.gender),
                          background: HayPetSemantic.warning(context)
                              .withValues(alpha: 0.12),
                          foreground: HayPetSemantic.warning(context),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text.rich(
                      TextSpan(
                        children: [
                          if (age != null && age.isNotEmpty)
                            TextSpan(
                              text: age,
                              style: TextStyle(
                                color: HayPetSemantic.success(context),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          if (age != null && age.isNotEmpty)
                            TextSpan(
                              text: '的',
                              style: TextStyle(
                                color: HayPetText.secondary(context),
                              ),
                            ),
                          if (breedText.isNotEmpty)
                            TextSpan(
                              text: breedText,
                              style: TextStyle(
                                color: primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          if (breedText.isNotEmpty)
                            TextSpan(
                              text: '一枚',
                              style: TextStyle(
                                color: HayPetText.secondary(context),
                              ),
                            ),
                          if (contract != null && contract.isNotEmpty) ...[
                            TextSpan(
                              text: '，已签订契约',
                              style: TextStyle(
                                color: HayPetText.secondary(context),
                              ),
                            ),
                            TextSpan(
                              text: contract,
                              style: TextStyle(
                                color: HayPetSemantic.info(context),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ],
                      ),
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.35,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (visibleTags.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          ...visibleTags.map(
                            (tag) {
                              final chipColor = Color(
                                int.parse(
                                  petTagColor(tag).replaceFirst('#', '0xFF'),
                                ),
                              );
                              return _Tag(
                                text: tag,
                                background: chipColor.withValues(alpha: 0.12),
                                foreground: chipColor,
                              );
                            },
                          ),
                          if (moreCount > 0)
                            _Tag(
                              text: '+$moreCount',
                              background: HayPetText.tertiary(context)
                                  .withValues(alpha: 0.12),
                              foreground: HayPetText.secondary(context),
                            ),
                        ],
                      ),
                    ],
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
