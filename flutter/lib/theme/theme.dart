import 'package:flutter/material.dart';

import 'appearance.dart';

class HayPetColors {
  static const Color primary = Color(0xFFD9772B);
  static const Color primaryHover = Color(0xFFE48D49);
  static const Color primaryBg = Color(0xFFFFF1E4);

  static const Color secondary = Color(0xFFC96D88);
  static const Color success = Color(0xFF5FA87A);
  static const Color warning = Color(0xFFD89A3A);
  static const Color error = Color(0xFFB85C5C);
  static const Color info = Color(0xFF4B74C6);

  static const Color text = Color(0xFF2E2B28);
  static const Color textSecondary = Color(0xFF6F675F);
  static const Color textTertiary = Color(0xFFA69C91);
  static const Color border = Color(0xFFE8DCCF);
  static const Color bg = Color(0xFFFFFCF8);
  static const Color bgSecondary = Color(0xFFF8F1E8);
  static const Color bgElevated = Color(0xFFFFFDFB);
}

class HayPetTheme {
  static const _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: HayPetColors.primary,
    onPrimary: Colors.white,
    primaryContainer: HayPetColors.primaryBg,
    onPrimaryContainer: HayPetColors.text,
    secondary: HayPetColors.secondary,
    onSecondary: Colors.white,
    secondaryContainer: Color(0xFFF8DCE3),
    onSecondaryContainer: HayPetColors.text,
    tertiary: HayPetColors.info,
    onTertiary: Colors.white,
    tertiaryContainer: Color(0xFFDCE7F8),
    onTertiaryContainer: HayPetColors.text,
    error: HayPetColors.error,
    onError: Colors.white,
    errorContainer: Color(0xFFF8D7D7),
    onErrorContainer: HayPetColors.text,
    surface: HayPetColors.bgElevated,
    onSurface: HayPetColors.text,
    surfaceContainerHighest: HayPetColors.bgSecondary,
    onSurfaceVariant: HayPetColors.textSecondary,
    outline: HayPetColors.border,
    outlineVariant: Color(0xFFF0E5D9),
    shadow: Color(0x22000000),
    scrim: Color(0x66000000),
    inverseSurface: Color(0xFF2E2B28),
    onInverseSurface: Colors.white,
    inversePrimary: Color(0xFFFFC8A8),
  );

  static const _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFFFFA366),
    onPrimary: Color(0xFF2A1A10),
    primaryContainer: Color(0xFF4C2F1E),
    onPrimaryContainer: Color(0xFFFFE5D5),
    secondary: Color(0xFFDF8DA4),
    onSecondary: Color(0xFF301720),
    secondaryContainer: Color(0xFF4D2635),
    onSecondaryContainer: Color(0xFFFADBE5),
    tertiary: Color(0xFF72A6E8),
    onTertiary: Color(0xFF0F1C2C),
    tertiaryContainer: Color(0xFF22354F),
    onTertiaryContainer: Color(0xFFD9E6FA),
    error: Color(0xFFE07C7C),
    onError: Color(0xFF2A1111),
    errorContainer: Color(0xFF532020),
    onErrorContainer: Color(0xFFF9DCDC),
    surface: Color(0xFF1D1814),
    onSurface: Color(0xFFF5EDE5),
    surfaceContainerHighest: Color(0xFF2A2520),
    onSurfaceVariant: Color(0xFFB5AAA0),
    outline: Color(0xFF302820),
    outlineVariant: Color(0xFF423831),
    shadow: Color(0x66000000),
    scrim: Color(0x88000000),
    inverseSurface: Color(0xFFF5EDE5),
    onInverseSurface: Color(0xFF1D1814),
    inversePrimary: Color(0xFFD9772B),
  );

  static ThemeData get light => forBrightness(Brightness.light);
  static ThemeData get dark => forBrightness(Brightness.dark);

  static ThemeData forBrightness(Brightness brightness,
          {HayPetAppearance appearance = const HayPetAppearance()}) =>
      _applyMiuix(
          brightness == Brightness.dark ? _darkBase : _lightBase, appearance);

  static ThemeData get _lightBase {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: _lightScheme,
      scaffoldBackgroundColor: HayPetColors.bgSecondary,
      appBarTheme: const AppBarTheme(
        backgroundColor: HayPetColors.bgSecondary,
        foregroundColor: HayPetColors.text,
        elevation: 0,
        centerTitle: false,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: HayPetColors.bgElevated,
        surfaceTintColor: Colors.transparent,
        indicatorColor: HayPetColors.primaryBg,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            color: selected ? HayPetColors.primary : HayPetColors.textSecondary,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
            fontSize: 12,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? HayPetColors.primary : HayPetColors.textSecondary,
            size: 24,
          );
        }),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: HayPetColors.bgElevated,
        selectedColor: HayPetColors.primaryBg,
        side: const BorderSide(color: HayPetColors.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        labelStyle: const TextStyle(
          color: HayPetColors.text,
          fontWeight: FontWeight.w600,
        ),
        secondaryLabelStyle: const TextStyle(
          color: HayPetColors.text,
          fontWeight: FontWeight.w700,
        ),
        deleteIconColor: HayPetColors.textSecondary,
      ),
      dividerTheme: const DividerThemeData(
        color: HayPetColors.border,
        thickness: 1,
        space: 1,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: HayPetColors.text,
        contentTextStyle: const TextStyle(color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        behavior: SnackBarBehavior.floating,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: HayPetColors.bgElevated,
        modalBackgroundColor: HayPetColors.bgElevated,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: HayPetColors.bgElevated,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(20)),
        ),
      ),
      cardTheme: CardThemeData(
        color: HayPetColors.bgElevated,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: HayPetColors.border, width: 1.5),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: HayPetColors.primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: HayPetColors.text,
          side: const BorderSide(color: HayPetColors.border),
          minimumSize: const Size(0, 44),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: HayPetColors.primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: HayPetColors.primary,
          minimumSize: const Size(40, 40),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: HayPetColors.textSecondary,
          backgroundColor: Colors.transparent,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: HayPetColors.bgElevated,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: HayPetColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: HayPetColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: HayPetColors.primary, width: 2),
        ),
      ),
    );
  }

  static ThemeData get _darkBase {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: _darkScheme,
      scaffoldBackgroundColor: const Color(0xFF14110E),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF14110E),
        foregroundColor: Color(0xFFF5EDE5),
        elevation: 0,
        centerTitle: false,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: const Color(0xFF1D1814),
        surfaceTintColor: Colors.transparent,
        indicatorColor: const Color(0x33FFA366),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            color: selected ? const Color(0xFFFFA366) : const Color(0xFFB5AAA0),
            fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
            fontSize: 12,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? const Color(0xFFFFA366) : const Color(0xFFB5AAA0),
            size: 24,
          );
        }),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: const Color(0xFF1D1814),
        selectedColor: const Color(0x33FFA366),
        side: const BorderSide(color: Color(0xFF302820)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        labelStyle: const TextStyle(
          color: Color(0xFFF5EDE5),
          fontWeight: FontWeight.w600,
        ),
        secondaryLabelStyle: const TextStyle(
          color: Color(0xFFFFE5D5),
          fontWeight: FontWeight.w700,
        ),
        deleteIconColor: const Color(0xFFB5AAA0),
      ),
      dividerTheme: const DividerThemeData(
        color: Color(0xFF302820),
        thickness: 1,
        space: 1,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: const Color(0xFFF5EDE5),
        contentTextStyle: const TextStyle(color: Color(0xFF14110E)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        behavior: SnackBarBehavior.floating,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Color(0xFF1D1814),
        modalBackgroundColor: Color(0xFF1D1814),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: Color(0xFF1D1814),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(20)),
        ),
      ),
      cardTheme: CardThemeData(
        color: const Color(0xFF1D1814),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFF302820), width: 1.5),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF1D1814),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFF302820)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFF302820)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFFFA366), width: 2),
        ),
      ),
    );
  }
}

/// Shared design system approved in M1; preserve existing semantic colors.
ThemeData _applyMiuix(ThemeData base, HayPetAppearance appearance) {
  final brightness = base.brightness;
  final dark = brightness == Brightness.dark;
  final background = dark ? const Color(0xFF151517) : const Color(0xFFF2F3F5);
  final surface = dark ? const Color(0xFF232326) : Colors.white;
  final layer = dark ? const Color(0xFF303034) : const Color(0xFFF4F5F7);
  final text = dark ? const Color(0xFFF2F2F3) : const Color(0xFF202124);
  final muted = dark ? const Color(0xFFBBBBC2) : const Color(0xFF5E6067);
  final outline = dark ? const Color(0xFF48484E) : const Color(0xFFD8D9DE);
  final neutralScheme = base.colorScheme.copyWith(
    surface: surface,
    surfaceContainer: surface,
    surfaceContainerHigh: layer,
    surfaceContainerHighest: layer,
    onSurface: text,
    onSurfaceVariant: muted,
    outline: outline,
    outlineVariant: outline,
    onPrimary: const Color(0xFF261507),
    secondaryContainer: layer,
    onSecondaryContainer: text,
  );
  final scheme = applyHayPetAccent(neutralScheme, appearance.accent);
  // ContinuousRectangleBorder is a native Flutter shape; not a port of
  // Miuix's shader or Kotlin geometry. Keep a simple solid surface.
  const cardShape = ContinuousRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(32)),
  );
  final controlShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(16),
  );
  return base.copyWith(
    colorScheme: scheme,
    extensions: [appearance],
    // Only the Flutter page transition is selected; Android keeps its system
    // gesture dispatcher and all PopScope cancellation/protection semantics.
    pageTransitionsTheme: PageTransitionsTheme(builders: {
      ...base.pageTransitionsTheme.builders,
      TargetPlatform.android: appearance.predictiveBack
          ? const PredictiveBackPageTransitionsBuilder()
          : const ZoomPageTransitionsBuilder(),
    }),
    scaffoldBackgroundColor: background,
    canvasColor: background,
    appBarTheme: AppBarTheme(
      backgroundColor: background,
      foregroundColor: text,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    cardTheme: CardThemeData(
      color: surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: cardShape,
    ),
    dividerTheme: DividerThemeData(
      color: outline.withValues(alpha: .6),
      thickness: 1,
      space: 1,
    ),
    // Miuix uses a solid, borderless track and circular thumb. Keep Flutter's
    // native switch gestures, focus, disabled semantics and padded hit area.
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) {
          return Color.lerp(surface, text, dark ? .55 : .28);
        }
        if (states.contains(WidgetState.selected)) {
          return dark ? scheme.onPrimary : Colors.white;
        }
        return Colors.white;
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        final track = selected
            ? (dark || appearance.accent != HayPetAccent.brand
                ? scheme.primary
                : const Color(0xFFB45416))
            : Color.lerp(surface, muted, dark ? .60 : .78)!;
        return states.contains(WidgetState.disabled)
            ? Color.lerp(surface, track, .35)
            : track;
      }),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      materialTapTargetSize: MaterialTapTargetSize.padded,
    ),
    // Shared selection controls use the same neutral layer and semantic accent
    // as Miuix preference rows; keep Material's interaction/accessibility.
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) return null;
        return states.contains(WidgetState.selected)
            ? scheme.primary
            : Colors.transparent;
      }),
      checkColor: WidgetStatePropertyAll(scheme.onPrimary),
      side: BorderSide(color: scheme.outline, width: 1.5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      materialTapTargetSize: MaterialTapTargetSize.padded,
    ),
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) return null;
        return states.contains(WidgetState.selected)
            ? scheme.primary
            : scheme.onSurfaceVariant;
      }),
      materialTapTargetSize: MaterialTapTargetSize.padded,
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        shape: WidgetStatePropertyAll(controlShape),
        minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
        side: WidgetStatePropertyAll(BorderSide(color: outline)),
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) return null;
          return states.contains(WidgetState.selected)
              ? scheme.primaryContainer
              : layer;
        }),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) return null;
          return states.contains(WidgetState.selected)
              ? scheme.onPrimaryContainer
              : scheme.onSurfaceVariant;
        }),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: surface,
      surfaceTintColor: Colors.transparent,
      elevation: 3,
      shape: controlShape,
      textStyle: base.textTheme.bodyMedium?.copyWith(color: text),
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      shape: cardShape,
      headerBackgroundColor: surface,
      headerForegroundColor: text,
      todayBorder: BorderSide(color: scheme.primary),
      dayShape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
      yearShape: WidgetStatePropertyAll(controlShape),
      dayBackgroundColor: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.selected) &&
                  !states.contains(WidgetState.disabled)
              ? scheme.primary
              : null),
      dayForegroundColor: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.selected) &&
                  !states.contains(WidgetState.disabled)
              ? scheme.onPrimary
              : null),
      dividerColor: outline,
    ),
    timePickerTheme: TimePickerThemeData(
      backgroundColor: surface,
      shape: cardShape,
      hourMinuteShape: controlShape,
      dayPeriodShape: controlShape,
      hourMinuteColor: WidgetStateColor.resolveWith((states) =>
          states.contains(WidgetState.selected)
              ? scheme.primaryContainer
              : layer),
      hourMinuteTextColor: WidgetStateColor.resolveWith((states) =>
          states.contains(WidgetState.selected)
              ? scheme.onPrimaryContainer
              : text),
      dialBackgroundColor: layer,
      dialHandColor: scheme.primary,
      dialTextColor: WidgetStateColor.resolveWith((states) =>
          states.contains(WidgetState.selected) ? scheme.onPrimary : text),
      dayPeriodColor: WidgetStateColor.resolveWith((states) =>
          states.contains(WidgetState.selected)
              ? scheme.primaryContainer
              : layer),
      dayPeriodTextColor: WidgetStateColor.resolveWith((states) =>
          states.contains(WidgetState.selected)
              ? scheme.onPrimaryContainer
              : text),
    ),
    navigationBarTheme: appearance.accent == HayPetAccent.brand
        ? base.navigationBarTheme
        : base.navigationBarTheme.copyWith(
            backgroundColor: surface,
            indicatorColor: scheme.primaryContainer,
            labelTextStyle:
                WidgetStateProperty.resolveWith((states) => TextStyle(
                      color: states.contains(WidgetState.selected)
                          ? scheme.primary
                          : muted,
                      fontWeight: states.contains(WidgetState.selected)
                          ? FontWeight.w700
                          : FontWeight.w600,
                      fontSize: 12,
                    )),
            iconTheme:
                WidgetStateProperty.resolveWith((states) => IconThemeData(
                      color: states.contains(WidgetState.selected)
                          ? scheme.primary
                          : muted,
                      size: 24,
                    )),
          ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: surface,
      selectedColor: scheme.primaryContainer,
      side: BorderSide(color: outline),
      labelStyle: TextStyle(color: text, fontWeight: FontWeight.w600),
      secondaryLabelStyle: TextStyle(
          color: scheme.onPrimaryContainer, fontWeight: FontWeight.w700),
      deleteIconColor: muted,
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        minimumSize: const Size(48, 48),
        shape: controlShape,
      ),
    ),
    // Let Material resolve colors for regular and tonal variants separately.
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: controlShape,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: scheme.onSurface,
        side: BorderSide(color: outline),
        minimumSize: const Size(48, 48),
        shape: controlShape,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: scheme.onSurface,
        minimumSize: const Size(48, 48),
        shape: controlShape,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        minimumSize: const Size(48, 48),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: layer,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: outline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: scheme.primary, width: 2),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      shape: cardShape,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: surface,
      modalBackgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
  );
}
