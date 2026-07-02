import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/pet.dart';
import '../providers/expense_providers.dart';
import '../providers/event_providers.dart';
import '../providers/weight_providers.dart';
import '../theme/tokens.dart';
import '../utils/pet_utils.dart';
import '../utils/weight_units.dart';
import 'common/app_empty.dart';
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
  });

  final Pet? pet;
  final VoidCallback onCreatePet;
  final VoidCallback onViewDetails;
  final VoidCallback? onViewProfile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentPet = pet;
    final weightState = ref.watch(weightStateProvider);
    final expenseState = ref.watch(expenseStateProvider);
    final eventState = ref.watch(eventStateProvider);

    final weightRecords = weightState.filteredRecords;
    final latest = weightState.latestWeight;
    final change = weightState.change;
    final pendingTasks = eventState.pendingTasks;

    final recentItems = _mergeRecent(
      weightRecords: weightRecords,
      weightUnit: weightState.unit,
      expenseRecords: expenseState.sortedRecords,
      eventRecords: eventState.sortedRecords,
    );

    final now = DateTime.now();
    final monthStart = DateTime(now.year, now.month, 1);
    final completedThisMonth = eventState.records.where((record) {
      if (!record.isCheckinRecord) return false;
      final date = DateTime.tryParse(record.date);
      return date != null &&
          !date.isBefore(DateTime(monthStart.year, monthStart.month, monthStart.day));
    }).length;

    final content = currentPet == null
        ? <Widget>[
            AppEmpty(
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
          ]
        : <Widget>[
            ProfileCard(
              pet: currentPet,
              onTap: onViewProfile ?? onViewDetails,
            ),
            const SizedBox(height: HayPetSpacing.lg),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 900 ? 4 : 2;
                return GridView.count(
                  crossAxisCount: columns,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: HayPetSpacing.sm,
                  crossAxisSpacing: HayPetSpacing.sm,
                  childAspectRatio: columns == 4 ? 1.18 : 1.42,
                  children: [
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
                      value: '${eventState.records.where((r) => !r.isCheckinTask).length}',
                      icon: Icons.list_alt_outlined,
                      color: const Color(0xFF3874D8),
                      change: '本月',
                      changeUp: true,
                      onTap: onViewDetails,
                    ),
                    StatCard(
                      label: '花费总计',
                      value: expenseState.records.isEmpty
                          ? '--'
                          : '¥${expenseState.totalAmount.toStringAsFixed(0)}',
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
                  ],
                );
              },
            ),
            const SizedBox(height: HayPetSpacing.xl),
            if (pendingTasks.isNotEmpty) const PendingTasksCard(),
            if (pendingTasks.isNotEmpty) const SizedBox(height: HayPetSpacing.md),
            Row(
              children: [
                Expanded(
                  child: Text('最近记录', style: HayPetTextStyles.title(context)),
                ),
                TextButton(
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
              for (final item in recentItems.take(5))
                Padding(
                  padding: const EdgeInsets.only(bottom: HayPetSpacing.sm),
                  child: RecordTile(
                    title: item.title,
                    subtitle: item.subtitle,
                    icon: item.icon,
                    iconColor: item.color,
                    onTap: onViewDetails,
                  ),
                ),
          ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        HayPetSpacing.lg,
        HayPetSpacing.lg,
        HayPetSpacing.lg,
        96,
      ),
      children: [
        WelcomeBanner(pet: pet),
        const SizedBox(height: HayPetSpacing.lg),
        ...content,
      ],
    );
  }

  List<_RecentItem> _mergeRecent({
    required List weightRecords,
    required WeightUnit weightUnit,
    required List expenseRecords,
    required List eventRecords,
  }) {
    final items = <_RecentItem>[];

    for (final r in weightRecords) {
      items.add(_RecentItem(
        date: r.date,
        title: formatWeight(r.weight, weightUnit),
        subtitle: r.notes?.trim().isNotEmpty == true ? r.notes!.trim() : '体重记录',
        icon: Icons.monitor_weight_outlined,
        color: const Color(0xFF21A67A),
      ));
    }

    for (final r in expenseRecords) {
      final note = r.notes?.trim().isNotEmpty == true ? r.notes!.trim() : '花费记录';
      items.add(_RecentItem(
        date: r.date,
        title: '¥${r.amount.toStringAsFixed(0)}',
        subtitle: '${displayExpenseCategory(r.category)} · $note',
        icon: Icons.payments_outlined,
        color: const Color(0xFF8B5CF6),
      ));
    }

    for (final r in eventRecords) {
      if (r.isCheckinTask) continue;
      final isCheckin = r.isCheckinRecord;
      final baseLabel = displayEventType(r.recordType);
      final note = r.notes?.trim().isNotEmpty == true ? ' · ${r.notes!.trim()}' : '';
      final title = isCheckin
          ? '打卡记录'
          : (r.description.isNotEmpty ? r.description : '事件记录');
      final subtitle = isCheckin
          ? '打卡项目：$baseLabel$note'
          : '$baseLabel$note';

      items.add(_RecentItem(
        date: r.date,
        title: title,
        subtitle: subtitle,
        icon: isCheckin ? Icons.check_circle_outline : Icons.article_outlined,
        color: isCheckin ? const Color(0xFFF28D34) : const Color(0xFF4B74C6),
      ));
    }

    items.sort((a, b) => b.date.compareTo(a.date));
    return items;
  }
}

class _RecentItem {
  final String date;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;

  const _RecentItem({
    required this.date,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
  });
}
