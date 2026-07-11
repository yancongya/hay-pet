import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../l10n/app_localizations.dart';
import '../../providers/event_providers.dart';
import '../../providers/pet_config_provider.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../../utils/taxonomy_resolver.dart';
import 'checkin_button.dart';

class PendingTasksCard extends ConsumerWidget {
  const PendingTasksCard({super.key});

  String _countdownText(AppLocalizations l10n, int countdown) {
    if (countdown < 0) return l10n.taskOverdue(-countdown);
    if (countdown == 0) return l10n.taskToday;
    return l10n.taskUpcoming(countdown);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final eventState = ref.watch(eventStateProvider);
    final pendingTasks = eventState.pendingTasks;
    final taxonomy = TaxonomyResolver(ref.watch(petConfigProvider).config);

    if (pendingTasks.isEmpty) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: HayPetColors.bgElevated,
        borderRadius: BorderRadius.circular(HayPetRadius.md),
        border: Border.all(color: HayPetColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Row(
              children: [
                const Icon(
                  LucideIcons.calendarCheck,
                  size: 16,
                  color: HayPetColors.textSecondary,
                ),
                const SizedBox(width: 8),
                Text(
                  l10n.pendingTasks,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: HayPetColors.textSecondary,
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(
                    color: HayPetColors.primaryBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${pendingTasks.length}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: HayPetColors.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          ...pendingTasks.map((task) {
            final countdown = eventState.getCountdown(task);
            final isOverdue = countdown < 0;
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: (isOverdue
                              ? HayPetColors.error
                              : HayPetColors.primary)
                          .withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isOverdue ? LucideIcons.alertCircle : LucideIcons.clock,
                      size: 16,
                      color:
                          isOverdue ? HayPetColors.error : HayPetColors.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          task.description.isNotEmpty
                              ? task.description
                              : taxonomy.eventLabel(task.recordType),
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                            color: HayPetColors.text,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _countdownText(l10n, countdown),
                          style: TextStyle(
                            fontSize: 12,
                            color: isOverdue
                                ? HayPetColors.error
                                : countdown == 0
                                    ? HayPetColors.warning
                                    : HayPetColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  CheckinButton(taskId: task.id, size: 34),
                ],
              ),
            );
          }),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
