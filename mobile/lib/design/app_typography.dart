import 'package:flutter/material.dart';

/// Typographic scale using bundled Plus Jakarta Sans + tabular figures.
@immutable
class AppTypography extends ThemeExtension<AppTypography> {
  static const String fontFamily = 'PlusJakartaSans';

  final TextStyle display;
  final TextStyle title;
  final TextStyle subtitle;
  final TextStyle body;
  final TextStyle label;
  final TextStyle caption;
  final TextStyle tabularHero;
  final TextStyle tabularMetric;

  const AppTypography({
    required this.display,
    required this.title,
    required this.subtitle,
    required this.body,
    required this.label,
    required this.caption,
    required this.tabularHero,
    required this.tabularMetric,
  });

  factory AppTypography.fromColors(Color primaryText, Color mutedText) {
    return AppTypography(
      display: TextStyle(
        fontFamily: fontFamily,
        fontSize: 34,
        height: 40 / 34,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.6,
        color: primaryText,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      title: TextStyle(
        fontFamily: fontFamily,
        fontSize: 22,
        height: 28 / 22,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.35,
        color: primaryText,
      ),
      subtitle: TextStyle(
        fontFamily: fontFamily,
        fontSize: 17,
        height: 24 / 17,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.15,
        color: primaryText,
      ),
      body: TextStyle(
        fontFamily: fontFamily,
        fontSize: 15,
        height: 22 / 15,
        fontWeight: FontWeight.w500,
        color: primaryText,
      ),
      label: TextStyle(
        fontFamily: fontFamily,
        fontSize: 13,
        height: 18 / 13,
        fontWeight: FontWeight.w700,
        color: primaryText,
      ),
      caption: TextStyle(
        fontFamily: fontFamily,
        fontSize: 12,
        height: 16 / 12,
        fontWeight: FontWeight.w600,
        color: mutedText,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      tabularHero: TextStyle(
        fontFamily: fontFamily,
        fontSize: 34,
        height: 40 / 34,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.6,
        color: primaryText,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      tabularMetric: TextStyle(
        fontFamily: fontFamily,
        fontSize: 16,
        height: 22 / 16,
        fontWeight: FontWeight.w800,
        color: primaryText,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }

  /// Build Material [TextTheme] backed cleanly by [AppTypography].
  TextTheme toTextTheme() {
    return TextTheme(
      displaySmall: display,
      headlineMedium: display,
      headlineSmall: title,
      titleLarge: title,
      titleMedium: subtitle,
      titleSmall: label.copyWith(fontSize: 14),
      bodyLarge: body.copyWith(fontSize: 16),
      bodyMedium: body,
      bodySmall: caption,
      labelLarge: label.copyWith(fontSize: 14),
      labelMedium: label,
      labelSmall: caption.copyWith(fontSize: 11),
    );
  }

  @override
  AppTypography copyWith({
    TextStyle? display,
    TextStyle? title,
    TextStyle? subtitle,
    TextStyle? body,
    TextStyle? label,
    TextStyle? caption,
    TextStyle? tabularHero,
    TextStyle? tabularMetric,
  }) {
    return AppTypography(
      display: display ?? this.display,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      body: body ?? this.body,
      label: label ?? this.label,
      caption: caption ?? this.caption,
      tabularHero: tabularHero ?? this.tabularHero,
      tabularMetric: tabularMetric ?? this.tabularMetric,
    );
  }

  @override
  AppTypography lerp(covariant ThemeExtension<AppTypography>? other, double t) {
    if (other is! AppTypography) return this;
    return AppTypography(
      display: TextStyle.lerp(display, other.display, t)!,
      title: TextStyle.lerp(title, other.title, t)!,
      subtitle: TextStyle.lerp(subtitle, other.subtitle, t)!,
      body: TextStyle.lerp(body, other.body, t)!,
      label: TextStyle.lerp(label, other.label, t)!,
      caption: TextStyle.lerp(caption, other.caption, t)!,
      tabularHero: TextStyle.lerp(tabularHero, other.tabularHero, t)!,
      tabularMetric: TextStyle.lerp(tabularMetric, other.tabularMetric, t)!,
    );
  }
}
