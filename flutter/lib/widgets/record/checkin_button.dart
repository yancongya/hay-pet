import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../providers/event_providers.dart';
import '../../theme/tokens.dart';

class CheckinButton extends ConsumerWidget {
  const CheckinButton({
    super.key,
    required this.taskId,
    this.onCompleted,
    this.size = 36,
  });

  final String taskId;
  final VoidCallback? onCompleted;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final eventState = ref.watch(eventStateProvider);
    final task = eventState.records.where((r) => r.id == taskId).firstOrNull;

    if (task == null) return const SizedBox.shrink();

    final countdown = eventState.getCountdown(task);
    final isOverdue = countdown < 0;

    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: size < 48 ? 48 : size),
      child: FilledButton.tonalIcon(
        onPressed: () async {
          final success = await ref
              .read(eventStateProvider.notifier)
              .completeCheckin(taskId);
          if (success) {
            onCompleted?.call();
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(isOverdue ? '已补卡' : '打卡成功')),
              );
            }
          }
        },
        icon: Icon(
          isOverdue ? LucideIcons.calendarCheck : LucideIcons.checkCircle,
          size: 16,
        ),
        label: Text(
          isOverdue ? '补卡' : '打卡',
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        ),
        style: FilledButton.styleFrom(
          backgroundColor: isOverdue
              ? Theme.of(context).colorScheme.errorContainer
              : Theme.of(context).colorScheme.primaryContainer,
          foregroundColor: isOverdue
              ? Theme.of(context).colorScheme.onErrorContainer
              : Theme.of(context).colorScheme.onPrimaryContainer,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(HayPetRadius.md)),
        ),
      ),
    );
  }
}
