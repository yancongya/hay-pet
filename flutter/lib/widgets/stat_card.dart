import 'package:flutter/material.dart';

import '../theme/theme.dart';
import '../theme/tokens.dart';

class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.color = HayPetColors.primary,
    this.change,
    this.changeUp,
    this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final String? change;
  final bool? changeUp;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final indicatorColor = changeUp == false
        ? HayPetSemantic.success(context)
        : HayPetSemantic.info(context);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(HayPetRadius.lg),
        child: Ink(
          decoration: BoxDecoration(
            color: isDark
                ? HayPetSurface.elevated(context)
                : color.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(HayPetRadius.lg),
            border: Border.all(
              color: color.withValues(alpha: isDark ? 0.16 : 0.22),
              width: 1.2,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(HayPetSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(icon, color: Colors.white, size: 20),
                    ),
                    const Spacer(),
                    if (change != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: indicatorColor.withValues(alpha: 0.12),
                          borderRadius:
                              BorderRadius.circular(HayPetRadius.full),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              changeUp == false
                                  ? Icons.arrow_downward
                                  : Icons.arrow_upward,
                              size: 10,
                              color: indicatorColor,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              change!,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: indicatorColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const Spacer(),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: HayPetText.secondary(context),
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
