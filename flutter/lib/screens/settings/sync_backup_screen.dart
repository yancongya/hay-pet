import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/cloud_account_provider.dart';
import '../../providers/data_mode_provider.dart';
import '../../providers/session_providers.dart';
import '../../providers/sync_backup_provider.dart';
import '../../services/sync_realtime_service.dart';
import '../../services/icloud_backup_transport.dart';
import '../../theme/tokens.dart';
import '../../widgets/common/miuix_segmented_control.dart';
import '../auth/account_auth_screen.dart';
import 'data_management_screen.dart';
import 'settings_subpage_widgets.dart';
import 'sync_detail_screen.dart';
import 'server_endpoint_screen.dart';
import 'remote_backup_browser_screen.dart';
import 'local_backup_screen.dart';
import '../../providers/server_endpoints_provider.dart';

class SyncBackupScreen extends ConsumerStatefulWidget {
  const SyncBackupScreen({super.key});

  @override
  ConsumerState<SyncBackupScreen> createState() => _SyncBackupScreenState();
}

String _modeTitle(SyncServiceMode mode) => switch (mode) {
      SyncServiceMode.local => '离线模式',
      SyncServiceMode.backup => '备份同步',
      SyncServiceMode.cloud => '云端协同',
    };

class _SyncBackupScreenState extends ConsumerState<SyncBackupScreen> {
  SyncServiceMode? _viewMode;
  bool _changing = false;

  Future<void> _activate(SyncServiceMode mode) async {
    if (_changing) return;
    final session = ref.read(sessionProvider);
    if (mode != SyncServiceMode.cloud && session.isReal) {
      final approved = await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                    title: const Text('切换数据模式'),
                    content: const Text(
                        '将退出云端账号，返回本机访客数据空间。原账号的本机记录、未同步变更和云端数据保留，重新登录原服务器可继续。不会把不同账号的数据自动合并。'),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('取消')),
                      FilledButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: const Text('退出并切换')),
                    ],
                  )) ??
          false;
      if (!approved ||
          !mounted ||
          !identical(ref.read(sessionProvider), session)) {
        return;
      }
    }
    setState(() => _changing = true);
    try {
      if (mode != SyncServiceMode.cloud && session.isReal) {
        await ref.read(sessionProvider.notifier).logout();
        if (!mounted || ref.read(sessionProvider).isReal) return;
      }
      await ref.read(syncBackupProvider.notifier).setServiceMode(mode);
    } finally {
      if (mounted) setState(() => _changing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(syncBackupProvider.select((state) => state.serviceMode),
        (previous, next) {
      if (previous != next && _viewMode != null) {
        setState(() => _viewMode = null);
      }
    });
    final dataMode = ref.watch(dataModeProvider);
    final sync = ref.watch(syncBackupProvider);
    final view = _viewMode ?? sync.serviceMode;
    if (dataMode.isDemo) {
      return const SettingsSubpageScaffold(
        title: '云服务',
        subtitle: '演示记录仅在本次会话中临时保存',
        children: [
          SettingsSection(children: [
            SettingsInfoTile(
              icon: Icons.science_outlined,
              title: '当前：演示模式',
              subtitle: '不读取账号或备份凭据，不连接远端。退出演示后可配置离线备份或云端协同。',
            ),
          ]),
        ],
      );
    }

    return Semantics(
      key: const ValueKey('sync-backup-screen'),
      container: true,
      label: '同步与备份',
      child: SettingsSubpageScaffold(
        title: '云服务',
        subtitle: '离线、存储备份与多端协同；一次启用一种模式',
        children: [
          SettingsSection(children: [
            SettingsInfoTile(
                icon: Icons.check_circle_outline,
                title: '当前模式',
                subtitle: _modeTitle(sync.serviceMode),
                trailing: const _ModeTag(label: '使用中')),
          ]),
          const SizedBox(height: 12),
          _SyncModeSelector(
              selected: view,
              onSelect: (mode) {
                setState(() => _viewMode = mode);
              }),
          if (view != sync.serviceMode) ...[
            const SizedBox(height: 12),
            FilledButton(
                onPressed:
                    _changing || sync.loading ? null : () => _activate(view),
                child: Text('启用${_modeTitle(view)}')),
          ],
          const SizedBox(height: 12),
          _SyncModeSection(
            mode: view,
            dataMode: dataMode,
            sync: sync,
          ),
          const SizedBox(height: 12),
          if (sync.error != null) ...[
            const SizedBox(height: 12),
            _ErrorPanel(message: sync.error!),
          ],
        ],
      ),
    );
  }
}

class _SyncModeSelector extends StatelessWidget {
  const _SyncModeSelector({required this.selected, required this.onSelect});
  final ValueChanged<SyncServiceMode> onSelect;

  final SyncServiceMode selected;

  @override
  Widget build(BuildContext context) {
    return HayPetSegmentedControl<SyncServiceMode>(
      key: const ValueKey('cloud-mode-tabs'),
      segments: const [
        ButtonSegment(
          value: SyncServiceMode.local,
          label: Text('离线模式'),
        ),
        ButtonSegment(
          value: SyncServiceMode.backup,
          label: Text('备份同步'),
        ),
        ButtonSegment(
          value: SyncServiceMode.cloud,
          label: Text('云端协同'),
        ),
      ],
      value: selected,
      onChanged: onSelect,
    );
  }
}

class _SyncModeSection extends ConsumerWidget {
  const _SyncModeSection({
    required this.mode,
    required this.dataMode,
    required this.sync,
  });

  final SyncServiceMode mode;
  final DataModeInfo dataMode;
  final SyncBackupState sync;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account =
        mode == SyncServiceMode.cloud ? ref.watch(cloudAccountProvider) : null;
    final canUseRemote = dataMode.isDemo || account?.isConnected == true;
    return switch (mode) {
      SyncServiceMode.local => SettingsSection(
          children: [
            SettingsInfoTile(
              icon: Icons.inventory_2_outlined,
              title: '完整本机备份',
              subtitle: '导出或恢复所有宠物、记录和实际本机附件（V2）',
              trailing: Icon(
                Icons.chevron_right,
                color: HayPetText.tertiary(context),
              ),
              onTap: sync.serviceMode == SyncServiceMode.local &&
                      dataMode.isVisitor
                  ? () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => const LocalBackupScreen()))
                  : null,
            ),
            const SettingsDivider(),
            SettingsInfoTile(
                icon: Icons.description_outlined,
                title: '旧版文件与数据管理',
                subtitle: '记录导出、旧版格式导入及数据整理',
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const DataManagementScreen())),
                trailing: const Icon(Icons.chevron_right)),
            const SettingsDivider(),
            SettingsInfoTile(
              icon: Icons.check_circle_outline,
              title:
                  sync.serviceMode == SyncServiceMode.local ? '当前可用' : '本地模式说明',
              subtitle: '不依赖登录和后端服务，适合手动迁移或备份',
              trailing: const _ModeTag(label: '离线'),
            ),
          ],
        ),
      SyncServiceMode.backup => _BackupServiceSection(sync: sync),
      SyncServiceMode.cloud => SettingsSection(
          children: [
            SettingsInfoTile(
              key: const ValueKey('cloud-server-endpoint'),
              icon: Icons.dns_outlined,
              title: '自建服务端',
              subtitle:
                  ref.watch(serverEndpointsProvider).active ?? '配置 Docker 服务地址',
              trailing: const Icon(Icons.chevron_right),
              onTap: () => ServerEndpointScreen.show(context),
            ),
            const SettingsDivider(),
            _CloudAccountEntry(account: account!),
            const SettingsDivider(),
            SettingsInfoTile(
              icon: Icons.sync_outlined,
              title: '自动同步',
              subtitle: dataMode.isReal
                  ? canUseRemote
                      ? '保存后自动上传本地变更并拉取其他设备的数据'
                      : '账号验证通过后可使用云同步，本地数据和待同步变更保留'
                  : dataMode.isDemo
                      ? '演示模式保存开关并模拟同步状态'
                      : '请先登录账号后使用云同步',
              trailing: Switch.adaptive(
                value: sync.autoSync,
                onChanged: canUseRemote
                    ? ref.read(syncBackupProvider.notifier).setAutoSync
                    : null,
              ),
              onTap: canUseRemote
                  ? () => ref
                      .read(syncBackupProvider.notifier)
                      .setAutoSync(!sync.autoSync)
                  : null,
            ),
            const SettingsDivider(),
            SettingsInfoTile(
              icon: Icons.cloud_sync_outlined,
              title: '手动同步',
              subtitle: dataMode.isVisitor
                  ? '请先登录账号后使用云同步'
                  : dataMode.isReal && !canUseRemote
                      ? '请先恢复账号连接，本地待同步变更不会删除'
                      : _syncSubtitle(sync, demo: dataMode.isDemo),
              trailing: sync.syncing || sync.pushing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const _ModeTag(label: '同步'),
              onTap: canUseRemote && !sync.syncing && !sync.pushing
                  ? () => _runManualSync(context, ref)
                  : null,
            ),
            const SettingsDivider(),
            SettingsInfoTile(
              icon: Icons.sensors_outlined,
              title: '实时同步',
              subtitle: _realtimeSubtitle(sync),
              trailing: _ModeTag(label: _realtimeLabel(sync)),
              onTap: dataMode.isReal && canUseRemote
                  ? ref.read(syncBackupProvider.notifier).configureRealtime
                  : null,
            ),
            const SettingsDivider(),
            SettingsInfoTile(
              icon: Icons.list_alt_outlined,
              title: '同步详情',
              subtitle: '查看待同步队列、最近结果和实时连接',
              trailing: Icon(
                Icons.chevron_right,
                color: HayPetText.tertiary(context),
              ),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SyncDetailScreen()),
              ),
            ),
            const SettingsDivider(),
            SettingsInfoTile(
              icon: Icons.pending_actions_outlined,
              title: '本地待同步',
              subtitle: '宠物、记录、相册、设置和系统审计变更会进入本地队列',
              trailing: _ModeTag(label: '${sync.pendingLocalChanges} 条'),
            ),
            const SettingsDivider(),
            SettingsInfoTile(
              icon: Icons.cloud_upload_outlined,
              title: '最近上传',
              subtitle: _pushSubtitle(sync),
              trailing: const _ModeTag(label: '上传'),
            ),
            const SettingsDivider(),
            SettingsInfoTile(
              icon: Icons.cloud_download_outlined,
              title: '最近应用',
              subtitle: _applySubtitle(sync, dataMode: dataMode),
              trailing: const _ModeTag(label: '拉取'),
            ),
          ],
        ),
    };
  }
}

class _CloudAccountEntry extends ConsumerWidget {
  const _CloudAccountEntry({required this.account});

  final CloudAccountState account;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = account.status;
    if (!ref.watch(serverConfiguredProvider)) {
      return SettingsInfoTile(
        key: const ValueKey('cloud-account-entry'),
        icon: Icons.dns_outlined,
        title: '配置服务端后登录',
        subtitle: '登录与注册仅适用于已连接的自建 HeyPet 服务端。',
        trailing: const Icon(Icons.chevron_right),
        onTap: () => ServerEndpointScreen.show(context),
      );
    }
    final checking = status == CloudAccountStatus.checking;
    return SettingsInfoTile(
      key: const ValueKey('cloud-account-entry'),
      icon: switch (status) {
        CloudAccountStatus.connected => Icons.verified_user_outlined,
        CloudAccountStatus.unavailable => Icons.wifi_off_outlined,
        CloudAccountStatus.forbidden => Icons.block_outlined,
        _ => Icons.account_circle_outlined,
      },
      title: switch (status) {
        CloudAccountStatus.signedOut => '登录或注册',
        CloudAccountStatus.checking => '正在验证账号',
        CloudAccountStatus.connected => '账号已连接',
        CloudAccountStatus.expired => '登录状态已失效',
        CloudAccountStatus.forbidden => '账号不可用',
        CloudAccountStatus.unavailable => '暂时无法验证账号',
      },
      subtitle: account.message ??
          switch (status) {
            CloudAccountStatus.connected =>
              '账号验证通过，可用于 Web、Flutter 与其他设备间的数据同步',
            CloudAccountStatus.checking => '正在检查登录状态，本地数据和待同步变更保留',
            _ => '登录同一账号，在 Web、Flutter 与其他设备间同步数据',
          },
      trailing: checking
          ? const SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : _ModeTag(
              label: switch (status) {
                CloudAccountStatus.connected => '已验证',
                CloudAccountStatus.expired ||
                CloudAccountStatus.forbidden =>
                  '重新登录',
                CloudAccountStatus.unavailable => '重试',
                _ => '登录',
              },
            ),
      onTap: checking
          ? null
          : () async {
              switch (status) {
                case CloudAccountStatus.connected:
                  await _showCloudAccountSheet(context, ref);
                case CloudAccountStatus.unavailable:
                  await ref.read(cloudAccountProvider.notifier).verify();
                default:
                  await AccountAuthScreen.show(context);
              }
            },
    );
  }
}

Future<void> _showCloudAccountSheet(
  BuildContext context,
  WidgetRef ref,
) async {
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '账号云同步',
              style: Theme.of(sheetContext).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              '当前账号已连接，宠物、记录、相册、标签和设置可在设备间同步。',
              style: TextStyle(color: HayPetText.secondary(sheetContext)),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              key: const ValueKey('cloud-verify-account'),
              onPressed: () {
                Navigator.of(sheetContext).pop();
                ref.read(cloudAccountProvider.notifier).verify();
              },
              icon: const Icon(Icons.refresh),
              label: const Text('验证连接'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const ValueKey('cloud-switch-account'),
              onPressed: () async {
                Navigator.of(sheetContext).pop();
                await AccountAuthScreen.show(context);
              },
              icon: const Icon(Icons.switch_account_outlined),
              label: const Text('切换账号'),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              key: const ValueKey('cloud-logout-account'),
              onPressed: () async {
                final confirmed = await showDialog<bool>(
                  context: sheetContext,
                  builder: (dialogContext) => AlertDialog(
                    title: const Text('退出当前账号？'),
                    content: const Text('本地未上传的变更会保留，重新登录后可继续同步。'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(dialogContext).pop(false),
                        child: const Text('取消'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.of(dialogContext).pop(true),
                        child: const Text('退出登录'),
                      ),
                    ],
                  ),
                );
                if (confirmed != true) return;
                final signedOut = await ref
                    .read(syncBackupProvider.notifier)
                    .logoutToOffline();
                if (sheetContext.mounted && signedOut) {
                  Navigator.of(sheetContext).pop();
                }
              },
              icon: const Icon(Icons.logout_outlined),
              label: const Text('退出登录'),
            ),
          ],
        ),
      ),
    ),
  );
}

class _BackupServiceSection extends ConsumerWidget {
  const _BackupServiceSection({required this.sync});

  final SyncBackupState sync;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedConfigured =
        sync.backupConfig.isConfigured(sync.backupServiceMode);
    final activeBackup = sync.serviceMode == SyncServiceMode.backup &&
        ref.watch(sessionProvider).isVisitor;
    return Column(
      children: [
        const SettingsSection(children: [
          SettingsInfoTile(
              icon: Icons.info_outline,
              title: '备份同步不是实时协同',
              subtitle: '更换设备前先上传，新设备先下载。不要在多个设备同时编辑同一份备份。'),
        ]),
        const SizedBox(height: 12),
        SettingsSection(
          children: [
            if (iCloudBackupSupported) ...[
              _BackupServiceTile(
                  mode: BackupServiceMode.icloud,
                  icon: Icons.cloud_queue_outlined,
                  title: 'iCloud',
                  subtitle: 'iCloud Drive · 当前 Apple 账号',
                  selected: sync.backupServiceMode == BackupServiceMode.icloud,
                  configured: true,
                  onTap: () => ref
                      .read(syncBackupProvider.notifier)
                      .setBackupServiceMode(BackupServiceMode.icloud),
                  onConfigure: () => _testBackupConnection(context, ref)),
              const SettingsDivider(),
            ],
            _BackupServiceTile(
              mode: BackupServiceMode.webdav,
              icon: Icons.folder_shared_outlined,
              title: 'WebDAV',
              subtitle: sync.backupConfig.summary(BackupServiceMode.webdav),
              selected: sync.backupServiceMode == BackupServiceMode.webdav,
              configured: sync.backupConfig.webdavConfigured,
              onTap: () => _handleBackupServiceTap(
                context,
                ref,
                BackupServiceMode.webdav,
                sync.backupConfig,
              ),
              onConfigure: () => _showWebDavConfigDialog(
                context,
                ref,
                sync.backupConfig,
              ),
            ),
            const SettingsDivider(),
            _BackupServiceTile(
              mode: BackupServiceMode.s3,
              icon: Icons.storage_outlined,
              title: 'S3',
              subtitle: sync.backupConfig.summary(BackupServiceMode.s3),
              selected: sync.backupServiceMode == BackupServiceMode.s3,
              configured: sync.backupConfig.s3Configured,
              onTap: () => _handleBackupServiceTap(
                context,
                ref,
                BackupServiceMode.s3,
                sync.backupConfig,
              ),
              onConfigure: () => _showS3ConfigDialog(
                context,
                ref,
                sync.backupConfig,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SettingsSection(
          children: [
            SettingsInfoTile(
              icon: selectedConfigured
                  ? Icons.check_circle_outline
                  : Icons.info_outline,
              title: '当前备份方式',
              subtitle: selectedConfigured
                  ? '${_backupServiceTitle(sync.backupServiceMode)} 已配置，可作为备份同步目标'
                  : '先配置 ${_backupServiceTitle(sync.backupServiceMode)} 后再启用备份同步',
              trailing: _ModeTag(label: selectedConfigured ? '已配置' : '未配置'),
              onTap: () => _openBackupConfigForMode(
                context,
                ref,
                sync.backupServiceMode,
                sync.backupConfig,
              ),
            ),
            const SettingsDivider(),
            SettingsInfoTile(
              icon: Icons.wifi_find_outlined,
              title: '测试连接',
              subtitle: selectedConfigured
                  ? '按当前 ${_backupServiceTitle(sync.backupServiceMode)} 配置访问远端服务'
                  : '配置完整后可进行连接测试',
              trailing: sync.testingBackup
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const _ModeTag(label: '测试'),
              onTap: selectedConfigured && !sync.testingBackup
                  ? () => _testBackupConnection(context, ref)
                  : null,
            ),
            const SettingsDivider(),
            SettingsInfoTile(
              icon: Icons.cloud_upload_outlined,
              title: sync.uploadingBackup ? '正在上传备份' : '上传当前备份',
              subtitle: selectedConfigured
                  ? _backupUploadSubtitle(sync)
                  : '配置完整后可上传含附件的完整 V2 备份',
              trailing: sync.uploadingBackup
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const _ModeTag(label: '上传'),
              onTap: activeBackup && selectedConfigured && !sync.uploadingBackup
                  ? () => _uploadBackupSnapshot(context, ref)
                  : null,
            ),
            const SettingsDivider(),
            SettingsInfoTile(
              key: const ValueKey('remote-backup-browser'),
              icon: Icons.cloud_download_outlined,
              title: '远端备份',
              subtitle: '查看、下载及预检恢复当前备份源',
              onTap: activeBackup && selectedConfigured && !sync.uploadingBackup
                  ? () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => const RemoteBackupBrowserScreen()))
                  : null,
              trailing: const Icon(Icons.chevron_right),
            ),
          ],
        ),
      ],
    );
  }
}

class _BackupServiceTile extends StatelessWidget {
  const _BackupServiceTile({
    required this.mode,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.configured,
    required this.onTap,
    required this.onConfigure,
  });

  final BackupServiceMode mode;
  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final bool configured;
  final VoidCallback onTap;
  final VoidCallback onConfigure;

  @override
  Widget build(BuildContext context) {
    return SettingsInfoTile(
      icon: icon,
      title: title,
      subtitle: subtitle,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ModeTag(
              label: selected
                  ? '当前'
                  : configured
                      ? '已配置'
                      : '配置'),
          const SizedBox(width: 8),
          IconButton(
            tooltip: '配置 $title',
            icon: Icon(
              Icons.settings_outlined,
              size: 18,
              color: HayPetText.tertiary(context),
            ),
            onPressed: onConfigure,
          ),
        ],
      ),
      onTap: onTap,
    );
  }
}

Future<void> _handleBackupServiceTap(
  BuildContext context,
  WidgetRef ref,
  BackupServiceMode mode,
  BackupServiceConfig config,
) async {
  if (!config.isConfigured(mode)) {
    await _openBackupConfigForMode(context, ref, mode, config);
    return;
  }
  await ref.read(syncBackupProvider.notifier).setBackupServiceMode(mode);
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text('已切换到 ${_backupServiceTitle(mode)}')),
  );
}

Future<void> _openBackupConfigForMode(
  BuildContext context,
  WidgetRef ref,
  BackupServiceMode mode,
  BackupServiceConfig config,
) {
  return switch (mode) {
    BackupServiceMode.webdav => _showWebDavConfigDialog(context, ref, config),
    BackupServiceMode.s3 => _showS3ConfigDialog(context, ref, config),
    BackupServiceMode.icloud => _testBackupConnection(context, ref),
  };
}

Future<void> _showWebDavConfigDialog(
  BuildContext context,
  WidgetRef ref,
  BackupServiceConfig config,
) async {
  final url = TextEditingController(text: config.webdavUrl);
  final username = TextEditingController(text: config.webdavUsername);
  final password = TextEditingController(text: config.webdavPassword);
  final remotePath = TextEditingController(text: config.webdavRemotePath);
  try {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('配置 WebDAV'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: url,
                decoration: const InputDecoration(
                  labelText: '服务器地址',
                  hintText: 'https://dav.example.com/remote.php/dav/files/me',
                ),
                keyboardType: TextInputType.url,
              ),
              const SizedBox(height: 8),
              TextField(
                controller: username,
                decoration: const InputDecoration(labelText: '用户名'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: password,
                decoration: const InputDecoration(labelText: '密码'),
                obscureText: true,
              ),
              const SizedBox(height: 8),
              TextField(
                controller: remotePath,
                decoration: const InputDecoration(
                  labelText: '远端路径',
                  hintText: '/HayPet',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () async {
              if (url.text.trim().isEmpty ||
                  username.text.trim().isEmpty ||
                  password.text.trim().isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('请填写服务器地址、用户名和密码')),
                );
                return;
              }
              try {
                await ref.read(syncBackupProvider.notifier).saveWebDavConfig(
                      url: url.text,
                      username: username.text,
                      password: password.text,
                      remotePath: remotePath.text,
                    );
              } catch (_) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('备份配置未能安全保存，请重试')));
                return;
              }
              if (!dialogContext.mounted) return;
              Navigator.of(dialogContext).pop();
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('WebDAV 配置已保存')),
              );
            },
            child: const Text('保存'),
          ),
        ],
      ),
    );
  } finally {
    url.dispose();
    username.dispose();
    password.dispose();
    remotePath.dispose();
  }
}

Future<void> _showS3ConfigDialog(
  BuildContext context,
  WidgetRef ref,
  BackupServiceConfig config,
) async {
  final endpoint = TextEditingController(text: config.s3Endpoint);
  final region = TextEditingController(text: config.s3Region);
  final bucket = TextEditingController(text: config.s3Bucket);
  final remotePath = TextEditingController(text: config.s3RemotePath);
  final accessKey = TextEditingController(text: config.s3AccessKey);
  final secretKey = TextEditingController(text: config.s3SecretKey);
  try {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('配置 S3'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: endpoint,
                decoration: const InputDecoration(
                  labelText: 'Endpoint',
                  hintText: 'https://s3.amazonaws.com',
                ),
                keyboardType: TextInputType.url,
              ),
              const SizedBox(height: 8),
              TextField(
                controller: region,
                decoration: const InputDecoration(
                  labelText: 'Region',
                  hintText: 'auto / us-east-1',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: bucket,
                decoration: const InputDecoration(labelText: 'Bucket'),
              ),
              TextField(
                  controller: remotePath,
                  decoration: const InputDecoration(
                      labelText: '备份目录', hintText: '/HayPet')),
              const SizedBox(height: 8),
              TextField(
                controller: accessKey,
                decoration: const InputDecoration(labelText: 'Access Key'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: secretKey,
                decoration: const InputDecoration(labelText: 'Secret Key'),
                obscureText: true,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () async {
              if (endpoint.text.trim().isEmpty ||
                  bucket.text.trim().isEmpty ||
                  accessKey.text.trim().isEmpty ||
                  secretKey.text.trim().isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('请填写 Endpoint、Bucket 和访问密钥'),
                  ),
                );
                return;
              }
              try {
                await ref.read(syncBackupProvider.notifier).saveS3Config(
                      endpoint: endpoint.text,
                      region: region.text,
                      bucket: bucket.text,
                      accessKey: accessKey.text,
                      secretKey: secretKey.text,
                      remotePath: remotePath.text,
                    );
              } catch (_) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('备份配置未能安全保存，请重试')));
                return;
              }
              if (!dialogContext.mounted) return;
              Navigator.of(dialogContext).pop();
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('S3 配置已保存')),
              );
            },
            child: const Text('保存'),
          ),
        ],
      ),
    );
  } finally {
    endpoint.dispose();
    region.dispose();
    bucket.dispose();
    remotePath.dispose();
    accessKey.dispose();
    secretKey.dispose();
  }
}

Future<void> _runManualSync(BuildContext context, WidgetRef ref) async {
  final session = ref.read(sessionProvider);
  final account = ref.read(cloudAccountProvider.notifier);
  if (session.isReal && !await account.verify()) return;
  if (!context.mounted || !identical(ref.read(sessionProvider), session)) {
    return;
  }
  final ok = await ref.read(syncBackupProvider.notifier).syncNow();
  if (!context.mounted || !identical(ref.read(sessionProvider), session)) {
    return;
  }
  if (!ok && session.isReal) await account.verify();
  if (!context.mounted || !identical(ref.read(sessionProvider), session)) {
    return;
  }
  final state = ref.read(syncBackupProvider);
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        ok
            ? state.hasUnfinishedPush
                ? '同步尚未全部完成：${state.pendingLocalChanges} 条待同步，${state.lastPushDeferred} 条媒体待上传，${state.lastPushRejected ?? 0} 条被拒绝'
                : '同步完成：上传 ${state.lastPushAccepted ?? 0} 条，拉取 ${state.lastPulledChanges ?? 0} 条'
            : '同步失败',
      ),
    ),
  );
}

Future<void> _testBackupConnection(BuildContext context, WidgetRef ref) async {
  final ok = await ref.read(syncBackupProvider.notifier).testBackupConnection();
  if (!context.mounted) return;
  final state = ref.read(syncBackupProvider);
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(ok ? '连接测试成功' : state.error ?? '连接测试失败'),
    ),
  );
}

Future<void> _uploadBackupSnapshot(BuildContext context, WidgetRef ref) async {
  final ok = await ref.read(syncBackupProvider.notifier).uploadBackupSnapshot();
  if (!context.mounted) return;
  final state = ref.read(syncBackupProvider);
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        ok
            ? '已上传 ${state.lastBackupFileName ?? '备份文件'}'
            : state.error ?? '上传失败',
      ),
    ),
  );
}

String _syncSubtitle(SyncBackupState sync, {required bool demo}) {
  if (sync.pushing) return demo ? '正在模拟上传变更' : '正在上传本地变更';
  if (sync.syncing) return demo ? '正在模拟拉取变更' : '正在从后端拉取变更';
  if (sync.hasUnfinishedPush) {
    return '${sync.pendingLocalChanges} 条待同步 · 媒体待上传 ${sync.lastPushDeferred} · 拒绝 ${sync.lastPushRejected ?? 0}';
  }
  if (sync.lastSyncAt == null) {
    return demo ? '演示云同步，可模拟上传和拉取流程' : '手动上传本地变更，再拉取其他设备的数据';
  }
  final count = sync.lastPulledChanges ?? 0;
  final suffix = sync.lastSyncHasMore ? '，还有更多变更' : '';
  return '${_formatTime(sync.lastSyncAt)} · 拉取 $count 条$suffix';
}

String _pushSubtitle(SyncBackupState sync) {
  if (sync.lastPushAt == null) {
    return '尚未上传本地变更';
  }
  return '${_formatTime(sync.lastPushAt)} · 接受 ${sync.lastPushAccepted ?? 0} · 拒绝 ${sync.lastPushRejected ?? 0} · 跳过 ${sync.lastPushSkipped ?? 0} · 待上传 ${sync.lastPushDeferred}';
}

String _applySubtitle(SyncBackupState sync, {required DataModeInfo dataMode}) {
  if (sync.lastSyncAt == null) {
    return dataMode.isReal ? '尚未拉取并应用远端变更' : '演示/访客模式不写入本地缓存';
  }
  final applied = sync.lastAppliedChanges ?? 0;
  final skipped = sync.lastApplySkipped ?? 0;
  return '${_formatTime(sync.lastSyncAt)} · 应用 $applied · 跳过 $skipped';
}

String _realtimeSubtitle(SyncBackupState sync) {
  final last = sync.realtime.lastEventAt;
  final suffix = last == null ? '' : ' · 最近事件 ${_formatTime(last)}';
  final reconnect = sync.realtime.reconnectAttempts > 0
      ? ' · 重连 ${sync.realtime.reconnectAttempts} 次'
      : '';
  if (sync.realtime.error != null) return sync.realtime.error!;
  return switch (sync.realtime.status) {
    SyncRealtimeStatus.connected => '已准备接收远端变更$suffix$reconnect',
    SyncRealtimeStatus.connecting => '正在连接实时通道$reconnect',
    SyncRealtimeStatus.error => '实时通道连接失败$suffix$reconnect',
    SyncRealtimeStatus.disconnected => '开启自动同步后连接实时通道',
  };
}

String _realtimeLabel(SyncBackupState sync) {
  if (sync.realtime.isAuthenticationRejected) return '需登录';
  return switch (sync.realtime.status) {
    SyncRealtimeStatus.connected => '在线',
    SyncRealtimeStatus.connecting => '连接中',
    SyncRealtimeStatus.error => '错误',
    SyncRealtimeStatus.disconnected => '离线',
  };
}

String _backupUploadSubtitle(SyncBackupState sync) {
  if (sync.lastBackupAt == null) {
    return '生成当前 HeyPet JSON/ZIP 快照并上传到远端';
  }
  return '${_formatTime(sync.lastBackupAt)} · ${sync.lastBackupFileName ?? '备份文件'}';
}

String _backupServiceTitle(BackupServiceMode mode) {
  return switch (mode) {
    BackupServiceMode.webdav => 'WebDAV',
    BackupServiceMode.s3 => 'S3',
    BackupServiceMode.icloud => 'iCloud',
  };
}

class _ErrorPanel extends StatelessWidget {
  const _ErrorPanel({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: HayPetSemantic.error(context).withValues(alpha: 0.08),
        borderRadius: HayPetRadius.lgAll,
        border: Border.all(
          color: HayPetSemantic.error(context).withValues(alpha: 0.24),
        ),
      ),
      child: Text(
        message,
        style: TextStyle(
          color: HayPetSemantic.error(context),
          fontSize: 12,
        ),
      ),
    );
  }
}

class _ModeTag extends StatelessWidget {
  const _ModeTag({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: Theme.of(context).colorScheme.primary,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

String _formatTime(DateTime? time) {
  if (time == null) return '时间未知';
  return '${time.year}-${time.month.toString().padLeft(2, '0')}-${time.day.toString().padLeft(2, '0')} ${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
}
