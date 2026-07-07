import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/data_mode_provider.dart';
import '../../providers/developer_settings_provider.dart';
import '../../theme/tokens.dart';
import 'settings_subpage_widgets.dart';

class DeveloperSettingsScreen extends ConsumerWidget {
  const DeveloperSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dataMode = ref.watch(dataModeProvider);
    final state = ref.watch(developerSettingsProvider);

    return SettingsSubpageScaffold(
      title: '开发者设置',
      subtitle: 'PAT、MCP 调用日志和外部客户端接入',
      children: [
        SummaryCard(
          icon: Icons.key_outlined,
          title: 'Personal Access Tokens',
          value: dataMode.isReal ? '${state.pats.length} 个' : '未连接',
          subtitle: dataMode.isReal
              ? 'MCP 调用 ${state.stats.total} 次 · 近 24h ${state.stats.recent24h} 次'
              : '访客/演示模式不连接 PAT 服务',
        ),
        const SizedBox(height: 12),
        if (!dataMode.isReal)
          const SettingsSection(
            children: [
              SettingsInfoTile(
                icon: Icons.cloud_off_outlined,
                title: '需要登录账号',
                subtitle: '登录真实账号后可创建 PAT、撤销 token 并查看 MCP 调用日志',
              ),
            ],
          )
        else ...[
          SettingsSection(
            children: [
              SettingsInfoTile(
                icon: Icons.add_circle_outline,
                title: '新建 PAT',
                subtitle: '为 Claude Desktop、MCP 客户端创建长期 token',
                trailing: state.mutating
                    ? const _SmallProgress()
                    : Icon(Icons.chevron_right,
                        color: HayPetText.tertiary(context)),
                onTap: state.mutating
                    ? null
                    : () => _showCreatePatSheet(context, ref),
              ),
              const SettingsDivider(),
              SettingsInfoTile(
                icon: Icons.refresh_outlined,
                title: '刷新',
                subtitle:
                    state.loading ? '正在读取 /pats 和 /mcp-calls' : '同步 PAT 和调用日志',
                trailing: state.loading
                    ? const _SmallProgress()
                    : Icon(Icons.refresh,
                        color: HayPetText.tertiary(context), size: 18),
                onTap: ref.read(developerSettingsProvider.notifier).refresh,
              ),
            ],
          ),
          if (state.error != null) ...[
            const SizedBox(height: 12),
            _ErrorPanel(message: state.error!),
          ],
          if (state.createdToken != null) ...[
            const SizedBox(height: 12),
            _CreatedTokenPanel(token: state.createdToken!),
          ],
          const SizedBox(height: 12),
          _PatListSection(state: state),
          const SizedBox(height: 12),
          _McpCallsSection(state: state),
        ],
      ],
    );
  }
}

class _PatListSection extends ConsumerWidget {
  const _PatListSection({required this.state});

  final DeveloperSettingsState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (state.loading) {
      return const SettingsSection(
        children: [
          Padding(
            padding: EdgeInsets.all(18),
            child: Center(child: CircularProgressIndicator()),
          ),
        ],
      );
    }
    if (state.pats.isEmpty) {
      return const SettingsSection(
        children: [
          SettingsInfoTile(
            icon: Icons.key_off_outlined,
            title: '暂无 PAT',
            subtitle: '创建 token 后，外部 MCP 客户端可用它访问 Hay!Pet',
          ),
        ],
      );
    }
    return SettingsSection(
      children: [
        for (var i = 0; i < state.pats.length; i++) ...[
          _PatTile(pat: state.pats[i]),
          if (i != state.pats.length - 1) const SettingsDivider(),
        ],
      ],
    );
  }
}

class _PatTile extends ConsumerWidget {
  const _PatTile({required this.pat});

  final PersonalAccessTokenInfo pat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SettingsInfoTile(
      icon: Icons.vpn_key_outlined,
      title: pat.name,
      subtitle: [
        pat.prefix,
        pat.scopes.join(', '),
        if (pat.expiresAt != null) '过期 ${_formatDate(pat.expiresAt!)}',
        if (pat.lastUsedAt != null) '最近使用 ${_formatDate(pat.lastUsedAt!)}',
      ].where((item) => item.trim().isNotEmpty).join(' · '),
      trailing: Icon(Icons.delete_outline,
          color: HayPetSemantic.error(context), size: 20),
      onTap: () => _confirmRevokePat(context, ref, pat),
    );
  }
}

class _McpCallsSection extends StatelessWidget {
  const _McpCallsSection({required this.state});

  final DeveloperSettingsState state;

  @override
  Widget build(BuildContext context) {
    if (state.calls.isEmpty) {
      return const SettingsSection(
        children: [
          SettingsInfoTile(
            icon: Icons.history_toggle_off_outlined,
            title: '暂无 MCP 调用日志',
            subtitle: '外部客户端调用 Hay!Pet MCP 工具后会显示在这里',
          ),
        ],
      );
    }
    return SettingsSection(
      children: [
        for (var i = 0; i < state.calls.length; i++) ...[
          SettingsInfoTile(
            icon: state.calls[i].status == 'ok'
                ? Icons.check_circle_outline
                : Icons.error_outline,
            title: state.calls[i].toolName,
            subtitle: [
              state.calls[i].patName ?? state.calls[i].patPrefix ?? 'PAT',
              if (state.calls[i].durationMs != null)
                '${state.calls[i].durationMs}ms',
              if (state.calls[i].calledAt != null)
                _formatDate(state.calls[i].calledAt!),
              state.calls[i].errorMessage ?? state.calls[i].argsSummary ?? '',
            ].where((item) => item.trim().isNotEmpty).join(' · '),
          ),
          if (i != state.calls.length - 1) const SettingsDivider(),
        ],
      ],
    );
  }
}

class _CreatedTokenPanel extends ConsumerWidget {
  const _CreatedTokenPanel({required this.token});

  final String token;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: HayPetSurface.elevated(context),
        borderRadius: HayPetRadius.lgAll,
        border: Border.all(color: HayPetBorder.card(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '新 PAT 只显示一次',
            style: TextStyle(
              color: HayPetText.primary(context),
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          SelectableText(
            token,
            style: TextStyle(
              color: HayPetText.primary(context),
              fontFamily: 'monospace',
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              FilledButton.icon(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: token));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('PAT 已复制')),
                  );
                },
                icon: const Icon(Icons.copy, size: 16),
                label: const Text('复制'),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: ref
                    .read(developerSettingsProvider.notifier)
                    .clearCreatedToken,
                child: const Text('隐藏'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ErrorPanel extends StatelessWidget {
  const _ErrorPanel({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return SettingsSection(
      children: [
        SettingsInfoTile(
          icon: Icons.error_outline,
          title: '加载失败',
          subtitle: message,
        ),
      ],
    );
  }
}

class _SmallProgress extends StatelessWidget {
  const _SmallProgress();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 18,
      height: 18,
      child: CircularProgressIndicator(strokeWidth: 2),
    );
  }
}

void _showCreatePatSheet(BuildContext context, WidgetRef ref) {
  final nameController = TextEditingController(text: 'Hay!Pet MCP');
  var readScope = true;
  var writeScope = false;
  int? expiresInDays = 90;

  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: HayPetSurface.card(context),
    builder: (sheetContext) {
      return StatefulBuilder(
        builder: (context, setState) {
          return Padding(
            padding: EdgeInsets.fromLTRB(
              18,
              18,
              18,
              MediaQuery.of(context).viewInsets.bottom + 18,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '新建 PAT',
                  style: TextStyle(
                    color: HayPetText.primary(context),
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: '名称'),
                ),
                CheckboxListTile(
                  value: readScope,
                  onChanged: (value) =>
                      setState(() => readScope = value == true),
                  title: const Text('mcp:read'),
                  subtitle: const Text('允许读取宠物、记录和统计'),
                ),
                CheckboxListTile(
                  value: writeScope,
                  onChanged: (value) =>
                      setState(() => writeScope = value == true),
                  title: const Text('mcp:write'),
                  subtitle: const Text('允许创建和修改记录'),
                ),
                DropdownButtonFormField<int?>(
                  initialValue: expiresInDays,
                  decoration: const InputDecoration(labelText: '有效期'),
                  items: const [
                    DropdownMenuItem(value: 30, child: Text('30 天')),
                    DropdownMenuItem(value: 90, child: Text('90 天')),
                    DropdownMenuItem(value: 180, child: Text('180 天')),
                    DropdownMenuItem(value: 365, child: Text('365 天')),
                    DropdownMenuItem(value: null, child: Text('永不过期')),
                  ],
                  onChanged: (value) => setState(() => expiresInDays = value),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () async {
                      final scopes = <String>[
                        if (readScope) 'mcp:read',
                        if (writeScope) 'mcp:write',
                      ];
                      if (nameController.text.trim().isEmpty ||
                          scopes.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('请填写名称并至少选择一个权限')),
                        );
                        return;
                      }
                      final ok = await ref
                          .read(developerSettingsProvider.notifier)
                          .createPat(
                            name: nameController.text.trim(),
                            scopes: scopes,
                            expiresInDays: expiresInDays,
                          );
                      if (ok && sheetContext.mounted) {
                        Navigator.of(sheetContext).pop();
                      }
                    },
                    child: const Text('创建'),
                  ),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}

void _confirmRevokePat(
  BuildContext context,
  WidgetRef ref,
  PersonalAccessTokenInfo pat,
) {
  showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('撤销 PAT'),
      content: Text('撤销 ${pat.name} 后，使用该 token 的 MCP 客户端会立即失效。'),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () async {
            final ok = await ref
                .read(developerSettingsProvider.notifier)
                .revokePat(pat.id);
            if (ok && dialogContext.mounted) {
              Navigator.of(dialogContext).pop();
            }
          },
          child: const Text('撤销'),
        ),
      ],
    ),
  );
}

String _formatDate(DateTime value) {
  return '${value.year}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
}
