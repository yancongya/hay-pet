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
    final headerBg = HayPetSurface.header(context);
    final borderColor = HayPetBorder.divider(context);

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
          decoration: BoxDecoration(
            color: headerBg,
            border: Border(
              bottom: BorderSide(color: borderColor, width: 1),
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: HayPetSpacing.lg,
                vertical: 10,
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final isCompact = constraints.maxWidth < 360;
                  final headerTitle = GestureDetector(
                    onTap: onPetTap,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Hay!Pet',
                          style: TextStyle(
                            color: HayPetText.primary(context),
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
                            color: HayPetText.secondary(context),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  );

                  final avatar = GestureDetector(
                    onTap: onPetTap,
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.06)
                            : HayPetSurface.elevated(context),
                        border: Border.all(color: borderColor),
                        shape: BoxShape.circle,
                      ),
                      child: PetAvatar(pet: pet, size: 36),
                    ),
                  );

                  final actions = Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.end,
                    children: [
                      _HeaderIcon(
                        testKey: const ValueKey('header-annual-report'),
                        label: '年度报告',
                        icon: Icons.auto_awesome,
                        onTap: onReportTap,
                      ),
                      _HeaderIcon(
                        testKey: const ValueKey('header-ai'),
                        label: 'AI 助手',
                        icon: Icons.bolt_outlined,
                        onTap: onAiTap,
                      ),
                      _HeaderIcon(
                        testKey: const ValueKey('header-settings'),
                        label: '设置',
                        icon: Icons.settings_outlined,
                        onTap: onSettingsTap,
                      ),
                    ],
                  );

                  if (isCompact) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            avatar,
                            const SizedBox(width: HayPetSpacing.md),
                            Expanded(child: headerTitle),
                          ],
                        ),
                        const SizedBox(height: HayPetSpacing.sm),
                        actions,
                      ],
                    );
                  }

                  return Row(
                    children: [
                      avatar,
                      const SizedBox(width: HayPetSpacing.md),
                      Expanded(child: headerTitle),
                      actions,
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HeaderIcon extends StatelessWidget {
  const _HeaderIcon({
    required this.testKey,
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final Key testKey;
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Semantics(
      key: testKey,
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: isDark
                ? Colors.white.withValues(alpha: 0.06)
                : HayPetSurface.elevated(context),
            border: Border.all(color: HayPetBorder.divider(context)),
            shape: BoxShape.circle,
          ),
          child: Icon(
            icon,
            color: HayPetText.primary(context),
            size: HayPetIconSize.sm,
          ),
        ),
      ),
    );
  }
}
