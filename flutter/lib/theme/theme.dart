import 'package:flutter/material.dart';

class HayPetColors {
  // 主色调
  static const Color primary = Color(0xFFFF8C42);
  static const Color primaryHover = Color(0xFFFFA366);
  static const Color primaryBg = Color(0xFFFFF5EB);
  
  // 辅助色
  static const Color secondary = Color(0xFFFF6B9D);
  static const Color success = Color(0xFF7EC8A0);
  static const Color warning = Color(0xFFFFB347);
  static const Color error = Color(0xFFFF6B6B);
  static const Color info = Color(0xFF3B82F6);
  
  // 中性色
  static const Color text = Color(0xFF2D3436);
  static const Color textSecondary = Color(0xFF636E72);
  static const Color textTertiary = Color(0xFFB2BEC3);
  static const Color border = Color(0xFFF0EBE3);
  static const Color bg = Color(0xFFFFFFFF);
  static const Color bgSecondary = Color(0xFFF5F5F5);
  static const Color bgElevated = Color(0xFFFFFFFF);
}

class HayPetTheme {
  static ThemeData get light {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: ColorScheme.light(
        primary: HayPetColors.primary,
        secondary: HayPetColors.secondary,
        surface: HayPetColors.bg,
        background: HayPetColors.bg,
        error: HayPetColors.error,
        onPrimary: Colors.white,
        onSecondary: Colors.white,
        onSurface: HayPetColors.text,
        onBackground: HayPetColors.text,
      ),
      scaffoldBackgroundColor: HayPetColors.bg,
      appBarTheme: const AppBarTheme(
        backgroundColor: HayPetColors.bg,
        foregroundColor: HayPetColors.text,
        elevation: 0,
      ),
      cardTheme: CardTheme(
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
          minimumSize: const Size(double.infinity, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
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
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.dark(
        primary: HayPetColors.primary,
        secondary: HayPetColors.secondary,
        surface: const Color(0xFF1E1E1E),
        background: const Color(0xFF121212),
        error: HayPetColors.error,
        onPrimary: Colors.white,
        onSecondary: Colors.white,
        onSurface: Colors.white,
        onBackground: Colors.white,
      ),
      scaffoldBackgroundColor: const Color(0xFF121212),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF121212),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      cardTheme: CardTheme(
        color: const Color(0xFF1E1E1E),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Color(0xFF2E2E2E), width: 1.5),
        ),
      ),
    );
  }
}
