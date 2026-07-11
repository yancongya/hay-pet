import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/pet.dart';
import '../../providers/event_providers.dart';
import '../../providers/expense_providers.dart';
import '../../providers/pet_providers.dart';
import '../../providers/pet_config_provider.dart';
import '../../providers/weight_providers.dart';
import '../../theme/tokens.dart';
import '../../utils/insights_metrics.dart';
import '../../utils/weight_units.dart';
import '../reports/report_print_dialog.dart';
import '../../widgets/common/app_empty.dart';
import '../../widgets/common/section_card.dart';
import '../../widgets/insights/insight_breakdown_list.dart';
import '../../widgets/insights/insight_metric_grid.dart';
import '../../widgets/insights/insight_trend_card.dart';

class InsightsPlaceholder extends ConsumerStatefulWidget {
  const InsightsPlaceholder({super.key});

  @override
  ConsumerState<InsightsPlaceholder> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends ConsumerState<InsightsPlaceholder> {
  InsightType _type = InsightType.weight;
  InsightScope _scope = InsightScope.month;
  DateTime _focusDate = DateTime.now();

  void _setScope(InsightScope scope) {
    setState(() {
      _scope = scope;
      _focusDate = DateTime.now();
    });
  }

  void _shiftPeriod(int direction) {
    if (_scope == InsightScope.all) return;
    setState(() {
      _focusDate = shiftInsightFocus(_focusDate, _scope, direction);
    });
  }

  void _goLatest() {
    setState(() {
      _focusDate = DateTime.now();
    });
  }

  @override
  Widget build(BuildContext context) {
    final pet = ref.watch(petStateProvider).activePet;
    final weightState = ref.watch(weightStateProvider);
    final expenseState = ref.watch(expenseStateProvider);
    final eventState = ref.watch(eventStateProvider);
    final petConfig = ref.watch(petConfigProvider).config;

    if (pet == null) {
      return const AppEmpty(
        icon: Icons.insights_outlined,
        title: '先选择一只宠物，再查看洞察。',
      );
    }

    final metrics = buildInsightMetrics(
      weightState: weightState,
      expenseState: expenseState,
      eventState: eventState,
      scope: _scope,
      focusDate: _focusDate,
      pet: pet,
      petConfig: petConfig,
    );

    return ListView(
      padding: HayPetTabLayout.scrollPadding,
      children: [
        _InsightsControls(
          type: _type,
          scope: _scope,
          periodLabel: metrics.period.label,
          onTypeChanged: (type) => setState(() => _type = type),
          onScopeChanged: _setScope,
          onPrevious: () => _shiftPeriod(-1),
          onNext: () => _shiftPeriod(1),
          onLatest: _goLatest,
          onShare: () => _openReport(context, pet, metrics),
        ),
        const SizedBox(height: HayPetSpacing.md),
        SectionCard(
          child: _SummarySection(type: _type, metrics: metrics),
        ),
        SectionCard(
          child: _TrendSection(type: _type, metrics: metrics),
        ),
        SectionCard(
          child: _BreakdownSection(type: _type, metrics: metrics),
        ),
      ],
    );
  }

  Future<void> _openReport(
    BuildContext context,
    Pet pet,
    InsightMetrics metrics,
  ) {
    final kind = switch (_type) {
      InsightType.weight => FlutterReportKind.weight,
      InsightType.expense => FlutterReportKind.expense,
      InsightType.event => FlutterReportKind.event,
    };
    return ReportPrintDialog.show(
      context,
      kind: kind,
      pet: pet,
      metrics: metrics,
      year: _focusDate.year,
    );
  }
}

class _InsightsControls extends StatelessWidget {
  const _InsightsControls({
    required this.type,
    required this.scope,
    required this.periodLabel,
    required this.onTypeChanged,
    required this.onScopeChanged,
    required this.onPrevious,
    required this.onNext,
    required this.onLatest,
    required this.onShare,
  });

  final InsightType type;
  final InsightScope scope;
  final String periodLabel;
  final ValueChanged<InsightType> onTypeChanged;
  final ValueChanged<InsightScope> onScopeChanged;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onLatest;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      margin: EdgeInsets.zero,
      child: Column(
        children: [
          SizedBox(
            height: 42,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _TypeChip(
                  label: '体重',
                  icon: Icons.monitor_weight_outlined,
                  active: type == InsightType.weight,
                  onTap: () => onTypeChanged(InsightType.weight),
                ),
                const SizedBox(width: 8),
                _TypeChip(
                  label: '花费',
                  icon: Icons.payments_outlined,
                  active: type == InsightType.expense,
                  onTap: () => onTypeChanged(InsightType.expense),
                ),
                const SizedBox(width: 8),
                _TypeChip(
                  label: '事件',
                  icon: Icons.article_outlined,
                  active: type == InsightType.event,
                  onTap: () => onTypeChanged(InsightType.event),
                ),
                const SizedBox(width: 10),
                _IconButton(
                  tooltip: '分享',
                  icon: Icons.ios_share_outlined,
                  active: false,
                  onTap: onShare,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _ScopeButton(
                  selected: scope == InsightScope.month,
                  label: '月',
                  onTap: () => onScopeChanged(InsightScope.month),
                ),
                _ScopeButton(
                  selected: scope == InsightScope.quarter,
                  label: '季',
                  onTap: () => onScopeChanged(InsightScope.quarter),
                ),
                _ScopeButton(
                  selected: scope == InsightScope.year,
                  label: '年',
                  onTap: () => onScopeChanged(InsightScope.year),
                ),
                _ScopeButton(
                  selected: scope == InsightScope.all,
                  label: '全部',
                  onTap: () => onScopeChanged(InsightScope.all),
                ),
                const SizedBox(width: 12),
                _StepperButton(
                  tooltip: '上一周期',
                  onPressed: scope == InsightScope.all ? null : onPrevious,
                  icon: const Icon(Icons.chevron_left),
                ),
                const SizedBox(width: 6),
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 86),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: _insightPanelSurface(context),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _insightPanelBorder(context)),
                    ),
                    child: Text(
                      periodLabel,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: _insightPanelTextSecondary(context),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                _StepperButton(
                  tooltip: '下一周期',
                  onPressed: scope == InsightScope.all ? null : onNext,
                  icon: const Icon(Icons.chevron_right),
                ),
                const SizedBox(width: 6),
                TextButton(
                  onPressed: scope == InsightScope.all ? null : onLatest,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(46, 32),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text('最新'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TypeChip extends StatelessWidget {
  const _TypeChip({
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final foreground = active
        ? Theme.of(context).colorScheme.primary
        : _insightPanelTextSecondary(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(HayPetRadius.full),
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: active
                ? _insightPanelPrimaryBg(context)
                : _insightPanelSurface(context),
            borderRadius: BorderRadius.circular(HayPetRadius.full),
            border: Border.all(
              color: active
                  ? Theme.of(context).colorScheme.primary
                  : _insightPanelBorder(context),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: foreground),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: foreground,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScopeButton extends StatelessWidget {
  const _ScopeButton({
    required this.selected,
    required this.label,
    required this.onTap,
  });

  final bool selected;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(HayPetRadius.full),
        child: AnimatedContainer(
          duration: HayPetDuration.fast,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: selected
                ? _insightPanelPrimaryBg(context)
                : _insightPanelSurface(context),
            borderRadius: BorderRadius.circular(HayPetRadius.full),
            border: Border.all(
              color: selected ? color : _insightPanelBorder(context),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: selected ? color : _insightPanelTextSecondary(context),
            ),
          ),
        ),
      ),
    );
  }
}

class _IconButton extends StatelessWidget {
  const _IconButton({
    required this.tooltip,
    required this.icon,
    required this.active,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: active
                  ? _insightPanelPrimaryBg(context)
                  : _insightPanelSurface(context),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: active
                    ? Theme.of(context).colorScheme.primary
                    : _insightPanelBorder(context),
              ),
            ),
            child: Icon(
              icon,
              size: 18,
              color: active
                  ? Theme.of(context).colorScheme.primary
                  : _insightPanelTextSecondary(context),
            ),
          ),
        ),
      ),
    );
  }
}

class _StepperButton extends StatelessWidget {
  const _StepperButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final Widget icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: _insightPanelSurface(context),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _insightPanelBorder(context)),
            ),
            child: IconTheme(
              data: IconThemeData(
                size: 18,
                color: onPressed == null
                    ? _insightPanelTextTertiary(context)
                    : _insightPanelTextSecondary(context),
              ),
              child: icon,
            ),
          ),
        ),
      ),
    );
  }
}

class _SummarySection extends StatelessWidget {
  const _SummarySection({required this.type, required this.metrics});

  final InsightType type;
  final InsightMetrics metrics;

  @override
  Widget build(BuildContext context) {
    final activeColor = _colorForType(type);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
          icon: _iconForType(type),
          color: activeColor,
          title: '${type.label}摘要',
          subtitle: '${metrics.period.label} · ${metrics.activeDays} 个活跃日',
        ),
        const SizedBox(height: HayPetSpacing.md),
        InsightMetricGrid(metrics: _metricsForType(type, metrics)),
      ],
    );
  }
}

class _TrendSection extends StatelessWidget {
  const _TrendSection({required this.type, required this.metrics});

  final InsightType type;
  final InsightMetrics metrics;

  @override
  Widget build(BuildContext context) {
    final trend = switch (type) {
      InsightType.weight => metrics.weight.trend,
      InsightType.expense => metrics.expense.trend,
      InsightType.event => metrics.event.trend,
    };
    final subtitle = switch (type) {
      InsightType.weight => '${trend.length} 个体重点',
      InsightType.expense => '${metrics.expense.records.length} 笔花费',
      InsightType.event => '${metrics.event.records.length} 条事件',
    };
    return InsightTrendCard(
      title: '${type.label}趋势',
      subtitle: subtitle,
      points: trend,
      color: _colorForType(type),
    );
  }
}

class _BreakdownSection extends StatelessWidget {
  const _BreakdownSection({required this.type, required this.metrics});

  final InsightType type;
  final InsightMetrics metrics;

  @override
  Widget build(BuildContext context) {
    return switch (type) {
      InsightType.weight => _WeightBreakdown(metrics: metrics),
      InsightType.expense => InsightBreakdownList(
          title: '花费分类',
          items: metrics.expense.categoryRanking,
          color: _colorForType(type),
          valuePrefix: '¥',
        ),
      InsightType.event => Column(
          children: [
            _CheckinSummary(metrics: metrics.event),
            const SizedBox(height: HayPetSpacing.lg),
            InsightBreakdownList(
              title: '事件类型',
              items: metrics.event.typeRanking,
              color: _colorForType(type),
              valueSuffix: ' 次',
            ),
          ],
        ),
    };
  }
}

class _WeightBreakdown extends StatelessWidget {
  const _WeightBreakdown({required this.metrics});

  final InsightMetrics metrics;

  @override
  Widget build(BuildContext context) {
    final weight = metrics.weight;
    if (!weight.hasData) {
      return const AppEmpty(
        icon: Icons.monitor_weight_outlined,
        title: '暂无体重分析',
      );
    }
    final change = weight.change;
    final baseline = weight.baseline;
    final color = _colorForType(InsightType.weight);
    final trendStatus = change == 0
        ? '本周期体重保持稳定'
        : change > 0
            ? '本周期体重上升 ${_formatWeightValue(change, weight.unit)}'
            : '本周期体重下降 ${_formatWeightValue(change.abs(), weight.unit)}';
    final baselineStatus = baseline == null
        ? null
        : baseline.inRange
            ? '符合品种基准 ${baseline.rangeText}，偏差 ${baseline.deviationPercent >= 0 ? '+' : ''}${baseline.deviationPercent.toStringAsFixed(1)}%。'
            : '超出品种基准 ${baseline.rangeText}，建议结合食量、精神状态继续复核。';
    final status =
        baselineStatus == null ? trendStatus : '$trendStatus\n$baselineStatus';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
          icon: Icons.health_and_safety_outlined,
          color: color,
          title: '体重判断',
          subtitle: '基于当前筛选周期',
        ),
        const SizedBox(height: HayPetSpacing.md),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(HayPetSpacing.lg),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(HayPetRadius.lg),
            border: Border.all(color: color.withValues(alpha: 0.18)),
          ),
          child: Row(
            children: [
              Icon(
                change == 0
                    ? Icons.drag_handle
                    : change > 0
                        ? Icons.trending_up
                        : Icons.trending_down,
                color: color,
              ),
              const SizedBox(width: HayPetSpacing.md),
              Expanded(
                child: Text(
                  status,
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CheckinSummary extends StatelessWidget {
  const _CheckinSummary({required this.metrics});

  final EventInsightMetrics metrics;

  @override
  Widget build(BuildContext context) {
    final color = _colorForType(InsightType.event);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
          icon: Icons.task_alt_outlined,
          color: color,
          title: '打卡概览',
          subtitle: '${metrics.taskCount} 个任务',
        ),
        const SizedBox(height: HayPetSpacing.md),
        InsightMetricGrid(
          metrics: [
            InsightMetric(
              label: '任务数',
              value: '${metrics.taskCount}',
              icon: Icons.event_available_outlined,
              color: color,
            ),
            InsightMetric(
              label: '总打卡',
              value: '${metrics.totalCheckins}',
              icon: Icons.check_circle_outline,
              color: color,
            ),
            InsightMetric(
              label: '平均连续',
              value: '${metrics.averageStreak}天',
              icon: Icons.local_fire_department_outlined,
              color: color,
            ),
            InsightMetric(
              label: '完成率',
              value: '${metrics.completionRate}%',
              icon: Icons.pie_chart_outline,
              color: color,
            ),
          ],
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(HayPetRadius.full),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: HayPetSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: HayPetText.secondary(context)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

List<InsightMetric> _metricsForType(InsightType type, InsightMetrics metrics) {
  final color = _colorForType(type);
  return switch (type) {
    InsightType.weight => [
        InsightMetric(
          label: '最新',
          value: metrics.weight.hasData
              ? _formatWeightValue(metrics.weight.latest, metrics.weight.unit)
              : '--',
          icon: Icons.monitor_weight_outlined,
          color: color,
        ),
        InsightMetric(
          label: '最高',
          value: metrics.weight.hasData
              ? _formatWeightValue(metrics.weight.max, metrics.weight.unit)
              : '--',
          icon: Icons.arrow_upward,
          color: color,
        ),
        InsightMetric(
          label: '最低',
          value: metrics.weight.hasData
              ? _formatWeightValue(metrics.weight.min, metrics.weight.unit)
              : '--',
          icon: Icons.arrow_downward,
          color: color,
        ),
        InsightMetric(
          label: '基准',
          value: metrics.weight.baseline?.rangeText ??
              (metrics.weight.hasData
                  ? _formatWeightValue(
                      metrics.weight.average,
                      metrics.weight.unit,
                    )
                  : '--'),
          icon: Icons.balance_outlined,
          color: color,
        ),
      ],
    InsightType.expense => [
        InsightMetric(
          label: '总花费',
          value: '¥${metrics.expense.total.toStringAsFixed(0)}',
          icon: Icons.payments_outlined,
          color: color,
        ),
        InsightMetric(
          label: '日均',
          value: '¥${metrics.expense.dailyAverage.toStringAsFixed(0)}',
          icon: Icons.today_outlined,
          color: color,
        ),
        InsightMetric(
          label: '单笔',
          value: '¥${metrics.expense.transactionAverage.toStringAsFixed(0)}',
          icon: Icons.receipt_long_outlined,
          color: color,
        ),
        InsightMetric(
          label: '月均参考',
          value: metrics.expense.benchmark?.rangeText ??
              '${metrics.expense.categoryRanking.length}',
          icon: metrics.expense.benchmark == null
              ? Icons.category_outlined
              : Icons.tune_outlined,
          color: color,
        ),
      ],
    InsightType.event => [
        InsightMetric(
          label: '总次数',
          value: '${metrics.event.records.length}',
          icon: Icons.article_outlined,
          color: color,
        ),
        InsightMetric(
          label: '类型',
          value: '${metrics.event.typeCount}',
          icon: Icons.category_outlined,
          color: color,
        ),
        InsightMetric(
          label: '最高频',
          value: metrics.event.typeRanking.isEmpty
              ? '--'
              : metrics.event.typeRanking.first.label,
          icon: Icons.trending_up,
          color: color,
        ),
        InsightMetric(
          label: '常见项',
          value: metrics.event.commonEventHits.isEmpty
              ? '${metrics.activeDays}'
              : '${metrics.event.commonEventHits.length}',
          icon: metrics.event.commonEventHits.isEmpty
              ? Icons.calendar_month_outlined
              : Icons.verified_outlined,
          color: color,
        ),
      ],
  };
}

Color _colorForType(InsightType type) {
  return switch (type) {
    InsightType.weight => const Color(0xFF21A67A),
    InsightType.expense => const Color(0xFF8B5CF6),
    InsightType.event => const Color(0xFFF28D34),
  };
}

IconData _iconForType(InsightType type) {
  return switch (type) {
    InsightType.weight => Icons.monitor_weight_outlined,
    InsightType.expense => Icons.payments_outlined,
    InsightType.event => Icons.article_outlined,
  };
}

String _formatWeightValue(double grams, WeightUnit unit) {
  final value = gramsToWeight(grams, unit);
  final decimals = unit == WeightUnit.gram || value >= 10 ? 0 : 1;
  return '${value.toStringAsFixed(decimals)}${unit.label}';
}

Color _insightPanelSurface(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFF231C17)
        : HayPetSurface.elevated(context);

Color _insightPanelBorder(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFF302820)
        : HayPetBorder.card(context);

Color _insightPanelTextSecondary(BuildContext context) =>
    HayPetText.secondary(context);

Color _insightPanelTextTertiary(BuildContext context) =>
    HayPetText.tertiary(context);

Color _insightPanelPrimaryBg(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? const Color(0x33FFA366)
        : Theme.of(context).colorScheme.primary.withValues(alpha: 0.12);
