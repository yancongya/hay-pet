import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../theme/appearance.dart';
import '../theme/tokens.dart';

class HayPetBottomBar extends StatelessWidget {
  const HayPetBottomBar({
    super.key,
    required this.currentIndex,
    required this.onTabTap,
    required this.onCenterTap,
    this.appearance,
    this.preview = false,
  });

  final int currentIndex;
  final ValueChanged<int> onTabTap;
  final VoidCallback onCenterTap;
  final HayPetAppearance? appearance;
  final bool preview;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final style = appearance ?? HayPetAppearance.of(context);
    final scheme = Theme.of(context).colorScheme;
    final floating = style.style == HayPetNavStyle.floating;
    final surface = floating
        ? HayPetSurface.elevated(context)
        : HayPetSurface.card(context);
    final allLabels = [
      l10n.tabHome,
      l10n.tabDetails,
      l10n.recordAdd,
      l10n.tabInsights,
      l10n.tabPhotos,
    ];
    final reducedMotion = MediaQuery.disableAnimationsOf(context);

    Widget bar(BuildContext context, double availableWidth) {
      final side = floating ? (availableWidth < 360 ? 8.0 : 16.0) : 0.0;
      final width = math.min(640.0, availableWidth - side * 2);
      final showAny = style.labels != HayPetNavLabels.icons;
      final compactEnglish =
          Localizations.localeOf(context).languageCode == 'en' &&
              width / 5 < 72 &&
              MediaQuery.textScalerOf(context).scale(11) > 16.5;
      // At large font sizes a 5-way English bar cannot fit Details/Insights
      // without breaking words. Compact visible labels retain the full
      // localized accessible names and tooltips.
      final displayLabels = compactEnglish
          ? const ['Home', 'Log', 'Add', 'Stats', 'Pics']
          : allLabels;
      final labelSize = compactEnglish ? 10.0 : 11.0;
      final captionPadding = compactEnglish && floating ? 0.0 : 2.0;
      final labelStyle = TextStyle(
          fontSize: labelSize, height: 1.15, fontWeight: FontWeight.w700);
      // Reserve consistent geometry across tab changes (selected-label mode).
      double labelHeight = 0;
      if (showAny) {
        for (final label in displayLabels) {
          final painter = TextPainter(
            text: TextSpan(text: label, style: labelStyle),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
            maxLines: 2,
            ellipsis: '…',
          )..layout(maxWidth: math.max(0, width / 5 - captionPadding * 2));
          labelHeight = math.max(labelHeight, painter.height);
          painter.dispose();
        }
      }
      final height =
          math.max(56.0, 36.0 + (showAny ? labelHeight + 4 : 0.0) + 8.0);
      final selectedColor = contrastText(scheme.primary, surface) >= 4.5
          ? scheme.primary
          : scheme.onSurface;
      return Padding(
        padding:
            EdgeInsets.fromLTRB(side, floating ? 4 : 0, side, floating ? 8 : 0),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: width),
            child: Material(
              color: surface,
              clipBehavior: Clip.antiAlias,
              shape: floating
                  ? const ContinuousRectangleBorder(
                      borderRadius: BorderRadius.all(Radius.circular(40)))
                  : const RoundedRectangleBorder(),
              child: SizedBox(
                height: height,
                child: Row(
                  children: [
                    _tab(
                        context,
                        0,
                        Icons.home_outlined,
                        Icons.home,
                        allLabels[0],
                        displayLabels[0],
                        labelSize,
                        captionPadding,
                        style,
                        scheme,
                        selectedColor,
                        reducedMotion),
                    _tab(
                        context,
                        1,
                        Icons.receipt_long_outlined,
                        Icons.receipt_long,
                        allLabels[1],
                        displayLabels[1],
                        labelSize,
                        captionPadding,
                        style,
                        scheme,
                        selectedColor,
                        reducedMotion),
                    _item(
                      key: const ValueKey('bottom-add-record'),
                      label: allLabels[2],
                      displayLabel: displayLabels[2],
                      labelSize: labelSize,
                      captionPadding: captionPadding,
                      onTap: onCenterTap,
                      selected: false,
                      showLabel: style.labels == HayPetNavLabels.all,
                      foreground: scheme.onSurfaceVariant,
                      icon: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                            color: scheme.primary, shape: BoxShape.circle),
                        child:
                            Icon(Icons.add, color: scheme.onPrimary, size: 22),
                      ),
                    ),
                    _tab(
                        context,
                        2,
                        Icons.insights_outlined,
                        Icons.insights,
                        allLabels[3],
                        displayLabels[3],
                        labelSize,
                        captionPadding,
                        style,
                        scheme,
                        selectedColor,
                        reducedMotion),
                    _tab(
                        context,
                        4,
                        Icons.photo_library_outlined,
                        Icons.photo_library,
                        allLabels[4],
                        displayLabels[4],
                        labelSize,
                        captionPadding,
                        style,
                        scheme,
                        selectedColor,
                        reducedMotion),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final content = LayoutBuilder(
        builder: (context, constraints) => bar(
            context,
            constraints.hasBoundedWidth
                ? constraints.maxWidth
                : MediaQuery.sizeOf(context).width));
    final safe = preview ? content : SafeArea(top: false, child: content);
    return floating
        ? safe
        : DecoratedBox(
            decoration: BoxDecoration(
              color: surface,
              border:
                  Border(top: BorderSide(color: HayPetBorder.divider(context))),
            ),
            child: safe,
          );
  }

  Widget _tab(
    BuildContext context,
    int index,
    IconData icon,
    IconData activeIcon,
    String label,
    String displayLabel,
    double labelSize,
    double captionPadding,
    HayPetAppearance style,
    ColorScheme scheme,
    Color selectedColor,
    bool reducedMotion,
  ) {
    final selected = currentIndex == index;
    final showLabel = style.labels == HayPetNavLabels.all ||
        (style.labels == HayPetNavLabels.selected && selected);
    final selectedForeground =
        style.selectedCapsule ? scheme.onPrimaryContainer : scheme.primary;
    return _item(
      key: ValueKey('bottom-tab-$index'),
      label: label,
      displayLabel: displayLabel,
      labelSize: labelSize,
      captionPadding: captionPadding,
      selected: selected,
      showLabel: showLabel,
      onTap: () => onTabTap(index),
      foreground: selected ? selectedColor : scheme.onSurfaceVariant,
      icon: AnimatedContainer(
        key: ValueKey('bottom-indicator-$index'),
        duration: reducedMotion ? Duration.zero : HayPetDuration.fast,
        width: 40,
        height: 36,
        decoration: BoxDecoration(
          color: selected && style.selectedCapsule
              ? scheme.primaryContainer
              : Colors.transparent,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Icon(selected ? activeIcon : icon,
            color: selected ? selectedForeground : scheme.onSurfaceVariant,
            size: 24),
      ),
    );
  }

  Widget _item({
    required Key key,
    required String label,
    required String displayLabel,
    required double labelSize,
    required double captionPadding,
    required bool selected,
    required bool showLabel,
    required Color foreground,
    required Widget icon,
    required VoidCallback onTap,
  }) =>
      Expanded(
        child: Semantics(
          label: label,
          button: true,
          selected: selected,
          onTap: onTap,
          excludeSemantics: true,
          child: Tooltip(
            message: label,
            excludeFromSemantics: true,
            child: InkWell(
              key: key,
              onTap: onTap,
              child: SizedBox(
                height: double.infinity,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: captionPadding),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      icon,
                      if (showLabel) ...[
                        const SizedBox(height: 4),
                        Text(displayLabel,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: labelSize,
                                height: 1.15,
                                color: foreground,
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w500)),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

double contrastText(Color a, Color b) {
  final x = a.computeLuminance();
  final y = b.computeLuminance();
  return (math.max(x, y) + .05) / (math.min(x, y) + .05);
}
