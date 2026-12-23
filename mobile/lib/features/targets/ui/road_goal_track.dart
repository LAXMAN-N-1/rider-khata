import 'package:flutter/material.dart';

import 'package:rider_khata/design/design.dart';

/// Scenic Road-to-Goal progress track displaying 25%, 50%, 75%, and 100%
/// milestones with a mini rider bike positioned cleanly at exact progress.
class RoadGoalTrack extends StatelessWidget {
  final double progressPercent;
  final Color accentColor;
  final bool paused;

  const RoadGoalTrack({
    super.key,
    required this.progressPercent,
    required this.accentColor,
    this.paused = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.rkColors;
    final t = context.rkType;
    final r = context.rkRadii;
    final frac = (progressPercent / 100.0).clamp(0.0, 1.0);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 30,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              final bikeLeft = ((w - 24.0) * frac).clamp(0.0, w - 24.0);
              return Stack(
                alignment: Alignment.bottomLeft,
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 4,
                    child: Container(
                      height: 8,
                      decoration: BoxDecoration(
                        color: c.surfaceRaised,
                        borderRadius: r.pillRadius,
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    width: (w * frac).clamp(0.0, w),
                    bottom: 4,
                    child: Container(
                      height: 8,
                      decoration: BoxDecoration(
                        color: paused ? c.textMuted : accentColor,
                        borderRadius: r.pillRadius,
                      ),
                    ),
                  ),
                  for (final m in const [0.25, 0.50, 0.75])
                    Positioned(
                      left: (w * m - 2).clamp(0.0, w - 4),
                      bottom: 4,
                      child: Container(
                        width: 4,
                        height: 8,
                        color: frac >= m
                            ? c.heroText.withValues(alpha: 0.85)
                            : c.outline,
                      ),
                    ),
                  Positioned(
                    left: bikeLeft,
                    bottom: 10,
                    child: Container(
                      width: 24,
                      height: 18,
                      decoration: BoxDecoration(
                        color: paused ? c.surfaceRaised : accentColor,
                        borderRadius: r.pillRadius,
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        AppIcons.bike,
                        size: 13,
                        color: paused ? c.textMuted : c.heroText,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 2),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('0%', style: t.caption.copyWith(fontSize: 10)),
            Text(
              '25%',
              style: t.caption.copyWith(
                fontSize: 10,
                color: frac >= 0.25 ? accentColor : c.textMuted,
              ),
            ),
            Text(
              '50%',
              style: t.caption.copyWith(
                fontSize: 10,
                color: frac >= 0.50 ? accentColor : c.textMuted,
              ),
            ),
            Text(
              '75%',
              style: t.caption.copyWith(
                fontSize: 10,
                color: frac >= 0.75 ? accentColor : c.textMuted,
              ),
            ),
            Text(
              '100%',
              style: t.caption.copyWith(
                fontSize: 10,
                color: frac >= 1.0 ? c.incomeInk : c.textMuted,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
