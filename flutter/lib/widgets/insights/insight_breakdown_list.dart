import 'package:flutter/material.dart';

import '../../theme/tokens.dart';
import '../../utils/insights_metrics.dart';
import '../common/app_empty.dart';

class InsightBreakdownList extends StatelessWidget {
  const InsightBreakdownList({
    super.key,
    required this.title,
    required this.items,
    required this.color,
    this.valuePrefix = '',
    this.valueSuffix = '',
    this.emptyText = '暂无排行数据',
  });

  final String title;
  final List<InsightRankItem> items;
  final Color color;
  final String valuePrefix;
  final String valueSuffix;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const Spacer(),
            Text(
              '${items.length} 项',
              style: TextStyle(
                color: HayPetText.tertiary(context),
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: HayPetSpacing.md),
        if (items.isEmpty)
          AppEmpty(icon: Icons.stacked_bar_chart, title: emptyText)
        else
          for (var index = 0; index < items.take(6).length; index++)
            _BreakdownRow(
              item: items[index],
              index: index,
              color: color,
              valuePrefix: valuePrefix,
              valueSuffix: valueSuffix,
            ),
      ],
    );
  }
}

class _BreakdownRow extends StatelessWidget {
  const _BreakdownRow({
    required this.item,
    required this.index,
    required this.color,
    required this.valuePrefix,
    required this.valueSuffix,
  });

  final InsightRankItem item;
  final int index;
  final Color color;
  final String valuePrefix;
  final String valueSuffix;

  @override
  Widget build(BuildContext context) {
    final percent = (item.percent * 100).clamp(0, 100);
    final valueText = item.value % 1 == 0
        ? item.value.toStringAsFixed(0)
        : item.value.toStringAsFixed(1);

    return Padding(
      padding: const EdgeInsets.only(bottom: HayPetSpacing.md),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color.withValues(alpha: index < 3 ? 0.16 : 0.08),
              borderRadius: BorderRadius.circular(HayPetRadius.full),
            ),
            child: Text(
              '${index + 1}',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                color: color,
              ),
            ),
          ),
          const SizedBox(width: HayPetSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ),
                    const SizedBox(width: HayPetSpacing.sm),
                    Text(
                      '$valuePrefix$valueText$valueSuffix',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: color,
                          ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(HayPetRadius.full),
                  child: LinearProgressIndicator(
                    value: item.percent.clamp(0, 1),
                    minHeight: 6,
                    backgroundColor: color.withValues(alpha: 0.10),
                    valueColor: AlwaysStoppedAnimation<Color>(color),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${percent.toStringAsFixed(1)}%',
                  style: TextStyle(
                    fontSize: 11,
                    color: HayPetText.tertiary(context),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
