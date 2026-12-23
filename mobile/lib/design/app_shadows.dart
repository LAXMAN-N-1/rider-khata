import 'package:flutter/material.dart';

/// Soft layered shadows for light mode and crisp zero-blur elevation for dark mode.
@immutable
class AppShadows extends ThemeExtension<AppShadows> {
  final List<BoxShadow> card;
  final List<BoxShadow> hero;
  final List<BoxShadow> fab;

  const AppShadows({required this.card, required this.hero, required this.fab});

  factory AppShadows.light(Color primaryGlow) => AppShadows(
    card: const [
      BoxShadow(color: Color(0x0A131A33), blurRadius: 8, offset: Offset(0, 2)),
      BoxShadow(color: Color(0x0F131A33), blurRadius: 20, offset: Offset(0, 8)),
    ],
    hero: [
      BoxShadow(
        color: primaryGlow.withValues(alpha: 0.24),
        blurRadius: 20,
        offset: const Offset(0, 10),
      ),
    ],
    fab: [
      BoxShadow(
        color: primaryGlow.withValues(alpha: 0.34),
        blurRadius: 18,
        offset: const Offset(0, 8),
      ),
    ],
  );

  factory AppShadows.dark(Color primaryGlow) => AppShadows(
    card: const [],
    hero: [
      BoxShadow(
        color: primaryGlow.withValues(alpha: 0.22),
        blurRadius: 24,
        offset: const Offset(0, 10),
      ),
    ],
    fab: [
      BoxShadow(
        color: primaryGlow.withValues(alpha: 0.32),
        blurRadius: 18,
        offset: const Offset(0, 8),
      ),
    ],
  );

  @override
  AppShadows copyWith({
    List<BoxShadow>? card,
    List<BoxShadow>? hero,
    List<BoxShadow>? fab,
  }) {
    return AppShadows(
      card: card ?? this.card,
      hero: hero ?? this.hero,
      fab: fab ?? this.fab,
    );
  }

  @override
  AppShadows lerp(covariant ThemeExtension<AppShadows>? other, double t) {
    if (other is! AppShadows) return this;
    return AppShadows(
      card: BoxShadow.lerpList(card, other.card, t) ?? const [],
      hero: BoxShadow.lerpList(hero, other.hero, t) ?? const [],
      fab: BoxShadow.lerpList(fab, other.fab, t) ?? const [],
    );
  }
}
