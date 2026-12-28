import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../l10n/app_localizations.dart';
import '../../providers/event_providers.dart';
import '../../providers/pet_config_provider.dart';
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
    final scheme = Theme.of(context).colorScheme;
    final eventState = ref.watch(eventStateProvider);
    final pendingTasks = eventState.pendingTasks;
    final taxonomy = TaxonomyResolver(ref.watch(petConfigProvider).config);

    if (pendingTasks.isEmpty) return const SizedBox.shrink();

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Row(
              children: [
                Icon(
                  LucideIcons.calendarCheck,
                  size: 16,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                Expanded(
                    child: Text(
                  l10n.pendingTasks,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurfaceVariant,
                  ),
                )),
                const SizedBox(width: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${pendingTasks.length}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: scheme.onPrimaryContainer,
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
                      color: (isOverdue ? scheme.error : scheme.primary)
                          .withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isOverdue ? LucideIcons.alertCircle : LucideIcons.clock,
                      size: 16,
                      color: isOverdue ? scheme.error : scheme.primary,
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
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                            color: scheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _countdownText(l10n, countdown),
                          style: TextStyle(
                            fontSize: 12,
                            color: isOverdue
                                ? scheme.error
                                : countdown == 0
                                    ? HayPetSemantic.warning(context)
                                    : scheme.onSurfaceVariant,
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
