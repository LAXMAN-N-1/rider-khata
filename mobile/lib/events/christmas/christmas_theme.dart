import 'package:flutter/material.dart';

import 'package:rider_khata/events/event_theme.dart';

/// Core colour tokens for the Christmas 2026 event theme.
class ChristmasColors {
  ChristmasColors._();

  static const Color pine = Color(0xFF0F3D2E);
  static const Color forest = Color(0xFF1E6B4F);
  static const Color cranberry = Color(0xFFC0392B);
  static const Color softRed = Color(0xFFE8707C);
  static const Color gold = Color(0xFFF2C14E);
  static const Color snow = Color(0xFFFFFFFF);
  static const Color cream = Color(0xFFFFF8F0);
  static const Color midnight = Color(0xFF0E1B2C);
  static const Color darkPineCard = Color(0xFF142838);
}

/// Active window: release through 30 Dec 2026 23:59:59.999 IST
/// (automatically off at 2026-12-31 00:00:00 IST == 2026-12-30T18:30:00Z).
final EventTheme christmas2026Event = EventTheme(
  id: 'christmas_2026',
  name: 'Christmas 2026',
  startsAtUtc: DateTime.utc(2026, 12, 14, 18, 30, 0),
  endsAtUtc: DateTime.utc(2026, 12, 30, 18, 29, 59, 999),
  displayFontFamily: 'MountainsOfChristmas',
  greetingTitle: 'Merry Christmas',
  greetingSubtitle: 'Wishing you safe rides & joyful holidays',
  effects: const {
    EventEffect.snowfall,
    EventEffect.stringLights,
    EventEffect.headerScene,
    EventEffect.themedComponents,
    EventEffect.festiveSplash,
    EventEffect.santaScooter,
    EventEffect.goalCelebration,
    EventEffect.nativityCard,
  },
  light: const EventPalette(
    background: ChristmasColors.cream,
    card: ChristmasColors.snow,
    cardBorder: Color(0xFFE6DDD1),
    text: ChristmasColors.pine,
    muted: Color(0xFF3E5C52),
    accentPrimary: ChristmasColors.cranberry,
    accentSecondary: ChristmasColors.forest,
    goldAccent: Color(0xFFB8860B),
    shimmerBase: Color(0xFFF2E6D2),
    shimmerHighlight: Color(0xFFFFF5DC),
    pillTint: Color(0x24C0392B),
    heroGradientTop: Color(0xFFE8F1EC),
    heroGradientBottom: ChristmasColors.cream,
  ),
  dark: const EventPalette(
    background: ChristmasColors.midnight,
    card: ChristmasColors.darkPineCard,
    cardBorder: Color(0xFF284357),
    text: Color(0xFFF4F7FA),
    muted: Color(0xFFB5C4D4),
    accentPrimary: ChristmasColors.softRed,
    accentSecondary: Color(0xFF38A17A),
    goldAccent: ChristmasColors.gold,
    shimmerBase: Color(0xFF1A3142),
    shimmerHighlight: Color(0xFF2C4A5E),
    pillTint: Color(0x33E8707C),
    heroGradientTop: Color(0xFF0A1525),
    heroGradientBottom: ChristmasColors.midnight,
  ),
);
