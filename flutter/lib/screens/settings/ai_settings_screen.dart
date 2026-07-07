import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/ai_settings_provider.dart';
import '../../theme/tokens.dart';
import 'settings_subpage_widgets.dart';

class AISettingsScreen extends ConsumerStatefulWidget {
  const AISettingsScreen({super.key});

  @override
  ConsumerState<AISettingsScreen> createState() => _AISettingsScreenState();
}

class _AISettingsScreenState extends ConsumerState<AISettingsScreen> {
  bool _advancedExpanded = false;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(aiSettingsProvider);

    return SettingsSubpageScaffold(
      title: 'AI 设置',
      subtitle: '服务商、能力绑定和识别策略',
      children: [
        SettingsSection(
          children: [
            SwitchListTile.adaptive(
              secondary: const Icon(Icons.auto_awesome_outlined),
              title: const Text('启用 AI 能力'),
              subtitle: const Text('关闭后，文本和视觉能力不会被业务流程调用'),
              value: state.enabled,
              onChanged: state.loading
                  ? null
                  : ref.read(aiSettingsProvider.notifier).setEnabled,
            ),
          ],
        ),
        const SizedBox(height: 8),
        SettingsSection(
          children: [
            SettingsInfoTile(
              icon: Icons.cloud_outlined,
              title: '服务商管理',
              subtitle: '${state.providers.length} 个服务商 · 添加、编辑或删除配置',
              trailing: Icon(
                Icons.chevron_right,
                color: HayPetText.tertiary(context),
              ),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                    builder: (_) => const AIProviderManageScreen()),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _CapabilityBindingSection(state: state),
        const SizedBox(height: 8),
        SettingsSection(
          children: [
            SettingsInfoTile(
              icon: Icons.tune_outlined,
              title: '基础与高级设置',
              subtitle: _advancedExpanded ? '收起识别策略和请求参数' : '展开识别策略和请求参数',
              trailing: Icon(
                _advancedExpanded ? Icons.expand_less : Icons.expand_more,
                color: HayPetText.tertiary(context),
              ),
              onTap: () {
                setState(() => _advancedExpanded = !_advancedExpanded);
              },
            ),
            if (_advancedExpanded) ...[
              const SettingsDivider(),
              const _StaticSettingTile(
                icon: Icons.text_fields_outlined,
                title: '文本识别',
                subtitle: '使用当前文本能力绑定处理记录总结、问答和标签建议',
              ),
              const SettingsDivider(),
              const _StaticSettingTile(
                icon: Icons.image_search_outlined,
                title: '视觉识别',
                subtitle: '使用当前视觉能力绑定处理图片理解和内容提取',
              ),
              const SettingsDivider(),
              const _StaticSettingTile(
                icon: Icons.timer_outlined,
                title: '请求策略',
                subtitle: '连接测试超时 20 秒；业务调用会复用本地保存的模型绑定',
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _CapabilityBindingSection extends ConsumerWidget {
  const _CapabilityBindingSection({required this.state});

  final AISettingsState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SettingsSection(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
          child: Row(
            children: [
              const TileIcon(icon: Icons.link_outlined),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '能力绑定',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '分别选择文本和视觉能力使用的服务商模型',
                      style: TextStyle(
                        color: HayPetText.secondary(context),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SettingsDivider(),
        _CapabilityTile(
          icon: Icons.chat_outlined,
          title: '文本能力',
          subtitle: '对话、总结、结构化文本',
          selectedProviderId: state.bindings.textProviderId,
          selectedModel: state.bindings.textModel,
          providers: state.providers,
          onSelected: (provider) {
            ref
                .read(aiSettingsProvider.notifier)
                .setTextBinding(provider.id, provider.textModel);
          },
        ),
        const SettingsDivider(),
        _CapabilityTile(
          icon: Icons.image_outlined,
          title: '视觉能力',
          subtitle: '图片理解、照片识别',
          selectedProviderId: state.bindings.visionProviderId,
          selectedModel: state.bindings.visionModel,
          providers: state.providers,
          onSelected: (provider) {
            ref
                .read(aiSettingsProvider.notifier)
                .setVisionBinding(provider.id, provider.visionModel);
          },
        ),
      ],
    );
  }
}

class _CapabilityTile extends StatelessWidget {
  const _CapabilityTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selectedProviderId,
    required this.selectedModel,
    required this.providers,
    required this.onSelected,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String selectedProviderId;
  final String selectedModel;
  final List<AIProviderConfig> providers;
  final ValueChanged<AIProviderConfig> onSelected;

  @override
  Widget build(BuildContext context) {
    final selected = providers.where((item) => item.id == selectedProviderId);
    final selectedProvider = selected.isEmpty ? null : selected.first;
    final value = selectedProvider == null
        ? '未绑定'
        : '${selectedProvider.name} · ${selectedModel.isEmpty ? '未配置模型' : selectedModel}';

    return SettingsInfoTile(
      icon: icon,
      title: title,
      subtitle: '$subtitle · $value',
      trailing: Icon(Icons.chevron_right, color: HayPetText.tertiary(context)),
      onTap: () => _showProviderPicker(context),
    );
  }

  Future<void> _showProviderPicker(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            children: [
              Text(title, style: HayPetTextStyles.title(context)),
              const SizedBox(height: 8),
              if (providers.isEmpty)
                const ListTile(
                  leading: Icon(Icons.cloud_off_outlined),
                  title: Text('暂无服务商'),
                  subtitle: Text('请先到服务商管理中添加配置'),
                )
              else
                for (final provider in providers)
                  ListTile(
                    leading: const Icon(Icons.cloud_outlined),
                    title: Text(provider.name),
                    subtitle: Text(provider.textModel.isEmpty
                        ? provider.baseUrl
                        : provider.textModel),
                    trailing: provider.id == selectedProviderId
                        ? Icon(
                            Icons.check_circle,
                            color: Theme.of(context).colorScheme.primary,
                          )
                        : null,
                    onTap: () {
                      onSelected(provider);
                      Navigator.of(context).pop();
                    },
                  ),
            ],
          ),
        );
      },
    );
  }
}

class AIProviderManageScreen extends ConsumerWidget {
  const AIProviderManageScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(aiSettingsProvider);

    return SettingsSubpageScaffold(
      title: '服务商管理',
      subtitle: 'OpenAI、Claude、DeepSeek、通义千问和自定义接口',
      children: [
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: () => _showAddProviderSheet(context, ref),
                icon: const Icon(Icons.add),
                label: const Text('添加服务商'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (state.providers.isEmpty)
          const SettingsSection(
            children: [
              _StaticSettingTile(
                icon: Icons.cloud_off_outlined,
                title: '暂无服务商',
                subtitle: '点击上方按钮添加一个 AI 服务商',
              ),
            ],
          )
        else
          for (final provider in state.providers) ...[
            _ProviderCard(provider: provider),
            const SizedBox(height: 8),
          ],
      ],
    );
  }

  Future<void> _showAddProviderSheet(BuildContext context, WidgetRef ref) {
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            children: [
              Text('添加服务商', style: HayPetTextStyles.title(context)),
              const SizedBox(height: 8),
              for (final entry in providerPresets.entries)
                ListTile(
                  leading: const Icon(Icons.cloud_outlined),
                  title: Text(entry.value.name),
                  subtitle: Text(entry.value.baseUrl.isEmpty
                      ? '手动填写 Base URL 和模型'
                      : entry.value.baseUrl),
                  onTap: () async {
                    final provider = await ref
                        .read(aiSettingsProvider.notifier)
                        .addProvider(entry.key);
                    if (!context.mounted) return;
                    Navigator.of(context).pop();
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            AIProviderEditScreen(providerId: provider.id),
                      ),
                    );
                  },
                ),
            ],
          ),
        );
      },
    );
  }
}

class _ProviderCard extends ConsumerWidget {
  const _ProviderCard({required this.provider});

  final AIProviderConfig provider;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTest =
        ref.watch(aiSettingsProvider).testing['${provider.id}-text'];
    final visionTest =
        ref.watch(aiSettingsProvider).testing['${provider.id}-vision'];

    return SettingsSection(
      children: [
        SettingsInfoTile(
          icon: Icons.cloud_outlined,
          title: provider.name,
          subtitle:
              '${_providerTypeLabel(provider.type)} · ${provider.maskedApiKey}',
          trailing:
              Icon(Icons.edit_outlined, color: HayPetText.tertiary(context)),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => AIProviderEditScreen(providerId: provider.id),
            ),
          ),
        ),
        const SettingsDivider(),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                provider.baseUrl.isEmpty ? '未配置 Base URL' : provider.baseUrl,
                style: TextStyle(
                    color: HayPetText.secondary(context), fontSize: 12),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _ModelChip(label: '文本', value: provider.textModel),
                  _ModelChip(label: '视觉', value: provider.visionModel),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: textTest?.running == true
                          ? null
                          : () => ref
                              .read(aiSettingsProvider.notifier)
                              .testProvider(provider.id, AICapability.text),
                      icon: textTest?.running == true
                          ? const SizedBox.square(
                              dimension: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.bolt_outlined),
                      label: const Text('测试文本'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: visionTest?.running == true
                          ? null
                          : () => ref
                              .read(aiSettingsProvider.notifier)
                              .testProvider(provider.id, AICapability.vision),
                      icon: visionTest?.running == true
                          ? const SizedBox.square(
                              dimension: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.image_search_outlined),
                      label: const Text('测试视觉'),
                    ),
                  ),
                ],
              ),
              _TestResultLine(label: '文本', state: textTest),
              _TestResultLine(label: '视觉', state: visionTest),
            ],
          ),
        ),
        OverflowBar(
          alignment: MainAxisAlignment.end,
          children: [
            TextButton.icon(
              onPressed: () => _confirmDelete(context, ref),
              icon: const Icon(Icons.delete_outline),
              label: const Text('删除'),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除服务商'),
        content: Text('确定删除 ${provider.name}？相关能力绑定会被清空。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(aiSettingsProvider.notifier).removeProvider(provider.id);
    }
  }
}

class AIProviderEditScreen extends ConsumerStatefulWidget {
  const AIProviderEditScreen({super.key, required this.providerId});

  final String providerId;

  @override
  ConsumerState<AIProviderEditScreen> createState() =>
      _AIProviderEditScreenState();
}

class _AIProviderEditScreenState extends ConsumerState<AIProviderEditScreen> {
  late final TextEditingController _nameController;
  late final TextEditingController _baseUrlController;
  late final TextEditingController _apiKeyController;
  late final TextEditingController _textModelController;
  late final TextEditingController _visionModelController;
  AIProviderType _type = AIProviderType.custom;
  bool _initialized = false;

  @override
  void dispose() {
    if (_initialized) {
      _nameController.dispose();
      _baseUrlController.dispose();
      _apiKeyController.dispose();
      _textModelController.dispose();
      _visionModelController.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final matches = ref
        .watch(aiSettingsProvider)
        .providers
        .where((item) => item.id == widget.providerId);
    final provider = matches.isEmpty ? null : matches.first;

    if (provider == null) {
      return const SettingsSubpageScaffold(
        title: '编辑服务商',
        subtitle: '服务商不存在',
        children: [
          SettingsSection(
            children: [
              _StaticSettingTile(
                icon: Icons.error_outline,
                title: '未找到服务商',
                subtitle: '该配置可能已经被删除',
              ),
            ],
          ),
        ],
      );
    }

    _initialize(provider);

    return SettingsSubpageScaffold(
      title: '编辑服务商',
      subtitle: provider.name,
      children: [
        SettingsSection(
          children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  DropdownButtonFormField<AIProviderType>(
                    initialValue: _type,
                    decoration: const InputDecoration(labelText: '类型'),
                    items: [
                      for (final type in AIProviderType.values)
                        DropdownMenuItem(
                          value: type,
                          child: Text(_providerTypeLabel(type)),
                        ),
                    ],
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() {
                        _type = value;
                        final preset = providerPresets[value]!;
                        _nameController.text = preset.name;
                        _baseUrlController.text = preset.baseUrl;
                        _textModelController.text = preset.textModel;
                        _visionModelController.text = preset.visionModel;
                      });
                    },
                  ),
                  const SizedBox(height: 10),
                  _TextField(controller: _nameController, label: '名称'),
                  _TextField(controller: _baseUrlController, label: 'Base URL'),
                  _TextField(
                    controller: _apiKeyController,
                    label: 'API Key',
                    obscureText: true,
                  ),
                  _TextField(controller: _textModelController, label: '文本模型'),
                  _TextField(controller: _visionModelController, label: '视觉模型'),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('取消'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton(
                          onPressed: () => _save(provider),
                          child: const Text('保存'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  void _initialize(AIProviderConfig provider) {
    if (_initialized) return;
    _type = provider.type;
    _nameController = TextEditingController(text: provider.name);
    _baseUrlController = TextEditingController(text: provider.baseUrl);
    _apiKeyController = TextEditingController(text: provider.apiKey);
    _textModelController = TextEditingController(text: provider.textModel);
    _visionModelController = TextEditingController(text: provider.visionModel);
    _initialized = true;
  }

  Future<void> _save(AIProviderConfig provider) async {
    final updated = provider.copyWith(
      name: _nameController.text.trim(),
      type: _type,
      baseUrl: _baseUrlController.text.trim(),
      apiKey: _apiKeyController.text.trim(),
      textModel: _textModelController.text.trim(),
      visionModel: _visionModelController.text.trim(),
    );
    await ref
        .read(aiSettingsProvider.notifier)
        .updateProvider(provider.id, updated);
    if (mounted) Navigator.of(context).pop();
  }
}

class _TextField extends StatelessWidget {
  const _TextField({
    required this.controller,
    required this.label,
    this.obscureText = false,
  });

  final TextEditingController controller;
  final String label;
  final bool obscureText;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: controller,
        obscureText: obscureText,
        enableSuggestions: !obscureText,
        autocorrect: false,
        decoration: InputDecoration(labelText: label),
      ),
    );
  }
}

class _ModelChip extends StatelessWidget {
  const _ModelChip({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Chip(
      label: Text('$label: ${value.isEmpty ? '未配置' : value}'),
      visualDensity: VisualDensity.compact,
    );
  }
}

class _TestResultLine extends StatelessWidget {
  const _TestResultLine({required this.label, required this.state});

  final String label;
  final AITestState? state;

  @override
  Widget build(BuildContext context) {
    final result = state?.result;
    if (result == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Icon(
            result.success ? Icons.check_circle_outline : Icons.error_outline,
            size: 16,
            color: result.success
                ? Colors.green
                : Theme.of(context).colorScheme.error,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              '$label: ${result.message}',
              style: TextStyle(
                color: result.success
                    ? Colors.green
                    : Theme.of(context).colorScheme.error,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StaticSettingTile extends StatelessWidget {
  const _StaticSettingTile({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return SettingsInfoTile(
      icon: icon,
      title: title,
      subtitle: subtitle,
    );
  }
}

String _providerTypeLabel(AIProviderType type) {
  return switch (type) {
    AIProviderType.openai => 'OpenAI',
    AIProviderType.claude => 'Claude',
    AIProviderType.deepseek => 'DeepSeek',
    AIProviderType.qwen => '通义千问',
    AIProviderType.custom => '自定义',
  };
}
