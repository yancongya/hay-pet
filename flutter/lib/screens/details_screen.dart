import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/event_providers.dart';
import '../providers/expense_providers.dart';
import '../providers/pet_providers.dart';
import '../providers/weight_providers.dart';
import '../models/pet.dart';
import '../theme/theme.dart';
import '../utils/pet_utils.dart';
import '../utils/weight_units.dart';
import '../widgets/common/app_empty.dart';
import '../widgets/common/pet_avatar.dart';
import '../widgets/record/pending_tasks_card.dart';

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
  _RecordFilter _selectedFilter = _RecordFilter.all;
  _TimeScope _scope = _TimeScope.month;
  DateTime _focusDate = DateTime.now();
  bool _showSearch = false;
  bool _showSystemLogs = false;
  bool _didAutoAlignFocus = false;
  String? _activePetId;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final petState = ref.watch(petStateProvider);
    final weightState = ref.watch(weightStateProvider);
    final expenseState = ref.watch(expenseStateProvider);
    final eventState = ref.watch(eventStateProvider);
    final pet = petState.activePet;

    if (petState.loading && petState.pets.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (pet == null) {
      return const AppEmpty(
        icon: Icons.pets_outlined,
        title: '先选择一只宠物',
        description: '明细页会汇总这只宠物的体重、花费、事件和待办事项。',
      );
    }

    final records = _buildRecords(
      weightState: weightState,
      expenseState: expenseState,
      eventState: eventState,
    );
    if (_activePetId != pet.id) {
      _activePetId = pet.id;
      _didAutoAlignFocus = false;
    }
    _syncFocusToLatestData(records);
    final filteredRecords = records.where(_matchesSearch).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    final groupedRecords = _groupByDate(filteredRecords);
    final hasPendingTasks = eventState.pendingTasks.isNotEmpty &&
        (_selectedFilter == _RecordFilter.all ||
            _selectedFilter == _RecordFilter.event);

    final children = <Widget>[
      _SimplePageHeader(
        pet: pet,
        scopeLabel: _scopeLabel(),
      ),
      const SizedBox(height: 16),
      _FilterPanel(
        selectedFilter: _selectedFilter,
        scope: _scope,
        focusDate: _focusDate,
        showSearch: _showSearch,
        showSystemLogs: _showSystemLogs,
        onFilterChanged: (filter) {
          setState(() => _selectedFilter = filter);
        },
        onScopeChanged: (scope) {
          setState(() => _scope = scope);
        },
        onPrevious: _scope == _TimeScope.all ? null : () => _shiftScope(-1),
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
        onSystemLogsToggle: () {
          setState(() => _showSystemLogs = !_showSystemLogs);
        },
      ),
      if (_showSearch) ...[
        const SizedBox(height: 10),
        _SearchBar(
          controller: _searchController,
          onChanged: (value) => setState(() => _searchQuery = value),
          onClear: () {
            setState(() {
              _searchQuery = '';
              _searchController.clear();
            });
          },
        ),
      ],
      const SizedBox(height: 10),
      if (hasPendingTasks) const PendingTasksCard(),
      if (hasPendingTasks) const SizedBox(height: 8),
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
              ? '先添加体重、花费或事件记录，明细页会自动汇总在这里。'
              : '换个关键词再试一次。',
        )
      else
        for (final group in groupedRecords) ...[
          _RecordGroup(
            date: group.date,
            records: group.records,
          ),
          const SizedBox(height: 12),
        ],
      const SizedBox(height: 12),
    ];

    return RefreshIndicator(
      onRefresh: () async {
        await Future.wait([
          ref.read(weightStateProvider.notifier).loadWeights(),
          ref.read(expenseStateProvider.notifier).loadExpenses(),
          ref.read(eventStateProvider.notifier).loadEvents(),
        ]);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: children,
      ),
    );
  }

  void _syncFocusToLatestData(List<_UnifiedRecord> records) {
    if (_didAutoAlignFocus || _scope == _TimeScope.all || records.isEmpty) {
      return;
    }

    final hasVisibleRecords = records.any((record) => _matchesScope(record.date));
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
    setState(() {
      _didAutoAlignFocus = true;
      _focusDate = switch (_scope) {
        _TimeScope.month => _addMonths(_focusDate, direction),
        _TimeScope.quarter => _addMonths(_focusDate, direction * 3),
        _TimeScope.year => DateTime(_focusDate.year + direction, _focusDate.month),
        _TimeScope.all => _focusDate,
      };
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

  bool _matchesSearch(_UnifiedRecord record) {
    if (!_matchesScope(record.date)) return false;
    if (_selectedFilter != _RecordFilter.all &&
        record.type != _selectedFilter) {
      return false;
    }

    if (!_showSystemLogs && record.isSystemLog) {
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
    return switch (_scope) {
      _TimeScope.month =>
        date.year == _focusDate.year && date.month == _focusDate.month,
      _TimeScope.quarter =>
        date.year == _focusDate.year &&
            _quarterOf(date) == _quarterOf(_focusDate),
      _TimeScope.year => date.year == _focusDate.year,
      _TimeScope.all => true,
    };
  }

  List<_UnifiedRecord> _buildRecords({
    required WeightState weightState,
    required ExpenseState expenseState,
    required EventState eventState,
  }) {
    final records = <_UnifiedRecord>[];

    for (final record in weightState.records) {
      final parsed = DateTime.tryParse(record.date);
      if (parsed == null) continue;
      records.add(
        _UnifiedRecord(
          id: record.id,
          type: _RecordFilter.weight,
          date: parsed,
          title: formatWeight(record.weight, weightState.unit),
          subtitle: _recordSubtitle(
            parsed,
            record.notes,
            fallback: '体重记录',
          ),
          trailing: record.unit,
          icon: Icons.monitor_weight_outlined,
          iconColor: const Color(0xFF21A67A),
          titleColor: const Color(0xFF21A67A),
          raw: record,
          searchIndex: [
            record.weight.toString(),
            record.unit,
            record.notes ?? '',
          ].join(' '),
        ),
      );
    }

    for (final record in expenseState.sortedRecords) {
      final parsed = DateTime.tryParse(record.date);
      if (parsed == null) continue;
      final categoryLabel = displayExpenseCategory(record.category);
      records.add(
        _UnifiedRecord(
          id: record.id,
          type: _RecordFilter.expense,
          date: parsed,
          title: '￥${record.amount.toStringAsFixed(2)}',
          subtitle: _recordSubtitle(
            parsed,
            record.notes,
            fallback: categoryLabel,
          ),
          trailing: categoryLabel,
          icon: Icons.payments_outlined,
          iconColor: const Color(0xFF8B5CF6),
          titleColor: const Color(0xFF8B5CF6),
          raw: record,
          searchIndex: [
            record.amount.toString(),
            categoryLabel,
            record.notes ?? '',
          ].join(' '),
        ),
      );
    }

    for (final record in eventState.sortedRecords) {
      if (record.isCheckinTask) continue;
      if (record.isSystem && !_showSystemLogs) continue;
      final parsed = DateTime.tryParse(record.date);
      if (parsed == null) continue;
      final isCheckin = record.isCheckinRecord;
      final typeLabel = displayEventType(record.recordType);
      final title = record.description.trim().isEmpty
          ? (isCheckin ? '打卡记录' : '事件记录')
          : record.description.trim();
      final subtitle = _recordSubtitle(
        parsed,
        record.notes,
        fallback: isCheckin ? '打卡项目 · $typeLabel' : typeLabel,
      );
      records.add(
        _UnifiedRecord(
          id: record.id,
          type: _RecordFilter.event,
          date: parsed,
          title: title,
          subtitle: subtitle,
          trailing: isCheckin ? '打卡' : typeLabel,
          icon: isCheckin
              ? Icons.check_circle_outline
              : Icons.article_outlined,
          iconColor:
              isCheckin ? const Color(0xFFF28D34) : const Color(0xFF4B74C6),
          titleColor:
              isCheckin ? const Color(0xFFF28D34) : const Color(0xFF4B74C6),
          raw: record,
          isSystemLog: record.isSystem,
          searchIndex: [
            record.description,
            record.recordType,
            record.notes ?? '',
            typeLabel,
            isCheckin ? '打卡' : '',
          ].join(' '),
        ),
      );
    }

    records.sort((a, b) {
      final dateCompare = b.date.compareTo(a.date);
      if (dateCompare != 0) return dateCompare;
      return a.type.index.compareTo(b.type.index);
    });
    return records;
  }

  List<_GroupedRecords> _groupByDate(List<_UnifiedRecord> records) {
    final groups = <String, List<_UnifiedRecord>>{};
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
}

Color _panelBg(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFF1D1814)
        : HayPetColors.bgElevated;

Color _panelSurface(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFF231C17)
        : HayPetColors.bg;

Color _panelBorder(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFF302820)
        : HayPetColors.border;

Color _panelTextSecondary(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFFB5AAA0)
        : HayPetColors.textSecondary;

Color _panelTextTertiary(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFF8F847A)
        : HayPetColors.textTertiary;

Color _panelPrimaryBg(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? const Color(0x33FFA366)
        : HayPetColors.primaryBg;

class _SimplePageHeader extends StatelessWidget {
  const _SimplePageHeader({
    required this.pet,
    required this.scopeLabel,
  });

  final Pet pet;
  final String scopeLabel;

  @override
  Widget build(BuildContext context) {
    final tags = petPersonalityTags(pet);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _panelBg(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _panelBorder(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: _panelSurface(context),
                  shape: BoxShape.circle,
                  border: Border.all(color: _panelBorder(context)),
                ),
                child: PetAvatar(pet: pet, size: 44),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      pet.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      petSubtitle(pet),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: _panelTextTertiary(context),
                          ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: _panelSurface(context),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: _panelBorder(context)),
                ),
                child: Text(
                  scopeLabel,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _panelTextSecondary(context),
                  ),
                ),
              ),
            ],
          ),
          if (tags.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final tag in tags.take(3))
                  _TagChip(
                    label: tag,
                    color: Color(int.parse('FF${petTagColor(tag).replaceFirst('#', '')}', radix: 16)),
                  ),
                if (tags.length > 3)
                  _TagChip(
                    label: '+${tags.length - 3}',
                    color: HayPetColors.primary,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _TagChip extends StatelessWidget {
  const _TagChip({
    required this.label,
    required this.color,
  });

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _FilterPanel extends StatelessWidget {
  const _FilterPanel({
    required this.selectedFilter,
    required this.scope,
    required this.focusDate,
    required this.showSearch,
    required this.showSystemLogs,
    required this.onFilterChanged,
    required this.onScopeChanged,
    required this.onPrevious,
    required this.onNext,
    required this.onSearchToggle,
    required this.onSystemLogsToggle,
  });

  final _RecordFilter selectedFilter;
  final _TimeScope scope;
  final DateTime focusDate;
  final bool showSearch;
  final bool showSystemLogs;
  final ValueChanged<_RecordFilter> onFilterChanged;
  final ValueChanged<_TimeScope> onScopeChanged;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final VoidCallback onSearchToggle;
  final VoidCallback onSystemLogsToggle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _panelBg(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _panelBorder(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _FilterChip(
                      label: '全部',
                      icon: Icons.dashboard_outlined,
                      active: selectedFilter == _RecordFilter.all,
                      onTap: () => onFilterChanged(_RecordFilter.all),
                    ),
                    _FilterChip(
                      label: '体重',
                      icon: Icons.monitor_weight_outlined,
                      active: selectedFilter == _RecordFilter.weight,
                      onTap: () => onFilterChanged(_RecordFilter.weight),
                    ),
                    _FilterChip(
                      label: '花费',
                      icon: Icons.payments_outlined,
                      active: selectedFilter == _RecordFilter.expense,
                      onTap: () => onFilterChanged(_RecordFilter.expense),
                    ),
                    _FilterChip(
                      label: '事件',
                      icon: Icons.article_outlined,
                      active: selectedFilter == _RecordFilter.event,
                      onTap: () => onFilterChanged(_RecordFilter.event),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _IconToggle(
                icon: Icons.search,
                active: showSearch,
                onTap: onSearchToggle,
              ),
              const SizedBox(width: 8),
              _IconToggle(
                icon: showSystemLogs ? Icons.visibility : Icons.visibility_off,
                active: showSystemLogs,
                onTap: onSystemLogsToggle,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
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
              const Spacer(),
              _StepperButton(
                icon: Icons.chevron_left,
                onTap: onPrevious,
              ),
              const SizedBox(width: 6),
              _ScopeLabel(label: _scopeLabel(scope, focusDate)),
              const SizedBox(width: 6),
              _StepperButton(
                icon: Icons.chevron_right,
                onTap: onNext,
              ),
            ],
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
        Column(
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0,
                  ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: _panelTextTertiary(context),
                  ),
            ),
          ],
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Container(height: 1, color: _panelBorder(context)),
        ),
      ],
    );
  }
}

class _RecordGroup extends StatelessWidget {
  const _RecordGroup({
    required this.date,
    required this.records,
  });

  final DateTime date;
  final List<_UnifiedRecord> records;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _panelBg(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _panelBorder(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.calendar_today_outlined,
                  size: 14, color: _panelTextSecondary(context)),
              const SizedBox(width: 6),
              Text(
                _formatDateLabel(date),
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: _panelTextSecondary(context),
                    ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (var index = 0; index < records.length; index++) ...[
            _RecordRow(record: records[index]),
            if (index != records.length - 1) const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

class _RecordRow extends StatelessWidget {
  const _RecordRow({required this.record});

  final _UnifiedRecord record;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _panelSurface(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _panelBorder(context)),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: record.iconColor.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(record.icon, color: record.iconColor, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  record.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: record.titleColor,
                      ),
                ),
                const SizedBox(height: 3),
                Text(
                  record.subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: _panelTextSecondary(context),
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (record.trailing.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: record.iconColor.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                record.trailing,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: record.iconColor,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _UnifiedRecord {
  const _UnifiedRecord({
    required this.id,
    required this.type,
    required this.date,
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.icon,
    required this.iconColor,
    required this.titleColor,
    required this.raw,
    required this.searchIndex,
    this.isSystemLog = false,
  });

  final String id;
  final _RecordFilter type;
  final DateTime date;
  final String title;
  final String subtitle;
  final String trailing;
  final IconData icon;
  final Color iconColor;
  final Color titleColor;
  final Object raw;
  final String searchIndex;
  final bool isSystemLog;
}

class _GroupedRecords {
  const _GroupedRecords({
    required this.date,
    required this.records,
  });

  final DateTime date;
  final List<_UnifiedRecord> records;
}

enum _RecordFilter { all, weight, expense, event }

enum _TimeScope { month, quarter, year, all }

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
    final background = active ? HayPetColors.primary : _panelSurface(context);
    final foreground = active ? Colors.white : _panelTextSecondary(context);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: active ? HayPetColors.primary : _panelBorder(context),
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
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: active ? _panelPrimaryBg(context) : _panelSurface(context),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: active ? HayPetColors.primary : _panelBorder(context),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: active ? HayPetColors.primary : _panelTextSecondary(context),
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
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: active ? _panelPrimaryBg(context) : _panelSurface(context),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: active ? HayPetColors.primary : _panelBorder(context),
            ),
          ),
          child: Icon(
            icon,
            size: 18,
            color: active ? HayPetColors.primary : _panelTextSecondary(context),
          ),
        ),
      ),
    );
  }
}

class _StepperButton extends StatelessWidget {
  const _StepperButton({
    required this.icon,
    required this.onTap,
  });

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: onTap == null ? _panelSurface(context) : _panelSurface(context),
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

String _recordSubtitle(DateTime date, String? notes, {required String fallback}) {
  final note = notes?.trim();
  final dateLabel = _formatDateLabel(date);
  if (note != null && note.isNotEmpty) {
    return '$dateLabel · $note';
  }
  return '$dateLabel · $fallback';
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
  final nextMonth = month == 12 ? DateTime(year + 1, 1, 1) : DateTime(year, month + 1, 1);
  final currentMonth = DateTime(year, month, 1);
  return nextMonth.difference(currentMonth).inDays;
}








