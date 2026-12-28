import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../providers/server_endpoints_provider.dart';
import '../../providers/session_providers.dart';
import '../../services/server_capabilities.dart';
import '../../services/server_endpoint_store.dart';
import 'settings_subpage_widgets.dart';

/// A capability probe never sends a login token or follows redirects.
Future<String> checkServerEndpoint(String endpoint,
    {http.Client? client}) async {
  final transport = client ?? http.Client();
  try {
    final request = http.Request('GET', Uri.parse('$endpoint/capabilities'))
      ..followRedirects = false
      ..headers['Accept'] = 'application/json';
    final response =
        await transport.send(request).timeout(const Duration(seconds: 5));
    if (response.statusCode == 404) {
      await response.stream.listen((_) {}).cancel();
      return '服务可达；旧版本未提供能力接口，兼容性未知';
    }
    if (response.statusCode != 200 || (response.contentLength ?? 0) > 16384) {
      await response.stream.listen((_) {}).cancel();
      return '无法确认 HeyPet 服务能力（HTTP ${response.statusCode}）';
    }
    final bytes = <int>[];
    await for (final chunk
        in response.stream.timeout(const Duration(seconds: 5))) {
      bytes.addAll(chunk);
      if (bytes.length > 16384) throw const FormatException('响应过大');
    }
    final capabilities =
        ServerCapabilities.fromJson(jsonDecode(utf8.decode(bytes)));
    return capabilities.speaksApiV1 ? '连接成功 · API v1' : '服务可达，但不支持 API v1';
  } catch (_) {
    return '无法确认服务，请检查地址、网络和 HTTPS 证书';
  } finally {
    if (client == null) transport.close();
  }
}

class ServerEndpointScreen extends ConsumerStatefulWidget {
  const ServerEndpointScreen({super.key});

  static Future<void> show(BuildContext context) =>
      Navigator.of(context).push<void>(
          MaterialPageRoute(builder: (_) => const ServerEndpointScreen()));

  @override
  ConsumerState<ServerEndpointScreen> createState() =>
      _ServerEndpointScreenState();
}

class _ServerEndpointScreenState extends ConsumerState<ServerEndpointScreen> {
  final _address = TextEditingController();
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _address.dispose();
    super.dispose();
  }

  Future<void> _test() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final endpoint =
          normalizeServerEndpoint(_address.text, allowLocalHttp: !kReleaseMode);
      final message = await checkServerEndpoint(endpoint);
      if (mounted) setState(() => _message = message);
    } on FormatException catch (error) {
      if (mounted) setState(() => _message = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _confirmSwitch() async {
    if (!ref.read(sessionProvider).isReal) return true;
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('切换服务器'),
            content: const Text(
                '切换会退出当前账号。已同步和待同步的本地数据会保留在原服务器的账号空间；重新登录原服务器可继续使用。'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('取消')),
              FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('切换')),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _select(String? input) async {
    if (_busy) return;
    try {
      final value = input == null
          ? null
          : normalizeServerEndpoint(input, allowLocalHttp: !kReleaseMode);
      if (value != ref.read(serverEndpointsProvider).active &&
          !await _confirmSwitch()) {
        return;
      }
      if (!mounted) return;
      setState(() {
        _busy = true;
        _message = null;
      });
      final ok = await ref.read(serverEndpointActionsProvider).select(value);
      if (mounted) {
        setState(() => _message = ok
            ? value == null
                ? '已恢复默认离线配置'
                : '已保存服务端地址，请登录该实例的账号'
            : '账号状态发生变化，请重试');
      }
    } on FormatException catch (error) {
      if (mounted) setState(() => _message = error.message);
    } catch (_) {
      if (mounted) setState(() => _message = '无法保存服务端地址，请重试');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove(String address) async {
    if (_busy) return;
    if (address == ref.read(serverEndpointsProvider).active &&
        !await _confirmSwitch()) {
      return;
    }
    if (!mounted) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final ok = await ref.read(serverEndpointActionsProvider).remove(address);
      if (mounted) {
        setState(() => _message = ok ? '已移除地址，本地数据保留' : '账号状态发生变化，请重试');
      }
    } catch (_) {
      if (mounted) setState(() => _message = '无法移除地址，请重试');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(serverEndpointsProvider);
    return SettingsSubpageScaffold(
      title: '自建服务端',
      subtitle: '连接独立 Docker 实例，账号与数据按服务端隔离',
      children: [
        SettingsSection(children: [
          SettingsInfoTile(
            icon: Icons.dns_outlined,
            title: '当前服务端',
            subtitle: settings.active ?? '默认离线配置',
            trailing: settings.active == null
                ? null
                : TextButton(
                    onPressed: _busy ? null : () => _select(null),
                    child: const Text('恢复默认'),
                  ),
          ),
          const SettingsDivider(),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  key: const ValueKey('server-address-input'),
                  controller: _address,
                  enabled: !_busy,
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  decoration: const InputDecoration(
                    labelText: '服务器地址',
                    hintText: 'https://pet.example.com',
                  ),
                ),
                const SizedBox(height: 8),
                const Text(kReleaseMode
                    ? '使用 HTTPS 域名或 IP，自动补全 /api/v1。'
                    : '使用 HTTPS；调试环境也支持可信局域网 HTTP。'),
                const SizedBox(height: 12),
                LayoutBuilder(builder: (context, constraints) {
                  final test = FilledButton.tonal(
                    key: const ValueKey('server-address-test'),
                    onPressed: _busy ? null : _test,
                    child: const Text('测试连接'),
                  );
                  final save = FilledButton(
                    key: const ValueKey('server-address-save'),
                    onPressed: _busy ? null : () => _select(_address.text),
                    child: const Text('保存并使用'),
                  );
                  final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
                  if (constraints.maxWidth < 200 * scale) {
                    return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [test, const SizedBox(height: 8), save]);
                  }
                  return Row(children: [
                    Expanded(child: test),
                    const SizedBox(width: 8),
                    Expanded(child: save)
                  ]);
                }),
                if (_message != null) ...[
                  const SizedBox(height: 10),
                  Text(_message!, key: const ValueKey('server-address-result')),
                ],
              ],
            ),
          ),
        ]),
        const SizedBox(height: 12),
        if (settings.saved.isNotEmpty)
          SettingsSection(children: [
            for (final address in settings.saved)
              SettingsInfoTile(
                icon: address == settings.active
                    ? Icons.check_circle_outline
                    : Icons.dns_outlined,
                title: address,
                subtitle: address == settings.active ? '当前使用' : '点击切换',
                onTap: _busy ? null : () => _select(address),
                trailing: IconButton(
                  tooltip: '移除地址',
                  onPressed: _busy ? null : () => _remove(address),
                  icon: const Icon(Icons.delete_outline),
                ),
              ),
          ]),
      ],
    );
  }
}
