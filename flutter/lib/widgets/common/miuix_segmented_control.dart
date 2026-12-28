import 'package:flutter/material.dart';

import '../../theme/tokens.dart';

/// Single-value Miuix-style selector. Choosing a value only calls the supplied
/// callback; the owner retains all form, navigation and persistence policy.
class HayPetSegmentedControl<T> extends StatelessWidget {
  const HayPetSegmentedControl({
    super.key,
    required this.segments,
    required this.value,
    required this.onChanged,
    this.segmentKeys,
    this.compact = false,
  }) : assert(segments.length > 1);

  final List<ButtonSegment<T>> segments;
  final T value;
  final ValueChanged<T>? onChanged;
  final Map<T, Key>? segmentKeys;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final spacing = compact ? 2.0 : 4.0;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: HayPetSurface.cardSecondary(context),
        borderRadius: BorderRadius.circular(HayPetRadius.md),
      ),
      child: Padding(
        padding: EdgeInsets.all(spacing),
        child: LayoutBuilder(builder: (context, constraints) {
          final width =
              (constraints.maxWidth - spacing * (segments.length - 1)) /
                  segments.length;
          final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
          final showDecorativeIcon = scale <= 1.5 && width >= 90;
          return IntrinsicHeight(
            child:
                Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var i = 0; i < segments.length; i++) ...[
                if (i != 0) SizedBox(width: spacing),
                Expanded(
                    child: _buildSegment(
                        context, segments[i], showDecorativeIcon, scheme)),
              ],
            ]),
          );
        }),
      ),
    );
  }

  Widget _buildSegment(BuildContext context, ButtonSegment<T> segment,
      bool showDecorativeIcon, ColorScheme scheme) {
    final selected = segment.value == value;
    final enabled = onChanged != null && segment.enabled;
    final labelColor = !enabled
        ? Theme.of(context).disabledColor
        : selected
            ? scheme.onPrimaryContainer
            : scheme.onSurfaceVariant;
    final radius = BorderRadius.circular(HayPetRadius.sm);
    // Preserve selected state even while a form or network operation is busy.
    // InkWell retains keyboard focus and click activation.
    return Semantics(
      key: segmentKeys?[segment.value],
      container: true,
      button: true,
      selected: selected,
      enabled: enabled,
      inMutuallyExclusiveGroup: true,
      child: Material(
        color: selected ? scheme.primaryContainer : Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          canRequestFocus: enabled,
          onTap: !enabled
              ? null
              : () {
                  if (!selected) onChanged?.call(segment.value);
                },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
            child: Padding(
              padding: EdgeInsets.symmetric(
                  horizontal: compact ? 4 : 6, vertical: compact ? 4 : 6),
              child: Center(
                child: DefaultTextStyle.merge(
                  textAlign: TextAlign.center,
                  style: (Theme.of(context).textTheme.labelLarge ??
                          const TextStyle())
                      .copyWith(
                          color: labelColor,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500),
                  child: IconTheme.merge(
                    data: IconThemeData(color: labelColor, size: 18),
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 4,
                      runSpacing: 2,
                      children: [
                        if (segment.icon != null &&
                            (showDecorativeIcon || segment.label == null))
                          segment.icon!,
                        if (segment.label != null) segment.label!,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
