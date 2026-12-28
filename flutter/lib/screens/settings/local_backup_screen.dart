import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/portable_backup_provider.dart';
import '../../providers/session_providers.dart';
import '../../providers/sync_backup_provider.dart';
import '../../services/cloud_backup_service.dart';
import 'settings_subpage_widgets.dart';

class LocalBackupScreen extends ConsumerStatefulWidget {
  const LocalBackupScreen({super.key});
  @override
  ConsumerState<LocalBackupScreen> createState() => _LocalBackupScreenState();
}

class _LocalBackupScreenState extends ConsumerState<LocalBackupScreen> {
  bool _busy = false;
  bool _current(SessionState session) =>
      mounted &&
      identical(ref.read(sessionProvider), session) &&
      ref.read(syncBackupProvider).serviceMode == SyncServiceMode.local;
  bool get _available =>
      ref.read(sessionProvider).isVisitor &&
      ref.read(syncBackupProvider).serviceMode == SyncServiceMode.local &&
      ref.read(portableBackupProvider).available;
  void _notice(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> _export() async {
    if (_busy || !_available) return;
    final session = ref.read(sessionProvider);
    setState(() => _busy = true);
    try {
      final package = await ref.read(portableBackupProvider).capture();
      if (!_current(session)) return;
      final path = await FilePicker.platform.saveFile(
          dialogTitle: '保存完整本机备份',
          fileName: package.fileName,
          type: FileType.custom,
          allowedExtensions: ['json'],
          bytes: package.bytes);
      if (_current(session) && path != null) _notice('完整备份已保存');
    } catch (_) {
      if (_current(session)) _notice('备份生成或保存失败，请检查数据和附件后重试');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _import() async {
    if (_busy || !_available) return;
    final session = ref.read(sessionProvider);
    setState(() => _busy = true);
    try {
      final picked = await FilePicker.platform.pickFiles(
          type: FileType.custom,
          allowedExtensions: ['json'],
          allowMultiple: false,
          withData: false,
          withReadStream: true);
      if (!_current(session) || picked == null || picked.files.isEmpty) return;
      final file = picked.files.single;
      if (file.size <= 0 ||
          file.size > CloudBackupService.maxBackupBytes ||
          file.readStream == null) {
        throw const FormatException('备份文件为空、过大或无法读取');
      }
      final buffer = BytesBuilder(copy: false);
      await for (final chunk in file.readStream!) {
        if (!_current(session)) return;
        if (buffer.length + chunk.length > CloudBackupService.maxBackupBytes) {
          throw const FormatException('备份超出安全大小上限');
        }
        buffer.add(chunk);
      }
      if (!mounted || !_current(session)) return;
      final plan = ref.read(portableBackupProvider).preview(buffer.takeBytes());
      final approved = await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                    title: const Text('完整备份恢复预检'),
                    content: SingleChildScrollView(child: Text(plan.summary)),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('取消')),
                      FilledButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: const Text('确认恢复'))
                    ],
                  )) ??
          false;
      if (!approved || !_current(session)) return;
      final result = await plan.restore();
      if (_current(session)) _notice(result);
    } catch (_) {
      if (_current(session)) {
        _notice('恢复未能确认：请检查完整 V2 包及是否存在记录冲突。旧版文件请使用数据管理入口。');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(sessionProvider);
    ref.watch(syncBackupProvider);
    final available = _available && !_busy;
    return SettingsSubpageScaffold(
        title: '完整本机备份',
        subtitle: '所有宠物、记录及本机附件，离线保存和迁移',
        children: [
          SettingsSection(children: [
            SettingsInfoTile(
                icon: Icons.file_upload_outlined,
                title: '导出完整备份',
                subtitle: '保存包含实际媒体内容的 V2 JSON 文件',
                onTap: available ? _export : null,
                trailing: const Icon(Icons.chevron_right)),
            const SettingsDivider(),
            SettingsInfoTile(
                icon: Icons.file_download_outlined,
                title: '恢复完整备份',
                subtitle: '选择本机 V2 文件、预检并确认，不覆盖冲突记录',
                onTap: available ? _import : null,
                trailing: const Icon(Icons.chevron_right)),
          ]),
          if (_busy)
            const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator())),
          if (!_available)
            const Padding(
                padding: EdgeInsets.all(16), child: Text('需启用离线模式并使用本机原生客户端')),
        ]);
  }
}
