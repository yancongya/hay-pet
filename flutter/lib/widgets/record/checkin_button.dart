import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../providers/event_providers.dart';
import '../../theme/theme.dart';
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

    return SizedBox(
      height: size,
      child: FilledButton.tonalIcon(
        onPressed: () async {
          final success = await ref.read(eventStateProvider.notifier).completeCheckin(taskId);
          if (success) {
            onCompleted?.call();
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(isOverdue ? 'Check-in caught up!' : 'Check-in done!')),
              );
            }
          }
        },
        icon: Icon(
          isOverdue ? LucideIcons.calendarCheck : LucideIcons.checkCircle,
          size: 16,
        ),
        label: Text(
          isOverdue ? 'Catch Up' : 'Check In',
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        ),
        style: FilledButton.styleFrom(
          backgroundColor: isOverdue
              ? HayPetColors.error.withValues(alpha: 0.12)
              : HayPetColors.primaryBg,
          foregroundColor: isOverdue ? HayPetColors.error : HayPetColors.primary,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(HayPetRadius.sm)),
        ),
      ),
    );
  }
}
