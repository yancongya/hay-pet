import 'package:flutter/material.dart';
import '../../theme/theme.dart';
import '../../utils/lucide_icons.dart';

class IconPickerDialog extends StatefulWidget {
  const IconPickerDialog({
    super.key,
    this.selectedIcon,
  });

  final String? selectedIcon;

  static Future<String?> show(BuildContext context, {String? selected}) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => IconPickerDialog(selectedIcon: selected),
    );
  }

  @override
  State<IconPickerDialog> createState() => _IconPickerDialogState();
}

class _IconPickerDialogState extends State<IconPickerDialog> {
  late String _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.selectedIcon ?? 'Box';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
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
              color: HayPetColors.border,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: Text(
              'Select Icon',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Flexible(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: GridView.builder(
                shrinkWrap: true,
                itemCount: allIconNames.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisSpacing: 6,
                  crossAxisSpacing: 6,
                ),
                itemBuilder: (context, index) {
                  final name = allIconNames[index];
                  final selected = name == _selected;
                  return GestureDetector(
                    onTap: () {
                      setState(() => _selected = name);
                      Navigator.of(context).pop(name);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: selected
                              ? Theme.of(context).colorScheme.primary
                              : HayPetColors.border,
                          width: 1.5,
                        ),
                        color: selected
                            ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.1)
                            : HayPetColors.bgSecondary,
                      ),
                      child: Icon(
                        resolveIcon(name),
                        size: 20,
                        color: selected
                            ? Theme.of(context).colorScheme.primary
                            : HayPetColors.textSecondary,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}
