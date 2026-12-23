import 'package:flutter/material.dart';

import 'package:rider_khata/design/app_colors.dart';
import 'package:rider_khata/design/app_motion.dart';
import 'package:rider_khata/design/app_radii.dart';
import 'package:rider_khata/design/app_shadows.dart';
import 'package:rider_khata/design/app_spacing.dart';
import 'package:rider_khata/design/app_typography.dart';
import 'package:rider_khata/events/event_theme.dart';

/// Convenient typed lookup helpers on [BuildContext] for Design System v2 tokens.
extension RkThemeContextX on BuildContext {
  AppColors get rkColors =>
      Theme.of(this).extension<AppColors>() ??
      (Theme.of(this).brightness == Brightness.dark
          ? AppColors.regularDark
          : AppColors.regularLight);

  AppTypography get rkType =>
      Theme.of(this).extension<AppTypography>() ??
      AppTypography.fromColors(rkColors.textPrimary, rkColors.textMuted);

  AppSpacing get rkSpacing =>
      Theme.of(this).extension<AppSpacing>() ?? AppSpacing.standard;

  AppRadii get rkRadii =>
      Theme.of(this).extension<AppRadii>() ?? AppRadii.standard;

  AppMotion get rkMotion =>
      Theme.of(this).extension<AppMotion>() ?? AppMotion.standardTokens;

  AppShadows get rkShadows =>
      Theme.of(this).extension<AppShadows>() ??
      (Theme.of(this).brightness == Brightness.dark
          ? AppShadows.dark(rkColors.flame)
          : AppShadows.light(rkColors.flame));
}

/// Composes [ThemeData] from Design System v2 tokens, stripping out default
/// Material purple ripples, stock chip/switch chrome, and inconsistent corners.
class AppThemeBuilder {
  AppThemeBuilder._();

  static ThemeData build({
    required Brightness brightness,
    EventTheme? event,
    bool highContrast = false,
    AnimationTier animationTier = AnimationTier.balanced,
  }) {
    final isDark = brightness == Brightness.dark;
    final colors = AppColors.fromStyle(
      brightness: brightness,
      event: event,
      highContrast: highContrast,
    );
    final typography = AppTypography.fromColors(
      colors.textPrimary,
      colors.textMuted,
    );
    const spacing = AppSpacing.standard;
    const radii = AppRadii.standard;
    final motion = AppMotion(tier: animationTier);
    final shadows = isDark
        ? AppShadows.dark(colors.flame)
        : AppShadows.light(colors.flame);

    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: colors.flame,
      onPrimary: colors.heroText,
      secondary: colors.violetSolid,
      onSecondary: colors.heroText,
      tertiary: colors.aqua,
      onTertiary: colors.heroText,
      error: colors.destructive,
      onError: colors.heroText,
      surface: colors.surface,
      onSurface: colors.textPrimary,
      surfaceContainerHighest: colors.surfaceRaised,
      outline: colors.outline,
      outlineVariant: colors.outline,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: AppTypography.fontFamily,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colors.bg,
      textTheme: typography.toTextTheme(),
      splashFactory: InkSparkle.splashFactory,
      splashColor: colors.violet.withValues(alpha: 0.10),
      highlightColor: colors.violet.withValues(alpha: 0.06),
      focusColor: colors.violet.withValues(alpha: 0.14),
      hoverColor: colors.violet.withValues(alpha: 0.05),
      dividerTheme: DividerThemeData(
        color: colors.outline,
        thickness: 1,
        space: 1,
      ),
      cardTheme: CardThemeData(
        color: colors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: radii.mdRadius,
          side: BorderSide(color: colors.outline, width: 1),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: colors.bg,
        foregroundColor: colors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: typography.title,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: colors.badgeBackground(colors.violet),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? colors.violet : colors.textMuted,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return typography.caption.copyWith(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
            color: selected ? colors.violet : colors.textMuted,
          );
        }),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return colors.textMuted;
          }
          return colors.heroText;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return colors.violetSolid;
          }
          return colors.surfaceRaised;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return colors.violetSolid;
          }
          return colors.outline;
        }),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: colors.surfaceRaised,
        selectedColor: colors.badgeBackground(colors.violet),
        disabledColor: colors.surfaceRaised,
        side: BorderSide(color: colors.outline),
        shape: RoundedRectangleBorder(borderRadius: radii.smRadius),
        labelStyle: typography.label.copyWith(color: colors.textPrimary),
        secondaryLabelStyle: typography.label.copyWith(color: colors.violet),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            return states.contains(WidgetState.selected)
                ? colors.violetSolid
                : colors.surfaceRaised;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            return states.contains(WidgetState.selected)
                ? colors.heroText
                : colors.textMuted;
          }),
          side: WidgetStateProperty.all(BorderSide(color: colors.outline)),
          textStyle: WidgetStateProperty.all(typography.label),
          shape: WidgetStateProperty.all(
            RoundedRectangleBorder(borderRadius: radii.pillRadius),
          ),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        dragHandleColor: colors.outline,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(radii.lg)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: radii.lgRadius),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: colors.surfaceRaised,
        contentTextStyle: typography.body.copyWith(color: colors.textPrimary),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: radii.smRadius,
          side: BorderSide(color: colors.outline),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.surfaceRaised,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        hintStyle: typography.body.copyWith(color: colors.textMuted),
        labelStyle: typography.label.copyWith(color: colors.textMuted),
        errorStyle: typography.caption.copyWith(color: colors.spendInk),
        border: OutlineInputBorder(
          borderRadius: radii.smRadius,
          borderSide: BorderSide(color: colors.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: radii.smRadius,
          borderSide: BorderSide(color: colors.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: radii.smRadius,
          borderSide: BorderSide(color: colors.violet, width: 2.0),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: radii.smRadius,
          borderSide: BorderSide(color: colors.destructive, width: 1.6),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: radii.smRadius,
          borderSide: BorderSide(color: colors.destructive, width: 2.0),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          minimumSize: WidgetStateProperty.all(const Size.fromHeight(48)),
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return colors.surfaceRaised;
            }
            return colors.flame;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return colors.textMuted;
            }
            return colors.heroText;
          }),
          textStyle: WidgetStateProperty.all(
            typography.label.copyWith(fontSize: 14),
          ),
          shape: WidgetStateProperty.all(
            RoundedRectangleBorder(borderRadius: radii.smRadius),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          minimumSize: WidgetStateProperty.all(const Size.fromHeight(48)),
          foregroundColor: WidgetStateProperty.all(colors.textPrimary),
          backgroundColor: WidgetStateProperty.all(colors.surfaceRaised),
          side: WidgetStateProperty.all(BorderSide(color: colors.outline)),
          textStyle: WidgetStateProperty.all(
            typography.label.copyWith(fontSize: 14),
          ),
          shape: WidgetStateProperty.all(
            RoundedRectangleBorder(borderRadius: radii.smRadius),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          minimumSize: WidgetStateProperty.all(const Size(48, 44)),
          foregroundColor: WidgetStateProperty.all(colors.violet),
          textStyle: WidgetStateProperty.all(typography.label),
        ),
      ),
      extensions: <ThemeExtension<dynamic>>[
        colors,
        typography,
        spacing,
        radii,
        motion,
        shadows,
      ],
    );
  }
}
