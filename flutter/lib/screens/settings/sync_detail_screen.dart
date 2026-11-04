import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/sync_change.dart';
import '../../providers/sync_backup_provider.dart';
import '../../providers/account_storage_providers.dart';
import '../../providers/session_providers.dart';
import '../../services/sync_realtime_service.dart';
import '../../utils/user_facing_error.dart';
import '../../theme/tokens.dart';
import 'settings_subpage_widgets.dart';

class SyncDetailScreen extends ConsumerStatefulWidget {
  const SyncDetailScreen({super.key});

  @override
  ConsumerState<SyncDetailScreen> createState() => _SyncDetailScreenState();
}

class _SyncDetailScreenState extends ConsumerState<SyncDetailScreen> {
  List<PendingSyncChange> _pending = const [];
  String? _queueError;

  @override
  void initState() {
    super.initState();
    _loadPending();
  }

  Future<void> _loadPending() async {
    final session = ref.read(sessionProvider);
    try {
      final pending = await ref.read(syncChangeStoreProvider).listPending();
      if (!mounted || !identical(ref.read(sessionProvider), session)) return;
      setState(() {
        _pending = pending;
        _queueError = null;
      });
    } catch (error) {
      if (!mounted || !identical(ref.read(sessionProvider), session)) return;
      setState(() {
        _pending = const [];
        _queueError = userFacingError(error, fallback: '待同步队列读取失败');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(sessionProvider, (_, __) {
      setState(() {
        _pending = const [];
        _queueError = null;
      });
      _loadPending();
    });
    final sync = ref.watch(syncBackupProvider);
    return SettingsSubpageScaffold(
      key: const ValueKey('sync-detail-screen'),
      title: '同步详情',
      subtitle: '队列、结果和实时连接',
      children: [
        SummaryCard(
          icon: Icons.sync_alt_outlined,
          title: '同步状态',
          value: _queueError == null ? '${_pending.length} 条待同步' : '队列暂不可用',
          subtitle:
              '上传 ${sync.lastPushAccepted ?? 0}/${sync.lastPushRejected ?? 0}/${sync.lastPushSkipped ?? 0} · 应用 ${sync.lastAppliedChanges ?? 0} · 跳过 ${sync.lastApplySkipped ?? 0}',
        ),
        const SizedBox(height: 12),
        SettingsSection(
          children: [
            SettingsInfoTile(
              icon: Icons.sensors_outlined,
              title: '实时连接',
              subtitle:
                  '${_realtimeText(sync)}${sync.realtime.error == null ? '' : ' · ${sync.realtime.error}'}',
              trailing: IconButton(
                onPressed:
                    ref.read(syncBackupProvider.notifier).configureRealtime,
                icon: Icon(Icons.refresh,
                    color: HayPetText.tertiary(context), size: 18),
              ),
            ),
            const SettingsDivider(),
            SettingsInfoTile(
              icon: Icons.cloud_sync_outlined,
              title: '立即同步',
              subtitle: '先上传本地变更，再拉取其他设备的数据',
              trailing: sync.syncing || sync.pushing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(Icons.chevron_right,
                      color: HayPetText.tertiary(context)),
              onTap: sync.syncing || sync.pushing
                  ? null
                  : () async {
                      await ref.read(syncBackupProvider.notifier).syncNow();
                      await _loadPending();
                    },
            ),
          ],
        ),
        const SizedBox(height: 12),
        SettingsSection(
          children: [
            const SettingsInfoTile(
              icon: Icons.inventory_2_outlined,
              title: '应用范围',
              subtitle: '宠物、体重、花费、事件、相册、设置快照和系统审计',
            ),
            const SettingsDivider(),
            SettingsInfoTile(
              icon: Icons.bookmark_added_outlined,
              title: '最近同步位置',
              subtitle: sync.lastSyncCursor == null
                  ? '尚未完成远端拉取'
                  : '同步位置 ${sync.lastSyncCursor}',
            ),
          ],
        ),
        const SizedBox(height: 12),
        SettingsSection(
          children: [
            if (sync.lastPushResults.isEmpty)
              const SettingsInfoTile(
                icon: Icons.rule_folder_outlined,
                title: '最近推送结果',
                subtitle: '尚未收到后端的接受、拒绝或跳过明细',
              )
            else
              for (var i = 0; i < sync.lastPushResults.length; i++) ...[
                SettingsInfoTile(
                  icon: _pushResultIcon(sync.lastPushResults[i]),
                  title:
                      '${_entityLabel(sync.lastPushResults[i].entityType)} · ${sync.lastPushResults[i].displayStatus}',
                  subtitle: [
                    sync.lastPushResults[i].entityId,
                    if (sync.lastPushResults[i].reason != null)
                      _reasonLabel(sync.lastPushResults[i].reason!),
                  ].join(' · '),
                  trailing: _SyncStatusTag(
                    label: sync.lastPushResults[i].displayStatus,
                    color: _pushResultColor(context, sync.lastPushResults[i]),
                  ),
                ),
                if (i != sync.lastPushResults.length - 1)
                  const SettingsDivider(),
              ],
          ],
        ),
        const SizedBox(height: 12),
        SettingsSection(
          children: [
            SettingsInfoTile(
              icon: Icons.pending_actions_outlined,
              title: '本地待同步队列',
              subtitle: _queueError ??
                  (_pending.isEmpty
                      ? '本地队列为空'
                      : '失败 ${_failedPending.length} · 待推送 ${_readyPending.length}'),
            ),
            const SettingsDivider(),
            if (_queueError != null)
              SettingsInfoTile(
                icon: Icons.warning_amber_rounded,
                title: '暂时无法确认待同步数量',
                subtitle: _queueError!,
              )
            else if (_pending.isEmpty)
              const SettingsInfoTile(
                icon: Icons.check_circle_outline,
                title: '没有待同步变更',
                subtitle: '本地队列为空',
              )
            else ...[
              for (var i = 0; i < _failedPending.length; i++) ...[
                SettingsInfoTile(
                  icon: Icons.warning_amber_rounded,
                  title:
                      '${_entityLabel(_failedPending[i].entityType)} · ${_actionLabel(_failedPending[i].action)}',
                  subtitle: [
                    _failedPending[i].entityId,
                    '重试 ${_failedPending[i].retryCount}',
                    if (_failedPending[i].lastError != null)
                      _reasonLabel(_failedPending[i].lastError!),
                  ].join(' · '),
                  trailing: const _SyncStatusTag(
                    label: '需处理',
                    color: Color(0xFFCF5C5C),
                  ),
                ),
                const SettingsDivider(),
              ],
              for (var i = 0; i < _readyPending.length; i++) ...[
                SettingsInfoTile(
                  icon: Icons.pending_actions_outlined,
                  title:
                      '${_entityLabel(_readyPending[i].entityType)} · ${_actionLabel(_readyPending[i].action)}',
                  subtitle: _readyPending[i].entityId,
                  trailing: const _SyncStatusTag(
                    label: '待推送',
                    color: Color(0xFFE57C23),
                  ),
                ),
                if (i != _readyPending.length - 1) const SettingsDivider(),
              ],
            ],
          ],
        ),
      ],
    );
  }

  List<PendingSyncChange> get _failedPending =>
      _pending.where((change) => change.lastError != null).toList();

  List<PendingSyncChange> get _readyPending =>
      _pending.where((change) => change.lastError == null).toList();
}

String _realtimeText(SyncBackupState sync) {
  return switch (sync.realtime.status) {
    SyncRealtimeStatus.connected => '在线',
    SyncRealtimeStatus.connecting =>
      '连接中，重连 ${sync.realtime.reconnectAttempts} 次',
    SyncRealtimeStatus.error => '错误',
    SyncRealtimeStatus.disconnected => '离线',
  };
}

IconData _pushResultIcon(SyncPushResultDetail result) {
  if (result.isAccepted) return Icons.check_circle_outline;
  if (result.isSkipped) return Icons.low_priority_outlined;
  return Icons.report_gmailerrorred_outlined;
}

Color _pushResultColor(BuildContext context, SyncPushResultDetail result) {
  if (result.isAccepted) return HayPetSemantic.success(context);
  if (result.isSkipped) return HayPetSemantic.warning(context);
  return HayPetSemantic.error(context);
}

String _entityLabel(String value) {
  return switch (value) {
    'pet' => '宠物档案',
    'weight' => '体重',
    'expense' => '花费',
    'event' => '事件',
    'photo' => '相册',
    'settings' => '设置',
    _ => '其他数据',
  };
}

String _actionLabel(String value) {
  return switch (value) {
    'create' => '新增',
    'update' => '更新',
    'delete' => '删除',
    _ => '其他操作',
  };
}

String _reasonLabel(String value) {
  return switch (value) {
    'older_than_existing' => '远端版本更新，本地变更被拒绝',
    'duplicate' => '重复变更，后端已跳过',
    'missing_entity' => '目标记录不存在',
    'invalid_payload' => '数据格式不符合后端契约',
    _ => '后端返回了未识别的原因',
  };
}

class _SyncStatusTag extends StatelessWidget {
  const _SyncStatusTag({
    required this.label,
    required this.color,
  });

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
