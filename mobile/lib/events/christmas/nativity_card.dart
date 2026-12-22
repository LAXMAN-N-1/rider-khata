import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:rider_khata/events/christmas/christmas_theme.dart';

/// Tasteful, respectful flat vector illustration of the Nativity scene shown
/// only on 24 and 25 December (IST), once per day and dismissible.
class NativityGreetingCard extends StatefulWidget {
  final String? fontFamily;
  final bool reduceMotion;
  final VoidCallback onDismiss;

  const NativityGreetingCard({
    super.key,
    this.fontFamily,
    this.reduceMotion = false,
    required this.onDismiss,
  });

  @override
  State<NativityGreetingCard> createState() => _NativityGreetingCardState();
}

class _NativityGreetingCardState extends State<NativityGreetingCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _twinkleCtrl;

  @override
  void initState() {
    super.initState();
    _twinkleCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    );
    if (!widget.reduceMotion) {
      _twinkleCtrl.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant NativityGreetingCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reduceMotion != widget.reduceMotion) {
      if (widget.reduceMotion) {
        _twinkleCtrl.stop();
      } else {
        _twinkleCtrl.repeat(reverse: true);
      }
    }
  }

  @override
  void dispose() {
    _twinkleCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: ChristmasColors.gold.withValues(alpha: 0.65)),
      ),
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF0A1628),
              ChristmasColors.midnight,
              Color(0xFF132D2E),
            ],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 128,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: AnimatedBuilder(
                      animation: _twinkleCtrl,
                      builder: (context, _) {
                        return CustomPaint(
                          painter: _NativityScenePainter(
                            twinkle: widget.reduceMotion ? 0.5 : _twinkleCtrl.value,
                          ),
                        );
                      },
                    ),
                  ),
                  Positioned(
                    top: 4,
                    right: 4,
                    child: IconButton(
                      tooltip: 'Dismiss',
                      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                      onPressed: widget.onDismiss,
                      icon: const Icon(Icons.close, color: Colors.white70, size: 20),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
              child: Column(
                children: [
                  Text(
                    'Wishing you a blessed Christmas',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: widget.fontFamily,
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: ChristmasColors.gold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Peace, joy, and safe journeys to you and your family.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12.5, color: Color(0xFFDCE6F0)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NativityScenePainter extends CustomPainter {
  final double twinkle;

  _NativityScenePainter({required this.twinkle});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Quiet distant stars
    final starPositions = const [
      Offset(0.12, 0.22),
      Offset(0.24, 0.14),
      Offset(0.36, 0.28),
      Offset(0.66, 0.18),
      Offset(0.80, 0.26),
      Offset(0.88, 0.14),
    ];
    for (var i = 0; i < starPositions.length; i++) {
      final p = starPositions[i];
      final alpha = 0.45 + 0.45 * math.sin(twinkle * math.pi + i).abs();
      canvas.drawCircle(
        Offset(w * p.dx, h * p.dy),
        1.6,
        Paint()..color = const Color(0xFFFDE68A).withValues(alpha: alpha),
      );
    }

    // Star of Bethlehem centered above the manger
    final starX = w * 0.50;
    final starY = h * 0.24;
    canvas.drawCircle(
      Offset(starX, starY),
      18,
      Paint()..color = ChristmasColors.gold.withValues(alpha: 0.16),
    );
    final ray = Path()
      ..moveTo(starX, starY - 12)
      ..lineTo(starX + 2.5, starY - 2.5)
      ..lineTo(starX + 10, starY)
      ..lineTo(starX + 2.5, starY + 2.5)
      ..lineTo(starX, starY + 12)
      ..lineTo(starX - 2.5, starY + 2.5)
      ..lineTo(starX - 10, starY)
      ..lineTo(starX - 2.5, starY - 2.5)
      ..close();
    canvas.drawPath(ray, Paint()..color = ChristmasColors.gold);

    // Gentle hill horizon
    final hill = Path()
      ..moveTo(0, h)
      ..lineTo(0, h * 0.80)
      ..quadraticBezierTo(w * 0.50, h * 0.68, w, h * 0.82)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(hill, Paint()..color = const Color(0xFF1A3A35));

    // Warm glowing stable silhouette
    final roof = Path()
      ..moveTo(w * 0.34, h * 0.62)
      ..lineTo(w * 0.50, h * 0.43)
      ..lineTo(w * 0.66, h * 0.62)
      ..close();
    canvas.drawPath(roof, Paint()..color = const Color(0xFF5C4033));
    canvas.drawRect(
      Rect.fromLTWH(w * 0.37, h * 0.62, 4, h * 0.28),
      Paint()..color = const Color(0xFF4A3328),
    );
    canvas.drawRect(
      Rect.fromLTWH(w * 0.63 - 4, h * 0.62, 4, h * 0.28),
      Paint()..color = const Color(0xFF4A3328),
    );

    // Warm manger glow
    canvas.drawCircle(
      Offset(w * 0.50, h * 0.78),
      26,
      Paint()..color = ChristmasColors.gold.withValues(alpha: 0.14),
    );

    // Tasteful flat silhouettes: Joseph (left), Mary (right), Baby Jesus in crib (center),
    // and shepherds on the side hill.
    final silhouette = Paint()..color = const Color(0xFFEDE2CE);
    final robeDark = Paint()..color = const Color(0xFFD6C4A6);

    // Joseph standing calmly on left
    canvas.drawOval(
      Rect.fromLTWH(w * 0.41, h * 0.68, 12, 26),
      robeDark,
    );
    canvas.drawCircle(Offset(w * 0.43 + 4, h * 0.65), 4.2, silhouette);

    // Mary kneeling/leaning softly on right
    canvas.drawOval(
      Rect.fromLTWH(w * 0.54, h * 0.71, 12, 23),
      silhouette,
    );
    canvas.drawCircle(Offset(w * 0.56 + 4, h * 0.68), 4.0, robeDark);

    // Manger crib & baby Jesus silhouette
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.47, h * 0.80, 14, 7),
        const Radius.circular(2),
      ),
      Paint()..color = const Color(0xFF8C6239),
    );
    canvas.drawCircle(
      Offset(w * 0.50, h * 0.78),
      3.0,
      Paint()..color = ChristmasColors.gold,
    );

    // Distant shepherds silhouette on left & right hills
    for (final sx in [0.19, 0.24, 0.79]) {
      final bx = w * sx;
      canvas.drawOval(
        Rect.fromLTWH(bx - 4, h * 0.74, 8, 16),
        Paint()..color = const Color(0xFF2B4D46),
      );
      canvas.drawCircle(
        Offset(bx, h * 0.72),
        3.2,
        Paint()..color = const Color(0xFF2B4D46),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _NativityScenePainter oldDelegate) =>
      oldDelegate.twinkle != twinkle;
}
