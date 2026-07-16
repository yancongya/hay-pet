import 'package:flutter/material.dart';
import 'settings_subpage_widgets.dart';

class AboutHayPetScreen extends StatelessWidget {
  const AboutHayPetScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const SettingsSubpageScaffold(
      title: '关于 Hay!Pet',
      subtitle: '宠物档案、健康记录与多端同步工具',
      children: [
        SummaryCard(
          icon: Icons.pets_outlined,
          title: 'Hay!Pet',
          value: '2.0',
          subtitle: 'Flutter 客户端',
        ),
        SizedBox(height: 12),
        SettingsSection(
          children: [
            SettingsInfoTile(
              icon: Icons.info_outline,
              title: '项目说明',
              subtitle: '统一管理宠物档案、体重、花费、事件、相册、网课和年度报告。',
            ),
            SettingsDivider(),
            SettingsInfoTile(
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
