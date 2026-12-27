import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../models/event_record.dart';
import '../../models/expense_record.dart';
import '../../models/weight_record.dart';
import '../../models/record_type.dart';
import '../../models/user_tag.dart';
import '../../providers/expense_providers.dart';
import '../../providers/event_providers.dart';
import '../../providers/media_access_provider.dart';
import '../../providers/pet_providers.dart';
import '../../providers/session_providers.dart';
import '../../providers/weight_providers.dart';
import '../../providers/pet_config_provider.dart';
import '../../providers/record_form_provider.dart';
import '../../providers/user_tag_providers.dart';
import '../../services/media_use.dart';
import '../../theme/tokens.dart';
import '../../utils/taxonomy_resolver.dart';
import '../../utils/user_facing_error.dart';
import '../../utils/weight_units.dart';
import 'image_upload_widget.dart';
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
  double? _initialWeightValue;
  List<String> _images = [];
  List<String> _eventTagIds = [];
  bool _saving = false;
  bool _attachmentUploading = false;
  bool _autoOpenedEditor = false;
  bool _detailOpen = false;
  final _mediaUse = Completer<MediaUse>();
  SessionState? _draftSession;
  String? _draftPetId;

  bool get _editing => ref.read(recordFormProvider).isEditing;

  List<_CategoryItem> _categories(TaxonomyResolver taxonomy) {
    final group = _activeType == RecordType.expense ? 'expense' : 'event';
    return taxonomy
        .items(group)
        .where((item) => !item.system)
        .map(
          (item) => _CategoryItem(
            item.id,
            item.label,
            item.icon,
            parseTaxonomyColor(
              item.color,
              fallback: const Color(0xFF6b7280),
            ),
          ),
        )
        .toList();
  }

  String get _selectedCategory =>
      _activeType == RecordType.expense ? _category : _eventType;

  @override
  void initState() {
    super.initState();
    final state = ref.read(recordFormProvider);
    _activeType = state.defaultType;
    _weightUnit = ref.read(weightStateProvider).unit;
    _initForm(state);
    // Actions await the original future and surface acquisition failures.
    _mediaUse.future.ignore();
    ref.listenManual(sessionProvider, (_, session) {
      if (_draftSession != null || session.loading) return;
      _draftSession = session;
      _draftPetId = ref.read(petStateProvider).activePet?.id;
      _mediaUse.complete(Future<MediaUse>.sync(
        () => ref
            .read(mediaAccessProvider)
            .beginUse(MediaUseKind.draft, sources: _images),
      ));
    }, fireImmediately: true);
  }

  @override
  void dispose() {
    if (_draftSession != null) unawaited(_closeMediaUse());
    _notesCtrl.dispose();
    _weightCtrl.dispose();
    _amountCtrl.dispose();
    _intervalCtrl.dispose();
    super.dispose();
  }

  Future<void> _closeMediaUse() async {
    final MediaUse use;
    try {
      use = await _mediaUse.future;
    } catch (_) {
      return; // Acquisition errors remain available to save/upload callers.
    }
    try {
      await use.close();
    } catch (error, stack) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stack,
        context: ErrorDescription('closing record editor media use'),
      ));
    }
  }

  bool get _isDraftCurrent =>
      _draftSession != null &&
      identical(ref.read(sessionProvider), _draftSession) &&
      (!_draftSession!.isReal ||
          (_draftPetId != null &&
              ref.read(petStateProvider).activePet?.id == _draftPetId));

  void _checkDraftContext() {
    if (!_isDraftCurrent) {
      throw Exception('账号或宠物已切换，请重新打开记录编辑器');
    }
  }

  void _initForm(RecordFormState state) {
    final now = DateTime.now();
    _date =
        '${now.year}-${_pad(now.month)}-${_pad(now.day)}T${_pad(now.hour)}:${_pad(now.minute)}';
    if (!state.isEditing || state.editRecord == null) return;
    _activeType = state.editType ?? _activeType;
    if (state.editType == RecordType.weight) {
      final r = state.editRecord as WeightRecord;
      _weightCtrl.text = gramsToWeight(r.grams, _weightUnit).toString();
      _initialWeightValue = double.tryParse(_weightCtrl.text);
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
      _notesCtrl.text = r.description;
      _images = List.of(r.images);
      _eventTagIds = List.of(r.tagIds);
    }
  }

  String _pad(int n) => n.toString().padLeft(2, '0');

  String _normalizeDateTimeLocal(String value) {
    final parsed = DateTime.tryParse(value)?.toLocal();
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
      if (w == null || !w.isFinite || w <= 0) {
        _showSnack('\u8bf7\u8f93\u5165\u6709\u6548\u4f53\u91cd');
        return false;
      }
    } else if (_activeType == RecordType.expense) {
      final a = double.tryParse(_amountCtrl.text);
      if (a == null || !a.isFinite || a <= 0) {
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

  Future<bool> _save({bool closeDialog = true}) async {
    if (_saving || _attachmentUploading) return false;
    if (!_validate()) return false;
    setState(() => _saving = true);
    var saved = false;
    try {
      _checkDraftContext();
      final use = await _mediaUse.future;
      if (!mounted) return false;
      _checkDraftContext();
      final warning = await use.run(_writeRecord);
      if (!mounted) return false;
      _checkDraftContext();
      saved = true;
      if (warning != null) _showSnack(warning);
      ref.read(recordFormProvider.notifier).closeForm();
      if (closeDialog) Navigator.of(context).pop();
      return true;
    } catch (e) {
      if (mounted) {
        _showSnack(userFacingError(e, fallback: '保存失败，请稍后重试'));
      }
      return false;
    } finally {
      if (mounted && !saved) setState(() => _saving = false);
    }
  }

  Future<String?> _writeRecord() async {
    if (!mounted) throw StateError('Record editor is closed');
    _checkDraftContext();
    String? warning;
    if (_activeType == RecordType.weight) {
      final w = double.parse(_weightCtrl.text);
      final original = _editing
          ? ref.read(recordFormProvider).editRecord as WeightRecord
          : null;
      final savedWeight = weightValueForSave(
        enteredValue: w,
        initialDisplayedValue: _initialWeightValue,
        displayUnit: _weightUnit,
        originalWeight: original?.weight,
        originalUnit: original?.unit,
      );
      final draft = WeightDraft(
        weight: savedWeight.weight,
        unit: savedWeight.unit,
        date: _date,
        notes: _notesCtrl.text,
        images: _images,
      );
      if (_editing) {
        final r = ref.read(recordFormProvider).editRecord as WeightRecord;
        await ref.read(weightStateProvider.notifier).updateWeight(r.id, draft);
      } else {
        await ref.read(weightStateProvider.notifier).addWeight(draft);
        if (!mounted) return null;
        _checkDraftContext();
        warning = ref.read(weightStateProvider).error;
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
            notes: r.notes,
            metadata: r.metadata,
            eventCategory: _isCheckinTask
                ? 'checkin_task'
                : (r.isCheckinTask ? 'normal' : r.eventCategory),
            recurrenceType: _isCheckinTask ? _recurrence : 'none',
            recurrenceInterval: _recurrenceInterval,
            reminderTime: _isCheckinTask ? _reminderTime : null,
            images: _images,
            tagIds: _eventTagIds,
          ));
    } else if (_activeType == RecordType.expense) {
      await ref.read(expenseStateProvider.notifier).addRecord(ExpenseDraft(
            amount: double.parse(_amountCtrl.text),
            category: _category,
            date: _date,
            notes: _notesCtrl.text,
            images: _images,
          ));
      if (!mounted) return null;
      _checkDraftContext();
      warning = ref.read(expenseStateProvider).error;
    } else if (_activeType == RecordType.event) {
      final draft = EventDraft(
        recordType: _eventType,
        description: _notesCtrl.text,
        date: _date,
        eventCategory: _isCheckinTask ? 'checkin_task' : 'normal',
        recurrenceType: _isCheckinTask ? _recurrence : 'none',
        recurrenceInterval: _recurrenceInterval,
        reminderTime: _isCheckinTask ? _reminderTime : null,
        images: _images,
        tagIds: _eventTagIds,
      );
      if (_isCheckinTask) {
        await ref.read(eventStateProvider.notifier).createCheckinTask(draft);
      } else {
        await ref.read(eventStateProvider.notifier).addRecord(draft);
      }
      if (!mounted) return null;
      _checkDraftContext();
      warning = ref.read(eventStateProvider).error;
    }
    return warning;
  }

  void _cancel() {
    ref.read(recordFormProvider.notifier).closeForm();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(sessionProvider);
    ref.watch(petStateProvider.select((state) => state.activePet?.id));
    final formState = ref.watch(recordFormProvider);
    final taxonomy = TaxonomyResolver(ref.watch(petConfigProvider).config);
    if (_editing && !_autoOpenedEditor) {
      _autoOpenedEditor = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openDetailSheet();
      });
    }
    return Dialog.fullscreen(
      backgroundColor: HayPetSurface.scaffold(context),
      child: Scaffold(
        backgroundColor: HayPetSurface.scaffold(context),
        body: Column(
          children: [
            _RecordComposerHeader(
              activeType: _activeType,
              saving: _saving || _attachmentUploading,
              editing: _editing,
              onCancel: _cancel,
              onTypeChanged: _switchType,
            ),
            Expanded(
              child: _activeType == RecordType.weight
                  ? Align(
                      alignment: Alignment.bottomCenter,
                      child: _buildDetailSheet(),
                    )
                  : Stack(
                      children: [
                        ExcludeSemantics(
                          excluding: _detailOpen,
                          child: ExcludeFocus(
                            excluding: _detailOpen,
                            child: IgnorePointer(
                              ignoring: _detailOpen,
                              child: Column(
                                children: [
                                  Expanded(
                                    child: _editing
                                        ? _EditingPlaceholder(
                                            type: formState.editType ??
                                                _activeType,
                                            onOpen: _openDetailSheet,
                                          )
                                        : _ComposerSelector(
                                            activeType: _activeType,
                                            categories: _categories(taxonomy),
                                            selectedCategory: _selectedCategory,
                                            isCheckinTask: _isCheckinTask,
                                            recurrence: _recurrence,
                                            recurrenceInterval:
                                                _recurrenceInterval,
                                            reminderTime: _reminderTime,
                                            intervalCtrl: _intervalCtrl,
                                            onCategorySelected: (value) {
                                              setState(() {
                                                if (_activeType ==
                                                    RecordType.expense) {
                                                  _category = value;
                                                } else {
                                                  _eventType = value;
                                                }
                                              });
                                              _openDetailSheet();
                                            },
                                            onTaskModeChanged:
                                                _setEventTaskMode,
                                            onRecurrenceChanged: (value) =>
                                                setState(
                                                    () => _recurrence = value),
                                            onIntervalChanged: (value) =>
                                                setState(() =>
                                                    _recurrenceInterval =
                                                        value),
                                            onReminderChanged: (value) =>
                                                setState(() =>
                                                    _reminderTime = value),
                                            onCustom: () async {
                                              final result =
                                                  await CustomCategoryDialog
                                                      .show(context);
                                              if (result != null && mounted) {
                                                setState(() {
                                                  if (_activeType ==
                                                      RecordType.expense) {
                                                    _category = result.name;
                                                  } else {
                                                    _eventType = result.name;
                                                  }
                                                });
                                                _openDetailSheet();
                                              }
                                            },
                                          ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        if (_detailOpen) ...[
                          Positioned.fill(
                            child: GestureDetector(
                              excludeFromSemantics: true,
                              onTap: _saving ? null : _closeDetailSheet,
                              child:
                                  Container(color: Colors.black.withAlpha(92)),
                            ),
                          ),
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            child: _buildDetailSheet(),
                          ),
                        ],
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  void _switchType(RecordType type) {
    if (_saving || _attachmentUploading) return;
    setState(() {
      _activeType = type;
      _detailOpen = type == RecordType.weight;
    });
  }

  void _openDetailSheet() {
    setState(() => _detailOpen = true);
  }

  void _setEventTaskMode(bool value) {
    setState(() {
      _isCheckinTask = value;
      if (value) {
        _eventType = _eventType.isEmpty ? 'checkin' : _eventType;
        if (_recurrence == 'none') {
          _recurrence = 'daily';
        }
        if (_intervalCtrl.text.trim().isEmpty) {
          _intervalCtrl.text = _recurrenceInterval.toString();
        }
      }
    });
  }

  void _closeDetailSheet() {
    if (_saving || _attachmentUploading) return;
    if (!_editing && _activeType == RecordType.weight) {
      return;
    }
    setState(() => _detailOpen = false);
  }

  Widget _buildDetailSheet() {
    return _RecordDetailSheet(
      onCloseDetail:
          _activeType == RecordType.weight ? null : _closeDetailSheet,
      activeType: _activeType,
      editing: _editing,
      saving: _saving,
      uploading: _attachmentUploading,
      weightCtrl: _weightCtrl,
      weightUnit: _weightUnit,
      amountCtrl: _amountCtrl,
      notesCtrl: _notesCtrl,
      date: _date,
      images: _images,
      mediaUse: _mediaUse.future,
      mediaDisabled: !_isDraftCurrent,
      eventTagIds: _eventTagIds,
      isCheckinTask: _isCheckinTask,
      recurrence: _recurrence,
      recurrenceInterval: _recurrenceInterval,
      reminderTime: _reminderTime,
      intervalCtrl: _intervalCtrl,
      onDateChanged: (value) => setState(() => _date = value),
      onImagesChanged: (value) => setState(() => _images = value),
      onAttachmentBusyChanged: (value) {
        if (mounted) setState(() => _attachmentUploading = value);
      },
      onEventTagIdsChanged: (value) => setState(() => _eventTagIds = value),
      onTaskModeChanged: (value) => setState(() => _isCheckinTask = value),
      onRecurrenceChanged: (value) => setState(() => _recurrence = value),
      onIntervalChanged: (value) => setState(() => _recurrenceInterval = value),
      onReminderChanged: (value) => setState(() => _reminderTime = value),
      onSubmit: () async {
        final saved = await _save(closeDialog: false);
        if (!saved || !mounted) return;
        setState(() => _detailOpen = false);
        Navigator.of(context).pop();
      },
    );
  }
}

// 鈹€鈹€ Header 鈹€鈹€

class _RecordComposerHeader extends StatelessWidget {
  const _RecordComposerHeader({
    required this.activeType,
    required this.saving,
    required this.editing,
    required this.onCancel,
    required this.onTypeChanged,
  });

  final RecordType activeType;
  final bool saving;
  final bool editing;
  final VoidCallback onCancel;
  final ValueChanged<RecordType> onTypeChanged;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
        decoration: BoxDecoration(
          color: HayPetSurface.scaffold(context),
          border: Border(
            bottom: BorderSide(color: HayPetBorder.divider(context)),
          ),
        ),
        child: SizedBox(
          height: 48,
          child: Row(
            children: [
              Expanded(
                child: _HeaderTabs(
                  activeType: activeType,
                  enabled: !editing && !saving,
                  onChanged: onTypeChanged,
                ),
              ),
              TextButton(
                onPressed: saving ? null : onCancel,
                child: Text(
                  '\u53d6\u6d88',
                  style: TextStyle(color: HayPetText.primary(context)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeaderTabs extends StatelessWidget {
  const _HeaderTabs({
    required this.activeType,
    required this.enabled,
    required this.onChanged,
  });

  final RecordType activeType;
  final bool enabled;
  final ValueChanged<RecordType> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _HeaderTab(
          key: const ValueKey('record-tab-weight'),
          label: '\u4f53\u91cd',
          selected: activeType == RecordType.weight,
          enabled: enabled,
          onTap: () => onChanged(RecordType.weight),
        ),
        _HeaderTab(
          key: const ValueKey('record-tab-expense'),
          label: '\u82b1\u8d39',
          selected: activeType == RecordType.expense,
          enabled: enabled,
          onTap: () => onChanged(RecordType.expense),
        ),
        _HeaderTab(
          key: const ValueKey('record-tab-event'),
          label: '\u4e8b\u4ef6',
          selected: activeType == RecordType.event,
          enabled: enabled,
          onTap: () => onChanged(RecordType.event),
        ),
      ],
    );
  }
}

class _HeaderTab extends StatelessWidget {
  const _HeaderTab({
    super.key,
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color =
        selected ? HayPetText.primary(context) : HayPetText.secondary(context);
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(HayPetRadius.sm),
      child: Container(
        width: 76,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color:
                  selected ? HayPetText.primary(context) : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: enabled ? color : HayPetText.tertiary(context),
            fontSize: 15,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _ComposerSelector extends StatelessWidget {
  const _ComposerSelector({
    required this.activeType,
    required this.categories,
    required this.selectedCategory,
    required this.isCheckinTask,
    required this.recurrence,
    required this.recurrenceInterval,
    required this.reminderTime,
    required this.intervalCtrl,
    required this.onCategorySelected,
    required this.onTaskModeChanged,
    required this.onRecurrenceChanged,
    required this.onIntervalChanged,
    required this.onReminderChanged,
    required this.onCustom,
  });

  final RecordType activeType;
  final List<_CategoryItem> categories;
  final String selectedCategory;
  final bool isCheckinTask;
  final String recurrence;
  final int recurrenceInterval;
  final String reminderTime;
  final TextEditingController intervalCtrl;
  final ValueChanged<String> onCategorySelected;
  final ValueChanged<bool> onTaskModeChanged;
  final ValueChanged<String> onRecurrenceChanged;
  final ValueChanged<int> onIntervalChanged;
  final ValueChanged<String> onReminderChanged;
  final VoidCallback onCustom;

  @override
  Widget build(BuildContext context) {
    if (activeType == RecordType.weight) {
      return const SizedBox.shrink();
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(
        12,
        14,
        12,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        if (activeType == RecordType.event) ...[
          _TaskToggle(
            isCheckin: isCheckinTask,
            onChanged: onTaskModeChanged,
          ),
          if (isCheckinTask) ...[
            const SizedBox(height: 12),
            _RecurrenceSettings(
              recurrence: recurrence,
              interval: recurrenceInterval,
              reminderTime: reminderTime,
              intervalCtrl: intervalCtrl,
              onRecurrenceChanged: onRecurrenceChanged,
              onIntervalChanged: onIntervalChanged,
              onReminderChanged: onReminderChanged,
            ),
          ],
          const SizedBox(height: 18),
        ],
        _CategoryGrid(
          items: categories,
          selected: selectedCategory,
          onSelected: onCategorySelected,
          onCustom: onCustom,
        ),
      ],
    );
  }
}

class _EditingPlaceholder extends StatelessWidget {
  const _EditingPlaceholder({
    required this.type,
    required this.onOpen,
  });

  final RecordType type;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: TextButton.icon(
        onPressed: onOpen,
        icon: const Icon(LucideIcons.panelBottomOpen),
        label: Text('\u7ee7\u7eed\u7f16\u8f91${_typeLabel(type)}'),
      ),
    );
  }

  String _typeLabel(RecordType type) {
    return switch (type) {
      RecordType.weight => '\u4f53\u91cd',
      RecordType.expense => '\u82b1\u8d39',
      RecordType.event => '\u4e8b\u4ef6',
    };
  }
}

class _RecordDetailSheet extends ConsumerWidget {
  const _RecordDetailSheet({
    this.onCloseDetail,
    required this.activeType,
    required this.editing,
    required this.saving,
    required this.uploading,
    required this.weightCtrl,
    required this.weightUnit,
    required this.amountCtrl,
    required this.notesCtrl,
    required this.date,
    required this.images,
    required this.mediaUse,
    required this.mediaDisabled,
    required this.eventTagIds,
    required this.isCheckinTask,
    required this.recurrence,
    required this.recurrenceInterval,
    required this.reminderTime,
    required this.intervalCtrl,
    required this.onDateChanged,
    required this.onImagesChanged,
    required this.onAttachmentBusyChanged,
    required this.onEventTagIdsChanged,
    required this.onTaskModeChanged,
    required this.onRecurrenceChanged,
    required this.onIntervalChanged,
    required this.onReminderChanged,
    required this.onSubmit,
  });

  final RecordType activeType;
  final bool editing;
  final bool saving;
  final bool uploading;
  final TextEditingController weightCtrl;
  final WeightUnit weightUnit;
  final TextEditingController amountCtrl;
  final TextEditingController notesCtrl;
  final String date;
  final List<String> images;
  final Future<MediaUse> mediaUse;
  final bool mediaDisabled;
  final List<String> eventTagIds;
  final bool isCheckinTask;
  final String recurrence;
  final int recurrenceInterval;
  final String reminderTime;
  final TextEditingController intervalCtrl;
  final ValueChanged<String> onDateChanged;
  final ValueChanged<List<String>> onImagesChanged;
  final ValueChanged<bool> onAttachmentBusyChanged;
  final ValueChanged<List<String>> onEventTagIdsChanged;
  final ValueChanged<bool> onTaskModeChanged;
  final ValueChanged<String> onRecurrenceChanged;
  final ValueChanged<int> onIntervalChanged;
  final ValueChanged<String> onReminderChanged;
  final Future<void> Function() onSubmit;
  final VoidCallback? onCloseDetail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.86;
    return SafeArea(
      top: false,
      child: SizedBox(
        width: double.infinity,
        height: maxHeight,
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          child: Material(
            color: HayPetSurface.card(context),
            child: AnimatedPadding(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : HayPetDuration.fast,
              padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + bottomInset),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: onCloseDetail == null
                          ? Container(
                              width: 36,
                              height: 4,
                              decoration: BoxDecoration(
                                color: HayPetBorder.divider(context),
                                borderRadius: BorderRadius.circular(99),
                              ),
                            )
                          : IconButton(
                              tooltip: '返回分类',
                              onPressed:
                                  saving || uploading ? null : onCloseDetail,
                              icon:
                                  const Icon(Icons.keyboard_arrow_down_rounded),
                            ),
                    ),
                    const SizedBox(height: 14),
                    _SheetValueDisplay(
                      activeType: activeType,
                      weightCtrl: weightCtrl,
                      weightUnit: weightUnit,
                      amountCtrl: amountCtrl,
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: notesCtrl,
                      maxLines: 1,
                      decoration: InputDecoration(
                        hintText: activeType == RecordType.event
                            ? '\u8bb0\u5f55\u4e8b\u4ef6\u8bf4\u660e'
                            : '\u53ef\u586b\u5199\u5907\u6ce8',
                        isDense: true,
                        prefixIcon: const Icon(LucideIcons.messageSquareText),
                        filled: true,
                        fillColor: HayPetSurface.input(context),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (activeType == RecordType.event) ...[
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final tag in ref.watch(
                              userTagsByScopeProvider(UserTagScope.event)))
                            FilterChip(
                              label: Text(tag.name),
                              selected: eventTagIds.contains(tag.id),
                              onSelected: (selected) {
                                final ids = [...eventTagIds];
                                selected ? ids.add(tag.id) : ids.remove(tag.id);
                                onEventTagIdsChanged(ids);
                              },
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                    ],
                    _SheetMetaRow(
                      date: date,
                      images: images,
                      mediaUse: mediaUse,
                      disabled: saving || mediaDisabled,
                      onDateChanged: onDateChanged,
                      onImagesChanged: onImagesChanged,
                      onAttachmentBusyChanged: onAttachmentBusyChanged,
                    ),
                    const SizedBox(height: 10),
                    if (activeType == RecordType.event)
                      _EventSubmitButton(
                        saving: saving || uploading,
                        editing: editing,
                        onSubmit: onSubmit,
                      )
                    else
                      _RecordNumberPad(
                        key: ValueKey(activeType),
                        controller: activeType == RecordType.weight
                            ? weightCtrl
                            : amountCtrl,
                        date: date,
                        saving: saving || uploading,
                        editing: editing,
                        onDateChanged: onDateChanged,
                        onSubmit: onSubmit,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SheetValueDisplay extends StatelessWidget {
  const _SheetValueDisplay({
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
    if (activeType == RecordType.event) {
      return Text(
        '\u4e8b\u4ef6\u660e\u7ec6',
        style: TextStyle(
          color: HayPetText.primary(context),
          fontSize: 24,
          fontWeight: FontWeight.w700,
        ),
      );
    }

    final controller =
        activeType == RecordType.weight ? weightCtrl : amountCtrl;
    final suffix = activeType == RecordType.weight ? weightUnit.label : '';
    final prefix = activeType == RecordType.expense ? '\u00a5 ' : '';
    return Align(
      alignment: Alignment.centerRight,
      child: ValueListenableBuilder<TextEditingValue>(
        valueListenable: controller,
        builder: (context, value, _) {
          final text = value.text.trim().isEmpty ? '0' : value.text.trim();
          return FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '$prefix$text$suffix',
              maxLines: 1,
              softWrap: false,
              textAlign: TextAlign.right,
              style: TextStyle(
                color: HayPetText.primary(context),
                fontSize: 34,
                fontWeight: FontWeight.w700,
                letterSpacing: 0,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SheetMetaRow extends StatelessWidget {
  const _SheetMetaRow({
    required this.date,
    required this.images,
    required this.mediaUse,
    required this.disabled,
    required this.onDateChanged,
    required this.onImagesChanged,
    required this.onAttachmentBusyChanged,
  });

  final String date;
  final List<String> images;
  final Future<MediaUse> mediaUse;
  final bool disabled;
  final ValueChanged<String> onDateChanged;
  final ValueChanged<List<String>> onImagesChanged;
  final ValueChanged<bool> onAttachmentBusyChanged;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 520;
    final dateButton = _SheetDateButton(
      date: date,
      onChanged: onDateChanged,
    );
    final attachmentButton = ImageUploadWidget(
      images: images,
      mediaUse: mediaUse,
      disabled: disabled,
      onChanged: onImagesChanged,
      onBusyChanged: onAttachmentBusyChanged,
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: HayPetSurface.input(context),
        borderRadius: BorderRadius.circular(12),
      ),
      child: compact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                dateButton,
                const SizedBox(height: 10),
                attachmentButton,
              ],
            )
          : Row(
              children: [
                Expanded(child: dateButton),
                const SizedBox(width: 10),
                SizedBox(width: 260, child: attachmentButton),
              ],
            ),
    );
  }
}

class _SheetDateButton extends StatelessWidget {
  const _SheetDateButton({
    required this.date,
    required this.onChanged,
  });

  final String date;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final parsed = DateTime.tryParse(date);
    final label = parsed == null
        ? '\u9009\u62e9\u65e5\u671f\u548c\u65f6\u95f4'
        : '${parsed.year}\u5e74${parsed.month.toString().padLeft(2, '0')}\u6708${parsed.day.toString().padLeft(2, '0')}\u65e5 ${parsed.hour.toString().padLeft(2, '0')}:${parsed.minute.toString().padLeft(2, '0')}';
    return Material(
      color: HayPetSurface.card(context),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        key: const ValueKey('record-date-time-picker'),
        borderRadius: BorderRadius.circular(12),
        onTap: () async {
          final now = parsed ?? DateTime.now();
          final pickedDate = await showDatePicker(
            context: context,
            initialDate: now,
            firstDate: DateTime(2000),
            lastDate: DateTime(2100),
            locale: const Locale('zh'),
            helpText: '\u9009\u62e9\u65e5\u671f',
            cancelText: '\u53d6\u6d88',
            confirmText: '\u4e0b\u4e00\u6b65',
          );
          if (pickedDate == null || !context.mounted) return;
          final pickedTime = await showTimePicker(
            context: context,
            initialTime: TimeOfDay.fromDateTime(now),
            helpText: '\u9009\u62e9\u65f6\u95f4',
            cancelText: '\u53d6\u6d88',
            confirmText: '\u786e\u5b9a',
            builder: (context, child) {
              return Localizations.override(
                context: context,
                locale: const Locale('zh'),
                child: child,
              );
            },
          );
          if (pickedTime == null) return;
          final value = DateTime(
            pickedDate.year,
            pickedDate.month,
            pickedDate.day,
            pickedTime.hour,
            pickedTime.minute,
          );
          onChanged(
            '${value.year}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}T${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}',
          );
        },
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Icon(
                LucideIcons.clock,
                size: 18,
                color: HayPetText.secondary(context),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: HayPetText.primary(context),
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (date.isNotEmpty) ...[
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => onChanged(''),
                  child: Icon(
                    LucideIcons.x,
                    size: 16,
                    color: HayPetText.tertiary(context),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _RecordNumberPad extends StatefulWidget {
  const _RecordNumberPad({
    super.key,
    required this.controller,
    required this.date,
    required this.saving,
    required this.editing,
    required this.onDateChanged,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final String date;
  final bool saving;
  final bool editing;
  final ValueChanged<String> onDateChanged;
  final Future<void> Function() onSubmit;

  @override
  State<_RecordNumberPad> createState() => _RecordNumberPadState();
}

class _RecordNumberPadState extends State<_RecordNumberPad> {
  int _accumulator = 0;
  String? _operator;
  bool _waitingForOperand = false;

  TextEditingController get controller => widget.controller;

  int get _currentMinor =>
      ((double.tryParse(controller.text) ?? 0) * 100).round();

  String _formatMinor(int value) => (value / 100)
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');

  int _calculate() => _operator == '+'
      ? _accumulator + _currentMinor
      : _accumulator - _currentMinor;

  void _setOperator(String operator) {
    if (controller.text.isEmpty) return;
    setState(() {
      // Like the referenced amount editor, evaluate left to right. Minor units
      // keep the keypad's two-decimal additions and subtractions exact.
      if (!_waitingForOperand) {
        _accumulator = _operator == null ? _currentMinor : _calculate();
        controller.text = _formatMinor(_accumulator);
      }
      _operator = operator;
      _waitingForOperand = true;
    });
  }

  Future<void> _submit() async {
    if (_operator != null) {
      setState(() {
        controller.text =
            _formatMinor(_waitingForOperand ? _accumulator : _calculate());
        _operator = null;
        _waitingForOperand = false;
      });
      return;
    }
    await widget.onSubmit();
  }

  @override
  Widget build(BuildContext context) {
    final saving = widget.saving;
    Widget key(String label, VoidCallback onTap, {bool secondary = false}) {
      return Padding(
        padding: const EdgeInsets.all(5),
        child: Material(
          color: secondary
              ? HayPetSurface.cardSecondary(context)
              : HayPetSurface.input(context),
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            onTap: saving ? null : onTap,
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              height: 56,
              child: Center(
                child: Text(
                  label,
                  style: TextStyle(
                    color: HayPetText.primary(context),
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    Widget submitKey() {
      return Padding(
        padding: const EdgeInsets.all(5),
        child: Material(
          color: saving
              ? HayPetSurface.cardSecondary(context)
              : Theme.of(context).colorScheme.primary,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            onTap: saving ? null : _submit,
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              height: 56,
              child: Center(
                child: saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        _operator != null
                            ? '='
                            : widget.editing
                                ? '\u66f4\u65b0'
                                : '\u5b8c\u6210',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
              ),
            ),
          ),
        ),
      );
    }

    void append(String value) {
      if (_waitingForOperand) {
        controller.clear();
        _waitingForOperand = false;
      }
      final text = controller.text;
      if (value == '.' && text.contains('.')) return;
      if (text.contains('.')) {
        final decimals = text.length - text.indexOf('.') - 1;
        if (value != '.' && decimals >= 2) return;
      }
      if (text == '0' && value != '.') {
        controller.text = value;
      } else {
        controller.text = '$text$value';
      }
      controller.selection = TextSelection.collapsed(
        offset: controller.text.length,
      );
    }

    void backspace() {
      if (_waitingForOperand) {
        setState(() {
          _operator = null;
          _waitingForOperand = false;
        });
        return;
      }
      if (controller.text.isEmpty) return;
      controller.text =
          controller.text.substring(0, controller.text.length - 1);
      controller.selection = TextSelection.collapsed(
        offset: controller.text.length,
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth / 4;
        return Column(
          children: [
            SizedBox(
              height: 20,
              child: Align(
                alignment: Alignment.centerRight,
                child: Text(
                  _operator == null
                      ? ''
                      : '${_formatMinor(_accumulator)} ${_operator == '+' ? '+' : '\u2212'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: HayPetText.secondary(context)),
                ),
              ),
            ),
            Row(children: [
              SizedBox(width: w, child: key('7', () => append('7'))),
              SizedBox(width: w, child: key('8', () => append('8'))),
              SizedBox(width: w, child: key('9', () => append('9'))),
              SizedBox(
                width: w,
                child: _DateKey(
                  date: widget.date,
                  onChanged: widget.onDateChanged,
                ),
              ),
            ]),
            Row(children: [
              SizedBox(width: w, child: key('4', () => append('4'))),
              SizedBox(width: w, child: key('5', () => append('5'))),
              SizedBox(width: w, child: key('6', () => append('6'))),
              SizedBox(
                  width: w,
                  child: key('+', () => _setOperator('+'), secondary: true)),
            ]),
            Row(children: [
              SizedBox(width: w, child: key('1', () => append('1'))),
              SizedBox(width: w, child: key('2', () => append('2'))),
              SizedBox(width: w, child: key('3', () => append('3'))),
              SizedBox(
                  width: w,
                  child:
                      key('\u2212', () => _setOperator('-'), secondary: true)),
            ]),
            Row(children: [
              SizedBox(width: w, child: key('.', () => append('.'))),
              SizedBox(width: w, child: key('0', () => append('0'))),
              SizedBox(
                width: w,
                child: Padding(
                  padding: const EdgeInsets.all(5),
                  child: Material(
                    color: HayPetSurface.input(context),
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      onTap: saving ? null : backspace,
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        height: 56,
                        child: Center(
                          child: Icon(
                            LucideIcons.delete,
                            color: HayPetText.primary(context),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(width: w, child: submitKey()),
            ]),
          ],
        );
      },
    );
  }
}

class _DateKey extends StatelessWidget {
  const _DateKey({
    required this.date,
    required this.onChanged,
  });

  final String date;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final parsed = DateTime.tryParse(date);
    final label = parsed == null
        ? '\u65e5\u671f'
        : '${parsed.month}/${parsed.day}\n${parsed.hour.toString().padLeft(2, '0')}:${parsed.minute.toString().padLeft(2, '0')}';
    return Padding(
      padding: const EdgeInsets.all(5),
      child: Material(
        color: HayPetSurface.cardSecondary(context),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          key: const ValueKey('record-keypad-date-time-picker'),
          onTap: () async {
            final now = parsed ?? DateTime.now();
            final pickedDate = await showDatePicker(
              context: context,
              initialDate: now,
              firstDate: DateTime(2000),
              lastDate: DateTime(2100),
              locale: const Locale('zh'),
            );
            if (pickedDate == null || !context.mounted) return;
            final pickedTime = await showTimePicker(
              context: context,
              initialTime: TimeOfDay.fromDateTime(now),
              builder: (context, child) {
                return Localizations.override(
                  context: context,
                  locale: const Locale('zh'),
                  child: child,
                );
              },
            );
            if (pickedTime == null) return;
            final value = DateTime(
              pickedDate.year,
              pickedDate.month,
              pickedDate.day,
              pickedTime.hour,
              pickedTime.minute,
            );
            onChanged(
              '${value.year}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}T${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}',
            );
          },
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            height: 56,
            child: Center(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: HayPetText.primary(context),
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  height: 1.15,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EventSubmitButton extends StatelessWidget {
  const _EventSubmitButton({
    required this.saving,
    required this.editing,
    required this.onSubmit,
  });

  final bool saving;
  final bool editing;
  final Future<void> Function() onSubmit;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: saving ? null : onSubmit,
        child: saving
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Text(editing ? '\u66f4\u65b0' : '\u5b8c\u6210'),
      ),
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
          const _SectionLabel(label: '\u5206\u7c7b'),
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
                color: HayPetText.tertiary(context),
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
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: HayPetRadius.lgAll,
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
              ),
            ),
          ],
        ),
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
          const _SectionLabel(label: '\u4efb\u52a1\u6a21\u5f0f'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              _ToggleChip(
                icon: LucideIcons.clipboardList,
                label: '\u666e\u901a\u4e8b\u4ef6',
                selected: !isCheckin,
                onTap: () => onChanged(false),
              ),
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
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : HayPetDuration.fast,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(HayPetRadius.sm),
          color: selected
              ? Theme.of(context).colorScheme.primaryContainer
              : HayPetSurface.cardSecondary(context),
          border: Border.all(
              color: selected
                  ? Theme.of(context).colorScheme.primary
                  : HayPetBorder.divider(context)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon,
                size: 16,
                color: selected
                    ? Theme.of(context).colorScheme.primary
                    : HayPetText.secondary(context)),
            const SizedBox(width: 6),
            Text(label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: selected
                      ? Theme.of(context).colorScheme.primary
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
          const _SectionLabel(label: '\u5faa\u73af\u8bbe\u7f6e'),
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
                  width: 104,
                  child: OutlinedButton.icon(
                    key: const ValueKey('checkin-reminder-time'),
                    onPressed: () async {
                      final parts = reminderTime.split(':');
                      final hour =
                          parts.isNotEmpty ? int.tryParse(parts.first) : null;
                      final minute =
                          parts.length > 1 ? int.tryParse(parts[1]) : null;
                      final picked = await showTimePicker(
                        context: context,
                        initialTime: hour != null && minute != null
                            ? TimeOfDay(hour: hour, minute: minute)
                            : TimeOfDay.now(),
                        helpText: '\u9009\u62e9\u63d0\u9192\u65f6\u95f4',
                        cancelText: '\u53d6\u6d88',
                        confirmText: '\u786e\u5b9a',
                        builder: (context, child) => Localizations.override(
                          context: context,
                          locale: const Locale('zh'),
                          child: child,
                        ),
                      );
                      if (picked == null) return;
                      onReminderChanged(
                        '${picked.hour.toString().padLeft(2, '0')}:'
                        '${picked.minute.toString().padLeft(2, '0')}',
                      );
                    },
                    icon: const Icon(LucideIcons.clock, size: 15),
                    label: Text(
                      reminderTime.isEmpty
                          ? '\u9009\u62e9\u65f6\u95f4'
                          : reminderTime,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(104, 40),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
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
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : HayPetDuration.fast,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(HayPetRadius.full),
          color: selected
              ? Theme.of(context).colorScheme.primary
              : HayPetSurface.cardSecondary(context),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon,
                size: 14,
                color: selected
                    ? Theme.of(context).colorScheme.onPrimary
                    : HayPetText.secondary(context)),
            const SizedBox(width: 6),
            Text(label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: selected
                      ? Theme.of(context).colorScheme.onPrimary
                      : HayPetText.secondary(context),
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
