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
  ('none', '\u5355\u6b21', LucideIcons.x),
  ('daily', '\u6bcf\u5929', LucideIcons.calendarCheck),
  ('weekly', '\u6bcf\u5468', LucideIcons.calendarCheck),
  ('monthly', '\u6bcf\u6708', LucideIcons.repeat),
  ('yearly', '\u6bcf\u5e74', LucideIcons.repeat),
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
  WeightUnit _weightUnit = WeightUnit.gram;
  List<String> _images = [];
  bool _saving = false;

  bool get _editing => ref.read(recordFormProvider).isEditing;

  static const _expenseCategories = [
    ('food', '\u996e\u98df', 'UtensilsCrossed', Color(0xFFf59e0b)),
    ('medical', '\u533b\u7597', 'Stethoscope', Color(0xFFef4444)),
    ('grooming', '\u7f8e\u5bb9', 'Scissors', Color(0xFF8b5cf6)),
    ('toys', '\u73a9\u5177', 'Footprints', Color(0xFF10b981)),
    ('supplies', '\u7528\u54c1', 'Package', Color(0xFF3b82f6)),
    ('other', '\u5176\u4ed6', 'Box', Color(0xFF6b7280)),
  ];

  static const _eventTypes = [
    ('vaccination', '\u75ab\u82d7', 'Syringe', Color(0xFF3b82f6)),
    ('checkup', '\u4f53\u68c0', 'Stethoscope', Color(0xFF10b981)),
    ('deworming', '\u9a71\u866b', 'Bug', Color(0xFFf59e0b)),
    ('illness', '\u751f\u75c5', 'Thermometer', Color(0xFFef4444)),
    ('surgery', '\u624b\u672f', 'Scissors', Color(0xFF8b5cf6)),
    ('other', '\u5176\u4ed6', 'Box', Color(0xFF6b7280)),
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
    _weightUnit = ref.read(weightStateProvider).unit;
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
      _showSnack('\u8bf7\u9009\u62e9\u65e5\u671f\u548c\u65f6\u95f4');
      return false;
    }
    if (_activeType == RecordType.weight) {
      final w = double.tryParse(_weightCtrl.text);
      if (w == null || w <= 0) {
        _showSnack('\u8bf7\u8f93\u5165\u6709\u6548\u4f53\u91cd');
        return false;
      }
    } else if (_activeType == RecordType.expense) {
      final a = double.tryParse(_amountCtrl.text);
      if (a == null || a <= 0) {
        _showSnack('\u8bf7\u8f93\u5165\u6709\u6548\u91d1\u989d');
        return false;
      }
      if (_category.isEmpty) {
        _showSnack('\u8bf7\u9009\u62e9\u82b1\u8d39\u5206\u7c7b');
        return false;
      }
    } else if (_activeType == RecordType.event) {
      if (_eventType.isEmpty) {
        _showSnack('\u8bf7\u9009\u62e9\u4e8b\u4ef6\u7c7b\u578b');
        return false;
      }
      if (_isCheckinTask && _recurrence == 'none') {
        _showSnack(
            '\u6253\u5361\u4efb\u52a1\u9700\u8981\u8bbe\u7f6e\u5faa\u73af\u5468\u671f');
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
          unit: 'g',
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
      _showSnack('\u4fdd\u5b58\u5931\u8d25\uff1a$e');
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
    final contentWidth = screenW > 720 ? 640.0 : double.infinity;

    return Dialog.fullscreen(
      backgroundColor: HayPetSurface.scaffold(context),
      child: Scaffold(
        backgroundColor: HayPetSurface.scaffold(context),
        appBar: AppBar(
          leading: IconButton(
            onPressed: _saving ? null : _cancel,
            icon: const Icon(LucideIcons.x),
            tooltip: '\u53d6\u6d88',
          ),
          title: Text(
            _editing ? '\u7f16\u8f91\u8bb0\u5f55' : '\u6dfb\u52a0\u8bb0\u5f55',
          ),
          actions: [
            TextButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(_editing ? '\u66f4\u65b0' : '\u4fdd\u5b58'),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: contentWidth,
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                16,
                8,
                16,
                24 + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                if (_editing) ...[
                  Text(
                    _editingLabel(formState.editType),
                    style: TextStyle(
                      fontSize: 12,
                      color: HayPetText.tertiary(context),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                _TabRow(
                  activeType: _activeType,
                  enabled: !_editing,
                  onChanged: (t) => setState(() => _activeType = t),
                ),
                const SizedBox(height: 12),
                if (_activeType != RecordType.weight)
                  _SectionCard(
                    child: _CategoryGrid(
                      items: _categories,
                      selected: _selectedCategory,
                      onSelected: (v) => setState(() {
                        if (_activeType == RecordType.expense) {
                          _category = v;
                        } else {
                          _eventType = v;
                        }
                      }),
                      onCustom: () async {
                        final result = await CustomCategoryDialog.show(context);
                        if (result != null && mounted) {
                          setState(() {
                            if (_activeType == RecordType.expense) {
                              _category = result.name;
                            } else {
                              _eventType = result.name;
                            }
                          });
                        }
                      },
                    ),
                  ),
                if (_activeType != RecordType.weight)
                  const SizedBox(height: 12),
                if (_activeType != RecordType.event)
                  _SectionCard(
                    child: _ValueInput(
                      activeType: _activeType,
                      weightCtrl: _weightCtrl,
                      weightUnit: _weightUnit,
                      amountCtrl: _amountCtrl,
                    ),
                  ),
                if (_activeType != RecordType.event) const SizedBox(height: 12),
                if (_activeType == RecordType.event)
                  _SectionCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _TaskToggle(
                          isCheckin: _isCheckinTask,
                          onChanged: (v) => setState(() => _isCheckinTask = v),
                        ),
                        if (_isCheckinTask)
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
                      ],
                    ),
                  ),
                if (_activeType == RecordType.event) const SizedBox(height: 12),
                _SectionCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _SectionLabel(label: '\u65e5\u671f\u65f6\u95f4'),
                      const SizedBox(height: 8),
                      DateTimePickerWidget(
                        value: _date,
                        onChanged: (v) => setState(() => _date = v),
                      ),
                      const SizedBox(height: 16),
                      _SectionLabel(label: '\u5907\u6ce8'),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _notesCtrl,
                        maxLines: 3,
                        decoration: InputDecoration(
                          hintText: _activeType == RecordType.event
                              ? '\u8bb0\u5f55\u4e8b\u4ef6\u8bf4\u660e'
                              : '\u53ef\u586b\u5199\u5907\u6ce8',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _SectionCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _SectionLabel(label: '\u7167\u7247 / \u89c6\u9891'),
                      const SizedBox(height: 8),
                      ImageUploadWidget(
                        images: _images,
                        onChanged: (v) => setState(() => _images = v),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _editingLabel(RecordType? type) {
    final label = switch (type) {
      RecordType.weight => '\u4f53\u91cd',
      RecordType.expense => '\u82b1\u8d39',
      RecordType.event => '\u4e8b\u4ef6',
      null => '\u5f53\u524d',
    };
    return '\u6b63\u5728\u7f16\u8f91$label\u8bb0\u5f55\uff0c\u7c7b\u578b\u5df2\u9501\u5b9a';
  }
}

// 鈹€鈹€ Header 鈹€鈹€

// 鈹€鈹€ Tab Row 鈹€鈹€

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
    return SizedBox(
      width: double.infinity,
      child: SegmentedButton<RecordType>(
        segments: const [
          ButtonSegment(
            value: RecordType.weight,
            icon: Icon(LucideIcons.scale, size: 16),
            label: Text('\u4f53\u91cd'),
          ),
          ButtonSegment(
            value: RecordType.expense,
            icon: Icon(LucideIcons.dollarSign, size: 16),
            label: Text('\u82b1\u8d39'),
          ),
          ButtonSegment(
            value: RecordType.event,
            icon: Icon(LucideIcons.clipboardList, size: 16),
            label: Text('\u4e8b\u4ef6'),
          ),
        ],
        selected: {activeType},
        onSelectionChanged: enabled ? (v) => onChanged(v.first) : null,
        style: const ButtonStyle(
          visualDensity: VisualDensity.compact,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: HayPetSurface.card(context),
      surfaceTintColor: Theme.of(context).colorScheme.surfaceTint,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: HayPetBorder.card(context)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: child,
      ),
    );
  }
}

// 鈹€鈹€ Value Input 鈹€鈹€

class _ValueInput extends StatelessWidget {
  const _ValueInput({
    required this.activeType,
    required this.weightCtrl,
    required this.weightUnit,
    required this.amountCtrl,
  });
  final RecordType activeType;
  final TextEditingController weightCtrl;
  final WeightUnit weightUnit;
  final TextEditingController amountCtrl;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.zero,
      child: activeType == RecordType.weight
          ? _buildWeightInput(context)
          : _buildAmountInput(context),
    );
  }

  Widget _buildWeightInput(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionLabel(label: '\u4f53\u91cd'),
        const SizedBox(height: 6),
        TextField(
          controller: weightCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.w800,
            color: HayPetColors.text,
          ),
          decoration: InputDecoration(
            suffixText: weightUnit.label,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(HayPetRadius.sm),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 14,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '\u5355\u4f4d\u6765\u81ea\u8bbe\u7f6e\u9875',
          style: TextStyle(
            fontSize: 12,
            color: HayPetText.tertiary(context),
          ),
        ),
      ],
    );
  }

  Widget _buildAmountInput(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionLabel(label: '\u91d1\u989d'),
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
        Text('\u8f93\u5165\u672c\u6b21\u82b1\u8d39\u91d1\u989d',
            style:
                TextStyle(fontSize: 12, color: HayPetText.tertiary(context))),
      ],
    );
  }
}

// 鈹€鈹€ Category Grid 鈹€鈹€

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
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionLabel(label: '\u5206\u7c7b'),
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
                label: '\u81ea\u5b9a\u4e49',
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

// 鈹€鈹€ Task Toggle 鈹€鈹€

class _TaskToggle extends StatelessWidget {
  const _TaskToggle({required this.isCheckin, required this.onChanged});
  final bool isCheckin;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionLabel(label: '\u4efb\u52a1\u6a21\u5f0f'),
          const SizedBox(height: 8),
          Row(
            children: [
              _ToggleChip(
                icon: LucideIcons.clipboardList,
                label: '\u666e\u901a\u4e8b\u4ef6',
                selected: !isCheckin,
                onTap: () => onChanged(false),
              ),
              const SizedBox(width: 12),
              _ToggleChip(
                icon: LucideIcons.repeat,
                label: '\u6253\u5361\u4efb\u52a1',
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

// 鈹€鈹€ Recurrence Settings 鈹€鈹€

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
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionLabel(label: '\u5faa\u73af\u8bbe\u7f6e'),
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
                  '\u6bcf',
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
                  '\u63d0\u9192',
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
      'daily' => '\u5929',
      'weekly' => '\u5468',
      'monthly' => '\u6708',
      'yearly' => '\u5e74',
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

// 鈹€鈹€ Footer 鈹€鈹€

// 鈹€鈹€ Section Label 鈹€鈹€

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
