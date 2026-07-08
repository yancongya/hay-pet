import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/sync_change.dart';
import '../../providers/sync_backup_provider.dart';
import '../../services/sync_change_store.dart';
import '../../services/sync_realtime_service.dart';
import '../../theme/tokens.dart';
import 'settings_subpage_widgets.dart';

class SyncDetailScreen extends ConsumerStatefulWidget {
  const SyncDetailScreen({super.key});

  @override
  ConsumerState<SyncDetailScreen> createState() => _SyncDetailScreenState();
}

class _SyncDetailScreenState extends ConsumerState<SyncDetailScreen> {
  List<PendingSyncChange> _pending = const [];

  @override
  void initState() {
    super.initState();
    _loadPending();
  }

  Future<void> _loadPending() async {
    final pending = await const SyncChangeStore().listPending();
    if (!mounted) return;
    setState(() {
      _pending = pending;
    });
  }

  @override
  Widget build(BuildContext context) {
    final sync = ref.watch(syncBackupProvider);
    return SettingsSubpageScaffold(
      title: '同步详情',
      subtitle: '队列、结果和实时连接',
      children: [
        SummaryCard(
          icon: Icons.sync_alt_outlined,
          title: '同步状态',
          value: '${_pending.length} 条待同步',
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
              subtitle: '执行 push + pull，并刷新当前详情',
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
              title: '最近游标',
              subtitle: sync.lastSyncCursor == null
                  ? '尚未完成 pull'
                  : 'cursor ${sync.lastSyncCursor}',
            ),
            const SettingsDivider(),
            if (_pending.isEmpty)
              const SettingsInfoTile(
                icon: Icons.check_circle_outline,
                title: '没有待同步变更',
                subtitle: '本地队列为空',
              )
            else
              for (var i = 0; i < _pending.length; i++) ...[
                SettingsInfoTile(
                  icon: Icons.pending_actions_outlined,
                  title: '${_pending[i].entityType} · ${_pending[i].action}',
                  subtitle: [
                    _pending[i].entityId,
                    if (_pending[i].retryCount > 0)
                      '重试 ${_pending[i].retryCount}',
                    if (_pending[i].lastError != null) _pending[i].lastError!,
                  ].join(' · '),
                ),
                if (i != _pending.length - 1) const SettingsDivider(),
              ],
          ],
        ),
      ],
    );
  }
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
