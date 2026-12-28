import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';

import '../../models/event_record.dart';
import '../../models/expense_record.dart';
import '../../models/local_storage_stats.dart';
import '../../models/storage_stats.dart';
import '../../models/weight_record.dart';
import '../../providers/event_providers.dart';
import '../../providers/account_storage_providers.dart';
import '../../providers/data_mode_provider.dart';
import '../../providers/expense_providers.dart';
import '../../providers/pet_config_provider.dart';
import '../../providers/pet_providers.dart';
import '../../providers/settings_providers.dart';
import '../../providers/session_providers.dart';
import '../../providers/storage_stats_provider.dart';
import '../../providers/sync_backup_provider.dart';
import '../../providers/weight_providers.dart';
import '../../theme/tokens.dart';
import '../../utils/data_import_package.dart';
import '../../utils/export_downloader.dart';
import '../../utils/media_cleanup.dart';
import '../../utils/taxonomy_resolver.dart';
import '../../utils/weight_units.dart';
import 'settings_subpage_widgets.dart';

class DataExportScreen extends ConsumerWidget {
  const DataExportScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(sessionProvider).isDemo) {
      return const SettingsSubpageScaffold(
        title: '导出数据',
        subtitle: '演示数据只在内存中临时保存，退出演示后可使用真实数据管理。',
        children: [],
      );
    }
    final snapshot = _buildSnapshot(ref);

    return SettingsSubpageScaffold(
      title: '导出数据',
      subtitle: '导出宠物、记录和附件索引',
      children: [
        SummaryCard(
          icon: Icons.file_download_outlined,
          title: '可导出数据',
          value: '${snapshot.recordCount} 条记录',
          subtitle:
              '${snapshot.petCount} 个宠物 · ${snapshot.attachmentCount} 个附件引用',
        ),
        const SizedBox(height: 12),
        SettingsSection(
          children: [
            _MetricTile(
              icon: Icons.pets_outlined,
              title: '宠物档案',
              value: '${snapshot.petCount} 个',
            ),
            const SettingsDivider(),
            _MetricTile(
              icon: Icons.monitor_weight_outlined,
              title: '体重记录',
              value: '${snapshot.weightCount} 条',
            ),
            const SettingsDivider(),
            _MetricTile(
              icon: Icons.payments_outlined,
              title: '花费记录',
              value: '${snapshot.expenseCount} 条',
            ),
            const SettingsDivider(),
            _MetricTile(
              icon: Icons.event_note_outlined,
              title: '事件记录',
              value: '${snapshot.eventCount} 条',
            ),
          ],
        ),
        const SizedBox(height: 12),
        SettingsSection(
          children: [
            SettingsInfoTile(
              icon: Icons.data_object_outlined,
              title: '导出 JSON 文件',
              subtitle: '无媒体时导出完整 HeyPet JSON 文件',
              trailing: const _StatusPill(label: 'JSON'),
              onTap: () => _exportJsonFile(context, ref),
            ),
            const SettingsDivider(),
            SettingsInfoTile(
              icon: Icons.archive_outlined,
              title: '导出媒体压缩包',
              subtitle: snapshot.attachmentCount == 0
                  ? '当前没有媒体引用，可直接导出 JSON'
                  : '生成 ZIP，包含完整 JSON 和媒体清单',
              trailing: const _StatusPill(label: 'ZIP'),
              onTap: snapshot.attachmentCount == 0
                  ? null
                  : () => _exportMediaArchive(context, ref),
            ),
          ],
        ),
      ],
    );
  }
}

class DataImportScreen extends ConsumerWidget {
  const DataImportScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(sessionProvider).isDemo) {
      return const SettingsSubpageScaffold(
        title: '导入数据',
        subtitle: '演示数据只在内存中临时保存，退出演示后可使用真实数据管理。',
        children: [],
      );
    }
    final snapshot = _buildSnapshot(ref);

    return SettingsSubpageScaffold(
      title: '导入数据',
      subtitle: '导入前确认覆盖范围和冲突策略',
      children: [
        SummaryCard(
          icon: Icons.file_upload_outlined,
          title: '当前本地数据',
          value: '${snapshot.recordCount} 条记录',
          subtitle: '导入会先进入预检，不直接覆盖现有数据',
        ),
        const SizedBox(height: 12),
        SettingsSection(
          children: [
            const SettingsInfoTile(
              icon: Icons.rule_folder_outlined,
              title: '导入预检',
              subtitle: '检查文件版本、宠物匹配、重复记录和附件路径',
              trailing: _StatusPill(label: '必需'),
            ),
            const SettingsDivider(),
            const SettingsInfoTile(
              icon: Icons.merge_type_outlined,
              title: '冲突策略',
              subtitle: '先写入当前宠物的新记录；其他宠物记录会跳过',
              trailing: _StatusPill(label: '安全写入'),
            ),
            const SettingsDivider(),
            SettingsInfoTile(
              icon: Icons.folder_open_outlined,
              title: '选择导入文件',
              subtitle: '选择 .json 或 .zip，解析后进入预检',
              trailing: const _StatusPill(label: '预检'),
              onTap: () => _pickImportFilePreview(context, ref),
            ),
          ],
        ),
      ],
    );
  }
}

class ConfigMigrationScreen extends ConsumerWidget {
  const ConfigMigrationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(sessionProvider).isDemo) {
      return const SettingsSubpageScaffold(
        title: '配置导入导出',
        subtitle: '演示数据只在内存中临时保存，退出演示后可使用真实数据管理。',
        children: [],
      );
    }
    final settings = ref.watch(settingsProvider);
    final sync = ref.watch(syncBackupProvider);

    return SettingsSubpageScaffold(
      title: '配置导入导出',
      subtitle: '迁移偏好、媒体限制和同步设置',
      children: [
        SummaryCard(
          icon: Icons.settings_backup_restore,
          title: '当前配置',
          value: settings.loading ? '加载中' : '已就绪',
          subtitle: '单位、日期、外观、语言、媒体和同步偏好',
        ),
        const SizedBox(height: 12),
        SettingsSection(
          children: [
            _MetricTile(
              icon: Icons.monitor_weight_outlined,
              title: '体重单位',
              value: settings.weightUnit.label,
            ),
            const SettingsDivider(),
            _MetricTile(
              icon: Icons.calendar_month_outlined,
              title: '日期格式',
              value: settings.dateFormat,
            ),
            const SettingsDivider(),
            _MetricTile(
              icon: Icons.dark_mode_outlined,
              title: '外观模式',
              value: _themeLabel(settings.themeMode),
            ),
            const SettingsDivider(),
            _MetricTile(
              icon: Icons.translate_outlined,
              title: '语言',
              value: _languageLabel(settings.language),
            ),
            const SettingsDivider(),
            _MetricTile(
              icon: Icons.cloud_sync_outlined,
              title: '自动同步',
              value: sync.autoSync ? '开启' : '关闭',
            ),
          ],
        ),
        const SizedBox(height: 12),
        SettingsSection(
          children: [
            _MetricTile(
              icon: Icons.photo_size_select_large_outlined,
              title: '记录照片上限',
              value: '${settings.media.maxRecordPhotoSize} MB',
            ),
            const SettingsDivider(),
            _MetricTile(
              icon: Icons.video_file_outlined,
              title: '视频附件',
              value: settings.media.allowVideo
                  ? '${settings.media.maxVideoSize} MB'
                  : '关闭',
            ),
            const SettingsDivider(),
            _MetricTile(
              icon: Icons.photo_library_outlined,
              title: '相册图片上限',
              value: '${settings.media.maxAlbumSize} MB',
            ),
          ],
        ),
        const SizedBox(height: 12),
        SettingsSection(
          children: [
            SettingsInfoTile(
              icon: Icons.ios_share_outlined,
              title: '导出配置',
              subtitle: '生成轻量配置包并复制到剪贴板',
              trailing: const _StatusPill(label: '复制'),
              onTap: () => _copyConfigExport(context, ref),
            ),
            const SettingsDivider(),
            SettingsInfoTile(
              icon: Icons.input_outlined,
              title: '导入配置',
              subtitle: '粘贴配置 JSON，确认后写入本地偏好',
              trailing: const _StatusPill(label: '导入'),
              onTap: () => _showConfigImportDialog(context, ref),
            ),
          ],
        ),
      ],
    );
  }
}

class StorageManagementScreen extends ConsumerWidget {
  const StorageManagementScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cloud = ref.watch(accountStorageStatsProvider);
    final local = ref.watch(localStorageStatsProvider);
    final session = ref.watch(sessionProvider);
    final refreshing = cloud.isLoading || local.isLoading;

    return SettingsSubpageScaffold(
      title: '存储空间管理',
      subtitle: '数据库序列化字节与媒体文件，按账号分别统计',
      children: [
        SettingsSection(
          children: [
            SettingsInfoTile(
              key: const ValueKey('refresh-storage-stats'),
              icon: Icons.refresh,
              title: refreshing ? '正在刷新占用统计' : '刷新占用统计',
              subtitle: '重新请求云端统计并测量本机当前账号数据',
              onTap: refreshing
                  ? null
                  : () {
                      ref.invalidate(accountStorageStatsProvider);
                      ref.invalidate(localStorageStatsProvider);
                    },
            ),
          ],
        ),
        const SizedBox(height: 12),
        cloud.when(
          skipLoadingOnRefresh: false,
          skipLoadingOnReload: false,
          loading: () => const SummaryCard(
            icon: Icons.cloud_outlined,
            title: '账号云端存储',
            value: '读取中',
            subtitle: '正在读取当前账号的云端统计',
          ),
          error: (_, __) => const SummaryCard(
            icon: Icons.cloud_off_outlined,
            title: '账号云端存储',
            value: '暂无法读取',
            subtitle: '请检查账号验证和网络连接，然后刷新重试',
          ),
          data: (stats) => stats == null
              ? SummaryCard(
                  icon: Icons.cloud_off_outlined,
                  title: '账号云端存储',
                  value: session.loading ? '验证中' : '不可用',
                  subtitle:
                      session.isDemo ? '演示模式不提供账号存储统计' : '登录并完成当前账号验证后可读取云端统计',
                )
              : _CloudStorageSummary(stats: stats),
        ),
        const SizedBox(height: 12),
        local.when(
          skipLoadingOnRefresh: false,
          skipLoadingOnReload: false,
          loading: () => const SummaryCard(
            icon: Icons.sd_storage_outlined,
            title: '本机存储快照',
            value: '测量中',
            subtitle: '正在读取当前本地分区的数据库和媒体文件',
          ),
          error: (_, __) => const SummaryCard(
            icon: Icons.sd_storage_outlined,
            title: '本机存储快照',
            value: '测量失败',
            subtitle: '未使用云端或估算值替代，请刷新重试',
          ),
          data: (stats) => stats == null
              ? const SummaryCard(
                  icon: Icons.sd_storage_outlined,
                  title: '本机存储快照',
                  value: '不可用',
                  subtitle: kIsWeb
                      ? '浏览器不支持原生数据库与媒体目录测量'
                      : '仅原生本地分区支持测量；账号模式需先完成身份验证',
                )
              : _LocalStorageSummary(stats: stats),
        ),
        const SizedBox(height: 12),
        SettingsSection(
          children: [
            SettingsInfoTile(
              icon: Icons.folder_copy_outlined,
              title: '媒体文件索引',
              subtitle: '复制当前记录附件路径索引，辅助核对媒体文件',
              trailing: const _StatusPill(label: '复制'),
              onTap: () => _copyAttachmentIndex(context, ref),
            ),
          ],
        ),
      ],
    );
  }
}

class _CloudStorageSummary extends StatelessWidget {
  const _CloudStorageSummary({required this.stats});

  final AccountStorageStats stats;

  @override
  Widget build(BuildContext context) {
    final complete = stats.hasDetailedMeasurement &&
        stats.measurementComplete &&
        stats.warnings.isEmpty;
    final empty = complete && stats.totalBytes == 0 && stats.petCount == 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SummaryCard(
          icon: Icons.cloud_outlined,
          title: '账号云端存储',
          value:
              '${complete ? '' : '参考 '}${formatStorageBytes(stats.totalBytes)}',
          subtitle: !stats.hasDetailedMeasurement
              ? '旧版统计缺少完整测量字段，汇总仅供参考'
              : '${empty ? '暂无云端数据' : '${stats.petCount} 个宠物 · ${stats.recordCount} 条记录'}\n'
                  '数据库行序列化字节 + 媒体文件 + 待上传临时文件。'
                  '不含凭据内容、上传回执或锁文件，不代表 SQLite 文件大小。',
        ),
        const SizedBox(height: 12),
        SettingsSection(children: [
          _StorageMetric(
            icon: Icons.data_object_outlined,
            title: '云端数据库序列化',
            value: _measuredBytes(stats.structuredBytes),
          ),
          if (stats.accountStructuredBytes != null) ...[
            const SettingsDivider(),
            _StorageMetric(
              icon: Icons.manage_accounts_outlined,
              title: '其中账号公共数据',
              value: _measuredBytes(stats.accountStructuredBytes),
            ),
          ],
          const SettingsDivider(),
          _StorageMetric(
            icon: Icons.perm_media_outlined,
            title: '云端媒体文件',
            value: '${formatStorageBytes(stats.mediaBytes)} · '
                '${stats.mediaFileCount == null ? '文件数未提供' : '${stats.mediaFileCount} 个文件'}',
          ),
          const SettingsDivider(),
          _StorageMetric(
            icon: Icons.folder_outlined,
            title: '未归属宠物的媒体（已计入媒体）',
            value: _measuredBytes(stats.unassignedMediaBytes),
          ),
          const SettingsDivider(),
          _StorageMetric(
            icon: Icons.cloud_upload_outlined,
            title: '云端待上传临时文件（已计入总计）',
            value: _measuredBytes(stats.pendingUploadBytes),
          ),
          if (!complete) ...[
            const SettingsDivider(),
            const SettingsInfoTile(
              icon: Icons.info_outline,
              title: '云端统计不完整',
              subtitle: '部分项目未能确认，当前数值不能代表完整占用；可刷新重试',
            ),
          ],
        ]),
        for (final pet in stats.pets) ...[
          const SizedBox(height: 12),
          SettingsSection(children: [
            _StorageMetric(
              icon: Icons.pets_outlined,
              title: pet.name,
              value: '宠物小计 ${formatStorageBytes(pet.totalBytes)}（不含账号公共数据）',
            ),
            const SettingsDivider(),
            _StorageMetric(
              icon: Icons.list_alt_outlined,
              title: '宠物记录与文件',
              value:
                  '${pet.recordCount} 条记录 · 媒体 ${formatStorageBytes(pet.mediaBytes)}',
            ),
            for (final entry in pet.categories.entries) ...[
              const SettingsDivider(),
              _StorageMetric(
                icon: Icons.list_alt_outlined,
                title: _storageCategoryLabel(entry.key),
                value:
                    '${entry.value.count} 项 · ${formatStorageBytes(entry.value.bytes)}',
              ),
            ],
          ]),
        ],
      ],
    );
  }
}

class _LocalStorageSummary extends StatelessWidget {
  const _LocalStorageSummary({required this.stats});

  final LocalStorageStats stats;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SummaryCard(
          icon: Icons.sd_storage_outlined,
          title: '本机存储快照',
          value: '${stats.measurementComplete ? '' : '已测得 '}'
              '${formatStorageBytes(stats.totalBytes)}',
          subtitle:
              '${stats.totalBytes == 0 && stats.measurementComplete ? '暂无本机数据\n' : ''}'
              '当前本地分区的数据库行序列化字节 + 媒体文件长度。'
              '不含全部偏好或缓存，不代表 SQLite 文件或磁盘分配大小。',
        ),
        const SizedBox(height: 12),
        SettingsSection(children: [
          _StorageMetric(
            icon: Icons.data_object_outlined,
            title: '本机数据库序列化',
            value: formatStorageBytes(stats.structuredBytes),
          ),
          const SettingsDivider(),
          _StorageMetric(
            icon: Icons.perm_media_outlined,
            title: '本机媒体文件',
            value:
                '${formatStorageBytes(stats.mediaBytes)} · ${stats.fileCount} 个文件',
          ),
          const SettingsDivider(),
          _StorageMetric(
            icon: Icons.folder_outlined,
            title: '未索引文件（已计入媒体）',
            value: '${formatStorageBytes(stats.unindexedMediaBytes)} · '
                '${stats.unindexedFileCount} 个文件',
          ),
          const SettingsDivider(),
          _StorageMetric(
            icon: Icons.cloud_upload_outlined,
            title: '待确认上传文件（已计入媒体）',
            value: formatStorageBytes(stats.pendingMediaBytes),
          ),
          if (!stats.measurementComplete) ...[
            const SettingsDivider(),
            SettingsInfoTile(
              icon: Icons.info_outline,
              title: '本机测量不完整',
              subtitle: '缺失 ${stats.missingFileCount} 项 · '
                  '安全跳过 ${stats.unsafeEntryCount} 项 · '
                  '测量时变化 ${stats.changedFileCount} 项',
            ),
          ],
        ]),
      ],
    );
  }
}

class _StorageMetric extends StatelessWidget {
  const _StorageMetric({
    required this.icon,
    required this.title,
    required this.value,
  });

  final IconData icon;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) =>
      SettingsInfoTile(icon: icon, title: title, subtitle: value);
}

String _measuredBytes(int? bytes) =>
    bytes == null ? '未提供' : formatStorageBytes(bytes);

String _storageCategoryLabel(String category) => switch (category) {
      'weights' => '体重记录',
      'expenses' => '花费记录',
      'events' => '事件记录',
      'media' => '媒体文件与元数据',
      'profile' => '宠物档案',
      'settings' => '账号设置',
      'tags' => '标签数据',
      'sync' => '同步数据',
      _ => '其他数据',
    };

class DataCleanupScreen extends ConsumerWidget {
  const DataCleanupScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshot = _buildSnapshot(ref);
    final attachments = _collectAttachments(ref);
    final emptyCount =
        attachments.where((item) => item.path.trim().isEmpty).length;
    final duplicateCount = _duplicateAttachmentCount(attachments);
    final orphanScan = ref.watch(orphanMediaScanProvider);

    return SettingsSubpageScaffold(
      title: '数据清理',
      subtitle: '扫描无效附件、重复引用和临时数据',
      children: [
        SummaryCard(
          icon: Icons.cleaning_services_outlined,
          title: '清理扫描',
          value: '${emptyCount + duplicateCount} 项',
          subtitle: '空附件 $emptyCount · 重复引用 $duplicateCount',
        ),
        const SizedBox(height: 12),
        SettingsSection(
          children: [
            _MetricTile(
              icon: Icons.link_off_outlined,
              title: '空附件引用',
              value: '$emptyCount 个',
              subtitle: emptyCount == 0 ? '无需处理' : '可在清理执行流中移除',
            ),
            const SettingsDivider(),
            _MetricTile(
              icon: Icons.copy_all_outlined,
              title: '重复附件引用',
              value: '$duplicateCount 个',
              subtitle: duplicateCount == 0 ? '无需处理' : '保留记录，仅提示复用路径',
            ),
            const SettingsDivider(),
            orphanScan.when(
              skipLoadingOnRefresh: false,
              skipLoadingOnReload: false,
              loading: () => const _MetricTile(
                icon: Icons.perm_media_outlined,
                title: '孤儿媒体文件',
                value: '检查中',
                subtitle: '正在检查当前账号的媒体保护状态',
              ),
              error: (_, __) => const _MetricTile(
                icon: Icons.perm_media_outlined,
                title: '孤儿媒体文件',
                value: '检查失败',
                subtitle: '无法确认媒体状态，文件保持不变；请刷新重试',
              ),
              data: (result) => _MetricTile(
                icon: Icons.perm_media_outlined,
                title: '孤儿媒体文件',
                value: result.available ? '${result.count} 个' : '不可用',
                subtitle: result.available
                    ? '可释放 ${_formatBytes(result.totalBytes)}'
                    : result.reason ?? '当前平台不能扫描本地媒体目录',
              ),
            ),
            const SettingsDivider(),
            _MetricTile(
              icon: Icons.receipt_long_outlined,
              title: '系统日志',
              value: '${snapshot.systemLogCount} 条',
              subtitle: '可按设置选择是否在明细显示',
            ),
          ],
        ),
        const SizedBox(height: 12),
        SettingsSection(
          children: [
            SettingsInfoTile(
              icon: Icons.playlist_remove_outlined,
              title: '清理空附件引用',
              subtitle: emptyCount == 0 ? '当前没有可清理项' : '执行前会再次确认影响范围',
              trailing: _StatusPill(label: emptyCount == 0 ? '已干净' : '待确认'),
              onTap: emptyCount == 0
                  ? null
                  : () => _confirmClearEmptyAttachments(context, ref),
            ),
            const SettingsDivider(),
            orphanScan.when(
              skipLoadingOnRefresh: false,
              skipLoadingOnReload: false,
              loading: () => const SettingsInfoTile(
                icon: Icons.delete_forever_outlined,
                title: '删除孤儿媒体文件',
                subtitle: '媒体保护状态检查中，文件保持不变',
              ),
              error: (_, __) => const SettingsInfoTile(
                icon: Icons.delete_forever_outlined,
                title: '删除孤儿媒体文件',
                subtitle: '检查失败，不能删除文件；请刷新重试',
              ),
              data: (result) {
                final enabled = result.available && result.files.isNotEmpty;
                return SettingsInfoTile(
                  icon: Icons.delete_forever_outlined,
                  title: '删除孤儿媒体文件',
                  subtitle: result.reason ??
                      (result.available
                          ? '仅回收已结束使用且没有记录引用的本机媒体，云端文件保持不变'
                          : '当前平台不能扫描本地媒体目录'),
                  trailing: _StatusPill(
                    label: result.available ? '${result.count} 个' : '不可用',
                  ),
                  onTap: enabled
                      ? () => _confirmDeleteOrphanMedia(
                            context,
                            ref,
                            result.files,
                          )
                      : null,
                );
              },
            ),
            const SettingsDivider(),
            SettingsInfoTile(
              icon: Icons.refresh,
              title: '刷新媒体保护状态',
              subtitle: '重新检查当前账号的媒体文件保护状态',
              onTap: orphanScan.isLoading
                  ? null
                  : () => ref.invalidate(orphanMediaScanProvider),
            ),
            const SettingsDivider(),
            SettingsInfoTile(
              icon: Icons.delete_sweep_outlined,
              title: '复制清理报告',
              subtitle: '导出扫描结果，用于对照 Web 或后端清理策略',
              trailing: const _StatusPill(label: '复制'),
              onTap: () => _copyCleanupReport(context, ref),
            ),
          ],
        ),
      ],
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.icon,
    required this.title,
    required this.value,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String value;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return SettingsInfoTile(
      icon: icon,
      title: title,
      subtitle: subtitle ?? value,
      trailing: Text(
        value,
        style: TextStyle(
          color: HayPetText.primary(context),
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label});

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
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _DataSnapshot {
  const _DataSnapshot({
    required this.petCount,
    required this.weightCount,
    required this.expenseCount,
    required this.eventCount,
    required this.attachmentCount,
    required this.systemLogCount,
  });

  final int petCount;
  final int weightCount;
  final int expenseCount;
  final int eventCount;
  final int attachmentCount;
  final int systemLogCount;

  int get recordCount => weightCount + expenseCount + eventCount;
}

class _AttachmentInfo {
  const _AttachmentInfo({
    required this.icon,
    required this.title,
    required this.dateText,
    required this.path,
  });

  final IconData icon;
  final String title;
  final String dateText;
  final String path;
}

_DataSnapshot _buildSnapshot(WidgetRef ref) {
  final petState = ref.watch(petStateProvider);
  final weightState = ref.watch(weightStateProvider);
  final expenseState = ref.watch(expenseStateProvider);
  final eventState = ref.watch(eventStateProvider);
  final attachments = _collectAttachments(ref);

  return _DataSnapshot(
    petCount: petState.pets.length,
    weightCount: weightState.records.length,
    expenseCount: expenseState.records.length,
    eventCount: eventState.records.length,
    attachmentCount: attachments.length,
    systemLogCount:
        eventState.records.where((record) => record.isSystem).length,
  );
}

List<_AttachmentInfo> _collectAttachments(WidgetRef ref) {
  final weightState = ref.watch(weightStateProvider);
  final expenseState = ref.watch(expenseStateProvider);
  final eventState = ref.watch(eventStateProvider);
  final taxonomy = TaxonomyResolver(ref.watch(petConfigProvider).config);

  final items = <_AttachmentInfo>[];
  for (final record in weightState.records) {
    for (final image in record.images) {
      items.add(
        _AttachmentInfo(
          icon: Icons.monitor_weight_outlined,
          title: '体重记录附件',
          dateText: _dateText(record.date),
          path: image,
        ),
      );
    }
  }
  for (final record in expenseState.records) {
    for (final image in record.images) {
      items.add(
        _AttachmentInfo(
          icon: Icons.payments_outlined,
          title: '${taxonomy.expenseLabel(record.category)}附件',
          dateText: _dateText(record.date),
          path: image,
        ),
      );
    }
  }
  for (final record in eventState.records) {
    for (final image in record.images) {
      items.add(
        _AttachmentInfo(
          icon: Icons.event_note_outlined,
          title:
              '${record.description.isEmpty ? '事件记录' : record.description}附件',
          dateText: _dateText(record.date),
          path: image,
        ),
      );
    }
  }
  return items;
}

int _duplicateAttachmentCount(List<_AttachmentInfo> attachments) {
  final seen = <String>{};
  var duplicates = 0;
  for (final item in attachments) {
    final path = item.path.trim();
    if (path.isEmpty) continue;
    if (!seen.add(path)) duplicates += 1;
  }
  return duplicates;
}

Set<String> _referencedAttachmentPaths(WidgetRef ref) {
  return _collectAttachments(ref)
      .map((item) => item.path.trim())
      .where((path) => path.isNotEmpty)
      .toSet();
}

String _formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
}

String _dateText(String value) {
  final date = DateTime.tryParse(value);
  if (date == null) return value;
  return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}

String _themeLabel(HayPetThemeMode mode) {
  return switch (mode) {
    HayPetThemeMode.light => '浅色',
    HayPetThemeMode.dark => '深色',
    HayPetThemeMode.system => '跟随系统',
  };
}

String _languageLabel(HayPetLanguage language) {
  return switch (language) {
    HayPetLanguage.zhCN => '简体中文',
    HayPetLanguage.en => 'English',
  };
}

Map<String, dynamic> _buildDataExport(WidgetRef ref) {
  final petState = ref.read(petStateProvider);
  final weightState = ref.read(weightStateProvider);
  final expenseState = ref.read(expenseStateProvider);
  final eventState = ref.read(eventStateProvider);
  final settings = ref.read(settingsProvider);
  final sync = ref.read(syncBackupProvider);
  final attachments = _collectAttachments(ref);

  return {
    'schema': 'haypet.flutter.export.v1',
    'exported_at': DateTime.now().toIso8601String(),
    'summary': {
      'pets': petState.pets.length,
      'weights': weightState.records.length,
      'expenses': expenseState.records.length,
      'events': eventState.records.length,
      'attachments': attachments.length,
    },
    'settings': _buildConfigExport(ref),
    'pets': petState.pets
        .map((pet) => {
              ...pet.toJson(),
              'created_at': pet.createdAt.toIso8601String(),
              'updated_at': pet.updatedAt.toIso8601String(),
            })
        .toList(),
    'weights': weightState.records.map(_weightToJson).toList(),
    'expenses': expenseState.records.map(_expenseToJson).toList(),
    'events': eventState.records.map(_eventToJson).toList(),
    'attachments': attachments.map(_attachmentToJson).toList(),
    'sync': {'auto_sync': sync.autoSync},
    'notes': '当前 Flutter 导出用于迁移和排查；导入写入流程需经过预检后单独确认。',
    'settings_snapshot': {
      'weight_unit': settings.weightUnit.label,
      'date_format': settings.dateFormat,
      'theme': settings.themeMode.name,
      'language': settings.language.name,
    },
  };
}

Map<String, dynamic> _buildConfigExport(WidgetRef ref) {
  final settings = ref.read(settingsProvider);
  final sync = ref.read(syncBackupProvider);
  return {
    'schema': 'haypet.flutter.config.v1',
    'exported_at': DateTime.now().toIso8601String(),
    'weight_unit': settings.weightUnit.label,
    'date_format': settings.dateFormat,
    'theme': settings.themeMode.name,
    'language': switch (settings.language) {
      HayPetLanguage.zhCN => 'zh-CN',
      HayPetLanguage.en => 'en',
    },
    'show_system_logs': settings.showSystemLogs,
    'auto_sync': sync.autoSync,
    'media': {
      'max_avatar_size': settings.media.maxAvatarSize,
      'max_cover_size': settings.media.maxCoverSize,
      'max_record_photo_size': settings.media.maxRecordPhotoSize,
      'max_album_size': settings.media.maxAlbumSize,
      'max_video_size': settings.media.maxVideoSize,
      'allow_video': settings.media.allowVideo,
    },
  };
}

Map<String, dynamic> _weightToJson(WeightRecord record) {
  return {
    'id': record.id,
    'pet_id': record.petId,
    'weight': record.weight,
    'unit': record.unit,
    'date': record.date,
    'notes': record.notes,
    'images': record.images,
    'created_at': record.createdAt.toIso8601String(),
    'updated_at': record.updatedAt.toIso8601String(),
  };
}

Map<String, dynamic> _expenseToJson(ExpenseRecord record) {
  return {
    'id': record.id,
    'pet_id': record.petId,
    'amount': record.amount,
    'category': record.category,
    'date': record.date,
    'notes': record.notes,
    'images': record.images,
    'created_at': record.createdAt.toIso8601String(),
    'updated_at': record.updatedAt.toIso8601String(),
  };
}

Map<String, dynamic> _eventToJson(EventRecord record) {
  return {
    'id': record.id,
    'pet_id': record.petId,
    'record_type': record.recordType,
    'description': record.description,
    'date': record.date,
    'notes': record.notes,
    'images': record.images,
    'event_category': record.eventCategory,
    'recurrence_type': record.recurrenceType,
    'recurrence_interval': record.recurrenceInterval,
    'reminder_time': record.reminderTime,
    'total_checkins': record.totalCheckins,
    'missed_count': record.missedCount,
    'streak': record.streak,
    'last_checkin_date': record.lastCheckinDate,
    'parent_task_id': record.parentTaskId,
    'checkin_date': record.checkinDate,
    'next_due_date': record.nextDueDate,
    'created_at': record.createdAt.toIso8601String(),
    'updated_at': record.updatedAt.toIso8601String(),
  };
}

Map<String, dynamic> _attachmentToJson(_AttachmentInfo item) {
  return {
    'source': item.title,
    'date': item.dateText,
    'path': item.path,
  };
}

String _prettyJson(Object data) {
  return const JsonEncoder.withIndent('  ').convert(data);
}

Future<void> _exportJsonFile(BuildContext context, WidgetRef ref) async {
  final session = ref.read(sessionProvider);
  if (session.isDemo) return;
  final bytes = ref.read(dataModeProvider).isReal
      ? Uint8List.fromList(
          utf8.encode(
            _prettyJson(await ref
                .read(accountApiClientProvider)
                .get('/data/export?format=json')),
          ),
        )
      : Uint8List.fromList(utf8.encode(_prettyJson(_buildDataExport(ref))));
  if (!context.mounted || !identical(session, ref.read(sessionProvider))) {
    return;
  }
  final fileName = _exportFileName('json');
  final saved = await saveExportBytes(
    bytes: bytes,
    fileName: fileName,
    mimeType: 'application/json',
  );
  if (!context.mounted) return;
  _showInfo(context, '已导出 $saved');
}

Future<void> _exportMediaArchive(BuildContext context, WidgetRef ref) async {
  final session = ref.read(sessionProvider);
  if (session.isDemo) return;
  if (ref.read(dataModeProvider).isReal) {
    final bytes = await ref
        .read(accountApiClientProvider)
        .getBytes('/data/export?format=zip');
    if (!context.mounted || !identical(session, ref.read(sessionProvider))) {
      return;
    }
    final saved = await saveExportBytes(
      bytes: Uint8List.fromList(bytes),
      fileName: _exportFileName('zip'),
      mimeType: 'application/zip',
    );
    if (!context.mounted) return;
    _showInfo(context, '已导出 $saved');
    return;
  }
  final archive = Archive();
  final dataBytes = utf8.encode(_prettyJson(_buildDataExport(ref)));
  final mediaBytes = utf8.encode(_prettyJson({
    'schema': 'haypet.flutter.media-manifest.v1',
    'exported_at': DateTime.now().toIso8601String(),
    'items': _collectAttachments(ref).map(_attachmentToJson).toList(),
    'note': '当前 Flutter 记录保存的是媒体路径或 URL。可访问的二进制媒体文件接入文件系统后再内嵌。',
  }));
  archive.addFile(ArchiveFile('haypet-data.json', dataBytes.length, dataBytes));
  archive.addFile(
    ArchiveFile('media-manifest.json', mediaBytes.length, mediaBytes),
  );
  final zipBytes = ZipEncoder().encode(archive);
  if (zipBytes == null) {
    _showInfo(context, '压缩包生成失败');
    return;
  }
  final fileName = _exportFileName('zip');
  final saved = await saveExportBytes(
    bytes: Uint8List.fromList(zipBytes),
    fileName: fileName,
    mimeType: 'application/zip',
  );
  if (!context.mounted) return;
  _showInfo(context, '已导出 $saved');
}

Future<void> _copyConfigExport(BuildContext context, WidgetRef ref) async {
  if (ref.read(sessionProvider).isDemo) return;
  await Clipboard.setData(
      ClipboardData(text: _prettyJson(_buildConfigExport(ref))));
  if (!context.mounted) return;
  _showInfo(context, '已复制配置 JSON');
}

Future<void> _copyAttachmentIndex(BuildContext context, WidgetRef ref) async {
  final attachments = _collectAttachments(ref).map(_attachmentToJson).toList();
  await Clipboard.setData(
    ClipboardData(
      text: _prettyJson({
        'schema': 'haypet.flutter.attachments.v1',
        'exported_at': DateTime.now().toIso8601String(),
        'count': attachments.length,
        'items': attachments,
      }),
    ),
  );
  if (!context.mounted) return;
  _showInfo(context, '已复制附件索引');
}

Future<void> _copyCleanupReport(BuildContext context, WidgetRef ref) async {
  final attachments = _collectAttachments(ref);
  final empty = attachments.where((item) => item.path.trim().isEmpty).toList();
  final seen = <String>{};
  final duplicates = <_AttachmentInfo>[];
  for (final item in attachments) {
    final path = item.path.trim();
    if (path.isEmpty) continue;
    if (!seen.add(path)) duplicates.add(item);
  }
  await Clipboard.setData(
    ClipboardData(
      text: _prettyJson({
        'schema': 'haypet.flutter.cleanup-report.v1',
        'exported_at': DateTime.now().toIso8601String(),
        'empty_attachments': empty.map(_attachmentToJson).toList(),
        'duplicate_attachments': duplicates.map(_attachmentToJson).toList(),
        'referenced_attachment_paths': _referencedAttachmentPaths(ref).toList(),
      }),
    ),
  );
  if (!context.mounted) return;
  _showInfo(context, '已复制清理报告');
}

Future<void> _confirmDeleteOrphanMedia(
  BuildContext context,
  WidgetRef ref,
  List<OrphanMediaFile> files,
) {
  final store = ref.read(syncChangeStoreProvider);
  final session = ref.read(sessionProvider);
  final pageContext = context;
  var deleting = false;
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => StatefulBuilder(builder: (context, setState) {
      return PopScope(
          canPop: !deleting,
          child: AlertDialog(
            title: const Text('删除孤儿媒体文件'),
            content: Text(
              '将回收当前账号 ${files.length} 个已结束使用且没有记录引用的本机媒体文件，预计释放 ${_formatBytes(files.fold<int>(0, (total, file) => total + file.sizeBytes))}。云端文件、业务记录和受保护的媒体保持不变。',
            ),
            actions: [
              TextButton(
                onPressed: deleting ? null : () => Navigator.of(context).pop(),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: deleting
                    ? null
                    : () async {
                        setState(() => deleting = true);
                        final navigator = Navigator.of(context);
                        final messenger = ScaffoldMessenger.of(context);
                        String message;
                        try {
                          if (!identical(ref.read(sessionProvider), session) ||
                              !identical(
                                  ref.read(syncChangeStoreProvider), store)) {
                            throw StateError('登录账号已变更，请重新扫描后重试');
                          }
                          final count = await deleteOrphanMediaFiles(files,
                              changeStore: store);
                          message = '已回收 $count 个本机媒体文件';
                        } catch (error) {
                          message = error is StateError
                              ? error.message.toString()
                              : '媒体清理失败，请重新扫描后重试';
                        }
                        if (!context.mounted) return;
                        if (pageContext.mounted &&
                            identical(ref.read(sessionProvider), session) &&
                            identical(
                                ref.read(syncChangeStoreProvider), store)) {
                          ref.invalidate(orphanMediaScanProvider);
                          ref.invalidate(localStorageStatsProvider);
                        } else {
                          message = '账号或页面已变更，请重新查看清理结果';
                        }
                        navigator.pop();
                        messenger
                            .showSnackBar(SnackBar(content: Text(message)));
                      },
                child: const Text('删除'),
              ),
            ],
          ));
    }),
  );
}

Future<void> _pickImportFilePreview(BuildContext context, WidgetRef ref) async {
  final session = ref.read(sessionProvider);
  if (session.isDemo) return;
  final result = await FilePicker.platform.pickFiles(
    type: FileType.custom,
    allowedExtensions: const ['json', 'zip'],
    allowMultiple: false,
    withData: true,
  );
  if (!context.mounted ||
      !identical(ref.read(sessionProvider), session) ||
      result == null ||
      result.files.isEmpty) {
    return;
  }
  final file = result.files.first;
  final bytes = file.bytes;
  if (bytes == null) {
    _showInfo(context, '未读取到文件内容');
    return;
  }
  try {
    final package = parseDataImportPackage(file.name, bytes);
    _showImportPreviewResult(context, ref: ref, package: package);
  } catch (error) {
    _showImportPreviewError(context, '导入预检失败：$error');
  }
}

void _showImportPreviewResult(
  BuildContext context, {
  required WidgetRef? ref,
  required DataImportPackage package,
}) {
  showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('导入预检结果'),
      content: Text(
          '预检通过：${package.summaryText}\n\n写入模式：只写入当前宠物的新记录；其他宠物、缺失 ID 或重复记录会跳过。'),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: ref == null
              ? null
              : () async {
                  final navigator = Navigator.of(context);
                  final messenger = ScaffoldMessenger.of(context);
                  final result = await _applyDataImport(ref, package);
                  navigator.pop();
                  messenger.showSnackBar(
                    SnackBar(content: Text(result.summaryText)),
                  );
                },
          child: const Text('写入可导入记录'),
        ),
      ],
    ),
  );
}

void _showImportPreviewError(BuildContext context, String message) {
  showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('导入预检结果'),
      content: Text(message),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('知道了'),
        ),
      ],
    ),
  );
}

class _DataImportApplyResult {
  const _DataImportApplyResult({
    this.pets = 0,
    required this.weights,
    required this.expenses,
    required this.events,
    required this.skipped,
    this.photos = 0,
  });

  final int pets;
  final int weights;
  final int expenses;
  final int events;
  final int skipped;
  final int photos;

  String get summaryText =>
      '导入完成：宠物 $pets · 体重 $weights · 花费 $expenses · 事件 $events · 媒体 $photos · 跳过 $skipped';
}

Future<_DataImportApplyResult> _applyDataImport(
  WidgetRef ref,
  DataImportPackage package,
) async {
  if (ref.read(sessionProvider).isDemo) {
    throw StateError('请退出演示后导入记录');
  }
  if (ref.read(dataModeProvider).isReal) {
    final session = ref.read(sessionProvider);
    final response = await ref.read(accountApiClientProvider).uploadBytes(
      '/data/import',
      fieldName: 'file',
      filename: package.sourceName,
      bytes: package.rawBytes,
      fields: const {'strategy': 'skip'},
    ) as Map<String, dynamic>;
    if (!identical(session, ref.read(sessionProvider))) {
      throw StateError('账号状态已变化，请重新操作');
    }
    final counts = Map<String, dynamic>.from(response['counts'] as Map);
    await ref.read(petStateProvider.notifier).loadPets();
    return _DataImportApplyResult(
      pets: _intValue(counts['pets'], 0),
      weights: _intValue(counts['weights'], 0),
      expenses: _intValue(counts['expenses'], 0),
      events: _intValue(counts['events'], 0),
      photos: _intValue(counts['photos'], 0),
      skipped: _intValue(counts['skipped'], 0),
    );
  }
  final activePetId = ref.read(petStateProvider).activePet?.id;
  final existingWeights =
      ref.read(weightStateProvider).records.map((record) => record.id).toSet();
  final existingExpenses =
      ref.read(expenseStateProvider).records.map((record) => record.id).toSet();
  final existingEvents =
      ref.read(eventStateProvider).records.map((record) => record.id).toSet();

  var weights = 0;
  var expenses = 0;
  var events = 0;
  var skipped = 0;

  for (final row in package.weights) {
    final petId = row['pet_id']?.toString();
    final id = row['id']?.toString();
    if (petId == null ||
        id == null ||
        petId != activePetId ||
        existingWeights.contains(id)) {
      skipped += 1;
      continue;
    }
    await ref.read(weightStateProvider.notifier).addWeight(
          WeightDraft(
            weight: _doubleValue(row['weight'], 0),
            unit: row['unit']?.toString() ?? 'g',
            date: row['date']?.toString() ?? DateTime.now().toIso8601String(),
            notes: row['notes']?.toString(),
            images: _stringList(row['images']),
          ),
        );
    weights += 1;
    existingWeights.add(id);
  }

  for (final row in package.expenses) {
    final petId = row['pet_id']?.toString();
    final id = row['id']?.toString();
    if (petId == null ||
        id == null ||
        petId != activePetId ||
        existingExpenses.contains(id)) {
      skipped += 1;
      continue;
    }
    await ref.read(expenseStateProvider.notifier).addRecord(
          ExpenseDraft(
            amount: _doubleValue(row['amount'], 0),
            category: row['category']?.toString() ?? 'other',
            date: row['date']?.toString() ?? DateTime.now().toIso8601String(),
            notes: row['notes']?.toString(),
            images: _stringList(row['images']),
          ),
        );
    expenses += 1;
    existingExpenses.add(id);
  }

  for (final row in package.events) {
    final petId = row['pet_id']?.toString();
    final id = row['id']?.toString();
    if (petId == null ||
        id == null ||
        petId != activePetId ||
        existingEvents.contains(id)) {
      skipped += 1;
      continue;
    }
    await ref.read(eventStateProvider.notifier).addRecord(
          EventDraft(
            recordType: row['record_type']?.toString() ?? 'other',
            description: row['description']?.toString() ?? '',
            date: row['date']?.toString() ?? DateTime.now().toIso8601String(),
            notes: row['notes']?.toString(),
            images: _stringList(row['images']),
            eventCategory: row['event_category']?.toString() ?? 'normal',
            recurrenceType: row['recurrence_type']?.toString() ?? 'none',
            recurrenceInterval: _intValue(row['recurrence_interval'], 1),
            reminderTime: row['reminder_time']?.toString(),
            nextDueDate: row['next_due_date']?.toString(),
            totalCheckins: _intValue(row['total_checkins'], 0),
            missedCount: _intValue(row['missed_count'], 0),
            streak: _intValue(row['streak'], 0),
            lastCheckinDate: row['last_checkin_date']?.toString(),
            parentTaskId: row['parent_task_id']?.toString(),
            checkinDate: row['checkin_date']?.toString(),
          ),
        );
    events += 1;
    existingEvents.add(id);
  }

  return _DataImportApplyResult(
    weights: weights,
    expenses: expenses,
    events: events,
    skipped: skipped,
  );
}

double _doubleValue(Object? value, double fallback) {
  return value is num ? value.toDouble() : fallback;
}

List<String> _stringList(Object? value) {
  if (value is! List) return const [];
  return value.map((item) => item.toString()).toList();
}

String _exportFileName(String extension) {
  final now = DateTime.now();
  final stamp =
      '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}${now.second.toString().padLeft(2, '0')}';
  return 'haypet-export-$stamp.$extension';
}

Future<void> _showConfigImportDialog(BuildContext context, WidgetRef ref) {
  if (ref.read(sessionProvider).isDemo) return Future.value();
  final controller = TextEditingController();
  return showDialog<void>(
    context: context,
    builder: (context) {
      return AlertDialog(
        title: const Text('导入配置'),
        content: SizedBox(
          width: 420,
          child: TextField(
            controller: controller,
            minLines: 6,
            maxLines: 10,
            decoration: const InputDecoration(
              hintText: '粘贴配置 JSON',
              border: OutlineInputBorder(),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () async {
              final navigator = Navigator.of(context);
              final messenger = ScaffoldMessenger.of(context);
              final result = await _applyConfigImport(ref, controller.text);
              navigator.pop();
              messenger.showSnackBar(SnackBar(content: Text(result)));
            },
            child: const Text('导入'),
          ),
        ],
      );
    },
  ).whenComplete(controller.dispose);
}

Future<String> _applyConfigImport(WidgetRef ref, String text) async {
  if (ref.read(sessionProvider).isDemo) return '请退出演示后导入配置';
  try {
    final data = jsonDecode(text);
    if (data is! Map<String, dynamic>) return '配置 JSON 格式不正确';
    final settingsNotifier = ref.read(settingsProvider.notifier);
    final syncNotifier = ref.read(syncBackupProvider.notifier);

    final weightUnit = _weightUnitFromText(data['weight_unit']?.toString());
    if (weightUnit != null) await settingsNotifier.setWeightUnit(weightUnit);

    final dateFormat = data['date_format']?.toString();
    if (dateFormat != null && dateFormat.isNotEmpty) {
      await settingsNotifier.setDateFormat(dateFormat);
    }

    final theme = _themeFromText(data['theme']?.toString());
    if (theme != null) await settingsNotifier.setThemeMode(theme);

    final language = _languageFromText(data['language']?.toString());
    if (language != null) await settingsNotifier.setLanguage(language);

    final showSystemLogs = data['show_system_logs'];
    if (showSystemLogs is bool) {
      await settingsNotifier.setShowSystemLogs(showSystemLogs);
    }

    final media = data['media'];
    if (media is Map<String, dynamic>) {
      await settingsNotifier.updateMedia(
        MediaSettings(
          maxAvatarSize: _intValue(media['max_avatar_size'], 5),
          maxCoverSize: _intValue(media['max_cover_size'], 5),
          maxRecordPhotoSize: _intValue(media['max_record_photo_size'], 5),
          maxAlbumSize: _intValue(media['max_album_size'], 10),
          maxVideoSize: _intValue(media['max_video_size'], 50),
          allowVideo: media['allow_video'] is bool
              ? media['allow_video'] as bool
              : true,
        ),
      );
    }

    final autoSync = data['auto_sync'];
    if (autoSync is bool) await syncNotifier.setAutoSync(autoSync);
    return '配置已导入';
  } catch (error) {
    return '配置导入失败：$error';
  }
}

WeightUnit? _weightUnitFromText(String? value) {
  return switch (value) {
    'g' => WeightUnit.gram,
    'kg' => WeightUnit.kilogram,
    'lb' => WeightUnit.pound,
    _ => null,
  };
}

HayPetThemeMode? _themeFromText(String? value) {
  return switch (value) {
    'light' => HayPetThemeMode.light,
    'dark' => HayPetThemeMode.dark,
    'system' => HayPetThemeMode.system,
    _ => null,
  };
}

HayPetLanguage? _languageFromText(String? value) {
  return switch (value) {
    'zh-CN' || 'zhCN' => HayPetLanguage.zhCN,
    'en' => HayPetLanguage.en,
    _ => null,
  };
}

int _intValue(Object? value, int fallback) {
  return value is num ? value.toInt() : fallback;
}

Future<void> _confirmClearEmptyAttachments(
  BuildContext context,
  WidgetRef ref,
) {
  return showDialog<void>(
    context: context,
    builder: (context) {
      return AlertDialog(
        title: const Text('清理空附件引用'),
        content: const Text('此操作会移除记录中为空字符串的附件路径，不会删除记录本身。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () async {
              final navigator = Navigator.of(context);
              final messenger = ScaffoldMessenger.of(context);
              final count = await _clearEmptyAttachments(ref);
              navigator.pop();
              messenger.showSnackBar(
                SnackBar(content: Text('已清理 $count 个空附件引用')),
              );
            },
            child: const Text('清理'),
          ),
        ],
      );
    },
  );
}

Future<int> _clearEmptyAttachments(WidgetRef ref) async {
  var count = 0;
  final weightNotifier = ref.read(weightStateProvider.notifier);
  final expenseNotifier = ref.read(expenseStateProvider.notifier);
  final eventNotifier = ref.read(eventStateProvider.notifier);

  for (final record in ref.read(weightStateProvider).records) {
    final cleaned =
        record.images.where((item) => item.trim().isNotEmpty).toList();
    if (cleaned.length == record.images.length) continue;
    count += record.images.length - cleaned.length;
    await weightNotifier.updateWeight(
      record.id,
      WeightDraft(
        weight: record.weight,
        unit: record.unit,
        date: record.date,
        notes: record.notes,
        images: cleaned,
      ),
    );
  }

  for (final record in ref.read(expenseStateProvider).records) {
    final cleaned =
        record.images.where((item) => item.trim().isNotEmpty).toList();
    if (cleaned.length == record.images.length) continue;
    count += record.images.length - cleaned.length;
    await expenseNotifier.updateRecord(
      record.id,
      ExpenseDraft(
        amount: record.amount,
        category: record.category,
        date: record.date,
        notes: record.notes,
        images: cleaned,
      ),
    );
  }

  for (final record in ref.read(eventStateProvider).records) {
    final cleaned =
        record.images.where((item) => item.trim().isNotEmpty).toList();
    if (cleaned.length == record.images.length) continue;
    count += record.images.length - cleaned.length;
    await eventNotifier.updateRecord(
      record.id,
      EventDraft(
        recordType: record.recordType,
        description: record.description,
        date: record.date,
        notes: record.notes,
        images: cleaned,
        eventCategory: record.eventCategory,
        recurrenceType: record.recurrenceType,
        recurrenceInterval: record.recurrenceInterval,
        reminderTime: record.reminderTime,
        nextDueDate: record.nextDueDate,
        totalCheckins: record.totalCheckins,
        missedCount: record.missedCount,
        streak: record.streak,
        lastCheckinDate: record.lastCheckinDate,
        parentTaskId: record.parentTaskId,
        checkinDate: record.checkinDate,
      ),
    );
  }
  return count;
}

void _showInfo(BuildContext context, String text) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}
