import 'package:flutter/material.dart';
import '../../theme/tokens.dart';

// At narrow widths and accessibility text sizes decorative leading glyphs
// must not consume the space reserved for the actual label and summary.
bool _compactText(BuildContext context) =>
    MediaQuery.sizeOf(context).width < 380 &&
    MediaQuery.textScalerOf(context).scale(14) >= 21;

/// A single material surface for grouped settings. Children remain responsible
/// for their own semantics, callbacks and validation.
class HayPetPreferenceGroup extends StatelessWidget {
  const HayPetPreferenceGroup({
    super.key,
    required this.children,
    this.title,
  });
  final List<Widget> children;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: Semantics(
              header: true,
              child: Text(title!,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  )),
            ),
          ),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0)
                  Divider(
                      indent: _compactText(context) ? 16 : 52,
                      endIndent: 16,
                      height: 1),
                children[i],
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class HayPetPreferenceTile extends StatelessWidget {
  const HayPetPreferenceTile({
    super.key,
    required this.title,
    this.summary,
    this.icon,
    this.onTap,
    this.enabled = true,
  });
  final String title;
  final String? summary;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      enabled: enabled,
      onTap: enabled ? onTap : null,
      contentPadding: const EdgeInsets.symmetric(horizontal: HayPetSpacing.lg),
      minTileHeight: 60,
      minVerticalPadding: 12,
      horizontalTitleGap: 12,
      minLeadingWidth: 24,
      leading: icon == null || _compactText(context)
          ? null
          : Icon(icon,
              size: 22,
              color: enabled
                  ? scheme.onSurfaceVariant
                  : Theme.of(context).disabledColor),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: summary == null ? null : Text(summary!),
      trailing: onTap == null
          ? null
          : Icon(Icons.chevron_right_rounded,
              size: 22,
              color: enabled
                  ? scheme.onSurfaceVariant
                  : Theme.of(context).disabledColor),
    );
  }
}

class HayPetPreferenceSwitch extends StatelessWidget {
  const HayPetPreferenceSwitch({
    super.key,
    required this.title,
    this.summary,
    this.icon,
    required this.value,
    required this.onChanged,
  });
  final String title;
  final String? summary;
  final IconData? icon;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => SwitchListTile(
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: summary == null ? null : Text(summary!),
        secondary: icon == null || _compactText(context)
            ? null
            : Icon(icon,
                size: 22,
                color: Theme.of(context).colorScheme.onSurfaceVariant),
        value: value,
        onChanged: onChanged,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: HayPetSpacing.lg),
        controlAffinity: ListTileControlAffinity.trailing,
      );
}
