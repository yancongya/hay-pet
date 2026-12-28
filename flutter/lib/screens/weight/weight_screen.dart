import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/weight_record.dart';
import '../../providers/pet_providers.dart';
import '../../providers/weight_providers.dart';
import '../../theme/theme.dart';
import '../../utils/weight_units.dart';

class WeightScreen extends ConsumerWidget {
  const WeightScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pet = ref.watch(petStateProvider).activePet;
    final state = ref.watch(weightStateProvider);

    if (pet == null) return const Center(child: Text('Select a pet first'));

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showWeightSheet(context, unit: state.unit),
        icon: const Icon(Icons.add),
        label: const Text('Add weight'),
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(weightStateProvider.notifier).loadWeights(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            _WeightHero(petName: pet.name, state: state),
            const SizedBox(height: 16),
            const _WeightControls(),
            const SizedBox(height: 16),
            _WeightTrendCard(state: state),
            const SizedBox(height: 16),
            _WeightChart(records: state.filteredRecords, unit: state.unit),
            const SizedBox(height: 16),
            Text('Records', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            if (state.loading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (state.filteredRecords.isEmpty)
              const _EmptyWeights()
            else
              ...state.filteredRecords.map(
                (record) => _WeightTile(
                  record: record,
                  unit: state.unit,
                  onEdit: () => _showWeightSheet(
                    context,
                    record: record,
                    unit: state.unit,
                  ),
                  onDelete: () => ref
                      .read(weightStateProvider.notifier)
                      .deleteWeight(record.id),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _showWeightSheet(
    BuildContext context, {
    WeightRecord? record,
    required WeightUnit unit,
  }) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => _WeightForm(record: record, unit: unit),
    );
  }
}

class _WeightHero extends StatelessWidget {
  const _WeightHero({required this.petName, required this.state});

  final String petName;
  final WeightState state;

  @override
  Widget build(BuildContext context) {
    final latest = state.latestWeight;
    final change = state.change;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
            color:
                Theme.of(context).colorScheme.primary.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$petName weight',
              style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                latest == null
                    ? '--'
                    : gramsToWeight(latest, state.unit)
                        .toStringAsFixed(state.unit == WeightUnit.gram ? 1 : 2),
                style: Theme.of(context).textTheme.displaySmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: HayPetColors.text,
                    ),
              ),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(state.unit.label),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _MetricChip(
                label: 'Records',
                value: '${state.filteredRecords.length}',
              ),
              _MetricChip(
                label: 'Average',
                value: formatWeight(state.average, state.unit),
              ),
              _MetricChip(
                label: 'Change',
                value:
                    '${change >= 0 ? '+' : ''}${formatWeight(change.abs(), state.unit)}',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetricChip extends StatelessWidget {
  const _MetricChip({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Text('$label $value'),
      ),
    );
  }
}

class _WeightControls extends ConsumerWidget {
  const _WeightControls();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(weightStateProvider);
    final notifier = ref.read(weightStateProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<WeightRange>(
          segments: [
            for (final range in WeightRange.values)
              ButtonSegment(value: range, label: Text(range.label)),
          ],
          selected: {state.range},
          onSelectionChanged: (selected) => notifier.setRange(selected.first),
        ),
        const SizedBox(height: 10),
        SegmentedButton<WeightUnit>(
          segments: [
            for (final unit in WeightUnit.values)
              ButtonSegment(value: unit, label: Text(unit.label)),
          ],
          selected: {state.unit},
          onSelectionChanged: (selected) => notifier.setUnit(selected.first),
        ),
      ],
    );
  }
}

class _WeightTrendCard extends StatelessWidget {
  const _WeightTrendCard({required this.state});

  final WeightState state;

  @override
  Widget build(BuildContext context) {
    final records = state.filteredRecords;
    final latest = state.latestWeight;
    final change = state.change;
    final average = state.average;
    final isGrowing = change > 0;
    final isDeclining = change < 0;
    final tone = isGrowing
        ? HayPetColors.warning
        : isDeclining
            ? HayPetColors.info
            : HayPetColors.success;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: HayPetColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.trending_up, size: 18),
              const SizedBox(width: 8),
              Text(
                'Trend analysis',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _TrendRow(
              label: 'Latest',
              value: latest == null ? '--' : formatWeight(latest, state.unit)),
          _TrendRow(
            label: 'Direction',
            value: _trendLabel(change),
            valueColor: tone,
            leading: Icon(
              isGrowing
                  ? Icons.trending_up
                  : isDeclining
                      ? Icons.trending_down
                      : Icons.remove,
              size: 16,
              color: tone,
            ),
          ),
          _TrendRow(
            label: 'Change',
            value:
                '${change >= 0 ? '+' : ''}${formatWeight(change.abs(), state.unit)} / range',
            valueColor: tone,
          ),
          _TrendRow(label: 'Average', value: formatWeight(average, state.unit)),
          const SizedBox(height: 6),
          Row(
            children: [
              Text(
                '${records.length} records',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const Spacer(),
              _TrendStars(change: change),
            ],
          ),
        ],
      ),
    );
  }

  String _trendLabel(double change) {
    if (change > 0) return 'Growing';
    if (change < 0) return 'Declining';
    return 'Steady';
  }
}

class _TrendRow extends StatelessWidget {
  const _TrendRow({
    required this.label,
    required this.value,
    this.valueColor,
    this.leading,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          const Spacer(),
          if (leading != null) ...[leading!, const SizedBox(width: 4)],
          Text(
            value,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: valueColor,
                ),
          ),
        ],
      ),
    );
  }
}

class _TrendStars extends StatelessWidget {
  const _TrendStars({required this.change});

  final double change;

  @override
  Widget build(BuildContext context) {
    final stars = change.abs() < 10
        ? 5
        : change.abs() < 50
            ? 3
            : 1;
    final tone = change.abs() < 10
        ? HayPetColors.success
        : change.abs() < 50
            ? HayPetColors.warning
            : HayPetColors.error;
    return Row(
      children: [
        for (var i = 0; i < 5; i++)
          Icon(
            Icons.star,
            size: 14,
            color: i < stars ? tone : HayPetColors.border,
          ),
      ],
    );
  }
}

class _WeightChart extends StatelessWidget {
  const _WeightChart({required this.records, required this.unit});

  final List<WeightRecord> records;
  final WeightUnit unit;

  @override
  Widget build(BuildContext context) {
    final points = records.reversed.toList();
    return Container(
      height: 220,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: HayPetColors.border),
      ),
      child: points.length < 2
          ? const Center(child: Text('Add at least two records for a trend'))
          : LineChart(
              LineChartData(
                minY: 0,
                gridData: const FlGridData(show: false),
                borderData: FlBorderData(show: false),
                titlesData: const FlTitlesData(
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(showTitles: true, reservedSize: 40),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  topTitles: AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                ),
                lineBarsData: [
                  LineChartBarData(
                    spots: [
                      for (var i = 0; i < points.length; i++)
                        FlSpot(
                          i.toDouble(),
                          gramsToWeight(points[i].grams, unit),
                        ),
                    ],
                    isCurved: true,
                    color: HayPetColors.success,
                    barWidth: 3,
                    dotData: const FlDotData(show: true),
                    belowBarData: BarAreaData(
                      show: true,
                      color: HayPetColors.success.withValues(alpha: 0.12),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _WeightTile extends StatelessWidget {
  const _WeightTile({
    required this.record,
    required this.unit,
    required this.onEdit,
    required this.onDelete,
  });

  final WeightRecord record;
  final WeightUnit unit;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.monitor_weight)),
        title: Text(formatWeight(record.grams, unit)),
        subtitle: Text([
          record.date,
          if (record.notes != null && record.notes!.isNotEmpty) record.notes!,
        ].join(' · ')),
        trailing: Wrap(
          children: [
            IconButton(icon: const Icon(Icons.edit), onPressed: onEdit),
            IconButton(icon: const Icon(Icons.delete), onPressed: onDelete),
          ],
        ),
      ),
    );
  }
}

class _WeightForm extends ConsumerStatefulWidget {
  const _WeightForm({this.record, required this.unit});

  final WeightRecord? record;
  final WeightUnit unit;

  @override
  ConsumerState<_WeightForm> createState() => _WeightFormState();
}

class _WeightFormState extends ConsumerState<_WeightForm> {
  late final TextEditingController _weightController;
  late final TextEditingController _dateController;
  late final TextEditingController _notesController;
  late final double? _initialWeightValue;

  @override
  void initState() {
    super.initState();
    final record = widget.record;
    _weightController = TextEditingController(
      text: record == null
          ? ''
          : gramsToWeight(record.grams, widget.unit).toStringAsFixed(
              widget.unit == WeightUnit.gram ? 1 : 2,
            ),
    );
    _initialWeightValue = double.tryParse(_weightController.text);
    _dateController = TextEditingController(
      text: record?.date ?? DateTime.now().toIso8601String().substring(0, 10),
    );
    _notesController = TextEditingController(text: record?.notes ?? '');
  }

  @override
  void dispose() {
    _weightController.dispose();
    _dateController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, bottom + 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.record == null ? 'Add weight' : 'Edit weight',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _weightController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
            ],
            decoration: InputDecoration(
              labelText: 'Weight',
              suffixText: widget.unit.label,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _dateController,
            decoration: const InputDecoration(labelText: 'Date YYYY-MM-DD'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _notesController,
            decoration: const InputDecoration(labelText: 'Notes'),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _submit,
              child: const Text('Save'),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _submit() async {
    final weight = double.tryParse(_weightController.text.trim());
    if (weight == null) return;
    final record = widget.record;
    final savedWeight = weightValueForSave(
      enteredValue: weight,
      initialDisplayedValue: _initialWeightValue,
      displayUnit: widget.unit,
      originalWeight: record?.weight,
      originalUnit: record?.unit,
    );
    final draft = WeightDraft(
      weight: savedWeight.weight,
      unit: savedWeight.unit,
      date: _dateController.text.trim(),
      notes: _notesController.text.trim().isEmpty
          ? null
          : _notesController.text.trim(),
      images: record?.images ?? const [],
    );
    final notifier = ref.read(weightStateProvider.notifier);
    if (record == null) {
      await notifier.addWeight(draft);
    } else {
      await notifier.updateWeight(record.id, draft);
    }
    if (mounted) Navigator.of(context).pop();
  }
}

class _EmptyWeights extends StatelessWidget {
  const _EmptyWeights();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: HayPetColors.border),
      ),
      child: const Column(
        children: [
          Icon(Icons.monitor_weight_outlined, size: 40),
          SizedBox(height: 8),
          Text('No weight records yet'),
        ],
      ),
    );
  }
}
