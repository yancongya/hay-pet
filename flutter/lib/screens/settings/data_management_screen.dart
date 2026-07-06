import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/event_providers.dart';
import '../../providers/expense_providers.dart';
import '../../providers/pet_providers.dart';
import '../../providers/weight_providers.dart';
import '../../theme/tokens.dart';
import 'data_management_detail_screens.dart';
import 'settings_subpage_widgets.dart';
import 'sync_backup_screen.dart';

class DataManagementScreen extends ConsumerWidget {
  const DataManagementScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final petState = ref.watch(petStateProvider);
    final weightState = ref.watch(weightStateProvider);
    final expenseState = ref.watch(expenseStateProvider);
    final eventState = ref.watch(eventStateProvider);

    final recordCount = weightState.records.length +
        expenseState.records.length +
        eventState.records.length;
    final attachmentCount = [
      ...weightState.records.expand((record) => record.images),
      ...expenseState.records.expand((record) => record.images),
      ...eventState.records.expand((record) => record.images),
    ].length;

    return SettingsSubpageScaffold(
      title: '数据管理',
      subtitle: '导入导出、同步备份、存储和清理',
      children: [
        SummaryCard(
          icon: Icons.storage_outlined,
          title: '当前宠物数据',
          value: '$recordCount 条',
          subtitle: '${petState.pets.length} 个宠物 · $attachmentCount 个附件',
        ),
        const SizedBox(height: 12),
        SettingsSection(
          children: [
            SettingsInfoTile(
              icon: Icons.file_download_outlined,
              title: '导出数据',
              subtitle:
                  attachmentCount == 0 ? '导出完整 JSON 文件' : '导出 JSON；含媒体时生成压缩包',
              trailing: Icon(Icons.chevron_right,
                  color: HayPetText.tertiary(context)),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const DataExportScreen()),
              ),
            ),
            const SettingsDivider(),
            SettingsInfoTile(
              icon: Icons.file_upload_outlined,
              title: '导入数据',
              subtitle: '导入前需要确认覆盖范围和冲突策略',
              trailing: Icon(Icons.chevron_right,
                  color: HayPetText.tertiary(context)),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const DataImportScreen()),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SettingsSection(
          children: [
            SettingsInfoTile(
              icon: Icons.cloud_sync_outlined,
              title: '同步与备份',
              subtitle: '数据模式、手动同步、自动同步和备份记录',
              trailing: Icon(Icons.chevron_right,
                  color: HayPetText.tertiary(context)),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SyncBackupScreen()),
              ),
            ),
            const SettingsDivider(),
            SettingsInfoTile(
              icon: Icons.settings_backup_restore,
              title: '配置导入导出',
              subtitle: '偏好、媒体限制、同步设置等配置后续支持独立迁移',
              trailing: Icon(Icons.chevron_right,
                  color: HayPetText.tertiary(context)),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                    builder: (_) => const ConfigMigrationScreen()),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SettingsSection(
          children: [
            SettingsInfoTile(
              icon: Icons.sd_storage_outlined,
              title: '存储空间管理',
              subtitle: '查看照片、视频、缓存和本地数据库占用',
              trailing: Icon(Icons.chevron_right,
                  color: HayPetText.tertiary(context)),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const StorageManagementScreen(),
                ),
              ),
            ),
            const SettingsDivider(),
            SettingsInfoTile(
              icon: Icons.cleaning_services_outlined,
              title: '数据清理',
              subtitle: '扫描孤儿附件、无效记录和临时导出文件',
              trailing: Icon(Icons.chevron_right,
                  color: HayPetText.tertiary(context)),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const DataCleanupScreen()),
              ),
            ),
            const SettingsDivider(),
            SettingsInfoTile(
              icon: Icons.warning_amber_outlined,
              title: '清空本地数据',
              subtitle: '危险操作，接入前需要区分访客、演示和登录账号',
              trailing: Icon(Icons.chevron_right,
                  color: HayPetText.tertiary(context)),
              onTap: () => _showClearDataDialog(context),
            ),
          ],
        ),
      ],
    );
  }
}

Future<void> _showClearDataDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (context) {
      return AlertDialog(
        title: const Text('清空本地数据'),
        content: const Text('清空数据会影响当前数据源。该危险操作需要完整备份与恢复流程后再接入。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('知道了'),
          ),
        ],
      );
    },
  );
}
