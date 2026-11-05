import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/pet.dart';
import '../../providers/pet_providers.dart';
import '../../providers/remote_pet_deletion_recovery_provider.dart';
import '../../providers/session_providers.dart';
import '../../providers/sync_backup_provider.dart';
import '../../services/remote_pet_deletion_recovery.dart';
import '../../utils/user_facing_error.dart';
import 'settings_subpage_widgets.dart';

class RemotePetRecoveryScreen extends ConsumerStatefulWidget {
  const RemotePetRecoveryScreen({super.key, required this.item});
  final RemotePetRecoveryItem item;

  @override
  ConsumerState<RemotePetRecoveryScreen> createState() =>
      _RemotePetRecoveryScreenState();
}

class _RemotePetRecoveryScreenState
    extends ConsumerState<RemotePetRecoveryScreen> {
  late final RemotePetDeletionRecovery _service;
  late final SessionState _session;
  late final TextEditingController _name;
  RemotePetRecoveryPreview? _preview;
  RemotePetRecoveryProgress? _progress;
  List<Pet> _pets = const [];
  String? _selection;
  String? _error;
  String? _result;
  bool _loading = true;
  bool _busy = false;
  bool _refreshing = false;
  bool _restart = false;
  bool _stale = false;

  bool get _current =>
      mounted && identical(ref.read(sessionProvider), _session);

  @override
  void initState() {
    super.initState();
    _service = ref.read(remotePetDeletionRecoveryProvider);
    _session = ref.read(sessionProvider);
    _name = TextEditingController(text: '${widget.item.petName}（恢复）');
    unawaited(_load());
  }

  @override
  void dispose() {
    if (_busy) _service.cancel();
    _name.dispose();
    super.dispose();
  }

  Future<void> _load({bool clearError = true}) async {
    setState(() {
      _loading = true;
      if (clearError) _error = null;
    });
    try {
      final preview = await _service
          .preview(widget.item)
          .timeout(const Duration(seconds: 15));
      if (!_current) return;
      final pets = await ref
          .read(petRepositoryProvider)
          .listPets()
          .timeout(const Duration(seconds: 15));
      if (!_current) return;
      final destination = preview.destination;
      setState(() {
        _preview = preview;
        _pets = pets.where((pet) => pet.id != widget.item.petId).toList();
        _selection = destination?.createPet == true
            ? 'new'
            : destination?.petId ??
                (preview.hasPetChanges || _pets.isEmpty
                    ? 'new'
                    : _pets.first.id);
        if (destination?.createPet == true) _name.text = destination!.name;
        _loading = false;
      });
    } catch (error) {
      if (!_current) return;
      setState(() {
        _loading = false;
        _error = userFacingError(error, fallback: '保留数据读取失败，尚未执行恢复');
      });
    }
  }

  Future<bool> _confirm(String title, String message, String action) async =>
      await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
                title: Text(title),
                content: Text(message),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('取消')),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: Text(action)),
                ],
              )) ==
      true;

  Future<void> _changeTarget() async {
    if (!await _confirm(
            '更换恢复目标？', '新尝试会使用新的记录编号。此前已复制的记录和待同步项不会自动删除，可能形成重复内容。', '更换目标') ||
        !_current) {
      return;
    }
    setState(() {
      _restart = true;
      _error = null;
    });
  }

  Future<void> _restore() async {
    final preview = _preview;
    if (preview == null || _busy || _refreshing || !_current) return;
    final destination = !_restart && preview.destination != null
        ? preview.destination!
        : _selection == 'new'
            ? RemotePetRecoveryDestination.newPet(name: _name.text.trim())
            : RemotePetRecoveryDestination.existing(
                petId: _selection ?? '',
                name: _pets
                        .where((pet) => pet.id == _selection)
                        .firstOrNull
                        ?.name ??
                    '');
    if (destination.name.isEmpty) {
      setState(() => _error = '请填写新宠物名称或选择有效的恢复目标');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await _service.restore(widget.item, destination,
          restart: _restart, onProgress: (progress) {
        if (_current) setState(() => _progress = progress);
      });
      if (!_current) return;
      setState(() => _result = '已恢复 ${result.recordCount} 条待同步变更');
    } catch (error) {
      if (_current) {
        setState(() =>
            _error = userFacingError(error, fallback: '恢复未完成，原始数据和进度仍保留'));
      }
    } finally {
      if (_current) {
        setState(() {
          _busy = false;
          _refreshing = true;
          _restart = false;
          _progress = null;
        });
        try {
          await ref
              .read(syncBackupProvider.notifier)
              .refreshAfterPetRecovery()
              .timeout(const Duration(seconds: 15));
        } catch (_) {
          if (_current) setState(() => _error = '页面数据刷新失败，请返回后重新同步；恢复进度已保留');
        }
        if (_current) {
          if (_result == null) await _load(clearError: false);
          if (_current) setState(() => _refreshing = false);
        }
      }
    }
  }

  Future<void> _discard() async {
    if (_busy || _refreshing || !_current) return;
    if (!await _confirm('永久丢弃本机保留数据？',
            '此操作会删除这份原始快照和恢复进度，不能撤销。此前复制到目标宠物的记录及待同步项不会删除。', '永久丢弃') ||
        !_current) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _service.discard(widget.item);
      if (_current) setState(() => _result = '本机保留数据已丢弃');
    } catch (error) {
      if (_current) {
        setState(
            () => _error = userFacingError(error, fallback: '丢弃失败，原始数据仍保留'));
      }
    } finally {
      if (_current) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(sessionProvider, (_, next) {
      if (identical(next, _session)) return;
      _service.cancel();
      setState(() {
        _stale = true;
        _busy = false;
        _loading = false;
        _preview = null;
        _pets = const [];
        _progress = null;
        _result = null;
        _error = '登录账号已变更，请返回同步详情';
      });
    });
    final preview = _preview;
    final locked = !_restart && preview?.destination != null;
    final targets = <DropdownMenuItem<String>>[
      if (preview?.canCreatePet == true)
        const DropdownMenuItem(value: 'new', child: Text('新建宠物档案')),
      if (preview?.hasPetChanges != true)
        for (final pet in _pets)
          DropdownMenuItem(
              value: pet.id,
              child: Text(pet.name, overflow: TextOverflow.ellipsis)),
    ];
    return PopScope(
      canPop: !_busy,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || !_busy) return;
        if (await _confirm('取消本次恢复？', '原始数据和已完成的进度会保留，稍后可以继续。', '取消恢复') &&
            _current) {
          _service.cancel();
        }
      },
      child: SettingsSubpageScaffold(
        key: const ValueKey('remote-pet-recovery-screen'),
        title: '处理本机保留数据',
        subtitle: _stale ? '账号已变更' : widget.item.petName,
        children: [
          if (_loading) const Center(child: CircularProgressIndicator()),
          if (_error != null) ...[
            Text(_error!,
                key: const ValueKey('recovery-error'),
                style: TextStyle(color: Theme.of(context).colorScheme.error)),
            const SizedBox(height: 12),
          ],
          if (_result != null) ...[
            SummaryCard(
                icon: Icons.check_circle_outline,
                title: '处理完成',
                value: _result!,
                subtitle: '原宠物不会重新出现在同步列表中'),
            const SizedBox(height: 16),
            FilledButton.icon(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.arrow_back),
                label: const Text('返回同步详情')),
          ] else if (!_stale) ...[
            if (preview != null) ...[
              SummaryCard(
                  icon: Icons.inventory_2_outlined,
                  title: '待恢复内容',
                  value: '${preview.restorableCount} 条待同步变更',
                  subtitle:
                      '另需复制 ${preview.dependencyCount} 项依赖；${preview.deletionCount} 条删除操作不会复制'),
              const SizedBox(height: 16),
              if (!locked && targets.isEmpty)
                const Text('没有可用的恢复目标，请先创建一个宠物档案后重试。'),
              if (preview.lastError != null) ...[
                Text(preview.lastError!),
                const SizedBox(height: 12),
              ],
              if (locked)
                SettingsSection(children: [
                  SettingsInfoTile(
                      icon: Icons.folder_copy_outlined,
                      title: preview.destination!.name,
                      subtitle: '继续上次恢复，已完成 ${preview.completedSteps} 步'),
                  SettingsInfoTile(
                      icon: Icons.drive_file_move_outline,
                      title: '更换恢复目标',
                      subtitle: '此前复制的内容不会自动删除',
                      onTap: _busy || _refreshing ? null : _changeTarget,
                      trailing: const Icon(Icons.chevron_right)),
                ])
              else ...[
                DropdownButtonFormField<String>(
                  key: ValueKey(
                      'recovery-destination-$_selection-${targets.length}'),
                  initialValue:
                      targets.any((target) => target.value == _selection)
                          ? _selection
                          : null,
                  isExpanded: true,
                  items: targets,
                  decoration: const InputDecoration(labelText: '恢复到'),
                  onChanged: _busy || _refreshing
                      ? null
                      : (value) => setState(() => _selection = value),
                ),
                if (_selection == 'new') ...[
                  const SizedBox(height: 12),
                  TextField(
                      key: const ValueKey('recovery-new-pet-name'),
                      controller: _name,
                      enabled: !_busy && !_refreshing,
                      maxLength: 100,
                      decoration: const InputDecoration(labelText: '新宠物名称')),
                ],
                if (preview.hasPetChanges)
                  const Text('包含档案修改，需新建宠物，避免覆盖其他宠物的档案。'),
              ],
              const SizedBox(height: 16),
              if (_busy) ...[
                LinearProgressIndicator(
                    value: _progress == null || _progress!.total == 0
                        ? null
                        : (_progress!.completed / _progress!.total)
                            .clamp(0, 1)),
                const SizedBox(height: 8),
                Text(_progress?.message ?? '正在准备恢复'),
                TextButton.icon(
                    onPressed: _service.cancel,
                    icon: const Icon(Icons.stop_circle_outlined),
                    label: const Text('取消恢复')),
              ] else
                FilledButton.icon(
                    key: const ValueKey('restore-retained-data'),
                    onPressed: _refreshing ||
                            preview.restorableCount == 0 ||
                            (!locked &&
                                !targets
                                    .any((item) => item.value == _selection))
                        ? null
                        : _restore,
                    icon: const Icon(Icons.restore),
                    label: Text(locked ? '继续恢复' : '复制并恢复')),
            ],
            if (!_loading && !_busy) ...[
              const SizedBox(height: 12),
              if (preview == null)
                OutlinedButton.icon(
                    onPressed: _load,
                    icon: const Icon(Icons.refresh),
                    label: const Text('重新读取')),
              TextButton.icon(
                  key: const ValueKey('discard-retained-data'),
                  onPressed: _refreshing ? null : _discard,
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('丢弃本机保留数据'),
                  style: TextButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.error)),
            ],
          ],
        ],
      ),
    );
  }
}
