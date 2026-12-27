import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../theme/tokens.dart';
import '../../utils/lucide_icons.dart';
import 'category_icon_widget.dart';
import 'icon_picker_dialog.dart';

class CustomCategoryDialog extends StatefulWidget {
  const CustomCategoryDialog({super.key});

  static Future<({String name, String iconName, Color color})?> show(
    BuildContext context,
  ) {
    return showModalBottomSheet<({String name, String iconName, Color color})>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const CustomCategoryDialog(),
    );
  }

  @override
  State<CustomCategoryDialog> createState() => _CustomCategoryDialogState();
}

class _CustomCategoryDialogState extends State<CustomCategoryDialog> {
  final _nameController = TextEditingController();
  String _selectedIcon = 'Box';

  static const _autoColors = [
    Color(0xFFf59e0b),
    Color(0xFFef4444),
    Color(0xFF8b5cf6),
    Color(0xFF10b981),
    Color(0xFF3b82f6),
    Color(0xFFec4899),
    Color(0xFFf97316),
    Color(0xFF06b6d4),
    Color(0xFF84cc16),
    Color(0xFF636e72),
  ];

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _pickIcon() async {
    final result = await IconPickerDialog.show(
      context,
      selected: _selectedIcon,
    );
    if (result != null) {
      setState(() => _selectedIcon = result);
    }
  }

  void _submit() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('\u8bf7\u8f93\u5165\u5206\u7c7b\u540d\u79f0')),
      );
      return;
    }

    final colorIndex = allIconNames.indexOf(_selectedIcon) % _autoColors.length;
    Navigator.of(context).pop((
      name: name,
      iconName: _selectedIcon,
      color: _autoColors[colorIndex],
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 8),
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: HayPetBorder.input(context),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: Text(
              '\u6dfb\u52a0\u81ea\u5b9a\u4e49\u5206\u7c7b',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '\u540d\u79f0',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: HayPetText.secondary(context),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _nameController,
                  maxLength: 10,
                  decoration: InputDecoration(
                    hintText: '\u8f93\u5165\u5206\u7c7b\u540d\u79f0',
                    border: OutlineInputBorder(
                      borderRadius: const BorderRadius.all(Radius.circular(10)),
                      borderSide:
                          BorderSide(color: HayPetBorder.input(context)),
                    ),
                    counterText: '',
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                  ),
                  onSubmitted: (_) => _submit(),
                ),
                const SizedBox(height: 16),
                Text(
                  '\u56fe\u6807',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: HayPetText.secondary(context),
                  ),
                ),
                const SizedBox(height: 8),
                GestureDetector(
                  onTap: _pickIcon,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: HayPetBorder.input(context)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CategoryIconWidget(
                          iconName: _selectedIcon,
                          color: Theme.of(context).colorScheme.primary,
                          size: 44,
                        ),
                        const SizedBox(width: 12),
                        const Icon(LucideIcons.chevronDown, size: 16),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text('\u53d6\u6d88'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: _submit,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text('\u6dfb\u52a0'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
