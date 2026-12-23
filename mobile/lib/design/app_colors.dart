import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import 'package:rider_khata/events/event_theme.dart';

/// App-level colour tokens exposed via [ThemeExtension] for Rider Khata v2.
///
/// Semantic contract:
/// - [violet] (`primaryActionCalm` / selection): Focus rings, active tabs,
///   selected chips/segments, Today chart bar, and calm completion (`End Duty`).
/// - [flame] (`primary`): Affirmative CTAs (`Save`, `Set Aside`, `Add target`),
///   global `+` FAB, and streak/brand moments.
/// - [destructive]: Crimson outlined destructive actions (`Delete`, `Logout`).
/// - [income] / [spend] + `*Ink`: Always paired with `+`/`-` signs & directional
///   icons. `*Ink` variants guarantee >= 4.5:1 AA contrast for small text.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  final Brightness brightness;
  final bool isHighContrast;
  final bool isEventStyle;

  final Color bg;
  final Color surface;
  final Color surfaceRaised;
  final Color outline;

  final Color textPrimary;
  final Color textMuted;

  final Color flame;
  final Color flameInk;
  final Color violet;
  final Color violetSolid;
  final Color aqua;
  final Color aquaInk;

  final Color income;
  final Color incomeInk;
  final Color spend;
  final Color spendInk;
  final Color warning;
  final Color warningInk;
  final Color gold;
  final Color goldInk;
  final Color destructive;

  final Color heroStart;
  final Color heroEnd;
  final Color heroText;
  final Color heroScrim;

  const AppColors({
    required this.brightness,
    this.isHighContrast = false,
    this.isEventStyle = false,
    required this.bg,
    required this.surface,
    required this.surfaceRaised,
    required this.outline,
    required this.textPrimary,
    required this.textMuted,
    required this.flame,
    required this.flameInk,
    required this.violet,
    required this.violetSolid,
    required this.aqua,
    required this.aquaInk,
    required this.income,
    required this.incomeInk,
    required this.spend,
    required this.spendInk,
    required this.warning,
    required this.warningInk,
    required this.gold,
    required this.goldInk,
    required this.destructive,
    required this.heroStart,
    required this.heroEnd,
    required this.heroText,
    required this.heroScrim,
  });

  /// Regular v2 Light tokens (soft porcelain background, AA verified ink tokens).
  static const AppColors regularLight = AppColors(
    brightness: Brightness.light,
    bg: Color(0xFFF6F7FB),
    surface: Color(0xFFFFFFFF),
    surfaceRaised: Color(0xFFEEF0F8),
    outline: Color(0xFFE1E5F2),
    textPrimary: Color(0xFF131A33),
    textMuted: Color(0xFF4A5472),
    flame: Color(0xFFD62B3E),
    flameInk: Color(0xFFD62B3E),
    violet: Color(0xFF6D4AE0),
    violetSolid: Color(0xFF6D4AE0),
    aqua: Color(0xFF0AA79B),
    aquaInk: Color(0xFF087F76),
    income: Color(0xFF0E9F6E),
    incomeInk: Color(0xFF0B7D56),
    spend: Color(0xFFE5486B),
    spendInk: Color(0xFFC82D51),
    warning: Color(0xFFB86E00),
    warningInk: Color(0xFF9A5B00),
    gold: Color(0xFFD99A00),
    goldInk: Color(0xFF8F6300),
    destructive: Color(0xFFDC2626),
    heroStart: Color(0xFFD62B3E),
    heroEnd: Color(0xFF6D4AE0),
    heroText: Color(0xFFFFFFFF),
    heroScrim: Color(0x520B0F1A),
  );

  /// High-contrast sunlight Light tokens (>= 6.5:1 text & strong outlines).
  static const AppColors regularHighContrastLight = AppColors(
    brightness: Brightness.light,
    isHighContrast: true,
    bg: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF),
    surfaceRaised: Color(0xFFE4E8F5),
    outline: Color(0xFF9CA6C4),
    textPrimary: Color(0xFF090D1C),
    textMuted: Color(0xFF323B56),
    flame: Color(0xFFB51B2C),
    flameInk: Color(0xFFB51B2C),
    violet: Color(0xFF5130C2),
    violetSolid: Color(0xFF5130C2),
    aqua: Color(0xFF066E66),
    aquaInk: Color(0xFF066E66),
    income: Color(0xFF086646),
    incomeInk: Color(0xFF086646),
    spend: Color(0xFFB21E42),
    spendInk: Color(0xFFB21E42),
    warning: Color(0xFF8C5100),
    warningInk: Color(0xFF8C5100),
    gold: Color(0xFF855C00),
    goldInk: Color(0xFF855C00),
    destructive: Color(0xFFB91C1C),
    heroStart: Color(0xFFB51B2C),
    heroEnd: Color(0xFF5130C2),
    heroText: Color(0xFFFFFFFF),
    heroScrim: Color(0x73090D1C),
  );

  /// Regular v2 Dark tokens (`#0B0F1A` canvas, calm twilight surface depth).
  static const AppColors regularDark = AppColors(
    brightness: Brightness.dark,
    bg: Color(0xFF0B0F1A),
    surface: Color(0xFF121829),
    surfaceRaised: Color(0xFF1A2238),
    outline: Color(0xFF2A3350),
    textPrimary: Color(0xFFF4F6FF),
    textMuted: Color(0xFF9AA5C4),
    flame: Color(0xFFE03445),
    flameInk: Color(0xFFFF4F5E),
    violet: Color(0xFF8B5CF6),
    violetSolid: Color(0xFF6D4AE0),
    aqua: Color(0xFF19D3C5),
    aquaInk: Color(0xFF19D3C5),
    income: Color(0xFF1FD18B),
    incomeInk: Color(0xFF1FD18B),
    spend: Color(0xFFFF6B8A),
    spendInk: Color(0xFFFF6B8A),
    warning: Color(0xFFFFB22E),
    warningInk: Color(0xFFFFB22E),
    gold: Color(0xFFFFC857),
    goldInk: Color(0xFFFFC857),
    destructive: Color(0xFFF87171),
    heroStart: Color(0xFFD93347),
    heroEnd: Color(0xFF633FD6),
    heroText: Color(0xFFFFFFFF),
    heroScrim: Color(0x570B0F1A),
  );

  /// High-contrast Dark tokens with brighter outlines and ink luminance.
  static const AppColors regularHighContrastDark = AppColors(
    brightness: Brightness.dark,
    isHighContrast: true,
    bg: Color(0xFF060911),
    surface: Color(0xFF101626),
    surfaceRaised: Color(0xFF1E2842),
    outline: Color(0xFF4C5B82),
    textPrimary: Color(0xFFFFFFFF),
    textMuted: Color(0xFFC8D1EC),
    flame: Color(0xFFE03445),
    flameInk: Color(0xFFFF6B78),
    violet: Color(0xFFA78BFA),
    violetSolid: Color(0xFF7C5BF0),
    aqua: Color(0xFF45E5D9),
    aquaInk: Color(0xFF45E5D9),
    income: Color(0xFF3CE09E),
    incomeInk: Color(0xFF3CE09E),
    spend: Color(0xFFFF87A0),
    spendInk: Color(0xFFFF87A0),
    warning: Color(0xFFFFC65C),
    warningInk: Color(0xFFFFC65C),
    gold: Color(0xFFFFD67A),
    goldInk: Color(0xFFFFD67A),
    destructive: Color(0xFFFCA5A5),
    heroStart: Color(0xFFC82236),
    heroEnd: Color(0xFF5432BF),
    heroText: Color(0xFFFFFFFF),
    heroScrim: Color(0x80060911),
  );

  /// Layers an active [EventTheme] palette cleanly on top of Regular tokens.
  factory AppColors.fromStyle({
    required Brightness brightness,
    EventTheme? event,
    bool highContrast = false,
  }) {
    final base = brightness == Brightness.dark
        ? (highContrast ? regularHighContrastDark : regularDark)
        : (highContrast ? regularHighContrastLight : regularLight);
    if (event == null) return base;
    final p = event.paletteFor(brightness);
    final isDark = brightness == Brightness.dark;
    return base.copyWith(
      isEventStyle: true,
      bg: highContrast ? base.bg : p.background,
      surface: p.card,
      surfaceRaised: Color.lerp(p.card, p.text, isDark ? 0.08 : 0.05)!,
      outline: highContrast ? base.outline : p.cardBorder,
      textPrimary: highContrast ? base.textPrimary : p.text,
      textMuted: highContrast ? base.textMuted : p.muted,
      flame: p.accentPrimary,
      flameInk: isDark ? p.accentPrimary : base.flameInk,
      violet: p.accentSecondary,
      violetSolid: p.accentSecondary,
      gold: p.goldAccent,
      goldInk: isDark ? p.goldAccent : base.goldInk,
      heroStart: p.accentPrimary,
      heroEnd: p.accentSecondary,
    );
  }

  /// Tonal pill highlight background derived from [color].
  Color badgeBackground(Color color) =>
      color.withValues(alpha: brightness == Brightness.dark ? 0.17 : 0.11);

  @override
  AppColors copyWith({
    Brightness? brightness,
    bool? isHighContrast,
    bool? isEventStyle,
    Color? bg,
    Color? surface,
    Color? surfaceRaised,
    Color? outline,
    Color? textPrimary,
    Color? textMuted,
    Color? flame,
    Color? flameInk,
    Color? violet,
    Color? violetSolid,
    Color? aqua,
    Color? aquaInk,
    Color? income,
    Color? incomeInk,
    Color? spend,
    Color? spendInk,
    Color? warning,
    Color? warningInk,
    Color? gold,
    Color? goldInk,
    Color? destructive,
    Color? heroStart,
    Color? heroEnd,
    Color? heroText,
    Color? heroScrim,
  }) {
    return AppColors(
      brightness: brightness ?? this.brightness,
      isHighContrast: isHighContrast ?? this.isHighContrast,
      isEventStyle: isEventStyle ?? this.isEventStyle,
      bg: bg ?? this.bg,
      surface: surface ?? this.surface,
      surfaceRaised: surfaceRaised ?? this.surfaceRaised,
      outline: outline ?? this.outline,
      textPrimary: textPrimary ?? this.textPrimary,
      textMuted: textMuted ?? this.textMuted,
      flame: flame ?? this.flame,
      flameInk: flameInk ?? this.flameInk,
      violet: violet ?? this.violet,
      violetSolid: violetSolid ?? this.violetSolid,
      aqua: aqua ?? this.aqua,
      aquaInk: aquaInk ?? this.aquaInk,
      income: income ?? this.income,
      incomeInk: incomeInk ?? this.incomeInk,
      spend: spend ?? this.spend,
      spendInk: spendInk ?? this.spendInk,
      warning: warning ?? this.warning,
      warningInk: warningInk ?? this.warningInk,
      gold: gold ?? this.gold,
      goldInk: goldInk ?? this.goldInk,
      destructive: destructive ?? this.destructive,
      heroStart: heroStart ?? this.heroStart,
      heroEnd: heroEnd ?? this.heroEnd,
      heroText: heroText ?? this.heroText,
      heroScrim: heroScrim ?? this.heroScrim,
    );
  }

  @override
  AppColors lerp(covariant ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return AppColors(
      brightness: lerpDouble(0, 1, t)! < 0.5 ? brightness : other.brightness,
      isHighContrast: t < 0.5 ? isHighContrast : other.isHighContrast,
      isEventStyle: t < 0.5 ? isEventStyle : other.isEventStyle,
      bg: Color.lerp(bg, other.bg, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceRaised: Color.lerp(surfaceRaised, other.surfaceRaised, t)!,
      outline: Color.lerp(outline, other.outline, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      flame: Color.lerp(flame, other.flame, t)!,
      flameInk: Color.lerp(flameInk, other.flameInk, t)!,
      violet: Color.lerp(violet, other.violet, t)!,
      violetSolid: Color.lerp(violetSolid, other.violetSolid, t)!,
      aqua: Color.lerp(aqua, other.aqua, t)!,
      aquaInk: Color.lerp(aquaInk, other.aquaInk, t)!,
      income: Color.lerp(income, other.income, t)!,
      incomeInk: Color.lerp(incomeInk, other.incomeInk, t)!,
      spend: Color.lerp(spend, other.spend, t)!,
      spendInk: Color.lerp(spendInk, other.spendInk, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningInk: Color.lerp(warningInk, other.warningInk, t)!,
      gold: Color.lerp(gold, other.gold, t)!,
      goldInk: Color.lerp(goldInk, other.goldInk, t)!,
      destructive: Color.lerp(destructive, other.destructive, t)!,
      heroStart: Color.lerp(heroStart, other.heroStart, t)!,
      heroEnd: Color.lerp(heroEnd, other.heroEnd, t)!,
      heroText: Color.lerp(heroText, other.heroText, t)!,
      heroScrim: Color.lerp(heroScrim, other.heroScrim, t)!,
    );
  }
}
