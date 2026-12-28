import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../widgets/common/miuix_select.dart';
import '../widgets/common/miuix_segmented_control.dart';
import '../widgets/common/directional_sub_tab_swipe.dart';
import '../widgets/common/miuix_toolbar_search.dart';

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
import '../widgets/record/pending_tasks_card.dart';
import '../widgets/record/record_form_dialog.dart';

class DetailsScreen extends ConsumerStatefulWidget {
  const DetailsScreen({super.key, required this.onAddWeight});

  final VoidCallback onAddWeight;

  @override
  ConsumerState<DetailsScreen> createState() => _DetailsScreenState();
}

class _DetailsScreenState extends ConsumerState<DetailsScreen> {
  final ScrollController _scrollController = ScrollController(
    keepScrollOffset: false,
  );
  final GlobalKey _emptyPeriodKey = GlobalKey();
  static const _timelineCenterKey = ValueKey('details-timeline-center');
  final GlobalKey _listViewportKey = GlobalKey();
  final Map<String, GlobalKey> _groupKeys = {};
  _RecordFilter _selectedFilter = _RecordFilter.all;
  _TimeScope _scope = _TimeScope.month;
  _DetailsViewMode _viewMode = _DetailsViewMode.list;
  DateTime _focusDate = DateTime.now();
  bool _showSearch = false;
  bool _didAutoAlignFocus = false;
  bool _viewportSyncScheduled = false;
  bool _userBrowsingTimeline = false;
  bool _alignFilteredFocus = false;
  bool? _lastShowSystemLogs;
  int _timelineRevision = 0;
  DateTime? _anchorPeriod;
  _TimeScope _anchorScope = _TimeScope.month;
  String? _anchorGroupKey;
  DateTime? _emptyPeriodDate;
  String? _activePetId;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final petState = ref.watch(petStateProvider);
    final eventState = ref.watch(eventStateProvider);
    final dataMode = ref.watch(dataModeProvider);
    final showSystemLogs = ref.watch(
      settingsProvider.select((state) => state.showSystemLogs),
    );
    final pet = petState.activePet;

    if (petState.loading && petState.pets.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (pet == null) {
      return const AppEmpty(
        icon: Icons.pets_outlined,
        title: '先选择一只宠物',
        description: '明细页会汇总这只宠物的体重、花费、事件和待办事项。',
        actions: [DemoModeButton(variant: DemoModeButtonVariant.filled)],
      );
    }

    final records = ref.watch(unifiedRecordsProvider);
    if (_activePetId != pet.id) {
      _activePetId = pet.id;
      _didAutoAlignFocus = false;
      _focusDate = DateTime.now();
      _resetTimeline();
    }
    if (_lastShowSystemLogs != null &&
        _lastShowSystemLogs != showSystemLogs &&
        _viewMode == _DetailsViewMode.list) {
      _resetTimeline(alignFilteredFocus: true);
    }
    _lastShowSystemLogs = showSystemLogs;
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
    if (_alignFilteredFocus && groupedRecords.isNotEmpty) {
      _focusDate = groupedRecords.first.date;
      _alignFilteredFocus = false;
    }
    _trimUnusedGroupKeys(groupedRecords);
    final hasPendingTasks = eventState.pendingTasks.isNotEmpty &&
        (_selectedFilter == _RecordFilter.all ||
            _selectedFilter == _RecordFilter.event);

    return RefreshIndicator(
      onRefresh: () async {
        await Future.wait([
          ref.read(weightStateProvider.notifier).loadWeights(),
          ref.read(expenseStateProvider.notifier).loadExpenses(),
          ref.read(eventStateProvider.notifier).loadEvents(),
        ]);
      },
      child: DirectionalSubTabSwipe(
        index: _selectedFilter.index,
        count: _RecordFilter.values.length,
        onChanged: (index) => _setRecordFilter(_RecordFilter.values[index]),
        header: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                HayPetTabLayout.horizontal,
                4,
                HayPetTabLayout.horizontal,
                0,
              ),
              child: _FilterPanel(
                selectedFilter: _selectedFilter,
                scope: _scope,
                viewMode: _viewMode,
                focusDate: _focusDate,
                showSearch: _showSearch,
                showSystemLogs: showSystemLogs,
                onFilterChanged: _setRecordFilter,
                onScopeChanged: (scope) {
                  setState(() {
                    _scope = scope;
                    _didAutoAlignFocus = true;
                    if (_viewMode == _DetailsViewMode.list) {
                      _anchorFocusedPeriod();
                    }
                  });
                },
                onViewModeChanged: (mode) {
                  setState(() {
                    _viewMode = mode;
                    if (mode == _DetailsViewMode.calendar &&
                        _scope != _TimeScope.month) {
                      _scope = _TimeScope.month;
                    }
                    if (mode == _DetailsViewMode.list) {
                      _anchorFocusedPeriod();
                    } else {
                      _userBrowsingTimeline = false;
                      _timelineRevision++;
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
                      if (_viewMode == _DetailsViewMode.list) {
                        _resetTimeline(alignFilteredFocus: true);
                      }
                    }
                  });
                },
                onSystemLogsToggle: () => ref
                    .read(settingsProvider.notifier)
                    .setShowSystemLogs(!showSystemLogs),
              ),
            ),
            if (_showSearch) ...[
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: HayPetToolbarSearch(
                  hint: '搜索记录、备注、分类',
                  clearTooltip: '清除',
                  controller: _searchController,
                  onChanged: (value) => setState(() {
                    _searchQuery = value;
                    if (_viewMode == _DetailsViewMode.list) {
                      _resetTimeline(alignFilteredFocus: true);
                    }
                  }),
                  onClear: () {
                    setState(() {
                      _searchQuery = '';
                      _searchController.clear();
                      if (_viewMode == _DetailsViewMode.list) {
                        _resetTimeline(alignFilteredFocus: true);
                      }
                    });
                  },
                ),
              ),
            ],
            const SizedBox(height: 6),
          ],
        ),
        child: Container(
          key: _listViewportKey,
          color: Colors.transparent,
          child: _viewMode == _DetailsViewMode.calendar
              ? ListView(
                  key: const ValueKey('details-calendar-list'),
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
                  ],
                )
              : _buildTimeline(
                  groupedRecords,
                  hasPendingTasks: hasPendingTasks,
                  emptyDescription: dataMode.description,
                ),
        ),
      ),
    );
  }

  void _setRecordFilter(_RecordFilter filter) {
    if (_selectedFilter == filter) return;
    setState(() {
      _selectedFilter = filter;
      if (_viewMode == _DetailsViewMode.list) {
        _resetTimeline(alignFilteredFocus: true);
      }
    });
  }

  void _syncFocusToLatestData(List<UnifiedRecord> records) {
    if (_didAutoAlignFocus || _scope == _TimeScope.all || records.isEmpty) {
      return;
    }

    final hasVisibleRecords = records.any(
      (record) => _matchesScope(record.date),
    );
    if (hasVisibleRecords) {
      _didAutoAlignFocus = true;
      return;
    }

    _focusDate = records
        .reduce(
          (a, b) => a.date.isAfter(b.date) ? a : b,
        )
        .date;
    _didAutoAlignFocus = true;
  }

  void _shiftScope(int direction) {
    final nextFocus = switch (_scope) {
      _TimeScope.month => _addMonths(_focusDate, direction),
      _TimeScope.quarter => _addMonths(_focusDate, direction * 3),
      _TimeScope.year => DateTime(
          _focusDate.year + direction,
          _focusDate.month,
        ),
      _TimeScope.all => _focusDate,
    };
    setState(() {
      _didAutoAlignFocus = true;
      _focusDate = nextFocus;
      if (_viewMode == _DetailsViewMode.list) _anchorFocusedPeriod();
    });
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

  void _resetTimeline({bool alignFilteredFocus = false}) {
    _timelineRevision++;
    _anchorPeriod = null;
    _anchorGroupKey = null;
    _emptyPeriodDate = null;
    _groupKeys.clear();
    _userBrowsingTimeline = false;
    _alignFilteredFocus = alignFilteredFocus;
  }

  void _anchorFocusedPeriod() {
    _resetTimeline();
    if (_scope != _TimeScope.all) {
      _anchorPeriod = _focusDate;
      _anchorScope = _scope;
    }
  }

  DateTime _periodStart(DateTime focus, _TimeScope scope) => switch (scope) {
        _TimeScope.month => DateTime(focus.year, focus.month),
        _TimeScope.quarter =>
          DateTime(focus.year, ((focus.month - 1) ~/ 3) * 3 + 1),
        _TimeScope.year => DateTime(focus.year),
        _TimeScope.all => DateTime(focus.year),
      };

  bool _inAnchorPeriod(DateTime date, DateTime focus, _TimeScope scope) {
    final first = _periodStart(focus, scope);
    final end = switch (scope) {
      _TimeScope.month => DateTime(first.year, first.month + 1),
      _TimeScope.quarter => DateTime(first.year, first.month + 3),
      _TimeScope.year => DateTime(first.year + 1),
      _TimeScope.all => null,
    };
    return end == null || (!date.isBefore(first) && date.isBefore(end));
  }

  /// A center sliver starts at scroll offset zero, with independently lazy
  /// slivers before and after it. Explicit navigation therefore works even
  /// when the desired date is not currently mounted, without estimating pixel
  /// offsets or eagerly building historical record widgets.
  Widget _buildTimeline(
    List<_GroupedRecords> groups, {
    required bool hasPendingTasks,
    required String emptyDescription,
  }) {
    const headerId = '@header';
    const emptyPeriodId = '@empty-period';
    final entries = <String, _GroupedRecords?>{
      headerId: null,
      for (final group in groups) _groupKey(group.date): group,
    };
    final ids = entries.keys.toList();
    var anchorIndex = 0;
    _emptyPeriodDate = null;
    final period = _anchorPeriod;
    if (period != null && groups.isNotEmpty) {
      var target = _anchorGroupKey == null ? -1 : ids.indexOf(_anchorGroupKey!);
      if (target < 0) {
        final groupIndex = groups.indexWhere(
          (group) => _inAnchorPeriod(group.date, period, _anchorScope),
        );
        if (groupIndex >= 0) {
          target = groupIndex + 1;
          _anchorGroupKey = ids[target];
        }
      }
      if (target >= 0) {
        anchorIndex = target;
      } else {
        // Keep an empty requested period in its chronological position, so
        // navigation never invents records or silently skips a month. History
        // above and below it remains available by scrolling.
        final start = _periodStart(period, _anchorScope);
        final older = groups.indexWhere((group) => group.date.isBefore(start));
        anchorIndex = older < 0 ? ids.length : older + 1;
        ids.insert(anchorIndex, emptyPeriodId);
        _emptyPeriodDate = period;
      }
    }
    final indices = {
      for (var i = 0; i < ids.length; i++) ids[i]: i,
    };

    Widget buildEntry(int index) {
      final id = ids[index];
      final Widget child;
      if (id == headerId) {
        child = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (hasPendingTasks) const PendingTasksCard(),
            if (hasPendingTasks) const SizedBox(height: 8),
            _SectionHeader(title: '最近记录', subtitle: _scopeLabel()),
            const SizedBox(height: 10),
            if (groups.isEmpty)
              AppEmpty(
                icon: Icons.timeline_outlined,
                title: _searchQuery.trim().isEmpty ? '暂无记录' : '没有匹配的记录',
                description: _searchQuery.trim().isEmpty
                    ? '$emptyDescription\n先添加体重、花费或事件记录，明细页会自动汇总在这里。'
                    : '换个关键词再试一次。',
              ),
          ],
        );
      } else if (id == emptyPeriodId) {
        child = AppEmpty(
          key: _emptyPeriodKey,
          icon: Icons.event_note_outlined,
          title: '该周期暂无记录',
          description: '上下滑动可继续浏览其他周期记录。',
        );
      } else {
        final group = entries[id]!;
        child = _RecordGroup(
          key: _groupKeys.putIfAbsent(id, () => GlobalKey()),
          date: group.date,
          records: group.records,
          onRecordTap: _openRecordEditor,
          onRecordDelete: _confirmDeleteRecord,
        );
      }
      return Padding(
        key: ValueKey(id),
        padding: EdgeInsets.only(bottom: id == headerId ? 0 : 12),
        child: child,
      );
    }

    SliverChildBuilderDelegate delegate({required bool before}) =>
        SliverChildBuilderDelegate(
          (context, index) => buildEntry(
            before ? anchorIndex - 1 - index : anchorIndex + index,
          ),
          childCount: before ? anchorIndex : ids.length - anchorIndex,
          findChildIndexCallback: (key) {
            final absolute =
                key is ValueKey<String> ? indices[key.value] : null;
            if (absolute == null) return null;
            if (before) {
              return absolute < anchorIndex ? anchorIndex - 1 - absolute : null;
            }
            return absolute >= anchorIndex ? absolute - anchorIndex : null;
          },
          semanticIndexCallback: (_, index) =>
              before ? anchorIndex - 1 - index : anchorIndex + index,
        );

    return NotificationListener<ScrollNotification>(
      onNotification: _onTimelineScroll,
      child: CustomScrollView(
        key: ValueKey('details-timeline-$_timelineRevision'),
        controller: _scrollController,
        center: _timelineCenterKey,
        physics: const AlwaysScrollableScrollPhysics(),
        semanticChildCount: ids.length,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.symmetric(
              horizontal: HayPetTabLayout.horizontal,
            ),
            sliver: SliverList(delegate: delegate(before: true)),
          ),
          SliverPadding(
            key: _timelineCenterKey,
            padding: const EdgeInsets.fromLTRB(
              HayPetTabLayout.horizontal,
              0,
              HayPetTabLayout.horizontal,
              HayPetTabLayout.bottom,
            ),
            sliver: SliverList(delegate: delegate(before: false)),
          ),
        ],
      ),
    );
  }

  bool _onTimelineScroll(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    if (notification is UserScrollNotification &&
        notification.direction != ScrollDirection.idle) {
      _userBrowsingTimeline = true;
    }
    if (notification is ScrollStartNotification &&
        notification.dragDetails != null) {
      _userBrowsingTimeline = true;
    }
    if (notification is ScrollUpdateNotification &&
        (_userBrowsingTimeline || notification.dragDetails != null)) {
      _scheduleViewportSync();
    }
    if (notification is ScrollEndNotification && _userBrowsingTimeline) {
      _scheduleViewportSync();
      _userBrowsingTimeline = false;
    }
    return false;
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
    final revision = _timelineRevision;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _viewportSyncScheduled = false;
      if (!mounted ||
          revision != _timelineRevision ||
          _viewMode != _DetailsViewMode.list) {
        return;
      }
      _syncViewportFocus();
    });
  }

  void _syncViewportFocus() {
    final listBox = _listViewportKey.currentContext?.findRenderObject();
    if (listBox is! RenderBox || !listBox.attached) return;
    final listTop = listBox.localToGlobal(Offset.zero).dy;
    final listBottom = listTop + listBox.size.height;
    final threshold = listTop + 8;
    DateTime? candidate;
    double candidateTop = double.negativeInfinity;
    DateTime? firstVisible;
    double firstTop = double.infinity;

    void consider(GlobalKey key, DateTime date) {
      final box = key.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.attached || !box.hasSize) return;
      final top = box.localToGlobal(Offset.zero).dy;
      final bottom = top + box.size.height;
      if (bottom <= listTop || top >= listBottom) return;
      if (top <= threshold && bottom > threshold && top > candidateTop) {
        candidate = date;
        candidateTop = top;
      }
      if (top < firstTop) {
        firstVisible = date;
        firstTop = top;
      }
    }

    // Only actually mounted/visible render objects can inform the focus.
    // Never fall back to the newest historical record when the viewport is
    // changing or an explicit navigation target is empty.
    _groupKeys.removeWhere((_, key) => key.currentContext == null);
    for (final entry in _groupKeys.entries) {
      final date = DateTime.tryParse(entry.key);
      if (date != null) consider(entry.value, date);
    }
    final empty = _emptyPeriodDate;
    if (empty != null) consider(_emptyPeriodKey, empty);
    final nextFocus = candidate ?? firstVisible;
    if (nextFocus == null || _dateKey(_focusDate) == _dateKey(nextFocus)) {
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
    await RecordFormDialog.show(context);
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
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('已删除「${record.title}」')));
      }
      return true;
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('删除失败：$error')));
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
Color _panelBorder(BuildContext context) => HayPetBorder.divider(context);
Color _panelTextSecondary(BuildContext context) =>
    HayPetText.secondary(context);
Color _panelTextTertiary(BuildContext context) => HayPetText.tertiary(context);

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
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      label: '明细工具栏',
      container: true,
      child: Column(
        key: const ValueKey('details-filter-toolbar'),
        children: [
          Row(
            children: [
              IconButton(
                tooltip: '上一个周期',
                onPressed: onPrevious,
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: HayPetSelect<_TimeScope>(
                  tooltip: '选择时间范围',
                  value: scope,
                  onChanged: onScopeChanged,
                  options: const [
                    HayPetSelectOption(_TimeScope.month, '月'),
                    HayPetSelectOption(_TimeScope.quarter, '季'),
                    HayPetSelectOption(_TimeScope.year, '年'),
                    HayPetSelectOption(_TimeScope.all, '全部时间'),
                  ],
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Center(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Text(
                              _scopeLabel(scope, focusDate),
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                          const Icon(Icons.expand_more, size: 18),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: '下一个周期',
                onPressed: onNext,
                icon: const Icon(Icons.chevron_right),
              ),
              IconButton(
                tooltip: '搜索记录',
                isSelected: showSearch,
                selectedIcon: Icon(Icons.search, color: colors.primary),
                onPressed: onSearchToggle,
                icon: const Icon(Icons.search),
              ),
              PopupMenuButton<_DetailsMenuAction>(
                tooltip: '更多筛选',
                icon: const Icon(Icons.tune),
                onSelected: (action) {
                  switch (action) {
                    case _DetailsMenuAction.list:
                      onViewModeChanged(_DetailsViewMode.list);
                    case _DetailsMenuAction.calendar:
                      onViewModeChanged(_DetailsViewMode.calendar);
                    case _DetailsMenuAction.systemLogs:
                      onSystemLogsToggle();
                  }
                },
                itemBuilder: (_) => [
                  CheckedPopupMenuItem(
                    value: _DetailsMenuAction.list,
                    checked: viewMode == _DetailsViewMode.list,
                    child: const Text('列表'),
                  ),
                  CheckedPopupMenuItem(
                    value: _DetailsMenuAction.calendar,
                    checked: viewMode == _DetailsViewMode.calendar,
                    child: const Text('日历'),
                  ),
                  CheckedPopupMenuItem(
                    value: _DetailsMenuAction.systemLogs,
                    checked: showSystemLogs,
                    child: const Text('显示系统日志'),
                  ),
                ],
              ),
            ],
          ),
          HayPetSegmentedControl<_RecordFilter>(
            compact: true,
            value: selectedFilter,
            onChanged: onFilterChanged,
            segments: const [
              ButtonSegment(value: _RecordFilter.all, label: Text('全部')),
              ButtonSegment(value: _RecordFilter.weight, label: Text('体重')),
              ButtonSegment(value: _RecordFilter.expense, label: Text('花费')),
              ButtonSegment(value: _RecordFilter.event, label: Text('事件')),
            ],
            segmentKeys: {
              for (final filter in _RecordFilter.values)
                filter: ValueKey('details-filter-${filter.name}'),
            },
          ),
        ],
      ),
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

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Container(height: 1, color: _panelBorder(context))),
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
        Expanded(child: Container(height: 1, color: _panelBorder(context))),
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
                  (MediaQuery.textScalerOf(context).scale(13) * 2 + 20).clamp(
                48.0,
                180.0,
              ),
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
                            ? Theme.of(
                                context,
                              ).colorScheme.onPrimary.withValues(alpha: 0.45)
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
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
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
          child: LayoutBuilder(builder: (context, constraints) {
            final theme = Theme.of(context);
            final dateLabel = _formatDateLabel(date);
            final countLabel = '${records.length} 条';
            final dateStyle = theme.textTheme.labelMedium?.copyWith(
              color: _panelTextSecondary(context),
              fontWeight: FontWeight.w800,
              letterSpacing: 0,
            );
            final countStyle = theme.textTheme.labelSmall?.copyWith(
              color: _panelTextTertiary(context),
              fontWeight: FontWeight.w700,
            );
            double naturalWidth(String text, TextStyle? style) {
              final painter = TextPainter(
                text: TextSpan(
                  text: text,
                  style: DefaultTextStyle.of(context).style.merge(style),
                ),
                textDirection: Directionality.of(context),
                textScaler: MediaQuery.textScalerOf(context),
                locale: Localizations.maybeLocaleOf(context),
              )..layout();
              final width = painter.width;
              painter.dispose();
              return width;
            }

            final dateText = Text(dateLabel, style: dateStyle);
            final countText = Text(
              countLabel,
              textAlign: TextAlign.end,
              style: countStyle,
            );
            // The divider is decorative. If the full date and count do not
            // fit with the active font and text scale, let both labels wrap
            // rather than clipping dates or reducing the user's text scale.
            if (naturalWidth(dateLabel, dateStyle) +
                    naturalWidth(countLabel, countStyle) +
                    24 >
                constraints.maxWidth) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: dateText),
                  const SizedBox(width: 8),
                  Flexible(child: countText),
                ],
              );
            }
            return Row(
              children: [
                dateText,
                const SizedBox(width: 8),
                Expanded(
                  child: Container(height: 1, color: _panelBorder(context)),
                ),
                const SizedBox(width: 8),
                countText,
              ],
            );
          }),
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
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: _panelTextTertiary(context)),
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
  const _GroupedRecords({required this.date, required this.records});

  final DateTime date;
  final List<UnifiedRecord> records;
}

enum _RecordFilter { all, weight, expense, event }

enum _TimeScope { month, quarter, year, all }

enum _DetailsViewMode { list, calendar }

enum _DetailsMenuAction { list, calendar, systemLogs }

String _groupKey(DateTime date) {
  return _dateKey(date);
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
