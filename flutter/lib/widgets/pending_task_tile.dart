import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';
import '../theme/tokens.dart';

class PendingTaskTile extends StatelessWidget {
  const PendingTaskTile({
    super.key,
    required this.title,
    required this.countdown,
    required this.onCheckin,
  });

  final String title;
  final int countdown;
  final VoidCallback onCheckin;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isOverdue = countdown < 0;
    final isToday = countdown == 0;

    final statusColor = isOverdue
        ? HayPetSemantic.error(context)
        : isToday
            ? HayPetSemantic.warning(context)
            : HayPetText.secondary(context);

    final statusText = isOverdue
        ? l10n.ageLessThanMonth
        : isToday
            ? l10n.ageToday
            : '$countdown';

    return InkWell(
      onTap: onCheckin,
      borderRadius: BorderRadius.circular(HayPetRadius.lg),
      child: Container(
        padding: const EdgeInsets.all(HayPetSpacing.md),
        decoration: BoxDecoration(
          color: HayPetSurface.elevated(context),
          borderRadius: BorderRadius.circular(HayPetRadius.lg),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: (isOverdue
                        ? HayPetSemantic.error(context)
                        : HayPetSemantic.warning(context))
                    .withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.event_available,
                color: isOverdue
                    ? HayPetSemantic.error(context)
                    : HayPetSemantic.warning(context),
                size: 20,
              ),
            ),
            const SizedBox(width: HayPetSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Icon(Icons.schedule, size: 12, color: statusColor),
                      const SizedBox(width: 4),
                      Text(
                        statusText,
                        style: TextStyle(fontSize: 12, color: statusColor),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Text(
              isOverdue ? '补卡' : '打卡',
              style: TextStyle(
                color: isOverdue
                    ? HayPetSemantic.error(context)
                    : Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
