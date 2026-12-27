import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/event_providers.dart';
import '../providers/expense_providers.dart';
import '../providers/data_mode_provider.dart';
import '../providers/pet_providers.dart';
import '../providers/record_form_provider.dart';
import '../providers/settings_providers.dart';
import '../providers/unified_records_provider.dart';
import '../providers/weight_providers.dart';
import '../models/record_type.dart';
import '../theme/tokens.dart';
import '../utils/record_projection.dart';
import '../widgets/auth/demo_mode_button.dart';
import '../widgets/common/app_empty.dart';
import '../widgets/common/section_card.dart';
import '../widgets/record/pending_tasks_card.dart';
import '../widgets/record/record_form_dialog.dart';

class DetailsScreen extends ConsumerStatefulWidget {
  const DetailsScreen({
    super.key,
    required this.onAddWeight,
  });

  final VoidCallback onAddWeight;

  @override
  ConsumerState<DetailsScreen> createState() => _DetailsScreenState();
}

class _DetailsScreenState extends ConsumerState<DetailsScreen> {
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _listViewportKey = GlobalKey();
  final Map<String, GlobalKey> _groupKeys = {};
  _RecordFilter _selectedFilter = _RecordFilter.all;
  _TimeScope _scope = _TimeScope.month;
  _DetailsViewMode _viewMode = _DetailsViewMode.list;
  DateTime _focusDate = DateTime.now();
  bool _showSearch = false;
  bool _didAutoAlignFocus = false;
  bool _viewportSyncScheduled = false;
  String? _activePetId;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  List<_GroupedRecords> _latestGroupedRecords = const [];

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_scheduleViewportSync);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_scheduleViewportSync);
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final petState = ref.watch(petStateProvider);
    final eventState = ref.watch(eventStateProvider);
    final dataMode = ref.watch(dataModeProvider);
    final showSystemLogs =
        ref.watch(settingsProvider.select((state) => state.showSystemLogs));
    final pet = petState.activePet;

    if (petState.loading && petState.pets.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (pet == null) {
      return const AppEmpty(
        icon: Icons.pets_outlined,
        title: '先选择一只宠物',
        description: '明细页会汇总这只宠物的体重、花费、事件和待办事项。',
        actions: [
          DemoModeButton(
            variant: DemoModeButtonVariant.filled,
          ),
        ],
      );
    }

    final records = ref.watch(unifiedRecordsProvider);
    if (_activePetId != pet.id) {
      _activePetId = pet.id;
      _didAutoAlignFocus = false;
    }
    _syncFocusToLatestData(records);
    final filteredRecords = records.where(_matchesSearch).toList()
      ..sort((a, b) {
        final dateCompare = b.date.compareTo(a.date);
        if (dateCompare != 0) return dateCompare;
        return _recordTypeOrder(a.type).compareTo(_recordTypeOrder(b.type));
      });
    final calendarDayRecords = filteredRecords
        .where((record) => _dateKey(record.date) == _dateKey(_focusDate))
        .toList();
    final groupedRecords = _groupByDate(filteredRecords);
    _latestGroupedRecords = groupedRecords;
    _trimUnusedGroupKeys(groupedRecords);
    final hasPendingTasks = eventState.pendingTasks.isNotEmpty &&
        (_selectedFilter == _RecordFilter.all ||
            _selectedFilter == _RecordFilter.event);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _scheduleViewportSync();
    });

    return RefreshIndicator(
      onRefresh: () async {
        await Future.wait([
          ref.read(weightStateProvider.notifier).loadWeights(),
          ref.read(expenseStateProvider.notifier).loadExpenses(),
          ref.read(eventStateProvider.notifier).loadEvents(),
        ]);
      },
      child: Column(
        children: [
          Padding(
            padding: HayPetTabLayout.topPanelPadding,
            child: SectionCard(
              margin: EdgeInsets.zero,
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
              child: _FilterPanel(
                selectedFilter: _selectedFilter,
                scope: _scope,
                viewMode: _viewMode,
                focusDate: _focusDate,
                showSearch: _showSearch,
                showSystemLogs: showSystemLogs,
                onFilterChanged: (filter) {
                  setState(() => _selectedFilter = filter);
                },
                onScopeChanged: (scope) {
                  setState(() {
                    _scope = scope;
                    _didAutoAlignFocus = true;
                  });
                  if (_viewMode == _DetailsViewMode.list) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) _scrollToFocusedPeriod();
                    });
                  }
                },
                onViewModeChanged: (mode) {
                  setState(() {
                    _viewMode = mode;
                    if (mode == _DetailsViewMode.calendar &&
                        _scope != _TimeScope.month) {
                      _scope = _TimeScope.month;
                    }
                  });
                },
                onPrevious:
                    _scope == _TimeScope.all ? null : () => _shiftScope(-1),
                onNext: _scope == _TimeScope.all ? null : () => _shiftScope(1),
                onSearchToggle: () {
                  setState(() {
                    _showSearch = !_showSearch;
                    if (!_showSearch) {
                      _searchQuery = '';
                      _searchController.clear();
                    }
                  });
                },
                onSystemLogsToggle: () => ref
                    .read(settingsProvider.notifier)
                    .setShowSystemLogs(!showSystemLogs),
              ),
            ),
          ),
          if (_showSearch) ...[
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _SearchBar(
                controller: _searchController,
                onChanged: (value) => setState(() => _searchQuery = value),
                onClear: () {
                  setState(() {
                    _searchQuery = '';
                    _searchController.clear();
                  });
                },
              ),
            ),
          ],
          const SizedBox(height: 10),
          Expanded(
            child: Container(
              key: _listViewportKey,
              color: Colors.transparent,
              child: ListView(
                controller: _scrollController,
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(
                  HayPetTabLayout.horizontal,
                  0,
                  HayPetTabLayout.horizontal,
                  HayPetTabLayout.bottom,
                ),
                children: [
                  if (hasPendingTasks) const PendingTasksCard(),
                  if (hasPendingTasks) const SizedBox(height: 8),
                  if (_viewMode == _DetailsViewMode.calendar) ...[
                    _RecordCalendar(
                      focusDate: _focusDate,
                      records: filteredRecords,
                      onDateSelected: (date) {
                        setState(() {
                          _focusDate = date;
                          _didAutoAlignFocus = true;
                          _scope = _TimeScope.month;
                        });
                      },
                    ),
                    const SizedBox(height: 14),
                    _SectionHeader(
                      title: '当天记录',
                      subtitle: _dateScopeLabel(_focusDate),
                    ),
                    const SizedBox(height: 10),
                    if (calendarDayRecords.isEmpty)
                      const AppEmpty(
                        icon: Icons.event_note_outlined,
                        title: '当天暂无记录',
                        description: '切换日期或点击底部按钮添加记录。',
                      )
                    else
                      _RecordGroup(
                        date: _focusDate,
                        records: calendarDayRecords,
                        onRecordTap: _openRecordEditor,
                        onRecordDelete: _confirmDeleteRecord,
                      ),
                    const SizedBox(height: 12),
                  ] else ...[
                    _SectionHeader(
                      title: '最近记录',
                      subtitle: _scopeLabel(),
                    ),
                    const SizedBox(height: 10),
                    if (filteredRecords.isEmpty)
                      AppEmpty(
                        icon: Icons.timeline_outlined,
                        title: _searchQuery.trim().isEmpty ? '暂无记录' : '没有匹配的记录',
                        description: _searchQuery.trim().isEmpty
                            ? '${dataMode.description}\n先添加体重、花费或事件记录，明细页会自动汇总在这里。'
                            : '换个关键词再试一次。',
                      )
                    else
                      for (final group in groupedRecords) ...[
                        _RecordGroup(
                          key: _groupKeys.putIfAbsent(
                            _groupKey(group.date),
                            () => GlobalKey(),
                          ),
                          date: group.date,
                          records: group.records,
                          onRecordTap: _openRecordEditor,
                          onRecordDelete: _confirmDeleteRecord,
                        ),
                        const SizedBox(height: 12),
                      ],
                    const SizedBox(height: 12),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _syncFocusToLatestData(List<UnifiedRecord> records) {
    if (_didAutoAlignFocus || _scope == _TimeScope.all || records.isEmpty) {
      return;
    }

    final hasVisibleRecords =
        records.any((record) => _matchesScope(record.date));
    if (hasVisibleRecords) {
      _didAutoAlignFocus = true;
      return;
    }

    final latestDate = records.first.date;
    _didAutoAlignFocus = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {
        _focusDate = latestDate;
      });
    });
  }

  void _shiftScope(int direction) {
    final nextFocus = switch (_scope) {
      _TimeScope.month => _addMonths(_focusDate, direction),
      _TimeScope.quarter => _addMonths(_focusDate, direction * 3),
      _TimeScope.year =>
        DateTime(_focusDate.year + direction, _focusDate.month),
      _TimeScope.all => _focusDate,
    };
    setState(() {
      _didAutoAlignFocus = true;
      _focusDate = nextFocus;
    });
    if (_viewMode == _DetailsViewMode.list) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _scrollToFocusedPeriod();
      });
    }
  }

  String _scopeLabel() {
    return switch (_scope) {
      _TimeScope.month =>
        '${_focusDate.year}年${_focusDate.month.toString().padLeft(2, '0')}月',
      _TimeScope.quarter =>
        '${_focusDate.year}年第${((_focusDate.month - 1) ~/ 3) + 1}季度',
      _TimeScope.year => '${_focusDate.year}年',
      _TimeScope.all => '全部时间',
    };
  }

  String _dateScopeLabel(DateTime date) {
    return '${date.year}年${date.month.toString().padLeft(2, '0')}月${date.day.toString().padLeft(2, '0')}日';
  }

  bool _matchesSearch(UnifiedRecord record) {
    if (_viewMode == _DetailsViewMode.calendar && !_matchesScope(record.date)) {
      return false;
    }
    if (_selectedFilter != _RecordFilter.all &&
        record.type != _selectedFilter.name) {
      return false;
    }

    if (!ref.read(settingsProvider).showSystemLogs && record.isSystemLog) {
      return false;
    }

    final query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) return true;

    return record.title.toLowerCase().contains(query) ||
        record.subtitle.toLowerCase().contains(query) ||
        record.trailing.toLowerCase().contains(query) ||
        record.searchIndex.toLowerCase().contains(query);
  }

  bool _matchesScope(DateTime date) {
    return _matchesScopeForFocus(date, _focusDate);
  }

  bool _matchesScopeForFocus(DateTime date, DateTime focus) {
    return switch (_scope) {
      _TimeScope.month => date.year == focus.year && date.month == focus.month,
      _TimeScope.quarter =>
        date.year == focus.year && _quarterOf(date) == _quarterOf(focus),
      _TimeScope.year => date.year == focus.year,
      _TimeScope.all => true,
    };
  }

  void _scrollToFocusedPeriod() {
    if (!_scrollController.hasClients || _latestGroupedRecords.isEmpty) {
      return;
    }
    _GroupedRecords? target;
    for (final group in _latestGroupedRecords) {
      if (_matchesScopeForFocus(group.date, _focusDate)) {
        target = group;
        break;
      }
    }
    if (target == null) return;

    final key = _groupKeys[_groupKey(target.date)];
    final context = key?.currentContext;
    if (context == null) return;

    Scrollable.ensureVisible(
      context,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      alignment: 0,
    );
  }

  List<_GroupedRecords> _groupByDate(List<UnifiedRecord> records) {
    final groups = <String, List<UnifiedRecord>>{};
    for (final record in records) {
      final key = _dateKey(record.date);
      groups.putIfAbsent(key, () => []).add(record);
    }

    final entries = groups.entries.toList()
      ..sort((a, b) => b.key.compareTo(a.key));
    return entries
        .map(
          (entry) => _GroupedRecords(
            date: DateTime.parse(entry.key),
            records: entry.value,
          ),
        )
        .toList();
  }

  void _scheduleViewportSync() {
    if (_viewportSyncScheduled) return;
    _viewportSyncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _viewportSyncScheduled = false;
      if (!mounted ||
          !_scrollController.hasClients ||
          _latestGroupedRecords.isEmpty) {
        return;
      }
      _syncViewportFocus();
    });
  }

  void _syncViewportFocus() {
    final listContext = _listViewportKey.currentContext;
    if (listContext == null) return;
    final listBox = listContext.findRenderObject();
    if (listBox is! RenderBox || !listBox.attached) return;

    final listTop = listBox.localToGlobal(Offset.zero).dy;
    final threshold = listTop + 8;
    _GroupedRecords? candidate;
    double candidateTop = double.negativeInfinity;

    for (final group in _latestGroupedRecords) {
      final key = _groupKeys[_groupKey(group.date)];
      final context = key?.currentContext;
      if (context == null) continue;
      final renderObject = context.findRenderObject();
      if (renderObject is! RenderBox || !renderObject.attached) continue;
      final top = renderObject.localToGlobal(Offset.zero).dy;
      if (top <= threshold && top > candidateTop) {
        candidate = group;
        candidateTop = top;
      }
    }

    candidate ??= _latestGroupedRecords.first;
    final nextFocus = candidate.date;
    if (_focusDate.year == nextFocus.year &&
        _focusDate.month == nextFocus.month &&
        _focusDate.day == nextFocus.day) {
      return;
    }

    setState(() {
      _didAutoAlignFocus = true;
      _focusDate = nextFocus;
    });
  }

  void _trimUnusedGroupKeys(List<_GroupedRecords> groups) {
    final activeKeys = groups.map((group) => _groupKey(group.date)).toSet();
    _groupKeys.removeWhere((key, _) => !activeKeys.contains(key));
  }

  Future<void> _openRecordEditor(UnifiedRecord record) async {
    final type = switch (record.type) {
      'weight' => RecordType.weight,
      'expense' => RecordType.expense,
      'event' => RecordType.event,
      _ => null,
    };
    if (type == null) return;
    ref.read(recordFormProvider.notifier).openEdit(record.raw, type);
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const RecordFormDialog(),
    );
  }

  Future<bool> _confirmDeleteRecord(UnifiedRecord record) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('删除记录'),
          content: Text('确定删除「${record.title}」吗？删除后无法撤销。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('取消'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
                foregroundColor: Theme.of(context).colorScheme.onError,
              ),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('删除'),
            ),
          ],
        );
      },
    );
    if (confirmed != true) return false;

    try {
      switch (record.type) {
        case 'weight':
          await ref.read(weightStateProvider.notifier).deleteWeight(record.id);
        case 'expense':
          await ref.read(expenseStateProvider.notifier).deleteRecord(record.id);
        case 'event':
          await ref.read(eventStateProvider.notifier).deleteRecord(record.id);
        default:
          return false;
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('已删除「${record.title}」')),
        );
      }
      return true;
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('删除失败：$error')),
        );
      }
      return false;
    }
  }
}

int _recordTypeOrder(String type) {
  return switch (type) {
    'weight' => 0,
    'expense' => 1,
    'event' => 2,
    _ => 99,
  };
}

Color _panelBg(BuildContext context) => HayPetSurface.card(context);
Color _panelSurface(BuildContext context) =>
    HayPetSurface.cardSecondary(context);
Color _panelBorder(BuildContext context) => HayPetBorder.divider(context);
Color _panelTextSecondary(BuildContext context) =>
    HayPetText.secondary(context);
Color _panelTextTertiary(BuildContext context) => HayPetText.tertiary(context);
Color _panelPrimaryBg(BuildContext context) =>
    Theme.of(context).colorScheme.primaryContainer;

class _FilterPanel extends StatelessWidget {
  const _FilterPanel({
    required this.selectedFilter,
    required this.scope,
    required this.viewMode,
    required this.focusDate,
    required this.showSearch,
    required this.showSystemLogs,
    required this.onFilterChanged,
    required this.onScopeChanged,
    required this.onViewModeChanged,
    required this.onPrevious,
    required this.onNext,
    required this.onSearchToggle,
    required this.onSystemLogsToggle,
  });

  final _RecordFilter selectedFilter;
  final _TimeScope scope;
  final _DetailsViewMode viewMode;
  final DateTime focusDate;
  final bool showSearch;
  final bool showSystemLogs;
  final ValueChanged<_RecordFilter> onFilterChanged;
  final ValueChanged<_TimeScope> onScopeChanged;
  final ValueChanged<_DetailsViewMode> onViewModeChanged;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final VoidCallback onSearchToggle;
  final VoidCallback onSystemLogsToggle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '明细',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0,
                    ),
              ),
            ),
            _IconToggle(
              icon: Icons.search,
              label: '搜索记录',
              active: showSearch,
              onTap: onSearchToggle,
            ),
            const SizedBox(width: 8),
            _IconToggle(
              icon: showSystemLogs ? Icons.visibility : Icons.visibility_off,
              label: '显示系统日志',
              active: showSystemLogs,
              onTap: onSystemLogsToggle,
            ),
          ],
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _ScopePill(
                label: '月',
                active: scope == _TimeScope.month,
                onTap: () => onScopeChanged(_TimeScope.month),
              ),
              const SizedBox(width: 6),
              _ScopePill(
                label: '季',
                active: scope == _TimeScope.quarter,
                onTap: () => onScopeChanged(_TimeScope.quarter),
              ),
              const SizedBox(width: 6),
              _ScopePill(
                label: '年',
                active: scope == _TimeScope.year,
                onTap: () => onScopeChanged(_TimeScope.year),
              ),
              const SizedBox(width: 6),
              _ScopePill(
                label: '全部',
                active: scope == _TimeScope.all,
                onTap: () => onScopeChanged(_TimeScope.all),
              ),
              const SizedBox(width: 12),
              _StepperButton(
                icon: Icons.chevron_left,
                label: '上一个周期',
                onTap: onPrevious,
              ),
              const SizedBox(width: 6),
              _ScopeLabel(label: _scopeLabel(scope, focusDate)),
              const SizedBox(width: 6),
              _StepperButton(
                icon: Icons.chevron_right,
                label: '下一个周期',
                onTap: onNext,
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _FilterChip(
                label: '全部',
                icon: Icons.all_inclusive,
                active: selectedFilter == _RecordFilter.all,
                onTap: () => onFilterChanged(_RecordFilter.all),
              ),
              const SizedBox(width: 8),
              _FilterChip(
                label: '体重',
                icon: Icons.monitor_weight_outlined,
                active: selectedFilter == _RecordFilter.weight,
                onTap: () => onFilterChanged(_RecordFilter.weight),
              ),
              const SizedBox(width: 8),
              _FilterChip(
                label: '花费',
                icon: Icons.payments_outlined,
                active: selectedFilter == _RecordFilter.expense,
                onTap: () => onFilterChanged(_RecordFilter.expense),
              ),
              const SizedBox(width: 8),
              _FilterChip(
                label: '事件',
                icon: Icons.article_outlined,
                active: selectedFilter == _RecordFilter.event,
                onTap: () => onFilterChanged(_RecordFilter.event),
              ),
              const SizedBox(width: 10),
              _ViewModeSwitch(
                value: viewMode,
                onChanged: onViewModeChanged,
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _scopeLabel(_TimeScope scope, DateTime focusDate) {
    return switch (scope) {
      _TimeScope.month =>
        '${focusDate.year}-${focusDate.month.toString().padLeft(2, '0')}',
      _TimeScope.quarter =>
        '${focusDate.year} Q${((focusDate.month - 1) ~/ 3) + 1}',
      _TimeScope.year => '${focusDate.year}',
      _TimeScope.all => '全部',
    };
  }
}

class _SearchBar extends StatelessWidget {
  const _SearchBar({
    required this.controller,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: _panelBg(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _panelBorder(context)),
      ),
      child: Row(
        children: [
          Icon(Icons.search, size: 18, color: _panelTextTertiary(context)),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              decoration: const InputDecoration(
                hintText: '搜索记录、备注、分类',
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          if (controller.text.isNotEmpty)
            IconButton(
              onPressed: onClear,
              icon: const Icon(Icons.close, size: 18),
              tooltip: '清空',
            ),
        ],
      ),
    );
  }
}

class _ViewModeSwitch extends StatelessWidget {
  const _ViewModeSwitch({
    required this.value,
    required this.onChanged,
  });

  final _DetailsViewMode value;
  final ValueChanged<_DetailsViewMode> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: _panelSurface(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _panelBorder(context)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ViewModeSegment(
            label: '列表',
            icon: Icons.view_agenda_outlined,
            selected: value == _DetailsViewMode.list,
            onTap: () => onChanged(_DetailsViewMode.list),
          ),
          _ViewModeSegment(
            label: '日历',
            icon: Icons.calendar_month_outlined,
            selected: value == _DetailsViewMode.calendar,
            onTap: () => onChanged(_DetailsViewMode.calendar),
          ),
        ],
      ),
    );
  }
}

class _ViewModeSegment extends StatelessWidget {
  const _ViewModeSegment({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final foreground = selected
        ? Theme.of(context).colorScheme.primary
        : _panelTextSecondary(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? _panelPrimaryBg(context) : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: foreground),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  color: foreground,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.subtitle,
  });

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Container(height: 1, color: _panelBorder(context)),
        ),
        const SizedBox(width: 10),
        Flexible(
          flex: 8,
          child: Column(
            children: [
              Text(
                title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0,
                    ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: _panelTextTertiary(context),
                    ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Container(height: 1, color: _panelBorder(context)),
        ),
      ],
    );
  }
}

class _RecordCalendar extends StatelessWidget {
  const _RecordCalendar({
    required this.focusDate,
    required this.records,
    required this.onDateSelected,
  });

  final DateTime focusDate;
  final List<UnifiedRecord> records;
  final ValueChanged<DateTime> onDateSelected;

  @override
  Widget build(BuildContext context) {
    final monthStart = DateTime(focusDate.year, focusDate.month, 1);
    final firstWeekday = monthStart.weekday;
    final days = _daysInMonth(focusDate.year, focusDate.month);
    final leading = firstWeekday - 1;
    final totalCells = ((leading + days + 6) ~/ 7) * 7;
    final recordMap = <String, List<UnifiedRecord>>{};
    for (final record in records) {
      recordMap.putIfAbsent(_dateKey(record.date), () => []).add(record);
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
      decoration: BoxDecoration(
        color: _panelBg(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _panelBorder(context)),
      ),
      child: Column(
        children: [
          Row(
            children: const ['周一', '周二', '周三', '周四', '周五', '周六', '周日']
                .map(
                  (label) => Expanded(
                    child: Center(
                      child: Text(
                        label,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: _panelTextTertiary(context),
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 6),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: totalCells,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisExtent:
                  (MediaQuery.textScalerOf(context).scale(13) * 2 + 20)
                      .clamp(48.0, 180.0),
            ),
            itemBuilder: (context, index) {
              final day = index - leading + 1;
              if (day < 1 || day > days) {
                return const SizedBox.shrink();
              }
              final date = DateTime(focusDate.year, focusDate.month, day);
              final key = _dateKey(date);
              final dayRecords = recordMap[key] ?? const <UnifiedRecord>[];
              final selected = _dateKey(focusDate) == key;
              return _CalendarDayCell(
                date: date,
                records: dayRecords,
                selected: selected,
                onTap: () => onDateSelected(date),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _CalendarDayCell extends StatelessWidget {
  const _CalendarDayCell({
    required this.date,
    required this.records,
    required this.selected,
    required this.onTap,
  });

  final DateTime date;
  final List<UnifiedRecord> records;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hasWeight = records.any((record) => record.type == 'weight');
    final hasExpense = records.any((record) => record.type == 'expense');
    final hasEvent = records.any((record) => record.type == 'event');
    final textColor = selected
        ? Theme.of(context).colorScheme.onPrimary
        : Theme.of(context).colorScheme.onSurface;

    return Padding(
      padding: const EdgeInsets.all(2),
      child: Material(
        color: selected
            ? Theme.of(context).colorScheme.primary
            : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${date.day}',
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    color: textColor,
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w900 : FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 5),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (hasWeight) const _CalendarDot(color: Color(0xFF21A67A)),
                  if (hasExpense) const _CalendarDot(color: Color(0xFF8B5CF6)),
                  if (hasEvent) const _CalendarDot(color: Color(0xFFF28D34)),
                  if (records.isEmpty)
                    Container(
                      width: 4,
                      height: 4,
                      decoration: BoxDecoration(
                        color: selected
                            ? Theme.of(context)
                                .colorScheme
                                .onPrimary
                                .withValues(alpha: 0.45)
                            : Colors.transparent,
                        shape: BoxShape.circle,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CalendarDot extends StatelessWidget {
  const _CalendarDot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 5,
      height: 5,
      margin: const EdgeInsets.symmetric(horizontal: 1.5),
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
      ),
    );
  }
}

class _RecordGroup extends StatelessWidget {
  const _RecordGroup({
    super.key,
    required this.date,
    required this.records,
    required this.onRecordTap,
    required this.onRecordDelete,
  });

  final DateTime date;
  final List<UnifiedRecord> records;
  final ValueChanged<UnifiedRecord> onRecordTap;
  final Future<bool> Function(UnifiedRecord record) onRecordDelete;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 0, 2, 6),
          child: Row(
            children: [
              Text(
                _formatDateLabel(date),
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: _panelTextSecondary(context),
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0,
                    ),
              ),
              const SizedBox(width: 8),
              Expanded(
                  child: Container(height: 1, color: _panelBorder(context))),
              const SizedBox(width: 8),
              Text(
                '${records.length} 条',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: _panelTextTertiary(context),
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ],
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: _panelBg(context),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _panelBorder(context)),
          ),
          child: Column(
            children: [
              for (var index = 0; index < records.length; index++) ...[
                _RecordRow(
                  record: records[index],
                  onTap: () => onRecordTap(records[index]),
                  onDelete: () => onRecordDelete(records[index]),
                ),
                if (index != records.length - 1)
                  Padding(
                    padding: const EdgeInsets.only(left: 58),
                    child: Divider(
                      height: 1,
                      thickness: 1,
                      color: _panelBorder(context),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _RecordRow extends StatelessWidget {
  const _RecordRow({
    required this.record,
    required this.onTap,
    required this.onDelete,
  });

  final UnifiedRecord record;
  final VoidCallback onTap;
  final Future<bool> Function() onDelete;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Dismissible(
        key: ValueKey('record-${record.type}-${record.id}'),
        direction: DismissDirection.endToStart,
        confirmDismiss: (_) => onDelete(),
        background: const SizedBox.shrink(),
        secondaryBackground: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          color: Theme.of(context).colorScheme.errorContainer,
          child: Icon(
            Icons.delete_outline,
            color: Theme.of(context).colorScheme.onErrorContainer,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: record.iconColor.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(record.icon, color: record.iconColor, size: 18),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        record.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: record.titleColor,
                            ),
                      ),
                      if (record.subtitle.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          record.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: _panelTextTertiary(context),
                                  ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                if (record.trailing.isNotEmpty)
                  Text.rich(
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    TextSpan(
                      children: [
                        TextSpan(
                          text: record.trailing,
                          style:
                              Theme.of(context).textTheme.bodyLarge?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: record.titleColor,
                                  ),
                        ),
                        if (record.trailingSuffix != null)
                          TextSpan(
                            text: record.trailingSuffix,
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: _panelTextTertiary(context),
                                      fontWeight: FontWeight.w600,
                                    ),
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
}

class _GroupedRecords {
  const _GroupedRecords({
    required this.date,
    required this.records,
  });

  final DateTime date;
  final List<UnifiedRecord> records;
}

enum _RecordFilter { all, weight, expense, event }

enum _TimeScope { month, quarter, year, all }

enum _DetailsViewMode { list, calendar }

String _groupKey(DateTime date) {
  return _dateKey(date);
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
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
    final background =
        active ? Theme.of(context).colorScheme.primary : _panelSurface(context);
    final foreground = active
        ? Theme.of(context).colorScheme.onPrimary
        : _panelTextSecondary(context);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: active
                  ? Theme.of(context).colorScheme.primary
                  : _panelBorder(context),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: foreground),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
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

class _ScopePill extends StatelessWidget {
  const _ScopePill({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: active ? _panelPrimaryBg(context) : _panelSurface(context),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: active
                  ? Theme.of(context).colorScheme.primary
                  : _panelBorder(context),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: active
                  ? Theme.of(context).colorScheme.primary
                  : _panelTextSecondary(context),
            ),
          ),
        ),
      ),
    );
  }
}

class _IconToggle extends StatelessWidget {
  const _IconToggle({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: active ? _panelPrimaryBg(context) : _panelSurface(context),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: active
                    ? Theme.of(context).colorScheme.primary
                    : _panelBorder(context),
              ),
            ),
            child: Icon(
              icon,
              size: 18,
              color: active
                  ? Theme.of(context).colorScheme.primary
                  : _panelTextSecondary(context),
            ),
          ),
        ),
      ),
    );
  }
}

class _StepperButton extends StatelessWidget {
  const _StepperButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: _panelSurface(context),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _panelBorder(context)),
            ),
            child: Icon(
              icon,
              size: 18,
              color: onTap == null
                  ? _panelTextTertiary(context)
                  : _panelTextSecondary(context),
            ),
          ),
        ),
      ),
    );
  }
}

class _ScopeLabel extends StatelessWidget {
  const _ScopeLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 86),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: _panelSurface(context),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _panelBorder(context)),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: _panelTextSecondary(context),
        ),
      ),
    );
  }
}

String _dateKey(DateTime date) {
  return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}

String _formatDateLabel(DateTime date) {
  const weekdays = ['一', '二', '三', '四', '五', '六', '日'];
  return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')} 周${weekdays[date.weekday - 1]}';
}

int _quarterOf(DateTime date) => ((date.month - 1) ~/ 3) + 1;

DateTime _addMonths(DateTime date, int months) {
  final totalMonths = (date.year * 12) + (date.month - 1) + months;
  final year = totalMonths ~/ 12;
  final month = (totalMonths % 12) + 1;
  final day = date.day.clamp(1, _daysInMonth(year, month)).toInt();
  return DateTime(year, month, day, date.hour, date.minute, date.second);
}

int _daysInMonth(int year, int month) {
  final nextMonth =
      month == 12 ? DateTime(year + 1, 1, 1) : DateTime(year, month + 1, 1);
  final currentMonth = DateTime(year, month, 1);
  return nextMonth.difference(currentMonth).inDays;
}
