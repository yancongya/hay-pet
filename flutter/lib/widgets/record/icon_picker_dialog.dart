import 'package:flutter/material.dart';
import '../../theme/tokens.dart';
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
  late final String _selected;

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
              color: HayPetBorder.input(context),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: Text(
              Localizations.localeOf(context).languageCode == 'zh'
                  ? '选择图标'
                  : 'Select icon',
              style: HayPetTextStyles.title(context),
            ),
          ),
          Flexible(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: LayoutBuilder(builder: (context, constraints) {
                final columns = ((constraints.maxWidth + 6) / 54)
                    .floor()
                    .clamp(1, 8)
                    .toInt();
                return GridView.builder(
                  shrinkWrap: true,
                  itemCount: allIconNames.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    mainAxisSpacing: 6,
                    crossAxisSpacing: 6,
                  ),
                  itemBuilder: (context, index) {
                    final name = allIconNames[index];
                    final selected = name == _selected;
                    final scheme = Theme.of(context).colorScheme;
                    return Semantics(
                      selected: selected,
                      button: true,
                      child: Tooltip(
                        message: name,
                        child: Material(
                          color: selected
                              ? scheme.primaryContainer
                              : HayPetSurface.cardSecondary(context),
                          shape: RoundedRectangleBorder(
                            borderRadius: HayPetRadius.mdAll,
                            side: selected
                                ? BorderSide(color: scheme.primary, width: 2)
                                : BorderSide.none,
                          ),
                          child: InkWell(
                            key: ValueKey('category-icon-$name'),
                            borderRadius: HayPetRadius.mdAll,
                            onTap: () => Navigator.of(context).pop(name),
                            child: Icon(
                              resolveIcon(name),
                              size: 20,
                              color: selected
                                  ? scheme.onPrimaryContainer
                                  : scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                );
              }),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}
