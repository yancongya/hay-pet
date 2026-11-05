import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/data_mode_provider.dart';
import '../../providers/pet_providers.dart';
import '../../providers/settings_providers.dart';
import '../../theme/tokens.dart';
import '../../utils/weight_units.dart';
import '../../utils/user_facing_error.dart';
import '../pet_profile/pet_profile_screen.dart';
import 'account_management_screens.dart';
import 'about_help_screens.dart';
import 'app_lock_settings_screen.dart';
import 'ai_settings_screen.dart';
import 'data_management_screen.dart';
import 'developer_settings_screen.dart';
import 'log_center_screen.dart';
import 'sync_backup_screen.dart';
import 'sync_detail_screen.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final pets = ref.watch(petStateProvider);
    final dataMode = ref.watch(dataModeProvider);

    return Scaffold(
      backgroundColor: HayPetSurface.scaffold(context),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const _SettingsHeader(),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 110),
                children: [
                  if (settings.error != null)
                    ListTile(
                      leading: const Icon(Icons.error_outline),
                      title: Text(settings.error!),
                      trailing: IconButton(
                        tooltip: '重试设置同步',
                        icon: const Icon(Icons.refresh),
                        onPressed: () => _runSettingsAction(
                            context,
                            () => ref
                                .read(settingsProvider.notifier)
                                .load(fetchRemote: true)),
                      ),
                    ),
                  _SettingsSection(
                    children: [
                      _OptionTile(
                        testKey: const ValueKey('settings-app-lock'),
                        icon: Icons.fingerprint,
                        title: '应用锁',
                        subtitle: '生物识别与后台返回锁定时间',
                        onTap: () => _push(
                          context,
                          const AppLockSettingsScreen(),
                        ),
                      ),
                      const _SettingsDivider(),
                      _OptionTile(
                        testKey: const ValueKey('settings-cloud-service'),
                        icon: Icons.cloud_queue_outlined,
                        title: '云服务',
                        subtitle: _cloudServiceSubtitle(dataMode),
                        onTap: () => _push(
                          context,
                          const SyncBackupScreen(),
                        ),
                      ),
                      const _SettingsDivider(),
                      _OptionTile(
                        testKey: const ValueKey('settings-sync'),
                        icon: Icons.cloud_sync_outlined,
                        title: '同步',
                        subtitle: '查看同步状态，上传或拉取账号数据',
                        onTap: () => _push(
                          context,
                          const SyncDetailScreen(),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _SettingsSection(
                    children: [
                      _OptionTile(
                        testKey: const ValueKey('settings-data-management'),
                        icon: Icons.storage_outlined,
                        title: '数据管理',
                        subtitle: '导入导出、同步备份、存储和清理',
                        onTap: () => _push(
                          context,
                          const DataManagementScreen(),
                        ),
                      ),
                      const _SettingsDivider(),
                      _OptionTile(
                        testKey: const ValueKey('settings-pet-profile'),
                        icon: Icons.pets_outlined,
                        title: '宠物档案',
                        subtitle: pets.activePet == null
                            ? '添加和管理宠物资料'
                            : '当前 ${pets.activePet!.name} · 添加和管理资料',
                        onTap: () => _push(
                          context,
                          const PetProfileScreen(),
                        ),
                      ),
                      const _SettingsDivider(),
                      _OptionTile(
                        testKey: const ValueKey('settings-ai'),
                        icon: Icons.auto_awesome_outlined,
                        title: 'AI 设置',
                        subtitle: '服务商、模型和识别策略',
                        onTap: () => _push(
                          context,
                          const AISettingsScreen(),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _SettingsSection(
                    children: [
                      _OptionTile(
                        testKey: const ValueKey('settings-personalization'),
                        icon: Icons.palette_outlined,
                        title: '个性化设置',
                        subtitle:
                            '${_themeModeLabel(settings.themeMode)} · ${settings.weightUnit.label} · 照片 ${settings.media.maxRecordPhotoSize}MB',
                        onTap: () => _showAppearanceSheet(context, ref),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _SettingsSection(
                    children: [
                      _OptionTile(
                        testKey: const ValueKey('settings-developer'),
                        icon: Icons.key_outlined,
                        title: '开发者设置',
                        subtitle: 'PAT、MCP 调用日志和外部客户端接入',
                        onTap: () => _push(
                          context,
                          const DeveloperSettingsScreen(),
                        ),
                      ),
                      const _SettingsDivider(),
                      _OptionTile(
                        testKey: const ValueKey('settings-logs'),
                        icon: Icons.history_outlined,
                        title: '日志中心',
                        subtitle: '系统审计、同步状态和 AI/MCP 调用日志',
                        onTap: () => _push(
                          context,
                          const LogCenterScreen(),
                        ),
                      ),
                      const _SettingsDivider(),
                      _OptionTile(
                        testKey: const ValueKey('settings-devices'),
                        icon: Icons.devices_outlined,
                        title: '设备管理',
                        subtitle: '查看 Web 设备列表、在线状态和撤销设备',
                        onTap: () => _push(
                          context,
                          const DeviceManagementScreen(),
                        ),
                      ),
                      const _SettingsDivider(),
                      _OptionTile(
                        testKey: const ValueKey('settings-members'),
                        icon: Icons.group_outlined,
                        title: '成员管理',
                        subtitle: '管理成员、管理员权限和启用状态',
                        onTap: () => _push(
                          context,
                          const MemberManagementScreen(),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _SettingsSection(
                    children: [
                      _OptionTile(
                        icon: Icons.info_outline,
                        title: '关于 Hay!Pet',
                        subtitle: '版本、项目说明和开源组件',
                        onTap: () => _push(context, const AboutHayPetScreen()),
                      ),
                      const _SettingsDivider(),
                      _OptionTile(
                        icon: Icons.help_outline,
                        title: '使用帮助',
                        subtitle: '查看使用文档和常见问题',
                        onTap: () => _push(context, const HelpCenterScreen()),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsHeader extends StatelessWidget {
  const _SettingsHeader();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: HayPetSurface.header(context),
        border: Border(
          bottom: BorderSide(color: HayPetBorder.divider(context)),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(8, 8, 16, 12),
      child: Row(
        children: [
          IconButton(
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.arrow_back_ios_new, size: 18),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '设置',
                  style: TextStyle(
                    color: HayPetText.primary(context),
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '同步、数据、偏好和账号管理',
                  style: TextStyle(
                    color: HayPetText.secondary(context),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsSection extends StatelessWidget {
  const _SettingsSection({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: HayPetSurface.card(context),
        borderRadius: HayPetRadius.lgAll,
        border: Border.all(color: HayPetBorder.card(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }
}

class _SettingsDivider extends StatelessWidget {
  const _SettingsDivider();

  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 1,
      thickness: 1,
      indent: 58,
      color: HayPetBorder.divider(context),
    );
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    this.testKey,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final Key? testKey;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      key: testKey,
      button: true,
      label: title,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              _TileIcon(icon: icon),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: HayPetText.secondary(context),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: HayPetText.tertiary(context)),
            ],
          ),
        ),
      ),
    );
  }
}

class _TileIcon extends StatelessWidget {
  const _TileIcon({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer,
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: 18, color: Theme.of(context).colorScheme.primary),
    );
  }
}

Future<void> _showWeightUnitSheet(BuildContext context, WidgetRef ref) {
  return _showChoiceSheet<WeightUnit>(
    context,
    title: '体重单位',
    current: (settings) => settings.weightUnit,
    options: const [
      (value: WeightUnit.gram, label: '克 g'),
      (value: WeightUnit.kilogram, label: '千克 kg'),
      (value: WeightUnit.pound, label: '磅 lb'),
    ],
    onSelected: ref.read(settingsProvider.notifier).setWeightUnit,
  );
}

Future<void> _showDateFormatSheet(BuildContext context, WidgetRef ref) {
  return _showChoiceSheet<String>(
    context,
    title: '日期格式',
    current: (settings) => settings.dateFormat,
    options: const [
      (value: 'YYYY-MM-DD', label: 'YYYY-MM-DD'),
      (value: 'DD/MM/YYYY', label: 'DD/MM/YYYY'),
      (value: 'MM/DD/YYYY', label: 'MM/DD/YYYY'),
    ],
    onSelected: ref.read(settingsProvider.notifier).setDateFormat,
  );
}

Future<void> _showThemeModeSheet(BuildContext context, WidgetRef ref) {
  return _showChoiceSheet<HayPetThemeMode>(
    context,
    title: '外观模式',
    current: (settings) => settings.themeMode,
    options: const [
      (value: HayPetThemeMode.system, label: '跟随系统'),
      (value: HayPetThemeMode.light, label: '亮色模式'),
      (value: HayPetThemeMode.dark, label: '暗色模式'),
    ],
    onSelected: ref.read(settingsProvider.notifier).setThemeMode,
  );
}

Future<void> _showLanguageSheet(BuildContext context, WidgetRef ref) {
  return _showChoiceSheet<HayPetLanguage>(
    context,
    title: '语言',
    current: (settings) => settings.language,
    options: const [
      (value: HayPetLanguage.zhCN, label: '简体中文'),
      (value: HayPetLanguage.en, label: 'English'),
    ],
    onSelected: ref.read(settingsProvider.notifier).setLanguage,
  );
}

String _cloudServiceSubtitle(DataModeInfo dataMode) {
  if (dataMode.isReal) return '账号云同步与备份服务';
  if (dataMode.isDemo) return '演示模式，可体验同步与备份';
  return '默认模式（离线）';
}

Future<void> _showAppearanceSheet(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) =>
        Consumer(builder: (consumerContext, sheetRef, child) {
      final settings = sheetRef.watch(settingsProvider);
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _SheetAction(
              icon: Icons.brightness_6_outlined,
              title: '外观模式',
              subtitle: _themeModeLabel(settings.themeMode),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _showThemeModeSheet(context, ref);
              },
            ),
            _SheetAction(
              icon: Icons.language_outlined,
              title: '语言',
              subtitle: _languageLabel(settings.language),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _showLanguageSheet(context, ref);
              },
            ),
            _SheetAction(
              icon: Icons.monitor_weight_outlined,
              title: '记录偏好',
              subtitle: '${settings.weightUnit.label} · ${settings.dateFormat}',
              onTap: () {
                Navigator.of(sheetContext).pop();
                _showRecordPreferenceSheet(context, ref);
              },
            ),
            SwitchListTile.adaptive(
              secondary: const Icon(Icons.history_outlined),
              title: const Text('显示系统日志'),
              subtitle: const Text('控制明细页是否显示档案、设置等审计记录'),
              value: settings.showSystemLogs,
              onChanged: (value) => _runSettingsAction(
                  sheetContext,
                  () => ref
                      .read(settingsProvider.notifier)
                      .setShowSystemLogs(value)),
            ),
            _SheetAction(
              icon: Icons.perm_media_outlined,
              title: '媒体与附件',
              subtitle:
                  '照片 ${settings.media.maxRecordPhotoSize}MB · 视频 ${settings.media.maxVideoSize}MB',
              onTap: () {
                Navigator.of(sheetContext).pop();
                _showMediaSettingsSheet(context, ref);
              },
            ),
          ],
        ),
      );
    }),
  );
}

Future<void> _showRecordPreferenceSheet(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) =>
        Consumer(builder: (consumerContext, sheetRef, child) {
      final settings = sheetRef.watch(settingsProvider);
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _SheetAction(
              icon: Icons.monitor_weight_outlined,
              title: '体重单位',
              subtitle: settings.weightUnit.label,
              onTap: () {
                Navigator.of(sheetContext).pop();
                _showWeightUnitSheet(context, ref);
              },
            ),
            _SheetAction(
              icon: Icons.calendar_month_outlined,
              title: '日期格式',
              subtitle: settings.dateFormat,
              onTap: () {
                Navigator.of(sheetContext).pop();
                _showDateFormatSheet(context, ref);
              },
            ),
          ],
        ),
      );
    }),
  );
}

Future<void> _showMediaSettingsSheet(
  BuildContext context,
  WidgetRef ref,
) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) =>
        Consumer(builder: (consumerContext, sheetRef, child) {
      final media = sheetRef.watch(settingsProvider).media;
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _SheetAction(
              icon: Icons.photo_size_select_actual_outlined,
              title: '头像/封面大小',
              subtitle:
                  '头像 ${media.maxAvatarSize}MB · 封面 ${media.maxCoverSize}MB',
              onTap: () {
                Navigator.of(sheetContext).pop();
                _showMediaSizeSheet(context, ref, 'avatarCover');
              },
            ),
            _SheetAction(
              icon: Icons.attach_file_outlined,
              title: '记录/相册附件',
              subtitle:
                  '记录 ${media.maxRecordPhotoSize}MB · 相册 ${media.maxAlbumSize}MB',
              onTap: () {
                Navigator.of(sheetContext).pop();
                _showMediaSizeSheet(context, ref, 'recordAlbum');
              },
            ),
            SwitchListTile.adaptive(
              secondary: const Icon(Icons.videocam_outlined),
              title: const Text('允许视频附件'),
              subtitle: Text('视频上限 ${media.maxVideoSize}MB'),
              value: media.allowVideo,
              onChanged: (value) => _runSettingsAction(
                  sheetContext,
                  () => ref.read(settingsProvider.notifier).updateMedia(ref
                      .read(settingsProvider)
                      .media
                      .copyWith(allowVideo: value))),
            ),
            _SheetAction(
              icon: Icons.sd_storage_outlined,
              title: '视频大小上限',
              subtitle: '${media.maxVideoSize}MB',
              onTap: () {
                Navigator.of(sheetContext).pop();
                _showMediaSizeSheet(context, ref, 'video');
              },
            ),
          ],
        ),
      );
    }),
  );
}

class _SheetAction extends StatelessWidget {
  const _SheetAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}

Future<void> _showMediaSizeSheet(
  BuildContext context,
  WidgetRef ref,
  String target,
) {
  final options = switch (target) {
    'video' => const [20, 50, 100],
    _ => const [3, 5, 10],
  };

  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) =>
        Consumer(builder: (consumerContext, sheetRef, child) {
      final media = sheetRef.watch(settingsProvider).media;
      return SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          children: [
            Text('附件大小上限', style: HayPetTextStyles.title(context)),
            const SizedBox(height: 10),
            for (final size in options)
              ListTile(
                title: Text('$size MB'),
                trailing: (switch (target) {
                  'avatarCover' =>
                    media.maxAvatarSize == size && media.maxCoverSize == size,
                  'recordAlbum' => media.maxRecordPhotoSize == size &&
                      media.maxAlbumSize == size,
                  _ => media.maxVideoSize == size,
                })
                    ? const Icon(Icons.check_circle)
                    : null,
                onTap: () async {
                  final media = ref.read(settingsProvider).media;
                  final updated = switch (target) {
                    'avatarCover' => media.copyWith(
                        maxAvatarSize: size,
                        maxCoverSize: size,
                      ),
                    'recordAlbum' => media.copyWith(
                        maxRecordPhotoSize: size,
                        maxAlbumSize: size,
                      ),
                    'video' => media.copyWith(maxVideoSize: size),
                    _ => media,
                  };
                  final saved = await _runSettingsAction(
                      sheetContext,
                      () => ref
                          .read(settingsProvider.notifier)
                          .updateMedia(updated));
                  if (saved && sheetContext.mounted) {
                    Navigator.of(sheetContext).pop();
                  }
                },
              ),
          ],
        ),
      );
    }),
  );
}

Future<void> _showChoiceSheet<T>(
  BuildContext context, {
  required String title,
  required T Function(SettingsState) current,
  required List<({T value, String label})> options,
  required Future<void> Function(T value) onSelected,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) => Consumer(builder: (context, ref, _) {
      final selected = current(ref.watch(settingsProvider));
      return SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          children: [
            Text(title, style: HayPetTextStyles.title(context)),
            const SizedBox(height: 10),
            for (final option in options)
              ListTile(
                title: Text(option.label),
                trailing: option.value == selected
                    ? Icon(
                        Icons.check_circle,
                        color: Theme.of(context).colorScheme.primary,
                      )
                    : null,
                onTap: () async {
                  final saved = await _runSettingsAction(
                      context, () => onSelected(option.value));
                  if (saved && context.mounted) Navigator.of(context).pop();
                },
              ),
          ],
        ),
      );
    }),
  );
}

Future<bool> _runSettingsAction(
    BuildContext context, Future<void> Function() action) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await action();
    return true;
  } catch (error) {
    if (messenger.mounted) {
      messenger.showSnackBar(SnackBar(
          content: Text(userFacingError(error, fallback: '设置保存失败，请重试'))));
    }
    return false;
  }
}

String _themeModeLabel(HayPetThemeMode mode) {
  return switch (mode) {
    HayPetThemeMode.light => '亮色模式',
    HayPetThemeMode.dark => '暗色模式',
    HayPetThemeMode.system => '跟随系统',
  };
}

String _languageLabel(HayPetLanguage language) {
  return switch (language) {
    HayPetLanguage.en => 'English',
    HayPetLanguage.zhCN => '简体中文',
  };
}

void _push(BuildContext context, Widget page) {
  Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => page),
  );
}
