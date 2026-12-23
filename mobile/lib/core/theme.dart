import 'package:flutter/material.dart';

import 'package:rider_khata/design/app_motion.dart';
import 'package:rider_khata/design/app_theme_builder.dart';
import 'package:rider_khata/events/event_theme.dart';

class AppColors {
  AppColors._();

  // Warm joyful coral-berry primary paired with fresh mint-emerald & honey-gold
  static const Color primaryRed = Color(0xFFEE5A61);
  static const Color primaryRedDark = Color(0xFFF27379);
  static const Color negativeRed = Color(0xFFDC5B66);
  static const Color successGreen = Color(0xFF19A974);
  static const Color warmAmber = Color(0xFFF59E0B);

  // Soft warm porcelain light palette
  static const Color lightBackground = Color(0xFFFAF7F4);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightText = Color(0xFF232226);
  static const Color lightMuted = Color(0xFF78757E);
  static const Color lightBorder = Color(0xFFEBE5DF);

  // Lighter, pleasant twilight-slate dark palette (not harsh pitch black)
  static const Color darkBackground = Color(0xFF1C1F2A);
  static const Color darkCard = Color(0xFF252936);
  static const Color darkText = Color(0xFFF3F4F8);
  static const Color darkMuted = Color(0xFFA6ACC0);
  static const Color darkBorder = Color(0xFF34394A);
}

class AppTheme {
  AppTheme._();

  static const TextStyle tabularAmountStyle = TextStyle(
    fontWeight: FontWeight.w700,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static ThemeData light({
    EventTheme? event,
    bool highContrast = false,
    AnimationTier animationTier = AnimationTier.balanced,
  }) =>
      _buildTheme(
        Brightness.light,
        event: event,
        highContrast: highContrast,
        animationTier: animationTier,
      );

  static ThemeData dark({
    EventTheme? event,
    bool highContrast = false,
    AnimationTier animationTier = AnimationTier.balanced,
  }) =>
      _buildTheme(
        Brightness.dark,
        event: event,
        highContrast: highContrast,
        animationTier: animationTier,
      );

  static ThemeData _buildTheme(
    Brightness brightness, {
    EventTheme? event,
    bool highContrast = false,
    AnimationTier animationTier = AnimationTier.balanced,
  }) {
    final v2Theme = AppThemeBuilder.build(
      brightness: brightness,
      event: event,
      highContrast: highContrast,
      animationTier: animationTier,
    );
    final isDark = brightness == Brightness.dark;
    final palette = event?.paletteFor(brightness);
    final primary = palette?.accentPrimary ??
        (isDark ? AppColors.primaryRedDark : AppColors.primaryRed);
    final secondary = palette?.accentSecondary ?? AppColors.successGreen;
    final bg = palette?.background ??
        (isDark ? AppColors.darkBackground : AppColors.lightBackground);
    final card = palette?.card ?? (isDark ? AppColors.darkCard : AppColors.lightCard);
    final text = palette?.text ?? (isDark ? AppColors.darkText : AppColors.lightText);
    final muted = palette?.muted ?? (isDark ? AppColors.darkMuted : AppColors.lightMuted);
    final border = palette?.cardBorder ??
        (isDark ? AppColors.darkBorder : AppColors.lightBorder);
    final pillTint = palette?.pillTint ?? primary.withValues(alpha: isDark ? 0.22 : 0.14);

    final colorScheme = ColorScheme.fromSeed(
      seedColor: primary,
      brightness: brightness,
      primary: primary,
      secondary: secondary,
      tertiary: palette?.goldAccent ?? AppColors.warmAmber,
      surface: card,
      onSurface: text,
      error: AppColors.negativeRed,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: bg,
      cardTheme: CardThemeData(
        color: card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: border, width: 1),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        foregroundColor: text,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        indicatorColor: pillTint,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? primary : muted,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? primary : muted,
          );
        }),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: bg,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      chipTheme: ChipThemeData(
        selectedColor: pillTint,
        side: BorderSide(color: border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: card,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        hintStyle: TextStyle(color: muted),
        labelStyle: TextStyle(color: muted),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: primary, width: 1.8),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.negativeRed, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(48, 52),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: text,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          side: BorderSide(color: border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primary,
          minimumSize: const Size(48, 48),
        ),
      ),
      textTheme: ThemeData(brightness: brightness).textTheme.apply(
            bodyColor: text,
            displayColor: text,
          ),
      extensions: v2Theme.extensions.values,
    );
  }
}
