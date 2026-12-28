import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/session_providers.dart';

class DemoModeButton extends ConsumerStatefulWidget {
  const DemoModeButton({
    super.key,
    this.variant = DemoModeButtonVariant.filled,
  });

  final DemoModeButtonVariant variant;

  @override
  ConsumerState<DemoModeButton> createState() => _DemoModeButtonState();
}

enum DemoModeButtonVariant { filled, outlined }

class _DemoModeButtonState extends ConsumerState<DemoModeButton> {
  Future<void> _openDemoDialog() async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _DemoNameDialog(),
    );

    if (name == null) return;
    await ref.read(sessionProvider.notifier).enterDemoMode(name);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已进入演示模式')),
    );
  }

  @override
  Widget build(BuildContext context) {
    const icon = Icon(Icons.travel_explore_outlined);
    const label = Text('演示体验（样例数据）');

    return switch (widget.variant) {
      DemoModeButtonVariant.filled => FilledButton.icon(
          onPressed: _openDemoDialog,
          icon: icon,
          label: label,
        ),
      DemoModeButtonVariant.outlined => OutlinedButton.icon(
          onPressed: _openDemoDialog,
          icon: icon,
          label: label,
        ),
    };
  }
}

class _DemoNameDialog extends StatefulWidget {
  const _DemoNameDialog();

  @override
  State<_DemoNameDialog> createState() => _DemoNameDialogState();
}

class _DemoNameDialogState extends State<_DemoNameDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('演示体验'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('可新增、编辑和删除演示记录，临时保存。退出演示或重启应用后恢复样例，不写入本机记录或云端。'),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            autofocus: true,
            textInputAction: TextInputAction.done,
            decoration: const InputDecoration(
              labelText: '\u6635\u79f0',
              hintText: '\u7ed9\u81ea\u5df1\u53d6\u4e2a\u540d\u5b57\u5427',
            ),
            onSubmitted: (value) => Navigator.of(context).pop(value),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('\u53d6\u6d88'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: const Text('\u8fdb\u5165\u4f53\u9a8c'),
        ),
      ],
    );
  }
}

class DemoModeExitCard extends ConsumerWidget {
  const DemoModeExitCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Card(
        child: ListTile(
          leading: const Icon(Icons.preview_outlined),
          title: const Text('演示模式 · 样例数据'),
          subtitle: const Text('临时编辑可用；退出后丢弃演示修改，回到原有本机数据。'),
          trailing: TextButton(
            key: const ValueKey('demo-exit'),
            onPressed: () => ref.read(sessionProvider.notifier).logout(),
            child: const Text('退出演示'),
          ),
        ),
      );
}
