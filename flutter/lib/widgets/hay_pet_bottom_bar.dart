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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).colorScheme.primary;
    final inactiveColor = isDark ? Colors.white70 : Colors.black54;
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    const barHeight = 56.0;

    return SizedBox(
      height: barHeight + bottomPadding + 12,
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          bottom: bottomPadding + 12,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: HayPetSurface.card(context),
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.08),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: Row(
              children: [
                _buildTabItem(
                  context,
                  index: 0,
                  icon: Icons.home_outlined,
                  activeIcon: Icons.home,
                  label: l10n.tabHome,
                  isActive: currentIndex == 0,
                  primaryColor: primaryColor,
                  inactiveColor: inactiveColor,
                ),
                _buildTabItem(
                  context,
                  index: 1,
                  icon: Icons.pets_outlined,
                  activeIcon: Icons.pets,
                  label: l10n.tabProfile,
                  isActive: currentIndex == 1,
                  primaryColor: primaryColor,
                  inactiveColor: inactiveColor,
                ),
                _buildCenterTabItem(
                  context,
                  label: l10n.recordAdd,
                  inactiveColor: inactiveColor,
                ),
                _buildTabItem(
                  context,
                  index: 2,
                  icon: Icons.receipt_long_outlined,
                  activeIcon: Icons.receipt_long,
                  label: l10n.tabDetails,
                  isActive: currentIndex == 2,
                  primaryColor: primaryColor,
                  inactiveColor: inactiveColor,
                ),
                _buildTabItem(
                  context,
                  index: 3,
                  icon: Icons.insights_outlined,
                  activeIcon: Icons.insights,
                  label: l10n.tabInsights,
                  isActive: currentIndex == 3,
                  primaryColor: primaryColor,
                  inactiveColor: inactiveColor,
                ),
                _buildTabItem(
                  context,
                  index: 4,
                  icon: Icons.photo_library_outlined,
                  activeIcon: Icons.photo_library,
                  label: l10n.tabPhotos,
                  isActive: currentIndex == 4,
                  primaryColor: primaryColor,
                  inactiveColor: inactiveColor,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTabItem(
    BuildContext context, {
    required int index,
    required IconData icon,
    required IconData activeIcon,
    required String label,
    required bool isActive,
    required Color primaryColor,
    required Color inactiveColor,
  }) {
    final iconColor = isActive ? primaryColor : inactiveColor;

    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onTabTap(index),
        child: Center(
          child: AnimatedContainer(
            duration: HayPetDuration.fast,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
            decoration: BoxDecoration(
              color: isActive
                  ? primaryColor.withValues(alpha: 0.12)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(isActive ? activeIcon : icon, color: iconColor, size: 22),
                const SizedBox(height: 1),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  softWrap: false,
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    fontSize: 10,
                    color: iconColor,
                    fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCenterTabItem(
    BuildContext context, {
    required String label,
    required Color inactiveColor,
  }) {
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onCenterTap,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.add_circle_outline, color: inactiveColor, size: 22),
              const SizedBox(height: 1),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                softWrap: false,
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  fontSize: 10,
                  color: inactiveColor,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
