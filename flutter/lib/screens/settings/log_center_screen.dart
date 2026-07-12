import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/developer_settings_provider.dart';
import '../../providers/log_center_provider.dart';
import '../../theme/tokens.dart';
import 'settings_subpage_widgets.dart';

class LogCenterScreen extends ConsumerStatefulWidget {
  const LogCenterScreen({super.key});

  @override
  ConsumerState<LogCenterScreen> createState() => _LogCenterScreenState();
}

class _LogCenterScreenState extends ConsumerState<LogCenterScreen> {
  LogCenterFilter _filter = LogCenterFilter.all;

  @override
  Widget build(BuildContext context) {
    final localState = ref.watch(logCenterProvider);
    final remoteState = ref.watch(remoteLogCenterProvider);
    final state = remoteState.valueOrNull ?? localState;
    final developerState = ref.watch(developerSettingsProvider);
    final entries = _filter == LogCenterFilter.all
        ? state.entries
        : state.entries.where((entry) => entry.category == _filter).toList();

    return SettingsSubpageScaffold(
      title: '日志中心',
      subtitle: '系统审计、同步状态和 AI/MCP 调用日志',
      children: [
        SummaryCard(
          icon: Icons.history_outlined,
          title: '日志总览',
          value: '${state.entries.length} 条',
          subtitle:
              '系统 ${state.systemCount} · 同步 ${state.syncCount} · AI/MCP ${state.aiMcpCount}',
        ),
        const SizedBox(height: 12),
        if (remoteState.isLoading) const LinearProgressIndicator(),
        if (remoteState.hasError) ...[
          SettingsSection(
            children: [
              SettingsInfoTile(
                icon: Icons.cloud_off_outlined,
                title: '统一日志暂不可用',
                subtitle: '${remoteState.error}',
                onTap: () => ref.invalidate(remoteLogCenterProvider),
              ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        _FilterSection(
          selected: _filter,
          onChanged: (value) => setState(() => _filter = value),
        ),
        if (developerState.error != null) ...[
          const SizedBox(height: 12),
          SettingsSection(
            children: [
              SettingsInfoTile(
                icon: Icons.info_outline,
                title: 'AI/MCP 日志未完全加载',
                subtitle: developerState.error!,
              ),
            ],
          ),
        ],
        const SizedBox(height: 12),
        if (entries.isEmpty)
          SettingsSection(
            children: [
              SettingsInfoTile(
                icon: Icons.history_toggle_off_outlined,
                title: '暂无日志',
                subtitle: _emptyText(_filter),
              ),
            ],
          )
        else
          SettingsSection(
            children: [
              for (var i = 0; i < entries.length; i++) ...[
                _LogTile(entry: entries[i]),
                if (i != entries.length - 1) const SettingsDivider(),
              ],
            ],
          ),
        const SizedBox(height: 12),
        const SettingsSection(
          children: [
            SettingsInfoTile(
              icon: Icons.cleaning_services_outlined,
              title: '清理策略',
              subtitle: 'MCP 调用日志支持后端按天清理；系统审计随记录数据保留',
            ),
          ],
        ),
      ],
    );
  }
}

class _FilterSection extends StatelessWidget {
  const _FilterSection({required this.selected, required this.onChanged});

  final LogCenterFilter selected;
  final ValueChanged<LogCenterFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    return SettingsSection(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SegmentedButton<LogCenterFilter>(
              segments: const [
                ButtonSegment(
                  value: LogCenterFilter.all,
                  label: Text('全部'),
                  icon: Icon(Icons.all_inclusive),
                ),
                ButtonSegment(
                  value: LogCenterFilter.system,
                  label: Text('系统'),
                  icon: Icon(Icons.settings_outlined),
                ),
                ButtonSegment(
                  value: LogCenterFilter.sync,
                  label: Text('同步'),
                  icon: Icon(Icons.cloud_sync_outlined),
                ),
                ButtonSegment(
                  value: LogCenterFilter.aiMcp,
                  label: Text('AI/MCP'),
                  icon: Icon(Icons.terminal_outlined),
                ),
              ],
              selected: {selected},
              onSelectionChanged: (values) => onChanged(values.first),
            ),
          ),
        ),
      ],
    );
  }
}

class _LogTile extends StatelessWidget {
  const _LogTile({required this.entry});

  final LogCenterEntry entry;

  @override
  Widget build(BuildContext context) {
    final color = _categoryColor(context, entry);
    return SettingsInfoTile(
      icon: _categoryIcon(entry.category),
      title: entry.title,
      subtitle: [
        _categoryLabel(entry.category),
        _formatDateTime(entry.timestamp),
        entry.subtitle,
      ].where((item) => item.trim().isNotEmpty).join(' · '),
      trailing: entry.status == null
          ? null
          : Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                entry.status!,
                style: TextStyle(
                  color: color,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
    );
  }
}

IconData _categoryIcon(LogCenterFilter category) {
  return switch (category) {
    LogCenterFilter.system => Icons.settings_outlined,
    LogCenterFilter.sync => Icons.cloud_sync_outlined,
    LogCenterFilter.aiMcp => Icons.terminal_outlined,
    LogCenterFilter.all => Icons.history_outlined,
  };
}

String _categoryLabel(LogCenterFilter category) {
  return switch (category) {
    LogCenterFilter.system => '系统审计',
    LogCenterFilter.sync => '同步日志',
    LogCenterFilter.aiMcp => 'AI/MCP',
    LogCenterFilter.all => '全部',
  };
}

Color _categoryColor(BuildContext context, LogCenterEntry entry) {
  if (entry.status == 'error') return HayPetSemantic.error(context);
  return switch (entry.category) {
    LogCenterFilter.system => HayPetText.secondary(context),
    LogCenterFilter.sync => Theme.of(context).colorScheme.primary,
    LogCenterFilter.aiMcp => const Color(0xFF8B5CF6),
    LogCenterFilter.all => HayPetText.primary(context),
  };
}

String _emptyText(LogCenterFilter filter) {
  return switch (filter) {
    LogCenterFilter.system => '修改档案、设置后会在这里显示系统审计',
    LogCenterFilter.sync => '执行同步或备份后会在这里显示状态',
    LogCenterFilter.aiMcp => '外部 MCP 客户端或 AI 调用后会显示日志',
    LogCenterFilter.all => '暂无系统、同步或 AI/MCP 日志',
  };
}

String _formatDateTime(DateTime value) {
  return '${value.year}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')} '
      '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
}
