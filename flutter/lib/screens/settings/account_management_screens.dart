import '../../widgets/common/miuix_segmented_control.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/account_management_provider.dart';
import '../../models/storage_stats.dart';
import '../../providers/data_mode_provider.dart';
import '../../theme/tokens.dart';
import 'settings_subpage_widgets.dart';

class DeviceManagementScreen extends ConsumerWidget {
  const DeviceManagementScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dataMode = ref.watch(dataModeProvider);
    final state = ref.watch(deviceManagementProvider);

    return Semantics(
      key: const ValueKey('device-management-screen'),
      container: true,
      label: '设备管理',
      child: SettingsSubpageScaffold(
        title: '设备管理',
        subtitle: '查看在线设备和撤销设备访问',
        children: [
          SummaryCard(
            icon: Icons.devices_outlined,
            title: '连接设备',
            value: dataMode.isReal ? '${state.total} 台' : '未连接',
            subtitle: dataMode.isReal
                ? '${state.onlineCount} 台在线 · ${state.viewMode.label}'
                : '访客/演示模式不连接设备服务',
          ),
          const SizedBox(height: 12),
          if (!dataMode.isReal)
            const SettingsSection(
              children: [
                SettingsInfoTile(
                  icon: Icons.cloud_off_outlined,
                  title: '需要登录账号',
                  subtitle: '登录真实账号后可查看设备列表、在线状态并撤销设备',
                ),
              ],
            )
          else ...[
            _DeviceControlsSection(state: state),
            if (state.error != null) ...[
              const SizedBox(height: 12),
              _ErrorPanel(message: state.error!),
            ],
            const SizedBox(height: 12),
            _DeviceListSection(state: state),
          ],
        ],
      ),
    );
  }
}

class MemberManagementScreen extends ConsumerWidget {
  const MemberManagementScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dataMode = ref.watch(dataModeProvider);
    final state = ref.watch(memberManagementProvider);

    return Semantics(
      key: const ValueKey('member-management-screen'),
      container: true,
      label: '成员管理',
      child: SettingsSubpageScaffold(
        title: '成员管理',
        subtitle: '管理账号成员、权限和启用状态',
        children: [
          SummaryCard(
            icon: Icons.group_outlined,
            title: '账号成员',
            value: !dataMode.isReal
                ? '未连接'
                : state.permissionDenied
                    ? '仅管理员'
                    : '${state.members.length} 人',
            subtitle: dataMode.isReal && !state.permissionDenied
                ? '${state.adminCount} 位管理员 · ${state.enabledCount} 位启用'
                : state.permissionDenied
                    ? '当前账号没有成员管理权限'
                    : '访客/演示模式不连接成员服务',
          ),
          const SizedBox(height: 12),
          if (!dataMode.isReal)
            const SettingsSection(
              children: [
                SettingsInfoTile(
                  icon: Icons.cloud_off_outlined,
                  title: '需要登录账号',
                  subtitle: '登录真实账号后，管理员可创建成员、调整权限和禁用账号',
                ),
              ],
            )
          else if (state.loading)
            const SettingsSection(
              children: [
                SettingsInfoTile(
                  icon: Icons.sync_outlined,
                  title: '正在读取成员信息',
                  subtitle: '请稍候',
                  trailing: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              ],
            )
          else if (state.permissionDenied)
            const SettingsSection(
              children: [
                SettingsInfoTile(
                  icon: Icons.admin_panel_settings_outlined,
                  title: '需要管理员权限',
                  subtitle: '成员创建、权限调整和账号停用仅对管理员开放',
                ),
              ],
            )
          else ...[
            SettingsSection(
              children: [
                SettingsInfoTile(
                  icon: Icons.person_add_alt_outlined,
                  title: '添加成员',
                  subtitle: '创建用户名、邮箱、初始密码和角色',
                  trailing: state.mutatingId == 'create'
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(
                          Icons.chevron_right,
                          color: HayPetText.tertiary(context),
                        ),
                  onTap: state.mutatingId == 'create'
                      ? null
                      : () => _showCreateMemberSheet(context, ref),
                ),
                const SettingsDivider(),
                SettingsInfoTile(
                  icon: Icons.refresh_outlined,
                  title: '刷新成员列表',
                  subtitle: state.loading ? '正在加载' : '读取账号下的最新成员',
                  trailing: state.loading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(
                          Icons.refresh,
                          color: HayPetText.tertiary(context),
                          size: 18,
                        ),
                  onTap: ref.read(memberManagementProvider.notifier).refresh,
                ),
              ],
            ),
            if (state.error != null) ...[
              const SizedBox(height: 12),
              _ErrorPanel(message: state.error!),
            ],
            const SizedBox(height: 12),
            _MemberListSection(state: state),
          ],
        ],
      ),
    );
  }
}

class _DeviceControlsSection extends ConsumerWidget {
  const _DeviceControlsSection({required this.state});

  final DeviceManagementState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SettingsSection(
      children: [
        SettingsInfoTile(
          icon: Icons.verified_user_outlined,
          title: '当前设备',
          subtitle: state.currentDeviceId == null
              ? '刷新后会注册当前 Flutter/Web 预览设备'
              : 'ID ${_formatDeviceId(state.currentDeviceId!)}',
          trailing: _StatusPill(
            label: state.lastHeartbeatAt == null
                ? '未心跳'
                : '已心跳 ${_formatTime(state.lastHeartbeatAt)}',
            active: state.lastHeartbeatAt != null,
          ),
        ),
        const SettingsDivider(),
        SettingsInfoTile(
          icon: Icons.favorite_border,
          title: '更新在线状态',
          subtitle: state.heartbeating ? '正在更新当前设备在线状态' : '向服务器报告当前设备仍在线',
          trailing: state.heartbeating
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Icon(
                  Icons.chevron_right,
                  color: HayPetText.tertiary(context),
                ),
          onTap: state.heartbeating
              ? null
              : () async {
                  final messenger = ScaffoldMessenger.of(context);
                  final ok = await ref
                      .read(deviceManagementProvider.notifier)
                      .heartbeatCurrentDevice();
                  messenger.showSnackBar(
                    SnackBar(content: Text(ok ? '在线状态已更新' : '在线状态更新失败')),
                  );
                },
        ),
        const SettingsDivider(),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: SizedBox(
            width: double.infinity,
            child: HayPetSegmentedControl<DeviceViewMode>(
              segments: const [
                ButtonSegment(
                  value: DeviceViewMode.deduped,
                  icon: Icon(Icons.devices_other_outlined),
                  label: Text('去重'),
                ),
                ButtonSegment(
                  value: DeviceViewMode.sessions,
                  icon: Icon(Icons.history_outlined),
                  label: Text('会话'),
                ),
              ],
              value: state.viewMode,
              onChanged: state.loading
                  ? null
                  : (selection) {
                      ref
                          .read(deviceManagementProvider.notifier)
                          .setViewMode(selection);
                    },
            ),
          ),
        ),
        const SettingsDivider(),
        SettingsInfoTile(
          icon: Icons.refresh_outlined,
          title: '刷新设备列表',
          subtitle: state.loading ? '正在加载' : '读取账号下的最新设备',
          trailing: state.loading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Icon(
                  Icons.refresh,
                  color: HayPetText.tertiary(context),
                  size: 18,
                ),
          onTap: ref.read(deviceManagementProvider.notifier).refresh,
        ),
      ],
    );
  }
}

class _DeviceListSection extends ConsumerWidget {
  const _DeviceListSection({required this.state});

  final DeviceManagementState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (state.loading) {
      return const SettingsSection(
        children: [
          Padding(
            padding: EdgeInsets.all(18),
            child: Center(child: CircularProgressIndicator()),
          ),
        ],
      );
    }
    if (state.devices.isEmpty) {
      return const SettingsSection(
        children: [
          SettingsInfoTile(
            icon: Icons.devices_other_outlined,
            title: '暂无设备记录',
            subtitle: '登录或同步后会显示最近活跃设备',
          ),
        ],
      );
    }

    return SettingsSection(
      children: [
        for (var i = 0; i < state.devices.length; i++) ...[
          _DeviceTile(
            device: state.devices[i],
            isCurrent: state.devices[i].id == state.currentDeviceId,
          ),
          if (i != state.devices.length - 1) const SettingsDivider(),
        ],
      ],
    );
  }
}

class _DeviceTile extends ConsumerWidget {
  const _DeviceTile({required this.device, required this.isCurrent});

  final ManagedDevice device;
  final bool isCurrent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(deviceManagementProvider);
    final isRevoking = state.revokingId == device.id;
    final version = device.appVersion?.trim();
    final meta = [
      if (version != null && version.isNotEmpty && version != 'flutter-preview')
        '版本 $version'
      else
        '版本未知',
      if (device.deviceModel?.isNotEmpty == true) device.deviceModel!,
      if (device.osVersion?.isNotEmpty == true) device.osVersion!,
      if (device.lastSeenAt != null) '最后活跃 ${_formatTime(device.lastSeenAt)}',
    ].join(' · ');

    return SettingsInfoTile(
      icon: _deviceIcon(device.platform),
      title: isCurrent ? '${device.name}（当前）' : device.name,
      subtitle: meta.isEmpty ? _platformLabel(device.platform) : meta,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isCurrent) ...[
            const _StatusPill(label: '本机', active: true),
            const SizedBox(width: 8),
          ],
          _StatusPill(
            label: device.isOnline ? '在线' : '离线',
            active: device.isOnline,
          ),
          const SizedBox(width: 8),
          isRevoking
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Icon(
                  Icons.logout_outlined,
                  color: HayPetSemantic.error(context),
                  size: 20,
                ),
        ],
      ),
      onTap:
          isRevoking ? null : () => _confirmRevokeDevice(context, ref, device),
    );
  }
}

class _MemberListSection extends ConsumerWidget {
  const _MemberListSection({required this.state});

  final MemberManagementState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (state.loading) {
      return const SettingsSection(
        children: [
          Padding(
            padding: EdgeInsets.all(18),
            child: Center(child: CircularProgressIndicator()),
          ),
        ],
      );
    }
    if (state.members.isEmpty) {
      return const SettingsSection(
        children: [
          SettingsInfoTile(
            icon: Icons.group_off_outlined,
            title: '暂无成员',
            subtitle: '管理员创建成员后会显示在这里',
          ),
        ],
      );
    }

    return SettingsSection(
      children: [
        for (var i = 0; i < state.members.length; i++) ...[
          _MemberTile(member: state.members[i]),
          if (i != state.members.length - 1) const SettingsDivider(),
        ],
      ],
    );
  }
}

class _MemberTile extends ConsumerWidget {
  const _MemberTile({required this.member});

  final ManagedMember member;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final storage =
        ref.watch(memberManagementProvider).storageByUser[member.id];
    final state = ref.watch(memberManagementProvider);
    final mutating = state.mutatingId == member.id;

    return SettingsInfoTile(
      icon: member.isAdmin
          ? Icons.admin_panel_settings_outlined
          : Icons.person_outline,
      title: member.username,
      subtitle: storage == null
          ? '${member.email} · ${member.isAdmin ? '管理员' : '成员'} · ${member.isEnabled ? '已启用' : '已禁用'}'
          : '${member.email}\n${storage.petCount} 个宠物 · ${storage.recordCount} 条记录 · 媒体 ${formatStorageBytes(storage.mediaBytes)} · 总占用 ${formatStorageBytes(storage.totalBytes)}\n最近同步 ${_formatTime(storage.latestSyncAt)}',
      trailing: mutating
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(Icons.more_horiz, color: HayPetText.tertiary(context)),
      onTap: mutating ? null : () => _showMemberActions(context, ref, member),
    );
  }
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
        style: TextStyle(color: HayPetSemantic.error(context), fontSize: 12),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.active});

  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final color =
        active ? HayPetSemantic.success(context) : HayPetText.tertiary(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

Future<void> _confirmRevokeDevice(
  BuildContext context,
  WidgetRef ref,
  ManagedDevice device,
) {
  return showDialog<void>(
    context: context,
    builder: (context) {
      return AlertDialog(
        title: const Text('撤销设备'),
        content: Text('撤销后「${device.name}」将无法继续访问账号数据。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () async {
              final navigator = Navigator.of(context);
              final messenger = ScaffoldMessenger.of(context);
              final ok = await ref
                  .read(deviceManagementProvider.notifier)
                  .revoke(device.id);
              navigator.pop();
              messenger.showSnackBar(
                SnackBar(content: Text(ok ? '设备已撤销' : '撤销设备失败')),
              );
            },
            child: const Text('撤销'),
          ),
        ],
      );
    },
  );
}

Future<void> _showMemberActions(
  BuildContext context,
  WidgetRef ref,
  ManagedMember member,
) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: Icon(
                  member.isAdmin
                      ? Icons.shield_outlined
                      : Icons.admin_panel_settings_outlined,
                ),
                title: Text(member.isAdmin ? '取消管理员' : '设为管理员'),
                onTap: () async {
                  final navigator = Navigator.of(context);
                  final ok = await ref
                      .read(memberManagementProvider.notifier)
                      .updateRole(member, !member.isAdmin);
                  navigator.pop();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(ok ? '成员权限已更新' : '成员权限更新失败')),
                    );
                  }
                },
              ),
              ListTile(
                leading: Icon(
                  member.isEnabled
                      ? Icons.block_outlined
                      : Icons.check_circle_outline,
                ),
                title: Text(member.isEnabled ? '禁用成员' : '启用成员'),
                onTap: () async {
                  final navigator = Navigator.of(context);
                  final ok = await ref
                      .read(memberManagementProvider.notifier)
                      .updateEnabled(member, !member.isEnabled);
                  navigator.pop();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(ok ? '成员状态已更新' : '成员状态更新失败')),
                    );
                  }
                },
              ),
              ListTile(
                leading: Icon(
                  Icons.delete_outline,
                  color: HayPetSemantic.error(context),
                ),
                title: Text(
                  '删除成员',
                  style: TextStyle(color: HayPetSemantic.error(context)),
                ),
                onTap: () {
                  Navigator.of(context).pop();
                  _confirmDeleteMember(context, ref, member);
                },
              ),
            ],
          ),
        ),
      );
    },
  );
}

Future<void> _confirmDeleteMember(
  BuildContext context,
  WidgetRef ref,
  ManagedMember member,
) {
  return showDialog<void>(
    context: context,
    builder: (context) {
      return AlertDialog(
        title: const Text('删除成员'),
        content: Text('确定删除成员「${member.username}」吗？此操作不可撤销。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () async {
              final navigator = Navigator.of(context);
              final messenger = ScaffoldMessenger.of(context);
              final ok = await ref
                  .read(memberManagementProvider.notifier)
                  .deleteMember(member);
              navigator.pop();
              messenger.showSnackBar(
                SnackBar(content: Text(ok ? '成员已删除' : '成员删除失败')),
              );
            },
            child: const Text('删除'),
          ),
        ],
      );
    },
  );
}

Future<void> _showCreateMemberSheet(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => _CreateMemberSheet(ref: ref),
  );
}

class _CreateMemberSheet extends StatefulWidget {
  const _CreateMemberSheet({required this.ref});

  final WidgetRef ref;

  @override
  State<_CreateMemberSheet> createState() => _CreateMemberSheetState();
}

class _CreateMemberSheetState extends State<_CreateMemberSheet> {
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  var _isAdmin = false;

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 4, 20, bottom + 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '添加成员',
              style: TextStyle(
                color: HayPetText.primary(context),
                fontSize: 20,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _usernameController,
              decoration: const InputDecoration(labelText: '用户名'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: '邮箱'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _passwordController,
              obscureText: true,
              decoration: const InputDecoration(labelText: '初始密码'),
            ),
            const SizedBox(height: 8),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              value: _isAdmin,
              title: const Text('设为管理员'),
              onChanged: (value) => setState(() => _isAdmin = value),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _submit,
                child: const Text('创建成员'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _submit() async {
    final username = _usernameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (username.isEmpty || email.isEmpty || password.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请填写用户名、邮箱和至少 6 位密码')),
      );
      return;
    }
    final ok = await widget.ref.read(memberManagementProvider.notifier).create(
          MemberDraft(
            username: username,
            email: email,
            password: password,
            isAdmin: _isAdmin,
          ),
        );
    if (!mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(ok ? '成员已创建' : '成员创建失败')),
    );
  }
}

IconData _deviceIcon(String platform) {
  final value = platform.toLowerCase();
  if (value.contains('ios') || value.contains('iphone')) {
    return Icons.phone_iphone_outlined;
  }
  if (value.contains('android')) return Icons.phone_android_outlined;
  if (value.contains('web')) return Icons.language_outlined;
  if (value.contains('mac') || value.contains('win')) {
    return Icons.laptop_mac_outlined;
  }
  return Icons.devices_outlined;
}

String _platformLabel(String platform) {
  final value = platform.toLowerCase();
  if (value == 'ios') return 'iOS';
  if (value == 'android') return 'Android';
  if (value == 'web') return 'Web';
  return platform;
}

String _formatDeviceId(String id) {
  if (id.length <= 12) return id;
  return '${id.substring(0, 8)}…${id.substring(id.length - 4)}';
}

String _formatTime(DateTime? time) {
  if (time == null) return '时间未知';
  return '${time.year}-${time.month.toString().padLeft(2, '0')}-${time.day.toString().padLeft(2, '0')} ${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
}
