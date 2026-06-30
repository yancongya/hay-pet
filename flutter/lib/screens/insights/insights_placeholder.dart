import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/expense_providers.dart';
import '../../providers/event_providers.dart';
import '../../providers/pet_providers.dart';
import '../../providers/weight_providers.dart';
import '../../theme/tokens.dart';
import '../../utils/pet_utils.dart';
import '../../utils/weight_units.dart';
import '../../widgets/common/app_empty.dart';
import '../../widgets/common/section_card.dart';
import '../../widgets/record_tile.dart';
import '../../widgets/stat_card.dart';

class InsightsPlaceholder extends ConsumerWidget {
  const InsightsPlaceholder({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final petState = ref.watch(petStateProvider);
    final pet = petState.activePet;
    final weightState = ref.watch(weightStateProvider);
    final expenseState = ref.watch(expenseStateProvider);
    final eventState = ref.watch(eventStateProvider);

    if (pet == null) {
      return const AppEmpty(
        icon: Icons.insights_outlined,
        title: '先选择一只宠物，再查看洞察。',
      );
    }

    final weightRecords = weightState.filteredRecords;
    final recentEvents = eventState.sortedRecords
        .where((record) => !record.isCheckinTask)
        .take(4)
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '数据洞察',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 6),
              Text(
                '${pet.name} 的体重、花费和打卡会统一在这里聚合展示。',
                style: TextStyle(color: HayPetText.secondary(context)),
              ),
              const SizedBox(height: HayPetSpacing.lg),
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth >= 700 ? 4 : 2;
                  return GridView.count(
                    crossAxisCount: columns,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: HayPetSpacing.sm,
                    crossAxisSpacing: HayPetSpacing.sm,
                    childAspectRatio: 1.35,
                    children: [
                      StatCard(
                        label: '体重记录',
                        value: '${weightRecords.length}',
                        icon: Icons.monitor_weight_outlined,
                        color: const Color(0xFF21A67A),
                      ),
                      StatCard(
                        label: '平均体重',
                        value: weightRecords.isEmpty
                            ? '--'
                            : formatWeight(weightState.average, weightState.unit),
                        icon: Icons.show_chart_outlined,
                        color: const Color(0xFF3874D8),
                      ),
                      StatCard(
                        label: '总花费',
                        value: expenseState.records.isEmpty
                            ? '--'
                            : '¥${expenseState.totalAmount.toStringAsFixed(0)}',
                        icon: Icons.payments_outlined,
                        color: const Color(0xFFC45C84),
                      ),
                      StatCard(
                        label: '打卡次数',
                        value:
                            '${eventState.records.where((r) => r.isCheckinRecord).length}',
                        icon: Icons.check_circle_outline,
                        color: const Color(0xFFF28D34),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: HayPetSpacing.lg),
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '最近变化',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 12),
              if (recentEvents.isEmpty)
                const AppEmpty(
                  icon: Icons.auto_graph_outlined,
                  title: '还没有可分析的数据。',
                )
              else
                for (final event in recentEvents)
                  Padding(
                    padding: const EdgeInsets.only(bottom: HayPetSpacing.sm),
                    child: RecordTile(
                      title: event.description,
                      subtitle: event.recordType,
                      icon: event.isCheckinRecord
                          ? Icons.check_circle_outline
                          : Icons.article_outlined,
                      iconColor: event.isCheckinRecord
                          ? const Color(0xFFF28D34)
                          : const Color(0xFF4B74C6),
                    ),
                  ),
            ],
          ),
        ),
      ],
    );
  }
}
