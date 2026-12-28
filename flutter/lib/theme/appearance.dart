import 'package:flutter/material.dart';

enum HayPetNavStyle { docked, floating }

enum HayPetNavLabels { all, selected, icons }

enum HayPetAccent { brand, blue, green, purple, rose, teal, slate }

/// Client-only, device-local presentation preferences. The existing account
/// themeMode remains the authoritative light/dark/system setting.
@immutable
class HayPetAppearance extends ThemeExtension<HayPetAppearance> {
  const HayPetAppearance({
    this.style = HayPetNavStyle.docked,
    this.labels = HayPetNavLabels.all,
    this.selectedCapsule = false,
    this.accent = HayPetAccent.brand,
  });

  final HayPetNavStyle style;
  final HayPetNavLabels labels;
  final bool selectedCapsule;
  final HayPetAccent accent;

  static HayPetAppearance of(BuildContext context) =>
      Theme.of(context).extension<HayPetAppearance>() ??
      const HayPetAppearance();

  @override
  HayPetAppearance copyWith({
    HayPetNavStyle? style,
    HayPetNavLabels? labels,
    bool? selectedCapsule,
    HayPetAccent? accent,
  }) =>
      HayPetAppearance(
        style: style ?? this.style,
        labels: labels ?? this.labels,
        selectedCapsule: selectedCapsule ?? this.selectedCapsule,
        accent: accent ?? this.accent,
      );

  @override
  HayPetAppearance lerp(covariant HayPetAppearance? other, double t) =>
      other == null || t < .5 ? this : other;

  factory HayPetAppearance.fromJson(Map<String, dynamic> raw) {
    T read<T extends Enum>(List<T> values, Object? value, T fallback) =>
        values.where((item) => item.name == value).firstOrNull ?? fallback;
    return HayPetAppearance(
      style: read(HayPetNavStyle.values, raw['style'], HayPetNavStyle.docked),
      labels: read(HayPetNavLabels.values, raw['labels'], HayPetNavLabels.all),
      selectedCapsule: raw['selected_capsule'] == true,
      accent: read(HayPetAccent.values, raw['accent'], HayPetAccent.brand),
    );
  }

  Map<String, dynamic> toJson() => {
        'style': style.name,
        'labels': labels.name,
        'selected_capsule': selectedCapsule,
        'accent': accent.name,
      };

  @override
  bool operator ==(Object other) =>
      other is HayPetAppearance &&
      style == other.style &&
      labels == other.labels &&
      selectedCapsule == other.selectedCapsule &&
      accent == other.accent;

  @override
  int get hashCode => Object.hash(style, labels, selectedCapsule, accent);
}

/// Change only the primary color family; keep semantic success, error,
/// warning, info and surface/text roles intact. Brand default stays exact.
ColorScheme applyHayPetAccent(ColorScheme scheme, HayPetAccent accent) {
  if (accent == HayPetAccent.brand) return scheme;
  final dark = scheme.brightness == Brightness.dark;
  final (
    lightPrimary,
    lightContainer,
    lightOnContainer,
    darkPrimary,
    darkOnPrimary,
    darkContainer,
    darkOnContainer
  ) = switch (accent) {
    HayPetAccent.blue => (
        const Color(0xFF2857C8),
        const Color(0xFFDFE8FF),
        const Color(0xFF184495),
        const Color(0xFF9DB9FF),
        const Color(0xFF0C244F),
        const Color(0xFF263D6F),
        const Color(0xFFDDE6FF),
      ),
    HayPetAccent.green => (
        const Color(0xFF286844),
        const Color(0xFFDCEFE2),
        const Color(0xFF1A4F30),
        const Color(0xFF85D8A5),
        const Color(0xFF103820),
        const Color(0xFF214E34),
        const Color(0xFFD1F3DC),
      ),
    HayPetAccent.purple => (
        const Color(0xFF6346A4),
        const Color(0xFFEAE3FF),
        const Color(0xFF432A7B),
        const Color(0xFFC5B4FF),
        const Color(0xFF2E205A),
        const Color(0xFF463875),
        const Color(0xFFE9E1FF),
      ),
    HayPetAccent.rose => (
        const Color(0xFFAD346B),
        const Color(0xFFFFE2EF),
        const Color(0xFF782147),
        const Color(0xFFFFADD2),
        const Color(0xFF52192F),
        const Color(0xFF68324D),
        const Color(0xFFFFE0EC),
      ),
    HayPetAccent.teal => (
        const Color(0xFF146E76),
        const Color(0xFFD8F0F2),
        const Color(0xFF124E54),
        const Color(0xFF8DDEE4),
        const Color(0xFF0F4045),
        const Color(0xFF235B60),
        const Color(0xFFD3F3F5),
      ),
    HayPetAccent.slate => (
        const Color(0xFF495D77),
        const Color(0xFFE2E9F3),
        const Color(0xFF2E415A),
        const Color(0xFFB1C4DF),
        const Color(0xFF26364D),
        const Color(0xFF394D67),
        const Color(0xFFE2E9F7),
      ),
    HayPetAccent.brand =>
      throw StateError('Brand accent uses the existing scheme'),
  };
  return scheme.copyWith(
    primary: dark ? darkPrimary : lightPrimary,
    onPrimary: dark ? darkOnPrimary : Colors.white,
    primaryContainer: dark ? darkContainer : lightContainer,
    onPrimaryContainer: dark ? darkOnContainer : lightOnContainer,
    primaryFixed: lightContainer,
    primaryFixedDim: darkPrimary,
    onPrimaryFixed: darkOnPrimary,
    onPrimaryFixedVariant: lightOnContainer,
    inversePrimary: dark ? lightPrimary : darkPrimary,
    surfaceTint: dark ? darkPrimary : lightPrimary,
  );
}
