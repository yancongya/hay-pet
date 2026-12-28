import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/session_providers.dart';
import '../../providers/portable_backup_provider.dart';
import '../../providers/sync_backup_provider.dart';
import '../../services/cloud_backup_service.dart';
import '../../utils/export_downloader.dart';
import 'settings_subpage_widgets.dart';

class RemoteBackupBrowserScreen extends ConsumerStatefulWidget {
  const RemoteBackupBrowserScreen({super.key});

  @override
  ConsumerState<RemoteBackupBrowserScreen> createState() =>
      _RemoteBackupBrowserScreenState();
}

class _RemoteBackupBrowserScreenState
    extends ConsumerState<RemoteBackupBrowserScreen> {
  List<RemoteBackupFile>? _files;
  String? _error;
  bool _busy = false;
  int _revision = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  bool _isCurrent(int revision, SyncBackupState source, SessionState session) {
    if (!mounted ||
        revision != _revision ||
        !identical(ref.read(sessionProvider), session)) {
      return false;
    }
    final current = ref.read(syncBackupProvider);
    return current.serviceMode == SyncServiceMode.backup &&
        source.backupServiceMode == current.backupServiceMode &&
        identical(source.backupConfig, current.backupConfig);
  }

  Future<void> _load() async {
    if (_busy) return;
    final source = ref.read(syncBackupProvider);
    final session = ref.read(sessionProvider);
    final revision = ++_revision;
    setState(() {
      _busy = true;
      _files = null;
      _error = null;
    });
    try {
      if (source.serviceMode != SyncServiceMode.backup ||
          !source.backupConfig.isConfigured(source.backupServiceMode)) {
        throw const FormatException('请先配置并启用备份服务');
      }
      final files = await ref.read(cloudBackupServiceProvider).listBackups(
          mode: source.backupServiceMode, config: source.backupConfig);
      if (_isCurrent(revision, source, session)) setState(() => _files = files);
    } catch (_) {
      if (_isCurrent(revision, source, session)) {
        setState(() => _error = '无法读取远端备份，请检查地址、权限或连接。');
      }
    } finally {
      if (mounted && revision == _revision) setState(() => _busy = false);
    }
  }

  Future<void> _download(RemoteBackupFile file) async {
    if (_busy) return;
    final source = ref.read(syncBackupProvider);
    final session = ref.read(sessionProvider);
    final revision = ++_revision;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (!CloudBackupService.isBackupName(file.name)) {
        throw const FormatException('文件名无效');
      }
      final bytes = await ref.read(cloudBackupServiceProvider).downloadBackup(
          mode: source.backupServiceMode,
          config: source.backupConfig,
          fileName: file.name);
      if (!_isCurrent(revision, source, session)) return;
      if (file.size != null && file.size != bytes.length) {
        throw const FormatException('远端文件长度已变化');
      }
      await _confirmSave(file, bytes, revision, source, session);
    } catch (_) {
      if (_isCurrent(revision, source, session)) {
        setState(() => _error = '下载失败或远端文件已变化，请刷新后重试。');
      }
    } finally {
      if (mounted && revision == _revision) setState(() => _busy = false);
    }
  }

  Future<void> _confirmSave(RemoteBackupFile file, Uint8List bytes,
      int revision, SyncBackupState source, SessionState session) async {
    final hash = sha256.convert(bytes).toString();
    PortableRestorePreview? preview;
    final adapter = ref.read(portableBackupProvider);
    if (adapter.available) {
      try {
        preview = adapter.preview(bytes);
      } catch (_) {/* Legacy/invalid file is save-only. */}
    }
    final plan = preview;
    final action = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
              title: const Text('下载完成'),
              content: SelectableText(
                  '${file.name}\n${bytes.length} 字节\nSHA-256：$hash\n\n${plan?.summary ?? '此文件尚不能通过完整恢复预检，仅保存文件，不会替换或写入当前记录。'}'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context, 'cancel'),
                    child: const Text('取消')),
                OutlinedButton(
                    onPressed: () => Navigator.pop(context, 'save'),
                    child: const Text('保存文件')),
                if (plan != null)
                  FilledButton(
                      onPressed: () => Navigator.pop(context, 'restore'),
                      child: const Text('确认恢复')),
              ],
            ));
    if (!mounted ||
        !_isCurrent(revision, source, session) ||
        action == null ||
        action == 'cancel') {
      return;
    }
    if (action == 'restore' && plan != null) {
      try {
        final result = await plan.restore();
        if (mounted && _isCurrent(revision, source, session)) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(result)));
        }
      } catch (_) {
        if (mounted && _isCurrent(revision, source, session)) {
          setState(
              () => _error = '恢复未能确认：存在冲突、附件错误或空间已变更。不会覆盖冲突记录，请检查当前数据后再重试。');
        }
      }
      return;
    }
    if (action != 'save') return;
    final saved = await saveExportBytes(
        bytes: bytes,
        fileName:
            'download-${DateTime.now().microsecondsSinceEpoch}-${file.name}',
        mimeType: file.name.endsWith('.zip')
            ? 'application/zip'
            : 'application/json');
    if (mounted && _isCurrent(revision, source, session)) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('已保存：$saved')));
    }
  }

  @override
  Widget build(BuildContext context) {
    // If the provider scope or configuration changes, do not show another source's list.
    ref.listen(
        syncBackupProvider.select((state) => (
              state.serviceMode,
              state.backupServiceMode,
              state.backupConfig
            )), (before, after) {
      if (before != after) {
        ++_revision;
        setState(() {
          _files = null;
          _busy = false;
          _error = '备份源已改变，请刷新。';
        });
      }
    });
    ref.listen(sessionProvider, (before, after) {
      if (!identical(before, after)) {
        ++_revision;
        setState(() {
          _files = null;
          _busy = false;
          _error = '账号已改变，请刷新。';
        });
      }
    });
    return SettingsSubpageScaffold(
      title: '远端备份',
      subtitle: '仅显示当前备份源的 HeyPet 文件',
      children: [
        SettingsSection(children: [
          SettingsInfoTile(
              icon: Icons.refresh,
              title: '刷新备份列表',
              subtitle: '下载不会覆盖本机记录',
              onTap: _busy ? null : _load,
              trailing: _busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : null),
          if (_error != null)
            Padding(
                padding: const EdgeInsets.all(16),
                child: Text(_error!,
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.error))),
          if (!_busy && _files?.isEmpty == true)
            const Padding(
                padding: EdgeInsets.all(16), child: Text('当前目录还没有 HeyPet 备份')),
          for (final file in _files ?? const <RemoteBackupFile>[]) ...[
            const SettingsDivider(),
            SettingsInfoTile(
                key: ValueKey(file.name),
                icon: Icons.insert_drive_file_outlined,
                title: file.name,
                subtitle: file.size == null ? '大小未知' : '${file.size} 字节',
                trailing: const Icon(Icons.download_outlined),
                onTap: _busy ? null : () => _download(file)),
          ],
        ]),
      ],
    );
  }
}
