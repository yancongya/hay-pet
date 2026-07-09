import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/event_providers.dart';
import '../../providers/expense_providers.dart';
import '../../providers/pet_providers.dart';
import '../../providers/session_providers.dart';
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
              subtitle: '清空当前宠物的体重、花费和事件记录',
              trailing: Icon(Icons.chevron_right,
                  color: HayPetText.tertiary(context)),
              onTap: () => _showClearDataDialog(context, ref),
            ),
          ],
        ),
      ],
    );
  }
}

Future<void> _showClearDataDialog(BuildContext context, WidgetRef ref) {
  final session = ref.read(sessionProvider);
  final pet = ref.read(petStateProvider).activePet;
  final weightCount = ref.read(weightStateProvider).records.length;
  final expenseCount = ref.read(expenseStateProvider).records.length;
  final eventCount = ref.read(eventStateProvider).records.length;
  final total = weightCount + expenseCount + eventCount;
  final modeWarning = session.isReal
      ? '当前是登录账号模式，删除会通过同步仓库影响账号数据；请确认已经完成备份。'
      : session.isDemo
          ? '当前是演示模式，清空只影响本次演示数据。'
          : '当前是访客模式，清空当前设备上的本地记录。';
  return showDialog<void>(
    context: context,
    builder: (context) {
      return AlertDialog(
        title: const Text('清空本地数据'),
        content: Text(
          pet == null
              ? '当前没有可清空的宠物数据。'
              : '将清空「${pet.name}」的 $total 条记录：体重 $weightCount、花费 $expenseCount、事件 $eventCount。\n\n$modeWarning',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: pet == null || total == 0
                ? null
                : () async {
                    final navigator = Navigator.of(context);
                    final messenger = ScaffoldMessenger.of(context);
                    final deleted = await _clearCurrentPetRecords(ref);
                    navigator.pop();
                    messenger.showSnackBar(
                      SnackBar(content: Text('已清空 $deleted 条记录')),
                    );
                  },
            child: const Text('确认清空'),
          ),
        ],
      );
    },
  );
}

Future<int> _clearCurrentPetRecords(WidgetRef ref) async {
  final weights = List.of(ref.read(weightStateProvider).records);
  final expenses = List.of(ref.read(expenseStateProvider).records);
  final events = List.of(ref.read(eventStateProvider).records);
  final weightNotifier = ref.read(weightStateProvider.notifier);
  final expenseNotifier = ref.read(expenseStateProvider.notifier);
  final eventNotifier = ref.read(eventStateProvider.notifier);

  for (final record in weights) {
    await weightNotifier.deleteWeight(record.id);
  }
  for (final record in expenses) {
    await expenseNotifier.deleteRecord(record.id);
  }
  for (final record in events) {
    await eventNotifier.deleteRecord(record.id);
  }
  return weights.length + expenses.length + events.length;
}
