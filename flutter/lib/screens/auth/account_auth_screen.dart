import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/session_providers.dart';
import '../../theme/tokens.dart';
import '../../utils/user_facing_error.dart';
import '../settings/server_endpoint_screen.dart';
import '../settings/settings_subpage_widgets.dart';
import '../../widgets/common/miuix_segmented_control.dart';

enum _AuthMode { login, register }

typedef AuthServerCheck = Future<String> Function(String endpoint);
final authServerCheckProvider = Provider<AuthServerCheck>(
    (ref) => (endpoint) => checkServerEndpoint(endpoint));

class AccountAuthScreen extends ConsumerStatefulWidget {
  const AccountAuthScreen({super.key});

  static Future<bool?> show(BuildContext context) {
    return Navigator.of(context).push<bool>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => const AccountAuthScreen(),
      ),
    );
  }

  @override
  ConsumerState<AccountAuthScreen> createState() => _AccountAuthScreenState();
}

class _AccountAuthScreenState extends ConsumerState<AccountAuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _accountController = TextEditingController();
  final _emailController = TextEditingController();
  final _displayNameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  _AuthMode _mode = _AuthMode.login;
  bool _submitting = false;
  bool _obscurePassword = true;
  String? _error;

  @override
  void dispose() {
    _accountController.dispose();
    _emailController.dispose();
    _displayNameController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (!ref.read(serverConfiguredProvider)) {
      setState(() => _error = '请先配置自建服务端地址');
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final session = ref.read(sessionProvider);
    final backend = ref.read(apiBaseUrlProvider);
    final api = ref.read(accountApiClientProvider);
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final status = await ref.read(authServerCheckProvider)(backend);
      if (!mounted) return;
      if (!identical(ref.read(sessionProvider), session) ||
          ref.read(apiBaseUrlProvider) != backend) {
        setState(() => _error = '账号状态已变化，请重新操作');
        return;
      }
      if (status != '连接成功 · API v1') {
        setState(() => _error = '服务端尚未通过验证：$status');
        return;
      }
      final response = await api.post(
        _mode == _AuthMode.login ? '/auth/login' : '/auth/register',
        body: _mode == _AuthMode.login
            ? {
                'username': _accountController.text.trim(),
                'password': _passwordController.text,
              }
            : {
                'username': _displayNameController.text.trim(),
                'email': _emailController.text.trim(),
                'password': _passwordController.text,
              },
      ) as Map<String, dynamic>;
      final token = response['access_token']?.toString();
      if (token == null || token.isEmpty) throw Exception('登录响应缺少访问令牌');
      if (!mounted) return;
      final accepted = await ref.read(sessionProvider.notifier).setToken(
            token,
            expectedSession: session,
            verifiedUserId: response['user'] is Map
                ? response['user']['id'] as String?
                : null,
          );
      if (!accepted) {
        if (mounted) setState(() => _error = '账号状态已变化，请重新操作');
        return;
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) setState(() => _error = _message(error));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final registering = _mode == _AuthMode.register;
    final backendConfigured = ref.watch(serverConfiguredProvider);
    final backend = ref.watch(apiBaseUrlProvider);
    return SettingsSubpageScaffold(
      leading: const CloseButton(),
      title: !backendConfigured
          ? '配置自建服务端'
          : registering
              ? '注册账号'
              : '登录账号',
      subtitle: '登录同一账号，在 Web 与 Flutter 间同步宠物数据',
      children: [
        Icon(Icons.pets_outlined,
            size: 44, color: Theme.of(context).colorScheme.primary),
        const SizedBox(height: HayPetSpacing.md),
        Text(
          'HeyPet',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: HayPetSpacing.md),
        SettingsSection(children: [
          SettingsInfoTile(
            key: const ValueKey('auth-server-address'),
            icon: Icons.dns_outlined,
            title: '服务端地址',
            subtitle: backendConfigured ? backend : '尚未配置服务器',
            trailing: const Icon(Icons.chevron_right),
            onTap: _submitting
                ? null
                : () async {
                    await ServerEndpointScreen.show(context);
                    if (mounted) {
                      _passwordController.clear();
                      _confirmController.clear();
                      setState(() => _error = null);
                    }
                  },
          ),
        ]),
        if (!backendConfigured) ...[
          const Text('当前可继续离线使用全部本机记录功能。配置服务端后才开放账号登录和注册。'),
          const SizedBox(height: HayPetSpacing.md),
          FilledButton.tonal(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('继续离线使用'),
          ),
        ] else ...[
          const SizedBox(height: HayPetSpacing.xl),
          HayPetSegmentedControl<_AuthMode>(
            segments: const [
              ButtonSegment(value: _AuthMode.login, label: Text('登录')),
              ButtonSegment(value: _AuthMode.register, label: Text('注册')),
            ],
            value: _mode,
            onChanged: _submitting
                ? null
                : (value) => setState(() {
                      _mode = value;
                      _error = null;
                    }),
          ),
          const SizedBox(height: HayPetSpacing.lg),
          Form(
            key: _formKey,
            child: Column(
              children: [
                if (registering) ...[
                  TextFormField(
                    key: const ValueKey('auth-display-name'),
                    controller: _displayNameController,
                    decoration: const InputDecoration(
                      labelText: '用户名',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                    validator: _required,
                  ),
                  const SizedBox(height: HayPetSpacing.md),
                  TextFormField(
                    key: const ValueKey('auth-email'),
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: '邮箱',
                      prefixIcon: Icon(Icons.mail_outline),
                    ),
                    validator: (value) {
                      final text = value?.trim() ?? '';
                      if (!text.contains('@')) return '请输入有效邮箱';
                      return null;
                    },
                  ),
                ] else
                  TextFormField(
                    key: const ValueKey('auth-account'),
                    controller: _accountController,
                    decoration: const InputDecoration(
                      labelText: '用户名或邮箱',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                    validator: _required,
                  ),
                const SizedBox(height: HayPetSpacing.md),
                TextFormField(
                  key: const ValueKey('auth-password'),
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  decoration: InputDecoration(
                    labelText: '密码',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      tooltip: _obscurePassword ? '显示密码' : '隐藏密码',
                      onPressed: () => setState(
                        () => _obscurePassword = !_obscurePassword,
                      ),
                      icon: Icon(_obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined),
                    ),
                  ),
                  validator: (value) =>
                      (value?.length ?? 0) < 6 ? '密码至少需要 6 个字符' : null,
                ),
                if (registering) ...[
                  const SizedBox(height: HayPetSpacing.md),
                  TextFormField(
                    key: const ValueKey('auth-confirm-password'),
                    controller: _confirmController,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: '确认密码',
                      prefixIcon: Icon(Icons.lock_reset_outlined),
                    ),
                    validator: (value) =>
                        value != _passwordController.text ? '两次输入的密码不一致' : null,
                  ),
                ],
              ],
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: HayPetSpacing.md),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: HayPetSpacing.lg),
          FilledButton.icon(
            key: const ValueKey('auth-submit'),
            onPressed: _submitting ? null : _submit,
            icon: _submitting
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(registering ? Icons.person_add_outlined : Icons.login),
            label: Text(registering ? '创建并登录' : '登录'),
          ),
        ],
      ],
    );
  }
}

String? _required(String? value) =>
    value == null || value.trim().isEmpty ? '此项不能为空' : null;

String _message(Object error) {
  return userFacingError(error, fallback: '登录失败，请稍后重试');
}
