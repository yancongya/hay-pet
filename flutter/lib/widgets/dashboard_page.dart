import '../utils/acquisition_expense.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/pet.dart';
import '../l10n/app_localizations.dart';
import '../providers/lesson_shortcut_provider.dart';
import '../providers/session_providers.dart';
import '../providers/expense_providers.dart';
import '../providers/event_providers.dart';
import '../providers/unified_records_provider.dart';
import '../providers/weight_providers.dart';
import '../theme/tokens.dart';
import '../utils/weight_units.dart';
import 'auth/demo_mode_button.dart';
import 'auth/account_auth_button.dart';
import 'common/app_empty.dart';
import 'common/preference_group.dart';
import 'profile_card.dart';
import 'record/pending_tasks_card.dart';
import 'record_tile.dart';
import 'stat_card.dart';
import 'welcome_banner.dart';

class DashboardPage extends ConsumerWidget {
  const DashboardPage({
    super.key,
    required this.pet,
    required this.onCreatePet,
    required this.onViewDetails,
    this.onViewProfile,
    this.onOpenLessons,
  });

  final Pet? pet;
  final VoidCallback onCreatePet;
  final VoidCallback onViewDetails;
  final VoidCallback? onViewProfile;
  final VoidCallback? onOpenLessons;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentPet = pet;
    final scheme = Theme.of(context).colorScheme;
    final accentLuminance = scheme.primary.computeLuminance();
    final surfaceLuminance = HayPetSurface.scaffold(context).computeLuminance();
    final accentContrast = accentLuminance > surfaceLuminance
        ? (accentLuminance + .05) / (surfaceLuminance + .05)
        : (surfaceLuminance + .05) / (accentLuminance + .05);
    final linkColor = accentContrast >= 4.5 ? scheme.primary : scheme.onSurface;
    final session = ref.watch(sessionProvider);
    final weightState = ref.watch(weightStateProvider);
    final expenseState = ref.watch(expenseStateProvider);
    final eventState = ref.watch(eventStateProvider);

    final weightRecords = weightState.records;
    final latest = weightState.latestWeightAcrossHistory;
    final change = weightState.changeAcrossHistory;
    final pendingTasks = eventState.pendingTasks;

    final recentItems = ref.watch(unifiedRecordsProvider);

    final now = DateTime.now();
    final monthStart = DateTime(now.year, now.month, 1);
    final completedThisMonth = eventState.records.where((record) {
      if (!record.isCheckinRecord) return false;
      final date = DateTime.tryParse(record.date);
      return date != null &&
          !date.isBefore(
            DateTime(monthStart.year, monthStart.month, monthStart.day),
          );
    }).length;

    final content = currentPet == null
        ? <Widget>[
            const AppEmpty(
              icon: Icons.pets_outlined,
              title: '还没有添加宠物',
              description: '先添加你的第一只宠物，首页会自动显示封面和档案。',
            ),
            const SizedBox(height: HayPetSpacing.md),
            FilledButton.icon(
              onPressed: onCreatePet,
              icon: const Icon(Icons.add),
              label: const Text('添加宠物'),
            ),
            if (session.isVisitor && !session.loading) ...[
              const SizedBox(height: HayPetSpacing.md),
              const AccountAuthButton(),
              const SizedBox(height: HayPetSpacing.sm),
              const DemoModeButton(variant: DemoModeButtonVariant.outlined),
            ],
          ]
        : <Widget>[
            ProfileCard(
              pet: currentPet,
              onTap: onViewProfile ?? onViewDetails,
            ),
            if (onOpenLessons != null &&
                (ref
                        .watch(lessonShortcutProvider(
                            lessonShortcutKey(currentPet)))
                        .valueOrNull ??
                    currentPet.type == 'parrot')) ...[
              const SizedBox(height: HayPetSpacing.md),
              _LessonShortcutCard(pet: currentPet, onTap: onOpenLessons!),
            ],
            const SizedBox(height: HayPetSpacing.lg),
            LayoutBuilder(
              builder: (context, constraints) {
                final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
                final columns = constraints.maxWidth >= 900
                    ? 4
                    : (constraints.maxWidth < 360 && scale > 1.3 ? 1 : 2);
                final cardWidth =
                    (constraints.maxWidth - (columns - 1) * HayPetSpacing.sm) /
                        columns;
                final cards = <Widget>[
                  StatCard(
                    label: '最新体重',
                    value: latest == null
                        ? '--'
                        : formatWeight(latest, weightState.unit),
                    icon: Icons.monitor_weight_outlined,
                    color: const Color(0xFF21A67A),
                    change: weightRecords.length >= 2
                        ? '${change >= 0 ? '+' : ''}${formatWeight(change.abs(), weightState.unit)}'
                        : null,
                    changeUp: change >= 0,
                    onTap: onViewDetails,
                  ),
                  StatCard(
                    label: '事件记录',
                    value:
                        '${eventState.records.where((r) => !r.isCheckinTask).length}',
                    icon: Icons.list_alt_outlined,
                    color: const Color(0xFF3874D8),
                    change: '本月',
                    changeUp: true,
                    onTap: onViewDetails,
                  ),
                  StatCard(
                    label: '花费总计',
                    value: expenseState.records.isEmpty &&
                            acquisitionExpense(currentPet) == null
                        ? '--'
                        : '¥${(expenseState.totalAmount + (acquisitionExpense(currentPet) ?? 0)).toStringAsFixed(0)}',
                    icon: Icons.payments_outlined,
                    color: const Color(0xFF8B5CF6),
                    change: expenseState.records.isEmpty ? null : '本月',
                    changeUp: true,
                    onTap: onViewDetails,
                  ),
                  StatCard(
                    label: '本月打卡',
                    value: '$completedThisMonth',
                    icon: Icons.check_circle_outline,
                    color: const Color(0xFFF28D34),
                    change: pendingTasks.isEmpty
                        ? '暂无待办'
                        : '${pendingTasks.length} 个待办',
                    changeUp: false,
                    onTap: onViewDetails,
                  ),
                ];
                return Wrap(
                  spacing: HayPetSpacing.sm,
                  runSpacing: HayPetSpacing.sm,
                  children: [
                    for (final card in cards)
                      SizedBox(width: cardWidth, child: card)
                  ],
                );
              },
            ),
            const SizedBox(height: HayPetSpacing.xl),
            if (pendingTasks.isNotEmpty) const PendingTasksCard(),
            if (pendingTasks.isNotEmpty)
              const SizedBox(height: HayPetSpacing.md),
            Row(
              children: [
                Expanded(
                  child: Text('最近记录', style: HayPetTextStyles.title(context)),
                ),
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: linkColor,
                  ),
                  onPressed: onViewDetails,
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('查看详情'),
                      SizedBox(width: 2),
                      Icon(Icons.chevron_right, size: 16),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: HayPetSpacing.sm),
            if (recentItems.isEmpty)
              const AppEmpty(
                icon: Icons.timeline,
                title: '还没有记录，点击底部中间按钮开始添加。',
              )
            else
              HayPetPreferenceGroup(children: [
                for (final item in recentItems.take(5))
                  RecordTile(
                    title: switch (item.type) {
                      'weight' => [
                          item.trailing,
                          if (item.trailingSuffix?.isNotEmpty == true)
                            item.trailingSuffix!
                        ].join(' '),
                      'expense' => item.trailing,
                      _ => item.title,
                    },
                    subtitle: item.type == 'weight'
                        ? item.subtitle
                        : item.type == 'expense'
                            ? '${item.title} · ${item.subtitle}'
                            : item.subtitle,
                    icon: item.icon,
                    iconColor: item.iconColor,
                    onTap: onViewDetails,
                  ),
              ]),
          ];

    return ListView(
      padding: HayPetTabLayout.scrollPadding,
      children: [
        if (session.isDemo) ...[
          const DemoModeExitCard(),
          const SizedBox(height: HayPetSpacing.sm),
        ],
        WelcomeBanner(pet: pet),
        const SizedBox(height: HayPetSpacing.lg),
        ...content,
      ],
    );
  }
}

class _LessonShortcutCard extends ConsumerWidget {
  const _LessonShortcutCard({required this.pet, required this.onTap});
  final Pet pet;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final schedule =
        ref.watch(lessonShortcutScheduleProvider(pet.id)).valueOrNull;
    final material = MaterialLocalizations.of(context);
    final subtitle = schedule != null && schedule.isAfter(DateTime.now())
        ? '${l10n.lessonNextPlayback}: ${material.formatShortDate(schedule)} ${material.formatTimeOfDay(TimeOfDay.fromDateTime(schedule))}'
        : l10n.lessonToolDescription;
    return HayPetPreferenceGroup(children: [
      ListTile(
        key: const ValueKey('dashboard-lesson-shortcut'),
        leading: Icon(Icons.record_voice_over_outlined,
            color: Theme.of(context).colorScheme.primary),
        title: Text(l10n.lessonToolTitle),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    ]);
  }
}
