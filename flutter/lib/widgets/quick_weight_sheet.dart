import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/weight_record.dart';
import '../providers/weight_providers.dart';
import '../utils/weight_units.dart';

class QuickWeightSheet extends ConsumerStatefulWidget {
  const QuickWeightSheet({
    super.key,
    required this.petName,
    required this.initialUnit,
  });

  final String petName;
  final WeightUnit initialUnit;

  @override
  ConsumerState<QuickWeightSheet> createState() => _QuickWeightSheetState();
}

class _QuickWeightSheetState extends ConsumerState<QuickWeightSheet> {
  late final TextEditingController _weightController;
  late final TextEditingController _notesController;
  late WeightUnit _unit;
  late DateTime _date;

  @override
  void initState() {
    super.initState();
    _weightController = TextEditingController();
    _notesController = TextEditingController();
    _unit = widget.initialUnit;
    _date = DateTime.now();
  }

  @override
  void dispose() {
    _weightController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null) {
      setState(() => _date = picked);
    }
  }

  Future<void> _submit() async {
    final rawWeight = double.tryParse(_weightController.text.trim());
    if (rawWeight == null || rawWeight <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请输入有效体重')),
      );
      return;
    }

    final notes = _notesController.text.trim();
    final grams = weightToGrams(rawWeight, _unit.label);
    await ref.read(weightStateProvider.notifier).addWeight(
          WeightDraft(
            weight: grams,
            unit: 'g',
            date: _date.toIso8601String().split('T').first,
            notes: notes.isEmpty ? null : notes,
          ),
        );

    if (mounted) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('记录已保存')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '为 ${widget.petName} 记录体重',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _weightController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: '体重',
                  hintText: '输入数值',
                ),
              ),
              const SizedBox(height: 12),
              SegmentedButton<WeightUnit>(
                segments: const [
                  ButtonSegment(value: WeightUnit.gram, label: Text('g')),
                  ButtonSegment(value: WeightUnit.kilogram, label: Text('kg')),
                  ButtonSegment(value: WeightUnit.pound, label: Text('lb')),
                ],
                selected: {_unit},
                onSelectionChanged: (selected) {
                  setState(() => _unit = selected.first);
                },
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _pickDate,
                icon: const Icon(Icons.calendar_today_outlined),
                label: Text(_date.toIso8601String().split('T').first),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _notesController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: '备注',
                  hintText: '可选',
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _submit,
                child: const Text('保存记录'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
