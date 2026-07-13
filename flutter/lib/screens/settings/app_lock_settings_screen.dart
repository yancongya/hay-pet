import 'package:flutter/material.dart';

import '../../services/app_lock_service.dart';
import 'settings_subpage_widgets.dart';

class AppLockSettingsScreen extends StatefulWidget {
  const AppLockSettingsScreen({super.key, this.service});

  final AppLockService? service;

  @override
  State<AppLockSettingsScreen> createState() => _AppLockSettingsScreenState();
}

class _AppLockSettingsScreenState extends State<AppLockSettingsScreen> {
  late final AppLockService _service = widget.service ?? AppLockService();
  bool _enabled = false;
  bool _available = false;
  int _timeout = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final values = await Future.wait([
      _service.isEnabled(),
      _service.canEnable(),
      _service.timeoutSeconds(),
    ]);
    if (!mounted) return;
    setState(() {
      _enabled = values[0] as bool;
      _available = values[1] as bool;
      _timeout = values[2] as int;
      _loading = false;
    });
  }

  Future<void> _toggle(bool value) async {
    if (value) {
      final enabled = await _service.enable();
      if (!mounted) return;
      setState(() => _enabled = enabled);
      if (!enabled) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('生物识别不可用或验证未通过')),
        );
      }
    } else {
      await _service.disable();
      if (mounted) setState(() => _enabled = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SettingsSubpageScaffold(
      key: const ValueKey('app-lock-settings-screen'),
      title: '应用锁',
      subtitle: '保护本机中的宠物与账号数据',
      children: [
        if (_loading)
          const Center(child: CircularProgressIndicator())
        else
          SettingsSection(
            children: [
              SwitchListTile.adaptive(
                key: const ValueKey('app-lock-toggle'),
                secondary: const Icon(Icons.fingerprint),
                title: const Text('生物识别锁'),
                subtitle: Text(
                  _available ? '从后台返回时验证身份' : '当前设备或环境不支持生物识别',
                ),
                value: _enabled,
                onChanged: _available ? _toggle : null,
              ),
              const Divider(),
              ListTile(
                title: const Text('自动锁定'),
                subtitle: Text(_timeoutLabel(_timeout)),
                trailing: const Icon(Icons.chevron_right),
                enabled: _enabled,
                onTap: _enabled ? _selectTimeout : null,
              ),
            ],
          ),
      ],
    );
  }

  Future<void> _selectTimeout() async {
    final selected = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final option in const [0, 60, 300, 900])
              ListTile(
                title: Text(_timeoutLabel(option)),
                trailing: option == _timeout ? const Icon(Icons.check) : null,
                onTap: () => Navigator.pop(context, option),
              ),
          ],
        ),
      ),
    );
    if (selected == null) return;
    await _service.setTimeoutSeconds(selected);
    if (mounted) setState(() => _timeout = selected);
  }
}

String _timeoutLabel(int seconds) => switch (seconds) {
      0 => '立即锁定',
      60 => '1 分钟后',
      300 => '5 分钟后',
      900 => '15 分钟后',
      _ => '$seconds 秒后',
    };
