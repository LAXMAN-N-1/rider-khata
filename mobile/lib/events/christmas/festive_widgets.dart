import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:rider_khata/core/widgets/brand_logo.dart';
import 'package:rider_khata/events/christmas/christmas_theme.dart';

/// Rider Khata logo wearing a crisp original vector Santa hat on the top corner.
class SantaHatLogo extends StatelessWidget {
  final double size;
  final double radius;

  const SantaHatLogo({
    super.key,
    this.size = 52,
    this.radius = 14,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        RiderKhataLogo(size: size, radius: radius),
        Positioned(
          top: -size * 0.24,
          right: -size * 0.16,
          child: IgnorePointer(
            child: CustomPaint(
              size: Size(size * 0.58, size * 0.46),
              painter: _SantaHatPainter(),
            ),
          ),
        ),
      ],
    );
  }
}

class _SantaHatPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final hatPath = Path()
      ..moveTo(w * 0.12, h * 0.80)
      ..quadraticBezierTo(w * 0.35, h * 0.08, w * 0.86, h * 0.24)
      ..quadraticBezierTo(w * 0.72, h * 0.60, w * 0.78, h * 0.80)
      ..close();

    canvas.drawPath(
      hatPath,
      Paint()..color = ChristmasColors.cranberry,
    );

    // Fur trim cuff
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.05, h * 0.72, w * 0.78, h * 0.24),
        Radius.circular(h * 0.12),
      ),
      Paint()..color = ChristmasColors.snow,
    );

    // Fluffy pom-pom
    canvas.drawCircle(
      Offset(w * 0.88, h * 0.26),
      h * 0.14,
      Paint()..color = ChristmasColors.snow,
    );
  }

  @override
  bool shouldRepaint(covariant _SantaHatPainter oldDelegate) => false;
}

/// Scalloped string lights banner that twinkles in a gentle horizontal wave.
class StringLightsBar extends StatefulWidget {
  final bool reduceMotion;
  final double height;

  const StringLightsBar({
    super.key,
    this.reduceMotion = false,
    this.height = 24,
  });

  @override
  State<StringLightsBar> createState() => _StringLightsBarState();
}

class _StringLightsBarState extends State<StringLightsBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    );
    if (!widget.reduceMotion) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant StringLightsBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reduceMotion != widget.reduceMotion) {
      if (widget.reduceMotion) {
        _controller.stop();
      } else {
        _controller.repeat();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return IgnorePointer(
      child: RepaintBoundary(
        child: SizedBox(
          width: double.infinity,
          height: widget.height,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              return CustomPaint(
                painter: _StringLightsPainter(
                  phase: widget.reduceMotion ? 0.0 : _controller.value * math.pi * 2,
                  isDark: isDark,
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _StringLightsPainter extends CustomPainter {
  final double phase;
  final bool isDark;

  _StringLightsPainter({required this.phase, required this.isDark});

  static const _bulbColors = <Color>[
    ChristmasColors.gold,
    ChristmasColors.cranberry,
    ChristmasColors.forest,
    Color(0xFFFFE7A0),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final wirePaint = Paint()
      ..color = (isDark ? const Color(0xFF3E5E73) : ChristmasColors.pine)
          .withValues(alpha: 0.55)
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;

    const bulbCount = 12;
    final wirePath = Path();
    wirePath.moveTo(0, 2);
    final step = size.width / (bulbCount - 1);
    for (var i = 0; i < bulbCount - 1; i++) {
      final x1 = i * step;
      final x2 = (i + 1) * step;
      final midX = (x1 + x2) / 2;
      wirePath.quadraticBezierTo(midX, 9, x2, 2);
    }
    canvas.drawPath(wirePath, wirePaint);

    for (var i = 0; i < bulbCount; i++) {
      final bx = (i + 0.5) * (size.width / bulbCount);
      final by = 7.0 + math.sin((i / bulbCount) * math.pi * 4).abs() * 3.0;
      final color = _bulbColors[i % _bulbColors.length];
      final wave = 0.55 + 0.45 * math.sin(phase - i * 0.65);

      // Socket
      canvas.drawRect(
        Rect.fromCenter(center: Offset(bx, by - 3.5), width: 3.4, height: 3.2),
        Paint()..color = ChristmasColors.pine.withValues(alpha: 0.8),
      );

      // Soft warm glow halo
      canvas.drawCircle(
        Offset(bx, by + 2),
        6.5 * wave,
        Paint()..color = color.withValues(alpha: isDark ? 0.34 * wave : 0.22 * wave),
      );

      // Bulb body
      canvas.drawOval(
        Rect.fromCenter(center: Offset(bx, by + 1.5), width: 5.5, height: 8.0),
        Paint()..color = color.withValues(alpha: 0.65 + 0.35 * wave),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _StringLightsPainter oldDelegate) =>
      oldDelegate.phase != phase || oldDelegate.isDark != isDark;
}

/// Snowy village hill silhouette with warm cottage windows and gentle parallax.
class SnowyVillageHeader extends StatelessWidget {
  final double parallaxOffset;
  final double height;

  const SnowyVillageHeader({
    super.key,
    this.parallaxOffset = 0,
    this.height = 68,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return IgnorePointer(
      child: RepaintBoundary(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: SizedBox(
            height: height,
            width: double.infinity,
            child: CustomPaint(
              painter: _SnowyVillagePainter(
                parallaxOffset: parallaxOffset,
                isDark: isDark,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SnowyVillagePainter extends CustomPainter {
  final double parallaxOffset;
  final bool isDark;

  _SnowyVillagePainter({required this.parallaxOffset, required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final shift = (parallaxOffset * 0.22).clamp(-18.0, 18.0);

    // Subtle sky backdrop
    final skyPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: isDark
            ? [const Color(0xFF0A1626), const Color(0xFF132B3A)]
            : [const Color(0xFFE1EEE7), const Color(0xFFFFF8F0)],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), skyPaint);

    // Distant pine hill
    final backHill = Path()
      ..moveTo(0, h)
      ..lineTo(0, h * 0.62)
      ..quadraticBezierTo(w * 0.28 + shift * 0.4, h * 0.34, w * 0.58 + shift * 0.4, h * 0.58)
      ..quadraticBezierTo(w * 0.82 + shift * 0.4, h * 0.72, w, h * 0.48)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(
      backHill,
      Paint()
        ..color = isDark
            ? const Color(0xFF153835)
            : ChristmasColors.forest.withValues(alpha: 0.26),
    );

    // Foreground snowy ridge
    final frontHill = Path()
      ..moveTo(0, h)
      ..lineTo(0, h * 0.74)
      ..quadraticBezierTo(w * 0.35 + shift, h * 0.56, w * 0.70 + shift, h * 0.78)
      ..quadraticBezierTo(w * 0.88 + shift, h * 0.86, w, h * 0.70)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(
      frontHill,
      Paint()
        ..color = isDark
            ? const Color(0xFF1D4641)
            : const Color(0xFFFFFFFF).withValues(alpha: 0.92),
    );

    // Tiny pine trees along hill
    final treePaint = Paint()
      ..color = isDark ? const Color(0xFF0E2924) : ChristmasColors.pine;
    for (final tx in [0.10, 0.16, 0.46, 0.78, 0.84, 0.91]) {
      final cx = w * tx + shift * 0.75;
      final baseY = h * 0.70;
      final tree = Path()
        ..moveTo(cx, baseY - 18)
        ..lineTo(cx - 7, baseY)
        ..lineTo(cx + 7, baseY)
        ..close();
      canvas.drawPath(tree, treePaint);
    }

    // Two cozy village cottages with warm glowing windows
    for (final cxFactor in [0.28, 0.64]) {
      final cx = w * cxFactor + shift;
      final baseY = h * 0.72;
      final houseColor = isDark ? const Color(0xFF213C4E) : ChristmasColors.pine;
      canvas.drawRect(
        Rect.fromLTWH(cx - 12, baseY - 14, 24, 14),
        Paint()..color = houseColor,
      );
      final roof = Path()
        ..moveTo(cx - 15, baseY - 14)
        ..lineTo(cx, baseY - 25)
        ..lineTo(cx + 15, baseY - 14)
        ..close();
      canvas.drawPath(roof, Paint()..color = ChristmasColors.cranberry);
      // Warm glowing windows
      final winPaint = Paint()..color = ChristmasColors.gold;
      canvas.drawRect(Rect.fromLTWH(cx - 8, baseY - 10, 5, 5), winPaint);
      canvas.drawRect(Rect.fromLTWH(cx + 3, baseY - 10, 5, 5), winPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _SnowyVillagePainter oldDelegate) =>
      oldDelegate.parallaxOffset != parallaxOffset || oldDelegate.isDark != isDark;
}

/// Festive Gift-Box Floating Action Button with ribbon & subtle tap sparkle burst.
class GiftBoxFab extends StatefulWidget {
  final VoidCallback onPressed;
  final String tooltip;

  const GiftBoxFab({
    super.key,
    required this.onPressed,
    this.tooltip = 'Add',
  });

  @override
  State<GiftBoxFab> createState() => _GiftBoxFabState();
}

class _GiftBoxFabState extends State<GiftBoxFab>
    with SingleTickerProviderStateMixin {
  late final AnimationController _sparkCtrl;

  @override
  void initState() {
    super.initState();
    _sparkCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );
  }

  @override
  void dispose() {
    _sparkCtrl.dispose();
    super.dispose();
  }

  void _handleTap() {
    _sparkCtrl.forward(from: 0);
    widget.onPressed();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.tooltip,
      child: Tooltip(
        message: widget.tooltip,
        child: Material(
          color: ChristmasColors.cranberry,
          elevation: 5,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          child: InkWell(
            onTap: _handleTap,
            borderRadius: BorderRadius.circular(18),
            child: SizedBox(
              width: 58,
              height: 58,
              child: AnimatedBuilder(
                animation: _sparkCtrl,
                builder: (context, _) {
                  return CustomPaint(
                    painter: _GiftBoxPainter(sparkProgress: _sparkCtrl.value),
                    child: const Center(
                      child: Icon(Icons.add, color: Colors.white, size: 28),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GiftBoxPainter extends CustomPainter {
  final double sparkProgress;

  _GiftBoxPainter({required this.sparkProgress});

  @override
  void paint(Canvas canvas, Size size) {
    final ribbon = Paint()..color = ChristmasColors.gold.withValues(alpha: 0.90);
    // Vertical & horizontal gold ribbon bands framed cleanly behind +
    canvas.drawRect(
      Rect.fromLTWH(size.width * 0.43, 0, size.width * 0.14, size.height),
      ribbon,
    );
    canvas.drawRect(
      Rect.fromLTWH(0, size.height * 0.43, size.width, size.height * 0.14),
      ribbon,
    );
    // Tiny bow loops at top
    canvas.drawOval(
      Rect.fromCenter(center: Offset(size.width * 0.36, 6), width: 10, height: 6),
      Paint()..color = ChristmasColors.gold,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(size.width * 0.64, 6), width: 10, height: 6),
      Paint()..color = ChristmasColors.gold,
    );

    // Subtle sparkle dots expanding on press
    if (sparkProgress > 0 && sparkProgress < 1) {
      final alpha = (1.0 - sparkProgress) * 0.9;
      final sparkPaint = Paint()..color = ChristmasColors.gold.withValues(alpha: alpha);
      for (var i = 0; i < 6; i++) {
        final angle = (i / 6) * math.pi * 2;
        final dist = 20.0 + sparkProgress * 14.0;
        final cx = size.width / 2 + math.cos(angle) * dist;
        final cy = size.height / 2 + math.sin(angle) * dist;
        canvas.drawCircle(Offset(cx, cy), 2.5 * (1 - sparkProgress * 0.5), sparkPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _GiftBoxPainter oldDelegate) =>
      oldDelegate.sparkProgress != sparkProgress;
}

/// Pine wreath goal ring with cranberry berries that progressively fills with earnings.
class WreathGoalRing extends StatelessWidget {
  final double progress; // 0.0..1.0
  final bool goalReached;
  final Widget centerChild;
  final double size;

  const WreathGoalRing({
    super.key,
    required this.progress,
    required this.goalReached,
    required this.centerChild,
    this.size = 76,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size(size, size),
            painter: _WreathPainter(
              progress: progress.clamp(0.0, 1.0),
              goalReached: goalReached,
            ),
          ),
          centerChild,
        ],
      ),
    );
  }
}

class _WreathPainter extends CustomPainter {
  final double progress;
  final bool goalReached;

  _WreathPainter({required this.progress, required this.goalReached});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width / 2) - 6;

    // Track ring
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = ChristmasColors.forest.withValues(alpha: 0.22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8,
    );

    // Evergreen active arc
    if (progress > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        math.pi * 2 * progress,
        false,
        Paint()
          ..color = goalReached ? ChristmasColors.gold : ChristmasColors.forest
          ..style = PaintingStyle.stroke
          ..strokeWidth = 8
          ..strokeCap = StrokeCap.round,
      );
    }

    // Holly berry dots around wreath
    final totalBerries = 8;
    for (var i = 0; i < totalBerries; i++) {
      final frac = i / totalBerries;
      if (frac > progress && !goalReached) continue;
      final angle = -math.pi / 2 + frac * math.pi * 2;
      final pos = Offset(
        center.dx + math.cos(angle) * radius,
        center.dy + math.sin(angle) * radius,
      );
      canvas.drawCircle(pos, 2.7, Paint()..color = ChristmasColors.cranberry);
    }
  }

  @override
  bool shouldRepaint(covariant _WreathPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.goalReached != goalReached;
}

/// Candy-cane diagonal stripe progress bar for Targets and pace indicators.
class CandyCaneProgressBar extends StatelessWidget {
  final double value; // 0.0..1.0
  final double height;
  final Color? trackColor;

  const CandyCaneProgressBar({
    super.key,
    required this.value,
    this.height = 9,
    this.trackColor,
  });

  @override
  Widget build(BuildContext context) {
    final bg = trackColor ?? Theme.of(context).dividerColor.withValues(alpha: 0.25);
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(
          painter: _CandyCanePainter(
            value: value.clamp(0.0, 1.0),
            trackColor: bg,
          ),
        ),
      ),
    );
  }
}

class _CandyCanePainter extends CustomPainter {
  final double value;
  final Color trackColor;

  _CandyCanePainter({required this.value, required this.trackColor});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()..color = trackColor,
    );
    final fillW = size.width * value;
    if (fillW <= 0) return;

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, fillW, size.height));
    canvas.drawRect(
      Rect.fromLTWH(0, 0, fillW, size.height),
      Paint()..color = ChristmasColors.cranberry,
    );

    final stripePaint = Paint()
      ..color = ChristmasColors.cream.withValues(alpha: 0.90)
      ..strokeWidth = 5;
    for (double x = -size.height; x < fillW + size.height * 2; x += 14) {
      canvas.drawLine(
        Offset(x, size.height + 2),
        Offset(x + size.height + 2, -2),
        stripePaint,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CandyCanePainter oldDelegate) =>
      oldDelegate.value != value || oldDelegate.trackColor != trackColor;
}

/// 4-point twinkling Star of Bethlehem painter used on Splash and Nav indicator.
class BethlehemStarPainter extends CustomPainter {
  final Color color;
  final double glowScale;

  const BethlehemStarPainter({
    this.color = ChristmasColors.gold,
    this.glowScale = 1.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final outer = math.min(cx, cy) * 0.95 * glowScale;
    final inner = outer * 0.24;

    canvas.drawCircle(
      Offset(cx, cy),
      outer * 0.55,
      Paint()..color = color.withValues(alpha: 0.22),
    );

    final star = Path()
      ..moveTo(cx, cy - outer)
      ..lineTo(cx + inner, cy - inner)
      ..lineTo(cx + outer, cy)
      ..lineTo(cx + inner, cy + inner)
      ..lineTo(cx, cy + outer)
      ..lineTo(cx - inner, cy + inner)
      ..lineTo(cx - outer, cy)
      ..lineTo(cx - inner, cy - inner)
      ..close();
    canvas.drawPath(star, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant BethlehemStarPainter oldDelegate) =>
      oldDelegate.glowScale != glowScale || oldDelegate.color != color;
}
