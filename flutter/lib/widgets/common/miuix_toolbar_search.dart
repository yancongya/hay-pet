import 'package:flutter/material.dart';

import '../../theme/tokens.dart';

/// Compact, single-layer search capsule used in the main tab toolbars.
///
/// The field grows for large text, but always keeps 48dp icon hit targets.
/// The clear action appears only when it has something to clear.
class HayPetToolbarSearch extends StatelessWidget {
  const HayPetToolbarSearch({
    super.key,
    required this.controller,
    required this.hint,
    required this.clearTooltip,
    required this.onChanged,
    required this.onClear,
    this.focusNode,
    this.fieldKey,
  });

  final TextEditingController controller;
  final String hint;
  final String clearTooltip;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final FocusNode? focusNode;
  final Key? fieldKey;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final shape = BorderRadius.circular(24);
    final idle = OutlineInputBorder(
      borderRadius: shape,
      borderSide: BorderSide.none,
    );
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) => TextField(
        key: fieldKey,
        controller: controller,
        focusNode: focusNode,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: hint,
          filled: true,
          fillColor: HayPetSurface.cardSecondary(context),
          isDense: true,
          constraints: const BoxConstraints(minHeight: 48),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          prefixIcon:
              Icon(Icons.search, color: scheme.onSurfaceVariant, size: 20),
          prefixIconConstraints:
              const BoxConstraints(minWidth: 48, minHeight: 48),
          suffixIcon: value.text.isEmpty
              ? null
              : IconButton(
                  tooltip: clearTooltip,
                  onPressed: onClear,
                  icon: const Icon(Icons.close, size: 20),
                ),
          suffixIconConstraints:
              const BoxConstraints(minWidth: 48, minHeight: 48),
          border: idle,
          enabledBorder: idle,
          focusedBorder: OutlineInputBorder(
            borderRadius: shape,
            borderSide: BorderSide(color: scheme.primary, width: 1.5),
          ),
        ),
      ),
    );
  }
}
