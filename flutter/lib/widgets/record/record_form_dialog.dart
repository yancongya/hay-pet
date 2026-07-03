import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../models/event_record.dart';
import '../../models/expense_record.dart';
import '../../models/weight_record.dart';
import '../../models/record_type.dart';
import '../../providers/expense_providers.dart';
import '../../providers/event_providers.dart';
import '../../providers/weight_providers.dart';
import '../../providers/record_form_provider.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../../utils/weight_units.dart';
import 'image_upload_widget.dart';
import 'date_time_picker_widget.dart';
import 'category_icon_widget.dart';
import 'custom_category_dialog.dart';

const _recurrenceOptions = [
  ('none', 'Once', LucideIcons.x),
  ('daily', 'Daily', LucideIcons.calendarCheck),
  ('weekly', 'Weekly', LucideIcons.calendarCheck),
  ('monthly', 'Monthly', LucideIcons.repeat),
  ('yearly', 'Yearly', LucideIcons.repeat),
];

class RecordFormDialog extends ConsumerStatefulWidget {
  const RecordFormDialog({super.key});

  @override
  ConsumerState<RecordFormDialog> createState() => _RecordFormDialogState();
}

class _RecordFormDialogState extends ConsumerState<RecordFormDialog> {
  late RecordType _activeType;
  final _notesCtrl = TextEditingController();
  final _weightCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _intervalCtrl = TextEditingController();

  String _date = '';
  String _category = '';
  String _eventType = '';
  bool _isCheckinTask = false;
  String _recurrence = 'none';
  int _recurrenceInterval = 1;
  String _reminderTime = '';
  WeightUnit _weightUnit = WeightUnit.kilogram;
  List<String> _images = [];
  bool _saving = false;

  bool get _editing => ref.read(recordFormProvider).isEditing;

  static const _expenseCategories = [
    ('food', 'Food', 'UtensilsCrossed', Color(0xFFf59e0b)),
    ('medical', 'Medical', 'Stethoscope', Color(0xFFef4444)),
    ('grooming', 'Grooming', 'Scissors', Color(0xFF8b5cf6)),
    ('toys', 'Toys', 'Footprints', Color(0xFF10b981)),
    ('supplies', 'Supplies', 'Package', Color(0xFF3b82f6)),
    ('other', 'Other', 'Box', Color(0xFF6b7280)),
  ];

  static const _eventTypes = [
    ('vaccination', 'Vaccination', 'Syringe', Color(0xFF3b82f6)),
    ('checkup', 'Checkup', 'Stethoscope', Color(0xFF10b981)),
    ('deworming', 'Deworming', 'Bug', Color(0xFFf59e0b)),
    ('illness', 'Illness', 'Thermometer', Color(0xFFef4444)),
    ('surgery', 'Surgery', 'Scissors', Color(0xFF8b5cf6)),
    ('other', 'Other', 'Box', Color(0xFF6b7280)),
  ];

  List<_CategoryItem> get _categories =>
      (_activeType == RecordType.expense ? _expenseCategories : _eventTypes)
          .map((c) => _CategoryItem(c.$1, c.$2, c.$3, c.$4))
          .toList();

  String get _selectedCategory =>
      _activeType == RecordType.expense ? _category : _eventType;

  @override
  void initState() {
    super.initState();
    final state = ref.read(recordFormProvider);
    _activeType = state.defaultType;
    _initForm(state);
  }

  @override
  void dispose() {
    _notesCtrl.dispose();
    _weightCtrl.dispose();
    _amountCtrl.dispose();
    _intervalCtrl.dispose();
    super.dispose();
  }

  void _initForm(RecordFormState state) {
    final now = DateTime.now();
    _date =
        '${now.year}-${_pad(now.month)}-${_pad(now.day)}T${_pad(now.hour)}:${_pad(now.minute)}';
    if (!state.isEditing || state.editRecord == null) return;
    _activeType = state.editType ?? _activeType;
    if (state.editType == RecordType.weight) {
      final r = state.editRecord as WeightRecord;
      _weightUnit = WeightUnit.values.firstWhere((u) => u.label == r.unit,
          orElse: () => WeightUnit.kilogram);
      _weightCtrl.text = gramsToWeight(r.weight, _weightUnit).toString();
      _date = _normalizeDateTimeLocal(r.date);
      _notesCtrl.text = r.notes ?? '';
      _images = List.of(r.images);
    } else if (state.editType == RecordType.expense) {
      final r = state.editRecord as ExpenseRecord;
      _amountCtrl.text = r.amount.toStringAsFixed(2);
      _category = r.category;
      _date = _normalizeDateTimeLocal(r.date);
      _notesCtrl.text = r.notes ?? '';
      _images = List.of(r.images);
    } else if (state.editType == RecordType.event) {
      final r = state.editRecord as EventRecord;
      _eventType = r.recordType;
      _isCheckinTask = r.isCheckinTask;
      _recurrence = r.recurrenceType;
      _recurrenceInterval = r.recurrenceInterval;
      _intervalCtrl.text = _recurrenceInterval.toString();
      _reminderTime = r.reminderTime ?? '';
      _date = _normalizeDateTimeLocal(r.date);
      _notesCtrl.text = r.notes ?? r.description;
      _images = List.of(r.images);
    }
  }

  String _pad(int n) => n.toString().padLeft(2, '0');

  String _normalizeDateTimeLocal(String value) {
    if (value.length >= 16) return value.substring(0, 16);
    final parsed = DateTime.tryParse(value);
    if (parsed == null) return _date;
    return '${parsed.year}-${_pad(parsed.month)}-${_pad(parsed.day)}T${_pad(parsed.hour)}:${_pad(parsed.minute)}';
  }

  bool _validate() {
    if (_date.isEmpty) {
      _showSnack('Please select date and time');
      return false;
    }
    if (_activeType == RecordType.weight) {
      final w = double.tryParse(_weightCtrl.text);
      if (w == null || w <= 0) {
        _showSnack('Enter a valid weight');
        return false;
      }
    } else if (_activeType == RecordType.expense) {
      final a = double.tryParse(_amountCtrl.text);
      if (a == null || a <= 0) {
        _showSnack('Enter a valid amount');
        return false;
      }
      if (_category.isEmpty) {
        _showSnack('Select a category');
        return false;
      }
    } else if (_activeType == RecordType.event) {
      if (_eventType.isEmpty) {
        _showSnack('Select an event type');
        return false;
      }
      if (_isCheckinTask && _recurrence == 'none') {
        _showSnack('Set a recurrence for check-in tasks');
        return false;
      }
    }
    return true;
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _save() async {
    if (!_validate()) return;
    setState(() => _saving = true);
    try {
      if (_activeType == RecordType.weight) {
        final w = double.parse(_weightCtrl.text);
        final grams = weightToGrams(w, _weightUnit.label);
        final draft = WeightDraft(
          weight: grams,
          unit: _weightUnit.label,
          date: _date,
          notes: _notesCtrl.text,
          images: _images,
        );
        if (_editing) {
          final r = ref.read(recordFormProvider).editRecord as WeightRecord;
          await ref
              .read(weightStateProvider.notifier)
              .updateWeight(r.id, draft);
        } else {
          await ref.read(weightStateProvider.notifier).addWeight(draft);
        }
      } else if (_editing && _activeType == RecordType.expense) {
        final r = ref.read(recordFormProvider).editRecord as ExpenseRecord;
        await ref.read(expenseStateProvider.notifier).updateRecord(
            r.id,
            ExpenseDraft(
              amount: double.parse(_amountCtrl.text),
              category: _category,
              date: _date,
              notes: _notesCtrl.text,
              images: _images,
            ));
      } else if (_editing && _activeType == RecordType.event) {
        final r = ref.read(recordFormProvider).editRecord as EventRecord;
        await ref.read(eventStateProvider.notifier).updateRecord(
            r.id,
            EventDraft(
              recordType: _eventType,
              description: _notesCtrl.text,
              date: _date,
              eventCategory: _isCheckinTask ? 'checkin_task' : 'normal',
              recurrenceType: _isCheckinTask ? _recurrence : 'none',
              recurrenceInterval: _recurrenceInterval,
              reminderTime: _isCheckinTask ? _reminderTime : null,
              images: _images,
            ));
      } else if (_activeType == RecordType.expense) {
        await ref.read(expenseStateProvider.notifier).addRecord(ExpenseDraft(
              amount: double.parse(_amountCtrl.text),
              category: _category,
              date: _date,
              notes: _notesCtrl.text,
              images: _images,
            ));
      } else if (_activeType == RecordType.event) {
        await ref.read(eventStateProvider.notifier).addRecord(EventDraft(
              recordType: _eventType,
              description: _notesCtrl.text,
              date: _date,
              eventCategory: _isCheckinTask ? 'checkin_task' : 'normal',
              recurrenceType: _isCheckinTask ? _recurrence : 'none',
              recurrenceInterval: _recurrenceInterval,
              reminderTime: _isCheckinTask ? _reminderTime : null,
              images: _images,
            ));
      }
      ref.read(recordFormProvider.notifier).closeForm();
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      _showSnack('Failed to save: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _cancel() {
    ref.read(recordFormProvider.notifier).closeForm();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final formState = ref.watch(recordFormProvider);
    final screenW = MediaQuery.sizeOf(context).width;
    final dialogW = screenW > 600 ? 520.0 : screenW - 32;
    final maxH = MediaQuery.sizeOf(context).height * 0.85;

    return Dialog(
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(HayPetRadius.lg)),
      backgroundColor: HayPetSurface.card(context),
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: dialogW, maxHeight: maxH),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Header(
                title: _editing ? 'Edit Record' : 'New Record',
                onClose: _cancel),
            Divider(height: 1, color: HayPetBorder.divider(context)),
            if (_editing)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                child: Text(
                  'Editing ${formState.editType?.name ?? ''} record',
                  style: TextStyle(
                      fontSize: 12, color: HayPetText.tertiary(context)),
                ),
              ),
            _TabRow(
              activeType: _activeType,
              enabled: !_editing,
              onChanged: (t) => setState(() => _activeType = t),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_activeType != RecordType.event)
                      _ValueInput(
                        activeType: _activeType,
                        weightCtrl: _weightCtrl,
                        weightUnit: _weightUnit,
                        amountCtrl: _amountCtrl,
                        onWeightUnitChanged: (u) =>
                            setState(() => _weightUnit = u),
                      ),
                    if (_activeType != RecordType.weight)
                      _CategoryGrid(
                        items: _categories,
                        selected: _selectedCategory,
                        onSelected: (v) => setState(() {
                          if (_activeType == RecordType.expense)
                            _category = v;
                          else
                            _eventType = v;
                        }),
                        onCustom: () async {
                          final result =
                              await CustomCategoryDialog.show(context);
                          if (result != null && mounted) {
                            setState(() {
                              if (_activeType == RecordType.expense)
                                _category = result.name;
                              else
                                _eventType = result.name;
                            });
                          }
                        },
                      ),
                    if (_activeType == RecordType.event)
                      _TaskToggle(
                        isCheckin: _isCheckinTask,
                        onChanged: (v) => setState(() => _isCheckinTask = v),
                      ),
                    if (_activeType == RecordType.event && _isCheckinTask)
                      _RecurrenceSettings(
                        recurrence: _recurrence,
                        interval: _recurrenceInterval,
                        reminderTime: _reminderTime,
                        intervalCtrl: _intervalCtrl,
                        onRecurrenceChanged: (v) =>
                            setState(() => _recurrence = v),
                        onIntervalChanged: (v) =>
                            setState(() => _recurrenceInterval = v),
                        onReminderChanged: (v) =>
                            setState(() => _reminderTime = v),
                      ),
                    _SectionLabel(label: 'DATE & TIME'),
                    const SizedBox(height: 6),
                    DateTimePickerWidget(
                        value: _date,
                        onChanged: (v) => setState(() => _date = v)),
                    const SizedBox(height: 16),
                    _SectionLabel(label: 'NOTES'),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _notesCtrl,
                      maxLines: 3,
                      decoration: InputDecoration(
                        hintText: 'Optional',
                        border: OutlineInputBorder(
                            borderRadius:
                                BorderRadius.circular(HayPetRadius.sm)),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                      ),
                    ),
                    const SizedBox(height: 16),
                    _SectionLabel(label: 'IMAGES'),
                    const SizedBox(height: 6),
                    ImageUploadWidget(
                        images: _images,
                        onChanged: (v) => setState(() => _images = v)),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ),
            Divider(height: 1, color: HayPetBorder.divider(context)),
            _Footer(
                saving: _saving,
                editing: _editing,
                onCancel: _cancel,
                onSave: _save),
          ],
        ),
      ),
    );
  }
}

// ── Header ──

class _Header extends StatelessWidget {
  const _Header({required this.title, required this.onClose});
  final String title;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 8, 10),
      child: Row(
        children: [
          Expanded(
            child: Text(title,
                style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: HayPetColors.text)),
          ),
          SizedBox(
            height: 36,
            width: 36,
            child: IconButton(
              onPressed: onClose,
              icon: const Icon(LucideIcons.x, size: 18),
              padding: EdgeInsets.zero,
              style: IconButton.styleFrom(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Tab Row ──

class _TabRow extends StatelessWidget {
  const _TabRow(
      {required this.activeType,
      required this.enabled,
      required this.onChanged});
  final RecordType activeType;
  final bool enabled;
  final ValueChanged<RecordType> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
      child: Row(
        children: [
          _TabItem(
            icon: LucideIcons.scale,
            label: 'Weight',
            selected: activeType == RecordType.weight,
            enabled: enabled,
            onTap: enabled ? () => onChanged(RecordType.weight) : null,
          ),
          const SizedBox(width: 8),
          _TabItem(
            icon: LucideIcons.dollarSign,
            label: 'Expense',
            selected: activeType == RecordType.expense,
            enabled: enabled,
            onTap: enabled ? () => onChanged(RecordType.expense) : null,
          ),
          const SizedBox(width: 8),
          _TabItem(
            icon: LucideIcons.clipboardList,
            label: 'Event',
            selected: activeType == RecordType.event,
            enabled: enabled,
            onTap: enabled ? () => onChanged(RecordType.event) : null,
          ),
        ],
      ),
    );
  }
}

class _TabItem extends StatelessWidget {
  const _TabItem(
      {required this.icon,
      required this.label,
      required this.selected,
      this.enabled = true,
      this.onTap});
  final IconData icon;
  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: HayPetDuration.fast,
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(HayPetRadius.sm),
            color: selected ? HayPetColors.primaryBg : Colors.transparent,
            border: Border.all(
                color: selected ? HayPetColors.primary : Colors.transparent),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon,
                  size: 15,
                  color: selected
                      ? HayPetColors.primary
                      : HayPetText.secondary(context)),
              const SizedBox(width: 4),
              Text(label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: selected
                        ? HayPetColors.primary
                        : HayPetText.secondary(context),
                  )),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Value Input ──

class _ValueInput extends StatelessWidget {
  const _ValueInput({
    required this.activeType,
    required this.weightCtrl,
    required this.weightUnit,
    required this.amountCtrl,
    required this.onWeightUnitChanged,
  });
  final RecordType activeType;
  final TextEditingController weightCtrl;
  final WeightUnit weightUnit;
  final TextEditingController amountCtrl;
  final ValueChanged<WeightUnit> onWeightUnitChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: activeType == RecordType.weight
          ? _buildWeightInput(context)
          : _buildAmountInput(context),
    );
  }

  Widget _buildWeightInput(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionLabel(label: 'WEIGHT'),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: weightCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: HayPetColors.text,
                ),
                decoration: InputDecoration(
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(HayPetRadius.sm),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              flex: 0,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: SegmentedButton<WeightUnit>(
                  segments: const [
                    ButtonSegment(
                      value: WeightUnit.kilogram,
                      label: Text('kg', style: TextStyle(fontSize: 13)),
                    ),
                    ButtonSegment(
                      value: WeightUnit.gram,
                      label: Text('g', style: TextStyle(fontSize: 13)),
                    ),
                    ButtonSegment(
                      value: WeightUnit.pound,
                      label: Text('lb', style: TextStyle(fontSize: 13)),
                    ),
                  ],
                  selected: {weightUnit},
                  onSelectionChanged: (s) => onWeightUnitChanged(s.first),
                  style: const ButtonStyle(
                    visualDensity: VisualDensity.compact,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    minimumSize: WidgetStatePropertyAll(Size(0, 36)),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text('Enter weight in kg',
            style:
                TextStyle(fontSize: 12, color: HayPetText.tertiary(context))),
      ],
    );
  }

  Widget _buildAmountInput(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionLabel(label: 'AMOUNT'),
        const SizedBox(height: 6),
        Row(
          children: [
            Text(
              '\u00a5',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: HayPetText.secondary(context),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: amountCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: HayPetColors.text,
                ),
                decoration: InputDecoration(
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(HayPetRadius.sm),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text('Enter amount',
            style:
                TextStyle(fontSize: 12, color: HayPetText.tertiary(context))),
      ],
    );
  }
}

// ── Category Grid ──

class _CategoryItem {
  const _CategoryItem(this.value, this.label, this.iconName, this.color);
  final String value;
  final String label;
  final String iconName;
  final Color color;
}

class _CategoryGrid extends StatelessWidget {
  const _CategoryGrid({
    required this.items,
    required this.selected,
    required this.onSelected,
    required this.onCustom,
  });
  final List<_CategoryItem> items;
  final String selected;
  final ValueChanged<String> onSelected;
  final VoidCallback onCustom;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionLabel(label: 'CATEGORY'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 16,
            runSpacing: 12,
            children: [
              for (final item in items)
                _CategoryCircle(
                  iconName: item.iconName,
                  label: item.label,
                  color: item.color,
                  selected: selected == item.value,
                  onTap: () => onSelected(item.value),
                ),
              _CategoryCircle(
                iconName: 'Plus',
                label: 'Custom',
                color: HayPetColors.textTertiary,
                selected: false,
                onTap: onCustom,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CategoryCircle extends StatelessWidget {
  const _CategoryCircle({
    required this.iconName,
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });
  final String iconName;
  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: selected
                  ? color.withAlpha(40)
                  : HayPetSurface.cardSecondary(context),
              border: selected ? Border.all(color: color, width: 2) : null,
            ),
            child: CategoryIconWidget(
                iconName: iconName,
                color: selected ? color : HayPetText.secondary(context)),
          ),
          const SizedBox(height: 6),
          SizedBox(
            width: 64,
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: HayPetText.secondary(context)),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Task Toggle ──

class _TaskToggle extends StatelessWidget {
  const _TaskToggle({required this.isCheckin, required this.onChanged});
  final bool isCheckin;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionLabel(label: '任务模式'),
          const SizedBox(height: 8),
          Row(
            children: [
              _ToggleChip(
                icon: LucideIcons.clipboardList,
                label: '事件',
                selected: !isCheckin,
                onTap: () => onChanged(false),
              ),
              const SizedBox(width: 12),
              _ToggleChip(
                icon: LucideIcons.repeat,
                label: '打卡任务',
                selected: isCheckin,
                onTap: () => onChanged(true),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ToggleChip extends StatelessWidget {
  const _ToggleChip(
      {required this.icon,
      required this.label,
      required this.selected,
      required this.onTap});
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: HayPetDuration.fast,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(HayPetRadius.sm),
          color: selected
              ? HayPetColors.primaryBg
              : HayPetSurface.cardSecondary(context),
          border: Border.all(
              color: selected
                  ? HayPetColors.primary
                  : HayPetBorder.divider(context)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon,
                size: 16,
                color: selected
                    ? HayPetColors.primary
                    : HayPetText.secondary(context)),
            const SizedBox(width: 6),
            Text(label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: selected
                      ? HayPetColors.primary
                      : HayPetText.secondary(context),
                )),
          ],
        ),
      ),
    );
  }
}

// ── Recurrence Settings ──

class _RecurrenceSettings extends StatelessWidget {
  const _RecurrenceSettings({
    required this.recurrence,
    required this.interval,
    required this.reminderTime,
    required this.intervalCtrl,
    required this.onRecurrenceChanged,
    required this.onIntervalChanged,
    required this.onReminderChanged,
  });
  final String recurrence;
  final int interval;
  final String reminderTime;
  final TextEditingController intervalCtrl;
  final ValueChanged<String> onRecurrenceChanged;
  final ValueChanged<int> onIntervalChanged;
  final ValueChanged<String> onReminderChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionLabel(label: 'RECURRENCE'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _recurrenceOptions.map((opt) {
              final (key, label, icon) = opt;
              final sel = recurrence == key;
              return _RecurrenceChip(
                label: label,
                icon: icon,
                selected: sel,
                onTap: () => onRecurrenceChanged(key),
              );
            }).toList(),
          ),
          if (recurrence != 'none') ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Every',
                  style: TextStyle(
                    fontSize: 13,
                    color: HayPetText.secondary(context),
                  ),
                ),
                SizedBox(
                  width: 60,
                  child: TextField(
                    controller: intervalCtrl,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    decoration: InputDecoration(
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(HayPetRadius.sm),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      isDense: true,
                    ),
                    onChanged: (v) {
                      final n = int.tryParse(v);
                      if (n != null && n > 0) onIntervalChanged(n);
                    },
                  ),
                ),
                Text(
                  _recurrenceUnit,
                  style: TextStyle(
                    fontSize: 13,
                    color: HayPetText.secondary(context),
                  ),
                ),
                Text(
                  'Remind',
                  style: TextStyle(
                    fontSize: 13,
                    color: HayPetText.secondary(context),
                  ),
                ),
                SizedBox(
                  width: 80,
                  child: TextField(
                    decoration: InputDecoration(
                      hintText: 'HH:mm',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(HayPetRadius.sm),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      isDense: true,
                    ),
                    controller: TextEditingController(text: reminderTime),
                    onChanged: onReminderChanged,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  String get _recurrenceUnit {
    return switch (recurrence) {
      'daily' => 'day(s)',
      'weekly' => 'week(s)',
      'monthly' => 'month(s)',
      'yearly' => 'year(s)',
      _ => '',
    };
  }
}

class _RecurrenceChip extends StatelessWidget {
  const _RecurrenceChip(
      {required this.label,
      required this.icon,
      required this.selected,
      required this.onTap});
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: HayPetDuration.fast,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(HayPetRadius.full),
          color: selected
              ? HayPetColors.primary
              : HayPetSurface.cardSecondary(context),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon,
                size: 14,
                color: selected ? Colors.white : HayPetText.secondary(context)),
            const SizedBox(width: 6),
            Text(label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color:
                      selected ? Colors.white : HayPetText.secondary(context),
                )),
          ],
        ),
      ),
    );
  }
}

// ── Footer ──

class _Footer extends StatelessWidget {
  const _Footer(
      {required this.saving,
      required this.editing,
      required this.onCancel,
      required this.onSave});
  final bool saving;
  final bool editing;
  final VoidCallback onCancel;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          OutlinedButton(
            onPressed: saving ? null : onCancel,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 40),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(HayPetRadius.sm)),
            ),
            child: const Text('Cancel'),
          ),
          const SizedBox(width: 12),
          FilledButton(
            onPressed: saving ? null : onSave,
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 40),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(HayPetRadius.sm)),
            ),
            child: saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : Text(editing ? 'Update' : 'Save'),
          ),
        ],
      ),
    );
  }
}

// ── Section Label ──

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: HayPetText.secondary(context),
        ));
  }
}
