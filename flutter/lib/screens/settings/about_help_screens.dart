import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/app_build_info.dart';
import '../../services/patch_update_service.dart';
import '../../services/full_release_service.dart';
import '../../services/server_capabilities.dart';
import 'settings_subpage_widgets.dart';

class AboutHayPetScreen extends ConsumerWidget {
  const AboutHayPetScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final build = ref.watch(appBuildInfoProvider);
    final info = build.valueOrNull;
    final patches = ref.watch(patchUpdateProvider);
    final full = ref.watch(fullReleaseProvider);
    final capabilities = ref.watch(serverCapabilitiesProvider);
    final server = capabilities.valueOrNull;
    return SettingsSubpageScaffold(
      title: '关于 HeyPet',
      subtitle: '宠物档案、健康记录与多端同步工具',
      children: [
        SummaryCard(
          icon: Icons.pets_outlined,
          title: 'HeyPet',
          value: build.isLoading ? '读取中' : info?.deviceVersion ?? '版本未知',
          subtitle: 'Flutter 客户端',
        ),
        const SizedBox(height: 12),
        SettingsSection(
          children: [
            SettingsInfoTile(
              icon: Icons.system_update_alt_outlined,
              title: '更新渠道',
              subtitle: info?.channel ?? '未知',
            ),
            const SettingsDivider(),
            SettingsInfoTile(
              icon: Icons.update_outlined,
              title: '热更新',
              subtitle: patches.statusText,
              onTap: patches.canCheck
                  ? () =>
                      ref.read(patchUpdateProvider.notifier).checkAndDownload()
                  : null,
              trailing: patches.isBusy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : null,
            ),
            if (patches.current != null ||
                patches.next != null ||
                patches.phase == PatchPhase.restartRequired) ...[
              const SettingsDivider(),
              SettingsInfoTile(
                icon: Icons.layers_outlined,
                title: '补丁状态',
                subtitle:
                    '当前：${patches.current?.toString() ?? '未报告'} · 下次启动：${patches.next?.toString() ?? '基包或未报告'}',
              ),
            ],
            if (info?.channel == 'android-direct') ...[
              const SettingsDivider(),
              SettingsInfoTile(
                icon: Icons.system_update_outlined,
                title: '整包更新',
                subtitle: full.statusText,
                onTap: full.phase == FullReleasePhase.unavailable ||
                        full.phase == FullReleasePhase.checking
                    ? null
                    : () async {
                        final notifier = ref.read(fullReleaseProvider.notifier);
                        if (full.phase != FullReleasePhase.available) {
                          await notifier.check();
                          return;
                        }
                        final ok = await notifier.openDownloadPage();
                        if (!ok && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('无法打开下载页，请稍后重试。')),
                          );
                        }
                      },
                trailing: full.phase == FullReleasePhase.available
                    ? const Icon(Icons.open_in_new, size: 18)
                    : full.phase == FullReleasePhase.checking
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : null,
              ),
            ],
            const SettingsDivider(),
            SettingsInfoTile(
              icon: Icons.dns_outlined,
              title: '服务端与协议',
              subtitle: capabilities.isLoading
                  ? '检测中'
                  : server == null
                      ? '尚未取得服务端能力信息'
                      : '${server.serverBuildVersion ?? '服务端构建未知'} · API ${server.apiMajors.join('/')} · 内置目录 r${server.builtinCatalogRevision}${server.speaksApiV1 ? '' : ' · API 版本不匹配'}',
              onTap: () => ref.invalidate(serverCapabilitiesProvider),
            ),
            const SettingsDivider(),
            const SettingsInfoTile(
              icon: Icons.info_outline,
              title: '项目说明',
              subtitle: '统一管理宠物档案、体重、花费、事件、相册、网课和年度报告。',
            ),
            const SettingsDivider(),
            const SettingsInfoTile(
              icon: Icons.code_outlined,
              title: '开源组件',
              subtitle: 'Flutter、Riverpod、Drift、just_audio 等组件遵循各自开源许可证。',
            ),
          ],
        ),
      ],
    );
  }
}

class HelpCenterScreen extends StatelessWidget {
  const HelpCenterScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const SettingsSubpageScaffold(
      title: '使用帮助',
      subtitle: '常用流程和数据说明',
      children: [
        SettingsSection(
          children: [
            SettingsInfoTile(
              icon: Icons.add_circle_outline,
              title: '新增记录',
              subtitle: '使用底部“新建记录”，可添加体重、花费、事件和附件。',
            ),
            SettingsDivider(),
            SettingsInfoTile(
              icon: Icons.sync_outlined,
              title: '多端同步',
              subtitle: '登录同一真实账号后，在数据管理中启用自动同步或执行手动同步。',
            ),
            SettingsDivider(),
            SettingsInfoTile(
              icon: Icons.security_outlined,
              title: '数据安全',
              subtitle: '应用锁支持生物识别或设备密码；导出和清空数据前会再次确认。',
            ),
            SettingsDivider(),
            SettingsInfoTile(
              icon: Icons.school_outlined,
              title: '网课定时播放',
              subtitle: 'Android 支持系统后台定时；其他平台需保持应用处于前台。',
            ),
          ],
        ),
      ],
    );
  }
}
