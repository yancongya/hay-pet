import 'package:flutter/material.dart';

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

  static ThemeData get light {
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

  static ThemeData get dark {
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
