import 'package:flutter/material.dart';

/// Optional visual/interactive effects an [EventTheme] can activate.
enum EventEffect {
  snowfall,
  stringLights,
  headerScene,
  themedComponents,
  festiveSplash,
  santaScooter,
  goalCelebration,
  nativityCard,
}

/// Light or dark colour tokens for a seasonal/event theme.
class EventPalette {
  final Color background;
  final Color card;
  final Color cardBorder;
  final Color text;
  final Color muted;
  final Color accentPrimary;
  final Color accentSecondary;
  final Color goldAccent;
  final Color shimmerBase;
  final Color shimmerHighlight;
  final Color pillTint;
  final Color heroGradientTop;
  final Color heroGradientBottom;

  const EventPalette({
    required this.background,
    required this.card,
    required this.cardBorder,
    required this.text,
    required this.muted,
    required this.accentPrimary,
    required this.accentSecondary,
    required this.goldAccent,
    required this.shimmerBase,
    required this.shimmerHighlight,
    required this.pillTint,
    required this.heroGradientTop,
    required this.heroGradientBottom,
  });
}

/// Declarative seasonal/event theme definition consumed by the event engine.
class EventTheme {
  final String id;
  final String name;
  final DateTime startsAtUtc;
  final DateTime endsAtUtc;
  final String? displayFontFamily;
  final String greetingTitle;
  final String greetingSubtitle;
  final Set<EventEffect> effects;
  final EventPalette light;
  final EventPalette dark;

  const EventTheme({
    required this.id,
    required this.name,
    required this.startsAtUtc,
    required this.endsAtUtc,
    this.displayFontFamily,
    required this.greetingTitle,
    required this.greetingSubtitle,
    required this.effects,
    required this.light,
    required this.dark,
  });

  EventPalette paletteFor(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;

  bool hasEffect(EventEffect effect) => effects.contains(effect);

  bool isActiveAt(DateTime utcNow) =>
      !utcNow.isBefore(startsAtUtc) && !utcNow.isAfter(endsAtUtc);
}
