import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../theme/tokens.dart';

class HayPetBottomBar extends StatelessWidget {
  const HayPetBottomBar({
    super.key,
    required this.currentIndex,
    required this.onTabTap,
    required this.onCenterTap,
  });

  final int currentIndex;
  final ValueChanged<int> onTabTap;
  final VoidCallback onCenterTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final primaryColor = Theme.of(context).colorScheme.primary;
    final scheme = Theme.of(context).colorScheme;
    final inactiveColor = scheme.onSurfaceVariant;
    final horizontalPadding =
        MediaQuery.sizeOf(context).width < 360 ? 8.0 : 16.0;
    final labelHeight = MediaQuery.textScalerOf(context).scale(11) * 2.5;
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final surfaceColor = HayPetSurface.card(context);

    return SafeArea(
      top: false,
      child: Padding(
        padding:
            EdgeInsets.fromLTRB(horizontalPadding, 4, horizontalPadding, 8),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Material(
              color: surfaceColor,
              borderRadius: BorderRadius.circular(24),
              clipBehavior: Clip.antiAlias,
              child: SizedBox(
                height: 48 + labelHeight,
                child: Row(
                  children: [
                    _buildTabItem(
                      index: 0,
                      icon: Icons.home_outlined,
                      activeIcon: Icons.home,
                      label: l10n.tabHome,
                      isActive: currentIndex == 0,
                      primaryColor: primaryColor,
                      inactiveColor: inactiveColor,
                      reducedMotion: reducedMotion,
                    ),
                    _buildTabItem(
                      index: 1,
                      icon: Icons.receipt_long_outlined,
                      activeIcon: Icons.receipt_long,
                      label: l10n.tabDetails,
                      isActive: currentIndex == 1,
                      primaryColor: primaryColor,
                      inactiveColor: inactiveColor,
                      reducedMotion: reducedMotion,
                    ),
                    _buildCenterTabItem(
                      label: l10n.recordAdd,
                      onPrimary: scheme.onPrimary,
                      primaryColor: primaryColor,
                      inactiveColor: inactiveColor,
                    ),
                    _buildTabItem(
                      index: 2,
                      icon: Icons.insights_outlined,
                      activeIcon: Icons.insights,
                      label: l10n.tabInsights,
                      isActive: currentIndex == 2,
                      primaryColor: primaryColor,
                      inactiveColor: inactiveColor,
                      reducedMotion: reducedMotion,
                    ),
                    _buildTabItem(
                      index: 3,
                      icon: Icons.school_outlined,
                      activeIcon: Icons.school,
                      label: l10n.tabOnlineLessons,
                      isActive: currentIndex == 3,
                      primaryColor: primaryColor,
                      inactiveColor: inactiveColor,
                      reducedMotion: reducedMotion,
                    ),
                    _buildTabItem(
                      index: 4,
                      icon: Icons.photo_library_outlined,
                      activeIcon: Icons.photo_library,
                      label: l10n.tabPhotos,
                      isActive: currentIndex == 4,
                      primaryColor: primaryColor,
                      inactiveColor: inactiveColor,
                      reducedMotion: reducedMotion,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTabItem({
    required int index,
    required IconData icon,
    required IconData activeIcon,
    required String label,
    required bool isActive,
    required bool reducedMotion,
    required Color primaryColor,
    required Color inactiveColor,
  }) {
    final iconColor = isActive ? primaryColor : inactiveColor;

    return Expanded(
      child: Semantics(
        selected: isActive,
        button: true,
        child: Tooltip(
          message: label,
          excludeFromSemantics: true,
          child: InkWell(
            key: ValueKey('bottom-tab-$index'),
            onTap: () => onTabTap(index),
            child: SizedBox(
              height: double.infinity,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AnimatedContainer(
                    duration:
                        reducedMotion ? Duration.zero : HayPetDuration.fast,
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: isActive
                          ? primaryColor.withValues(alpha: 0.10)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(
                      isActive ? activeIcon : icon,
                      color: iconColor,
                      size: 21,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11,
                      color: iconColor,
                      fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCenterTabItem({
    required String label,
    required Color onPrimary,
    required Color primaryColor,
    required Color inactiveColor,
  }) {
    return Expanded(
      child: Semantics(
        button: true,
        child: Tooltip(
          message: label,
          excludeFromSemantics: true,
          child: InkWell(
            key: const ValueKey('bottom-add-record'),
            onTap: onCenterTap,
            child: SizedBox(
              height: double.infinity,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: primaryColor,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: primaryColor.withValues(alpha: 0.28),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Icon(Icons.add, color: onPrimary, size: 22),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11,
                      color: inactiveColor,
                      fontWeight: FontWeight.w500,
                    ),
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
