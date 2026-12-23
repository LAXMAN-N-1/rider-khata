import 'package:flutter/material.dart';

/// Quality tiers controlling animation density across mid/low-end phones.
enum AnimationTier {
  full('full', 'Full'),
  balanced('balanced', 'Balanced'),
  minimal('minimal', 'Minimal');

  final String slug;
  final String label;
  const AnimationTier(this.slug, this.label);

  static AnimationTier fromSlug(String? slug) {
    return AnimationTier.values.firstWhere(
      (v) => v.slug == slug,
      orElse: () => AnimationTier.balanced,
    );
  }
}

/// Durations and curves exposed via [ThemeExtension] to keep all motion cohesive.
@immutable
class AppMotion extends ThemeExtension<AppMotion> {
  final AnimationTier tier;
  final Duration instant;
  final Duration quick;
  final Duration standard;
  final Duration emphasized;
  final Duration reveal;
  final Duration scene;
  final Curve standardCurve;
  final Curve enterCurve;
  final Curve exitCurve;
  final Curve springCurve;

  const AppMotion({
    this.tier = AnimationTier.balanced,
    this.instant = const Duration(milliseconds: 90),
    this.quick = const Duration(milliseconds: 160),
    this.standard = const Duration(milliseconds: 260),
    this.emphasized = const Duration(milliseconds: 420),
    this.reveal = const Duration(milliseconds: 500),
    this.scene = const Duration(milliseconds: 700),
    this.standardCurve = const Cubic(0.2, 0.0, 0.0, 1.0),
    this.enterCurve = Curves.easeOutCubic,
    this.exitCurve = Curves.easeInCubic,
    this.springCurve = Curves.easeOutBack,
  });

  static const AppMotion standardTokens = AppMotion();

  /// Resolves [base] down to [Duration.zero] when Reduce Motion or Minimal tier
  /// is active so motion never delays input or overrides accessibility settings.
  Duration resolve(Duration base, {required bool reduceMotion}) {
    if (reduceMotion || tier == AnimationTier.minimal) {
      return Duration.zero;
    }
    return base;
  }

  @override
  AppMotion copyWith({
    AnimationTier? tier,
    Duration? instant,
    Duration? quick,
    Duration? standard,
    Duration? emphasized,
    Duration? reveal,
    Duration? scene,
    Curve? standardCurve,
    Curve? enterCurve,
    Curve? exitCurve,
    Curve? springCurve,
  }) {
    return AppMotion(
      tier: tier ?? this.tier,
      instant: instant ?? this.instant,
      quick: quick ?? this.quick,
      standard: standard ?? this.standard,
      emphasized: emphasized ?? this.emphasized,
      reveal: reveal ?? this.reveal,
      scene: scene ?? this.scene,
      standardCurve: standardCurve ?? this.standardCurve,
      enterCurve: enterCurve ?? this.enterCurve,
      exitCurve: exitCurve ?? this.exitCurve,
      springCurve: springCurve ?? this.springCurve,
    );
  }

  @override
  AppMotion lerp(covariant ThemeExtension<AppMotion>? other, double t) {
    if (other is! AppMotion) return this;
    return t < 0.5 ? this : other;
  }
}
