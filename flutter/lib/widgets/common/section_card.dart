import 'package:flutter/material.dart';
import '../../theme/tokens.dart';

class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: margin ?? const EdgeInsets.only(bottom: HayPetSpacing.md),
      decoration: BoxDecoration(
        color: HayPetSurface.card(context),
        borderRadius: BorderRadius.circular(HayPetRadius.md),
        border: Border.all(color: HayPetBorder.card(context)),
        boxShadow: isDark ? null : HayPetShadows.card,
      ),
      child: Padding(
        padding: padding ?? HayPetSpacing.cardPadding,
        child: child,
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle({
    super.key,
    required this.title,
    this.action,
    this.onAction,
  });

  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: HayPetSpacing.lg,
        vertical: HayPetSpacing.sm,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(title, style: HayPetTextStyles.title(context)),
          ),
          if (action != null)
            TextButton(
              onPressed: onAction,
              child: Text(action!),
            ),
        ],
      ),
    );
  }
}
