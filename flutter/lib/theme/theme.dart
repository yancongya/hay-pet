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
  static ThemeData get light {
    const scheme = ColorScheme.light(
      primary: HayPetColors.primary,
      secondary: HayPetColors.secondary,
      surface: HayPetColors.bgElevated,
      error: HayPetColors.error,
      onPrimary: Colors.white,
      onSecondary: Colors.white,
      onSurface: HayPetColors.text,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      scaffoldBackgroundColor: HayPetColors.bgSecondary,
      appBarTheme: const AppBarTheme(
        backgroundColor: HayPetColors.bgSecondary,
        foregroundColor: HayPetColors.text,
        elevation: 0,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: HayPetColors.bgElevated,
        surfaceTintColor: Colors.transparent,
        indicatorColor: HayPetColors.primaryBg,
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
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: HayPetColors.border, width: 1.5),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: HayPetColors.primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: HayPetColors.text,
          side: const BorderSide(color: HayPetColors.border),
          minimumSize: const Size(0, 44),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: HayPetColors.primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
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
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: HayPetColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: HayPetColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: HayPetColors.primary, width: 2),
        ),
      ),
    );
  }

  static ThemeData get dark {
    const scheme = ColorScheme.dark(
      primary: Color(0xFFFFA366),
      secondary: Color(0xFFDF8DA4),
      surface: Color(0xFF1D1814),
      error: Color(0xFFE07C7C),
      onPrimary: Colors.black,
      onSecondary: Colors.black,
      onSurface: Color(0xFFF5EDE5),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: const Color(0xFF14110E),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF14110E),
        foregroundColor: Color(0xFFF5EDE5),
        elevation: 0,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: const Color(0xFF1D1814),
        surfaceTintColor: Colors.transparent,
        indicatorColor: const Color(0x33FFA366),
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
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Color(0xFF302820), width: 1.5),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF1D1814),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFF302820)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFF302820)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFFFFA366), width: 2),
        ),
      ),
    );
  }
}
