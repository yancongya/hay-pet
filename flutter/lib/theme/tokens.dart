import 'package:flutter/material.dart';
import 'theme.dart';

/// 间距 Token
class HayPetSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;

  static const EdgeInsets pagePadding = EdgeInsets.fromLTRB(lg, lg, lg, xxl);
  static const EdgeInsets cardPadding = EdgeInsets.all(lg);
  static const EdgeInsets chipPadding =
      EdgeInsets.symmetric(horizontal: lg, vertical: sm);
}

class HayPetTabLayout {
  static const double horizontal = HayPetSpacing.lg;
  static const double top = HayPetSpacing.md;
  static const double bottom = 96;

  static const EdgeInsets scrollPadding = EdgeInsets.fromLTRB(
    horizontal,
    top,
    horizontal,
    bottom,
  );

  static const EdgeInsets topPanelPadding = EdgeInsets.fromLTRB(
    horizontal,
    top,
    horizontal,
    0,
  );
}

/// 圆角 Token
class HayPetRadius {
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double full = 999;

  static BorderRadius get smAll => BorderRadius.circular(sm);
  static BorderRadius get mdAll => BorderRadius.circular(md);
  static BorderRadius get lgAll => BorderRadius.circular(lg);
  static BorderRadius get xlAll => BorderRadius.circular(xl);
  static BorderRadius get fullAll => BorderRadius.circular(full);
}

/// 语义颜色 Token（自动适配亮暗主题）
class HayPetSemantic {
  static const Color successLight = Color(0xFF22C55E);
  static const Color successDark = Color(0xFF34D399);
  static const Color warningLight = Color(0xFFF59E0B);
  static const Color warningDark = Color(0xFFFBBF24);
  static const Color errorLight = Color(0xFFEF4444);
  static const Color errorDark = Color(0xFFF87171);
  static const Color infoLight = Color(0xFF3B82F6);
  static const Color infoDark = Color(0xFF60A5FA);

  static Color success(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? successDark
          : successLight;
  static Color warning(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? warningDark
          : warningLight;
  static Color error(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? errorDark : errorLight;
  static Color info(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? infoDark : infoLight;
}

/// 阴影 Token
class HayPetShadows {
  static List<BoxShadow> card = const [
    BoxShadow(
      color: Color(0x0A000000),
      blurRadius: 8,
      offset: Offset(0, 2),
    ),
  ];

  static List<BoxShadow> elevated = const [
    BoxShadow(
      color: Color(0x14000000),
      blurRadius: 16,
      offset: Offset(0, 4),
    ),
  ];
}

/// 语义化文字样式
class HayPetTextStyles {
  static TextStyle title(BuildContext context) =>
      Theme.of(context).textTheme.titleMedium!.copyWith(
            fontWeight: FontWeight.w700,
          );

  static TextStyle subtitle(BuildContext context) =>
      Theme.of(context).textTheme.bodyMedium!.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          );

  static TextStyle body(BuildContext context) =>
      Theme.of(context).textTheme.bodyMedium!;

  static TextStyle label(BuildContext context) =>
      Theme.of(context).textTheme.labelSmall!.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          );

  static TextStyle metric(BuildContext context) =>
      Theme.of(context).textTheme.headlineSmall!.copyWith(
            fontWeight: FontWeight.w800,
          );
}

/// 图标尺寸 Token
class HayPetIconSize {
  static const double xs = 14;
  static const double sm = 18;
  static const double md = 22;
  static const double lg = 28;
  static const double xl = 36;
  static const double xxl = 48;
}

/// 动画时长 Token
class HayPetDuration {
  static const Duration fast = Duration(milliseconds: 150);
  static const Duration normal = Duration(milliseconds: 250);
  static const Duration slow = Duration(milliseconds: 400);
}

/// 亮暗判断辅助
bool _isDark(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark;

/// 语义化 Surface Token（按 context 自动切换亮暗）
class HayPetSurface {
  static Color scaffold(BuildContext context) =>
      _isDark(context) ? const Color(0xFF14110E) : HayPetColors.bgSecondary;

  static Color card(BuildContext context) =>
      _isDark(context) ? const Color(0xFF1D1814) : HayPetColors.bgElevated;

  static Color cardSecondary(BuildContext context) =>
      _isDark(context) ? const Color(0xFF2A2520) : HayPetColors.bgSecondary;

  static Color elevated(BuildContext context) =>
      _isDark(context) ? const Color(0xFF231C17) : HayPetColors.bg;

  static Color input(BuildContext context) =>
      _isDark(context) ? const Color(0xFF231C17) : HayPetColors.bgElevated;

  static Color header(BuildContext context) =>
      _isDark(context) ? const Color(0xFF1D1814) : HayPetColors.bgElevated;
}

/// 语义化 Text Token
class HayPetText {
  static Color primary(BuildContext context) =>
      _isDark(context) ? const Color(0xFFF5EDE5) : HayPetColors.text;

  static Color secondary(BuildContext context) =>
      _isDark(context) ? const Color(0xFFB5AAA0) : HayPetColors.textSecondary;

  static Color tertiary(BuildContext context) =>
      _isDark(context) ? const Color(0xFF8F847A) : HayPetColors.textTertiary;

  static Color disabled(BuildContext context) =>
      _isDark(context) ? const Color(0xFF5A524A) : const Color(0xFFCCC4B8);
}

/// 语义化 Border Token
class HayPetBorder {
  static Color divider(BuildContext context) =>
      _isDark(context) ? const Color(0xFF3A3530) : HayPetColors.border;

  static Color card(BuildContext context) =>
      _isDark(context) ? const Color(0xFF3A3530) : HayPetColors.border;

  static Color input(BuildContext context) =>
      _isDark(context) ? const Color(0xFF4A4540) : const Color(0xFFD8CCC0);
}
