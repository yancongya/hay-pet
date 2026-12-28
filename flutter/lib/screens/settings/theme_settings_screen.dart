import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/appearance_provider.dart';
import '../../providers/settings_providers.dart';
import '../../theme/appearance.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import '../../utils/user_facing_error.dart';
import '../../widgets/common/miuix_select.dart';
import '../../widgets/common/preference_group.dart';
import '../../widgets/hay_pet_bottom_bar.dart';
import 'settings_subpage_widgets.dart';

String _tr(BuildContext context, String zh, String en) =>
    Localizations.localeOf(context).languageCode == 'zh' ? zh : en;

class ThemeSettingsScreen extends ConsumerStatefulWidget {
  const ThemeSettingsScreen({super.key});

  @override
  ConsumerState<ThemeSettingsScreen> createState() =>
      _ThemeSettingsScreenState();
}

class _ThemeSettingsScreenState extends ConsumerState<ThemeSettingsScreen> {
  int _previewIndex = 0;

  Future<void> _save(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
        userFacingError(error,
            fallback: _tr(context, '主题设置保存失败，请重试',
                'Unable to save appearance. Try again.')),
      )));
    }
  }

  @override
  Widget build(BuildContext context) {
    final appearance = ref.watch(appearanceProvider);
    final notifier = ref.read(appearanceProvider.notifier);
    final settings = ref.watch(settingsProvider);
    final canEdit = notifier.canEdit;
    final activeTheme = Theme.of(context);
    final previewTheme = HayPetTheme.forBrightness(activeTheme.brightness,
            appearance: appearance)
        .copyWith(
      textTheme: activeTheme.textTheme,
      primaryTextTheme: activeTheme.primaryTextTheme,
    );
    final scheme = previewTheme.colorScheme;
    final motions = [
      HayPetSelectOption(
          HayPetTabMotion.system, _tr(context, '跟随系统', 'Follow system')),
      HayPetSelectOption(
          HayPetTabMotion.slide, _tr(context, '平移过渡', 'Slide transitions')),
      HayPetSelectOption(
          HayPetTabMotion.reduced, _tr(context, '减少动态效果', 'Reduce motion')),
    ];
    return SettingsSubpageScaffold(
      title: _tr(context, '主题设置', 'Theme settings'),
      subtitle: _tr(context, '外观与底部导航', 'Appearance and bottom navigation'),
      children: [
        Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: Text(_tr(context, '实时预览', 'Live preview'),
                    style: HayPetTextStyles.title(context)),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(
                        child: _ColorSample(
                      label: _tr(context, '主题色示例', 'Accent sample'),
                      color: scheme.primary,
                      foreground: scheme.onPrimary,
                    )),
                    const SizedBox(width: 8),
                    Expanded(
                        child: _ColorSample(
                      label: _tr(context, '选中色示例', 'Selected sample'),
                      color: scheme.primaryContainer,
                      foreground: scheme.onPrimaryContainer,
                    )),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Theme(
                data: previewTheme,
                child: ColoredBox(
                  color: previewTheme.scaffoldBackgroundColor,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: HayPetBottomBar(
                      key: const ValueKey('theme-navigation-preview'),
                      currentIndex: _previewIndex,
                      onTabTap: (index) =>
                          setState(() => _previewIndex = index),
                      onCenterTap: () {},
                      preview: true,
                      appearance: appearance,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                child: Text(
                    _tr(context, '新增始终居中；预览不会添加记录。',
                        'Add stays centered. This preview creates no records.'),
                    style: HayPetTextStyles.subtitle(context)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        HayPetPreferenceGroup(
          title: _tr(context, '主题', 'Theme'),
          children: [
            HayPetPreferenceSwitch(
              key: const ValueKey('theme-mode-system'),
              title: _tr(context, '跟随系统', 'Follow system'),
              value: settings.themeMode == HayPetThemeMode.system,
              onChanged: canEdit
                  ? (enabled) => _save(() => ref
                      .read(settingsProvider.notifier)
                      .setThemeMode(enabled
                          ? HayPetThemeMode.system
                          : (activeTheme.brightness == Brightness.dark
                              ? HayPetThemeMode.dark
                              : HayPetThemeMode.light)))
                  : null,
            ),
            HayPetPreferenceSwitch(
              key: const ValueKey('theme-mode-dark'),
              title: _tr(context, '深色模式', 'Dark mode'),
              value: activeTheme.brightness == Brightness.dark,
              onChanged: canEdit && settings.themeMode != HayPetThemeMode.system
                  ? (enabled) => _save(() => ref
                      .read(settingsProvider.notifier)
                      .setThemeMode(enabled
                          ? HayPetThemeMode.dark
                          : HayPetThemeMode.light))
                  : null,
            ),
            _AccentPalette(
              key: const ValueKey('theme-color-palette'),
              selected: appearance.accent,
              onChanged: canEdit
                  ? (color) => _save(() => notifier.setAccent(color))
                  : null,
            ),
          ],
        ),
        const SizedBox(height: 16),
        HayPetPreferenceGroup(
          title: _tr(context, '底部导航', 'Bottom navigation'),
          children: [
            HayPetPreferenceSwitch(
              key: const ValueKey('theme-navigation-style'),
              title: _tr(context, '悬浮胶囊', 'Floating navigation'),
              value: appearance.style == HayPetNavStyle.floating,
              onChanged: canEdit
                  ? (enabled) => _save(() => notifier.setStyle(enabled
                      ? HayPetNavStyle.floating
                      : HayPetNavStyle.docked))
                  : null,
            ),
            HayPetPreferenceSwitch(
              key: const ValueKey('theme-navigation-labels'),
              title: _tr(context, '显示文字', 'Show labels'),
              value: appearance.labels != HayPetNavLabels.icons,
              onChanged: canEdit
                  ? (enabled) => _save(() => notifier.setLabels(
                      enabled ? HayPetNavLabels.all : HayPetNavLabels.icons))
                  : null,
            ),
            HayPetPreferenceSwitch(
              key: const ValueKey('theme-navigation-capsule'),
              title: _tr(context, '选中胶囊', 'Selected capsule'),
              value: appearance.selectedCapsule,
              onChanged: canEdit
                  ? (value) => _save(() => notifier.setCapsule(value))
                  : null,
            ),
          ],
        ),
        const SizedBox(height: 16),
        HayPetPreferenceGroup(
          title: _tr(context, '交互动效', 'Transitions'),
          children: [
            _AppearanceChoice<HayPetTabMotion>(
              key: const ValueKey('theme-navigation-motion'),
              title: _tr(context, '页面切换动画', 'Page transitions'),
              options: motions,
              value: appearance.effectiveTabMotion,
              onChanged: canEdit
                  ? (value) => _save(() => notifier.setTabMotion(value))
                  : null,
            ),
            HayPetPreferenceSwitch(
              key: const ValueKey('theme-predictive-back'),
              title: _tr(context, '预测式返回', 'Predictive back'),
              summary: _tr(context, '关闭时使用普通页面返回动效',
                  'Use the standard page transition when off'),
              value: appearance.predictiveBack,
              onChanged: canEdit
                  ? (enabled) =>
                      _save(() => notifier.setPredictiveBack(enabled))
                  : null,
            ),
          ],
        ),
        const SizedBox(height: 16),
        HayPetPreferenceGroup(
          children: [
            HayPetPreferenceTile(
              key: const ValueKey('theme-reset-local'),
              title: _tr(context, '恢复本机样式默认', 'Reset local appearance'),
              summary: _tr(
                  context, '不改变账号同步的外观模式', 'Keeps the synced light/dark mode'),
              icon: Icons.refresh_rounded,
              enabled: canEdit,
              onTap: () => _save(notifier.reset),
            ),
          ],
        ),
      ],
    );
  }
}

String _accentName(BuildContext context, HayPetAccent accent) =>
    switch (accent) {
      HayPetAccent.brand => _tr(context, '品牌橙（默认）', 'Brand orange (default)'),
      HayPetAccent.blue => _tr(context, 'Miuix 蓝', 'Miuix blue'),
      HayPetAccent.green => _tr(context, '自然绿', 'Natural green'),
      HayPetAccent.purple => _tr(context, '雾紫', 'Mist purple'),
      HayPetAccent.rose => _tr(context, '莓粉', 'Berry rose'),
      HayPetAccent.teal => _tr(context, '潮汐青', 'Tidal teal'),
      HayPetAccent.slate => _tr(context, '岩灰', 'Stone slate'),
    };

/// Direct color palette: a single tap updates the actual theme immediately.
/// Each swatch is independently labelled and selectable without a modal.
class _AccentPalette extends StatelessWidget {
  const _AccentPalette({super.key, required this.selected, this.onChanged});

  final HayPetAccent selected;
  final ValueChanged<HayPetAccent>? onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final brandScheme = HayPetTheme.forBrightness(theme.brightness).colorScheme;
    const accents = HayPetAccent.values;
    return SizedBox(
      width: double.infinity,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_tr(context, '主题色', 'Accent color'),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      )),
                  const SizedBox(height: 2),
                  Text(
                    _accentName(context, selected),
                    key: const ValueKey('theme-current-accent'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final width =
                      (constraints.maxWidth / accents.length).clamp(48.0, 76.0);
                  return SingleChildScrollView(
                    key: const ValueKey('theme-accent-scroll'),
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final accent in accents)
                          SizedBox(
                            width: width,
                            height: 48,
                            child: _AccentDot(
                              key: ValueKey('theme-accent-${accent.name}'),
                              label: _accentName(context, accent),
                              accent: applyHayPetAccent(brandScheme, accent),
                              selected: selected == accent,
                              onTap: onChanged == null
                                  ? null
                                  : () => onChanged!(accent),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccentDot extends StatelessWidget {
  const _AccentDot({
    super.key,
    required this.label,
    required this.accent,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final ColorScheme accent;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: label,
      selected: selected,
      enabled: onTap != null,
      onTap: onTap,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Center(
            child: Container(
              width: 42,
              height: 42,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  width: 2,
                  color: selected ? scheme.onSurface : Colors.transparent,
                ),
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: onTap == null
                      ? accent.primary.withValues(alpha: .45)
                      : accent.primary,
                  shape: BoxShape.circle,
                ),
                child: selected
                    ? Icon(
                        Icons.check_rounded,
                        size: 20,
                        color: accent.onPrimary,
                      )
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ColorSample extends StatelessWidget {
  const _ColorSample(
      {required this.label, required this.color, required this.foreground});
  final String label;
  final Color color;
  final Color foreground;
  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
        decoration: BoxDecoration(
            color: color, borderRadius: BorderRadius.circular(16)),
        alignment: Alignment.center,
        child: Text(label,
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .labelLarge
                ?.copyWith(color: foreground)),
      );
}

class _AppearanceChoice<T> extends StatelessWidget {
  const _AppearanceChoice(
      {super.key,
      required this.title,
      required this.options,
      required this.value,
      required this.onChanged});

  final String title;
  final List<HayPetSelectOption<T>> options;
  final T value;
  final ValueChanged<T>? onChanged;

  @override
  Widget build(BuildContext context) => HayPetSelect<T>(
        tooltip: title,
        wheel: true,
        options: options,
        value: value,
        onChanged: onChanged,
        child: ListTile(
          enabled: onChanged != null,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16),
          minTileHeight: 60,
          minVerticalPadding: 10,
          title:
              Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle:
              Text(options.firstWhere((entry) => entry.value == value).label),
          trailing: const Icon(Icons.unfold_more_rounded, size: 20),
        ),
      );
}
