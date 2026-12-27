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
    final scheme = Theme.of(context).colorScheme;
    final statusColor = changeUp == false
        ? HayPetSemantic.warning(context)
        : HayPetSemantic.info(context);
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints:
              BoxConstraints(minHeight: 118 + (scale - 1).clamp(0, 2) * 70),
          child: Padding(
            padding: const EdgeInsets.all(HayPetSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(icon, color: color, size: 22),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(label,
                          style:
                              Theme.of(context).textTheme.labelLarge?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                    fontWeight: FontWeight.w600,
                                  )),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(value,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w800,
                        )),
                if (change != null) ...[
                  const SizedBox(height: 4),
                  Text(change!,
                      style: TextStyle(
                        color: statusColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      )),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
