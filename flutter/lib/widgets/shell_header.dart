import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../l10n/app_localizations.dart';
import '../models/pet.dart';
import '../theme/tokens.dart';
import 'common/pet_avatar.dart';

class ShellHeader extends StatelessWidget {
  const ShellHeader({
    super.key,
    required this.pet,
    required this.onPetTap,
    required this.onReportTap,
    required this.onAiTap,
    required this.onSettingsTap,
  });

  final Pet? pet;
  final VoidCallback onPetTap;
  final VoidCallback onReportTap;
  final VoidCallback onAiTap;
  final VoidCallback onSettingsTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;
    final headerBg = isDark ? Colors.black : primary;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        systemStatusBarContrastEnforced: false,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
      ),
      child: Material(
        color: Colors.transparent,
        child: Container(
          decoration: BoxDecoration(color: headerBg),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: HayPetSpacing.lg, vertical: HayPetSpacing.sm),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: onPetTap,
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        shape: BoxShape.circle,
                      ),
                      child: PetAvatar(pet: pet, size: 36),
                    ),
                  ),
                  const SizedBox(width: HayPetSpacing.md),
                  Expanded(
                    child: GestureDetector(
                      onTap: onPetTap,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Hay!Pet',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            pet?.name ?? l10n.petSelectHint,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.7),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  _HeaderIcon(
                    icon: Icons.auto_awesome,
                    onTap: onReportTap,
                  ),
                  const SizedBox(width: HayPetSpacing.sm),
                  _HeaderIcon(
                    icon: Icons.bolt_outlined,
                    onTap: onAiTap,
                  ),
                  const SizedBox(width: HayPetSpacing.sm),
                  _HeaderIcon(
                    icon: Icons.settings_outlined,
                    onTap: onSettingsTap,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HeaderIcon extends StatelessWidget {
  const _HeaderIcon({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.15),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: Colors.white, size: HayPetIconSize.sm),
      ),
    );
  }
}
