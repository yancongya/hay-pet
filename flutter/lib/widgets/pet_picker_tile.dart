import 'package:flutter/material.dart';

import '../models/pet.dart';
import '../theme/tokens.dart';
import '../utils/pet_utils.dart';
import 'common/pet_avatar.dart';

class PetPickerTile extends StatelessWidget {
  const PetPickerTile({
    super.key,
    required this.pet,
    required this.selected,
    required this.onTap,
  });

  final Pet pet;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(HayPetRadius.lg),
      child: Container(
        padding: const EdgeInsets.all(HayPetSpacing.md),
        decoration: BoxDecoration(
          color: selected
              ? primary.withValues(alpha: 0.08)
              : HayPetSurface.elevated(context),
          borderRadius: BorderRadius.circular(HayPetRadius.lg),
          border: Border.all(
            color: selected ? primary : HayPetBorder.divider(context),
            width: 1.2,
          ),
        ),
        child: Row(
          children: [
            PetAvatar(pet: pet, size: 40),
            const SizedBox(width: HayPetSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    pet.name,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    petSubtitle(pet),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: HayPetText.secondary(context),
                    ),
                  ),
                ],
              ),
            ),
            if (selected)
              Icon(Icons.check_circle, color: primary)
            else
              Icon(
                Icons.radio_button_unchecked,
                color: HayPetText.tertiary(context),
              ),
          ],
        ),
      ),
    );
  }
}
