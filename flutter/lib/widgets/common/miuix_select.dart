import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/app_localizations.dart';
import '../../theme/tokens.dart';

/// One controlled choice in a HeyPet selection control. A null [value] may
/// itself be a meaningful option (e.g. an expiry that never expires).
class HayPetSelectOption<T> {
  const HayPetSelectOption(
    this.value,
    this.label, {
    this.enabled = true,
    this.isAction = false,
  });

  final T value;
  final String label;
  final bool enabled;

  /// A trailing one-off action, not a selected option (e.g. jump to latest).
  final bool isAction;
}

/// Miuix-inspired, controlled single selection.
///
/// Short form choices use a fixed-extent centered wheel with explicit confirm.
/// Long forms retain a searchable sheet; compact toolbar/action triggers retain
/// the fast anchored popup. Modal routes handle dismissal and focus restoration.
/// This widget never owns or writes the caller's setting or business value.
class HayPetSelect<T> extends StatelessWidget {
  const HayPetSelect({
    super.key,
    this.label,
    required this.tooltip,
    required this.options,
    required this.value,
    required this.onChanged,
    this.placeholder,
    this.child,
    this.searchable,
    this.wheel = false,
  });

  final String? label;
  final String tooltip;
  final List<HayPetSelectOption<T>> options;
  final T? value;
  final ValueChanged<T>? onChanged;
  final String? placeholder;

  /// Optional compact trigger for an existing toolbar (must be >=48dp high).
  final Widget? child;

  /// Opt a preference/custom child trigger into the centered wheel while
  /// compact toolbar children keep fast popup selection by default.
  final bool wheel;

  /// Defaults to search for lists over eight non-action choices.
  final bool? searchable;

  HayPetSelectOption<T>? get _selected {
    for (final option in options) {
      if (!option.isAction && option.value == value) return option;
    }
    return null;
  }

  bool get _enabled => onChanged != null && options.any((o) => o.enabled);

  bool get _usesSheet =>
      searchable ?? options.where((option) => !option.isAction).length > 8;

  bool get _usesWheel =>
      (child == null || wheel) &&
      !_usesSheet &&
      !options.any((option) => option.isAction);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selected = _selected;
    final trigger = child ??
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Ink(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: HayPetSurface.input(context),
              borderRadius: HayPetRadius.mdAll,
              border: Border.all(color: HayPetBorder.card(context)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (label != null)
                        Text(label!,
                            style: theme.textTheme.labelMedium?.copyWith(
                                color: _enabled
                                    ? theme.colorScheme.onSurfaceVariant
                                    : theme.disabledColor)),
                      Text(
                        selected?.label ??
                            placeholder ??
                            Localizations.of<AppLocalizations>(
                                    context, AppLocalizations)
                                ?.profileNotFilled ??
                            '—',
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: !_enabled
                              ? theme.disabledColor
                              : selected == null
                                  ? theme.colorScheme.onSurfaceVariant
                                  : theme.colorScheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(Icons.unfold_more_rounded,
                    size: 20,
                    color: _enabled
                        ? theme.colorScheme.onSurfaceVariant
                        : theme.disabledColor),
              ],
            ),
          ),
        );
    if (_usesSheet || _usesWheel) {
      return Tooltip(
        message: tooltip,
        child: Semantics(
          button: true,
          enabled: _enabled,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: HayPetRadius.mdAll,
              onTap: _enabled
                  ? () async {
                      final picked =
                          await showModalBottomSheet<HayPetSelectOption<T>>(
                        context: context,
                        isScrollControlled: true,
                        useSafeArea: true,
                        showDragHandle: _usesSheet,
                        // Wheel drags belong only to its fixed-extent scroll,
                        // not a draggable bottom sheet.
                        enableDrag: !_usesWheel,
                        constraints: const BoxConstraints(maxWidth: 480),
                        builder: (_) => _usesWheel
                            ? _HayPetSelectWheel<T>(
                                title: label ?? tooltip,
                                options: options,
                                selected: selected,
                              )
                            : _HayPetSelectSheet<T>(
                                title: label ?? tooltip,
                                options: options,
                                selected: selected,
                                emptyLabel: placeholder,
                              ),
                      );
                      if (!context.mounted || picked == null) return;
                      onChanged?.call(picked.value);
                    }
                  : null,
              child: trigger,
            ),
          ),
        ),
      );
    }
    return PopupMenuButton<HayPetSelectOption<T>>(
      tooltip: tooltip,
      enabled: _enabled,
      position: PopupMenuPosition.under,
      offset: const Offset(0, 4),
      color: theme.colorScheme.surfaceContainer,
      surfaceTintColor: Colors.transparent,
      elevation: 4,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: HayPetRadius.lgAll),
      constraints: const BoxConstraints(minWidth: 200, maxWidth: 288),
      menuPadding: const EdgeInsets.symmetric(vertical: 4),
      onSelected: (option) => onChanged?.call(option.value),
      itemBuilder: (_) => [
        for (var i = 0; i < options.length; i++) ...[
          if (i > 0 && options[i].isAction && !options[i - 1].isAction)
            const PopupMenuDivider(height: 1),
          PopupMenuItem<HayPetSelectOption<T>>(
            key: ValueKey('haypet-select-option-$i'),
            value: options[i],
            enabled: options[i].enabled,
            height: 50,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: _SelectRow(
              label: options[i].label,
              enabled: options[i].enabled,
              selected: identical(options[i], selected),
            ),
          ),
        ],
      ],
      child: trigger,
    );
  }
}

/// Miuix NumberPicker-inspired presentation; Flutter's own fixed-extent
/// scrolling handles fling, snapping, pointer and accessibility scroll.
class _HayPetSelectWheel<T> extends StatefulWidget {
  const _HayPetSelectWheel({
    required this.title,
    required this.options,
    required this.selected,
  });

  final String title;
  final List<HayPetSelectOption<T>> options;
  final HayPetSelectOption<T>? selected;

  @override
  State<_HayPetSelectWheel<T>> createState() => _HayPetSelectWheelState<T>();
}

class _CancelSelectIntent extends Intent {
  const _CancelSelectIntent();
}

class _HayPetSelectWheelState<T> extends State<_HayPetSelectWheel<T>> {
  late final FixedExtentScrollController _controller;
  late int _index;
  bool _scrolling = false;

  @override
  void initState() {
    super.initState();
    final selected = widget.options.indexWhere(
      (option) => identical(option, widget.selected),
    );
    _index = selected >= 0
        ? selected
        : widget.options.indexWhere((option) => option.enabled);
    if (_index < 0) _index = 0;
    _controller = FixedExtentScrollController(initialItem: _index);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  int? _nextEnabled(int from, int direction) {
    for (var i = from + direction;
        i >= 0 && i < widget.options.length;
        i += direction) {
      if (widget.options[i].enabled) return i;
    }
    return null;
  }

  void _moveTo(int index) {
    if (!_controller.hasClients || !widget.options[index].enabled) return;
    if (MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context)) {
      _controller.jumpToItem(index);
    } else {
      _controller.animateToItem(
        index,
        duration: HayPetDuration.fast,
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _confirm() {
    if (_scrolling || !_controller.hasClients) return;
    final index = _controller.selectedItem;
    if (index != _index || !widget.options[index].enabled) return;
    // The non-null option object (even if its value is null) distinguishes
    // confirmed selection from cancel, outside tap or system Back.
    Navigator.pop(context, widget.options[index]);
  }

  KeyEventResult _onWheelKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    int? next;
    if (key == LogicalKeyboardKey.arrowUp) {
      next = _nextEnabled(_index, -1);
    } else if (key == LogicalKeyboardKey.arrowDown) {
      next = _nextEnabled(_index, 1);
    } else if (key == LogicalKeyboardKey.home) {
      next = _nextEnabled(-1, 1);
    } else if (key == LogicalKeyboardKey.end) {
      next = _nextEnabled(widget.options.length, -1);
    } else if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.space) {
      _confirm();
      return KeyEventResult.handled;
    } else {
      return KeyEventResult.ignored;
    }
    if (next != null) _moveTo(next);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = Localizations.of<AppLocalizations>(context, AppLocalizations);
    final material = MaterialLocalizations.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final highContrast = MediaQuery.highContrastOf(context);
    final selected = widget.options[_index];
    final next = _nextEnabled(_index, 1);
    final previous = _nextEnabled(_index, -1);
    final textStyle =
        (theme.textTheme.titleMedium ?? const TextStyle(fontSize: 16))
            .copyWith(height: 1.2);
    // A two-line option remains entirely inside the selected band at 2x.
    final extent = (scaler.scale(textStyle.fontSize ?? 16) * 2.4 + 16)
        .clamp(56.0, double.infinity);
    final available = MediaQuery.sizeOf(context).height;
    // Keep an odd number of rows and leave room for the title/actions in
    // landscape and accessibility layouts, without shrinking touch targets.
    final visibleRows =
        widget.options.length > 3 && available > extent * 5 + 164 ? 5 : 3;

    return Shortcuts(
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.escape): _CancelSelectIntent(),
      },
      child: Actions(
        actions: {
          _CancelSelectIntent: CallbackAction<_CancelSelectIntent>(
            onInvoke: (_) => Navigator.pop(context),
          ),
        },
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    widget.title,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Focus(
                    autofocus: true,
                    onKeyEvent: _onWheelKey,
                    child: Semantics(
                      container: true,
                      label: widget.title,
                      value: selected.label,
                      increasedValue:
                          next == null ? null : widget.options[next].label,
                      decreasedValue: previous == null
                          ? null
                          : widget.options[previous].label,
                      onIncrease: next == null ? null : () => _moveTo(next),
                      onDecrease:
                          previous == null ? null : () => _moveTo(previous),
                      child: SizedBox(
                        key: const ValueKey('haypet-select-wheel'),
                        height: extent * visibleRows,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Positioned(
                              left: 0,
                              right: 0,
                              child: IgnorePointer(
                                child: Container(
                                  key: const ValueKey(
                                      'haypet-select-wheel-band'),
                                  height: extent,
                                  decoration: BoxDecoration(
                                    color: scheme.primaryContainer,
                                    borderRadius: HayPetRadius.mdAll,
                                  ),
                                ),
                              ),
                            ),
                            NotificationListener<ScrollNotification>(
                              onNotification: (notification) {
                                if (notification.depth != 0) return false;
                                if (notification is ScrollStartNotification &&
                                    !_scrolling) {
                                  setState(() => _scrolling = true);
                                } else if (notification
                                        is ScrollEndNotification &&
                                    _scrolling) {
                                  setState(() => _scrolling = false);
                                }
                                return false;
                              },
                              child: ListWheelScrollView(
                                controller: _controller,
                                physics: const FixedExtentScrollPhysics(
                                  parent: ClampingScrollPhysics(),
                                ),
                                itemExtent: extent,
                                diameterRatio: 24,
                                perspective: .001,
                                onSelectedItemChanged: (index) {
                                  if (index != _index) {
                                    setState(() => _index = index);
                                  }
                                },
                                children: [
                                  for (var i = 0;
                                      i < widget.options.length;
                                      i++)
                                    _wheelRow(i, textStyle, highContrast),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          key: const ValueKey('haypet-select-cancel'),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 48),
                          ),
                          onPressed: () => Navigator.pop(context),
                          child: Text(
                              l10n?.cancel ?? material.cancelButtonLabel,
                              textAlign: TextAlign.center),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          key: const ValueKey('haypet-select-confirm'),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 48),
                          ),
                          onPressed:
                              selected.enabled && !_scrolling ? _confirm : null,
                          child: Text(l10n?.confirm ?? material.okButtonLabel,
                              textAlign: TextAlign.center),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _wheelRow(int index, TextStyle style, bool highContrast) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final option = widget.options[index];
    final centered = index == _index;
    final color = !option.enabled
        ? theme.disabledColor
        : centered
            ? scheme.onPrimaryContainer
            : highContrast || (index - _index).abs() <= 1
                ? scheme.onSurfaceVariant
                : Color.lerp(scheme.onSurfaceVariant, scheme.surface, .12)!;
    final tap = option.enabled ? () => _moveTo(index) : null;
    return Semantics(
      key: ValueKey('haypet-select-wheel-option-$index'),
      selected: centered,
      button: true,
      enabled: option.enabled,
      label: option.label,
      onTap: tap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: tap,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Text(
              option.label,
              style: style.copyWith(
                color: color,
                fontWeight: centered ? FontWeight.w700 : FontWeight.w400,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}

class _SelectRow extends StatelessWidget {
  const _SelectRow({
    required this.label,
    required this.enabled,
    required this.selected,
  });

  final String label;
  final bool enabled;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = !enabled
        ? theme.disabledColor
        : selected
            ? scheme.primary
            : scheme.onSurface;
    return Semantics(
      selected: selected,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: color,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 24,
              child: selected
                  ? Icon(Icons.check_rounded, size: 22, color: color)
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _HayPetSelectSheet<T> extends StatefulWidget {
  const _HayPetSelectSheet({
    required this.title,
    required this.options,
    required this.selected,
    this.emptyLabel,
  });

  final String title;
  final List<HayPetSelectOption<T>> options;
  final HayPetSelectOption<T>? selected;
  final String? emptyLabel;

  @override
  State<_HayPetSelectSheet<T>> createState() => _HayPetSelectSheetState<T>();
}

class _HayPetSelectSheetState<T> extends State<_HayPetSelectSheet<T>> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final localizations = MaterialLocalizations.of(context);
    final query = _query.trim().toLowerCase();
    final options = widget.options
        .where((option) => option.label.toLowerCase().contains(query))
        .toList();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) => ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: (MediaQuery.sizeOf(context).height * .72)
                  .clamp(0.0, constraints.maxHeight),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(widget.title,
                            style: theme.textTheme.titleLarge,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis),
                      ),
                      IconButton(
                        tooltip: localizations.closeButtonTooltip,
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    key: const ValueKey('haypet-select-search'),
                    onChanged: (value) => setState(() => _query = value),
                    decoration: InputDecoration(
                      hintText: localizations.searchFieldLabel,
                      prefixIcon: const Icon(Icons.search_rounded),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Flexible(
                    child: Material(
                      color: theme.colorScheme.surfaceContainer,
                      borderRadius: HayPetRadius.lgAll,
                      clipBehavior: Clip.antiAlias,
                      child: options.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.all(16),
                              child: Text(
                                  Localizations.of<AppLocalizations>(
                                              context, AppLocalizations)
                                          ?.empty ??
                                      widget.emptyLabel ??
                                      '—',
                                  textAlign: TextAlign.center),
                            )
                          : ListView.builder(
                              shrinkWrap: true,
                              itemCount: options.length,
                              itemBuilder: (context, index) {
                                final option = options[index];
                                return InkWell(
                                  onTap: option.enabled
                                      ? () => Navigator.pop(context, option)
                                      : null,
                                  child: ConstrainedBox(
                                    constraints:
                                        const BoxConstraints(minHeight: 50),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 16),
                                      child: _SelectRow(
                                        label: option.label,
                                        enabled: option.enabled,
                                        selected:
                                            identical(option, widget.selected),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
