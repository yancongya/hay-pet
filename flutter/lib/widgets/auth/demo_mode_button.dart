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
      const SnackBar(
          content: Text('\u5df2\u8fdb\u5165\u6e38\u5ba2\u6a21\u5f0f')),
    );
  }

  @override
  Widget build(BuildContext context) {
    const icon = Icon(Icons.travel_explore_outlined);
    const label = Text('\u6e38\u5ba2\u4f53\u9a8c');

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
      title: const Text('\u6e38\u5ba2\u4f53\u9a8c'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textInputAction: TextInputAction.done,
        decoration: const InputDecoration(
          labelText: '\u6635\u79f0',
          hintText: '\u7ed9\u81ea\u5df1\u53d6\u4e2a\u540d\u5b57\u5427',
        ),
        onSubmitted: (value) => Navigator.of(context).pop(value),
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
