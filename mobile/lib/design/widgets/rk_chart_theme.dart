import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import 'package:rider_khata/design/app_colors.dart';
import 'package:rider_khata/design/app_typography.dart';

/// Shared `fl_chart` styling helper enforcing Design System v2 bar gradients,
/// Violet Today highlights, dimmed future bars, and legible tooltips.
class RkChartTheme {
  RkChartTheme._();

  static FlGridData grid(AppColors c) => FlGridData(
    show: true,
    drawVerticalLine: false,
    getDrawingHorizontalLine: (_) =>
        FlLine(color: c.outline, strokeWidth: 1, dashArray: const [4, 4]),
  );

  static FlBorderData border() => FlBorderData(show: false);

  static BarTouchTooltipData tooltip(AppColors c, AppTypography t) =>
      BarTouchTooltipData(
        getTooltipColor: (_) => c.surfaceRaised,
        tooltipBorder: BorderSide(color: c.violet),
        tooltipRoundedRadius: 10,
        getTooltipItem: (group, groupIndex, rod, rodIndex) {
          return BarTooltipItem(
            '₹${rod.toY.round()}',
            t.caption.copyWith(
              color: c.textPrimary,
              fontWeight: FontWeight.w800,
            ),
          );
        },
      );

  /// Bar gradient: Violet highlight for Today, soft translucent Violet for past
  /// days, and muted surface outline for future empty days.
  static BarChartRodData dayBarRod({
    required AppColors c,
    required double y,
    required bool isToday,
    required bool isFuture,
    double width = 22,
  }) {
    if (isFuture) {
      return BarChartRodData(
        toY: 0.0,
        width: width,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
        color: c.surfaceRaised.withValues(alpha: 0.45),
      );
    }
    return BarChartRodData(
      toY: y,
      width: width,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
      gradient: isToday
          ? LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [c.violet, c.violetSolid],
            )
          : LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                c.violet.withValues(alpha: 0.48),
                c.violetSolid.withValues(alpha: 0.25),
              ],
            ),
    );
  }
}
