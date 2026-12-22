import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:rider_khata/events/christmas/christmas_theme.dart';
import 'package:rider_khata/events/christmas/festive_feedback.dart';

/// 20 curated, rider-friendly holiday notes revealed when tapping Santa's gift.
const List<String> christmasRiderMessages = <String>[
  'Stay safe on the roads tonight — warm tea waits at home!',
  'Merry Christmas! Check brake pads and tyre grip before every evening shift.',
  'Great work out there! Every rupee saved brings your goal closer.',
  'Keep an eye out at busy junctions — your family is cheering for you.',
  'Double orders add up fast! Take a breather and stay hydrated.',
  'Wishing you generous tips, smooth traffic, and green lights tonight.',
  'Protect your phone battery in the cold — brightness down saves charge.',
  'You are unstoppable! Even steady small savings beat big sprints.',
  'Slow down on damp corners tonight — reach home safely.',
  'Happy Holidays! Celebrate every milestone, no matter how small.',
  'Check your headlight & reflectors before sunset shifts.',
  'Kind riders earn big smiles — and surprise Christmas tips!',
  'Don’t skip meals during dinner rush — keep a warm snack handy.',
  'Warm wishes to you and your loved ones this festive season!',
  'Lock your helmet strap tight every single pickup — safety first.',
  'Today’s hustle builds tomorrow’s peace of mind.',
  'Keep a dry cloth in your bag in case winter drizzle hits.',
  'Thank you for bringing food to families celebrating tonight!',
  'One trip at a time — steady pace keeps both fuel and energy high.',
  'May your tank stay full and your targets turn green soon!',
];

/// Animated Santa on a red delivery scooter riding across the Home header every ~28s.
/// Tapping opens a festive gift note. Static banner in Reduce Motion mode.
class SantaScooterBanner extends StatefulWidget {
  final bool reduceMotion;
  final String? fontFamily;

  const SantaScooterBanner({
    super.key,
    this.reduceMotion = false,
    this.fontFamily,
  });

  @override
  State<SantaScooterBanner> createState() => _SantaScooterBannerState();
}

class _SantaScooterBannerState extends State<SantaScooterBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _rideCtrl;
  Timer? _cooldownTimer;
  int _rideCount = 0;

  @override
  void initState() {
    super.initState();
    _rideCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 7000),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          _scheduleNextRide();
        }
      });

    if (!widget.reduceMotion) {
      // Gentle entrance shortly after Home settles, then every ~26 seconds.
      _cooldownTimer = Timer(const Duration(seconds: 3), () {
        if (mounted && !widget.reduceMotion) {
          _rideCtrl.forward(from: 0);
        }
      });
    }
  }

  void _scheduleNextRide() {
    _cooldownTimer?.cancel();
    _cooldownTimer = Timer(const Duration(seconds: 26), () {
      if (mounted && !widget.reduceMotion) {
        _rideCount++;
        _rideCtrl.forward(from: 0);
      }
    });
  }

  @override
  void didUpdateWidget(covariant SantaScooterBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reduceMotion != widget.reduceMotion) {
      if (widget.reduceMotion) {
        _cooldownTimer?.cancel();
        _rideCtrl.stop();
      } else {
        _scheduleNextRide();
      }
    }
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _rideCtrl.dispose();
    super.dispose();
  }

  void _openGiftDialog() {
    triggerGiftHaptic();
    final idx =
        (DateTime.now().minute + DateTime.now().second + _rideCount) %
            christmasRiderMessages.length;
    final message = christmasRiderMessages[idx];
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.card_giftcard, color: ChristmasColors.cranberry),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Holiday Delivery Gift',
                style: TextStyle(
                  fontFamily: widget.fontFamily,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          message,
          style: const TextStyle(fontSize: 15.5, height: 1.4),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Thanks, Santa!'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      button: true,
      label: 'Tap for a Christmas gift message',
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: _openGiftDialog,
        child: Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: (isDark ? ChristmasColors.darkPineCard : ChristmasColors.snow)
                .withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: ChristmasColors.gold.withValues(alpha: 0.55),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    if (widget.reduceMotion) {
                      return Row(
                        children: [
                          SizedBox(
                            width: 68,
                            height: 44,
                            child: CustomPaint(
                              painter: _SantaScooterPainter(giftToss: 0.3),
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'Santa left a rider gift — tap to open',
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      );
                    }
                    return Stack(
                      alignment: Alignment.centerLeft,
                      children: [
                        Text(
                          'Tap Santa’s scooter gift for a rider tip ✨',
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark
                                ? const Color(0xFFB5C4D4)
                                : const Color(0xFF3E5C52),
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        AnimatedBuilder(
                          animation: _rideCtrl,
                          builder: (context, _) {
                            final t = _rideCtrl.value;
                            if (t == 0 && !_rideCtrl.isAnimating) {
                              return const SizedBox.shrink();
                            }
                            final travelW = (constraints.maxWidth - 74).clamp(40.0, 420.0);
                            final dx = -12 + (travelW + 24) * t;
                            final toss = (t > 0.35 && t < 0.85) ? ((t - 0.35) / 0.5) : 0.0;
                            return Transform.translate(
                              offset: Offset(dx, 0),
                              child: SizedBox(
                                width: 74,
                                height: 46,
                                child: CustomPaint(
                                  painter: _SantaScooterPainter(giftToss: toss),
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(width: 6),
              const Icon(Icons.card_giftcard, color: ChristmasColors.cranberry, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}

class _SantaScooterPainter extends CustomPainter {
  final double giftToss;

  _SantaScooterPainter({required this.giftToss});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Wheels
    final wheelPaint = Paint()..color = const Color(0xFF1F2937);
    final rimPaint = Paint()..color = ChristmasColors.snow;
    canvas.drawCircle(Offset(w * 0.24, h * 0.80), 6.5, wheelPaint);
    canvas.drawCircle(Offset(w * 0.24, h * 0.80), 2.5, rimPaint);
    canvas.drawCircle(Offset(w * 0.72, h * 0.80), 6.5, wheelPaint);
    canvas.drawCircle(Offset(w * 0.72, h * 0.80), 2.5, rimPaint);

    // Scooter chassis
    final body = Path()
      ..moveTo(w * 0.20, h * 0.74)
      ..lineTo(w * 0.56, h * 0.74)
      ..lineTo(w * 0.66, h * 0.52)
      ..lineTo(w * 0.74, h * 0.72)
      ..lineTo(w * 0.64, h * 0.76)
      ..close();
    canvas.drawPath(body, Paint()..color = ChristmasColors.cranberry);

    // Rear festive delivery crate
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.14, h * 0.48, 16, 15),
        const Radius.circular(3),
      ),
      Paint()..color = ChristmasColors.forest,
    );
    canvas.drawRect(
      Rect.fromLTWH(w * 0.14 + 6, h * 0.48, 4, 15),
      Paint()..color = ChristmasColors.gold,
    );

    // Santa rider body
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.47, h * 0.54), width: 15, height: 18),
      Paint()..color = ChristmasColors.cranberry,
    );
    // Head + beard
    canvas.drawCircle(
      Offset(w * 0.49, h * 0.34),
      6.2,
      Paint()..color = const Color(0xFFFFD8BE),
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.51, h * 0.41), width: 10, height: 7),
      Paint()..color = ChristmasColors.snow,
    );
    // Hat
    final hat = Path()
      ..moveTo(w * 0.41, h * 0.30)
      ..lineTo(w * 0.54, h * 0.16)
      ..lineTo(w * 0.57, h * 0.31)
      ..close();
    canvas.drawPath(hat, Paint()..color = ChristmasColors.cranberry);
    canvas.drawCircle(
      Offset(w * 0.40, h * 0.22),
      2.5,
      Paint()..color = ChristmasColors.snow,
    );

    // Thrown miniature gift floating slightly upward when in motion
    if (giftToss > 0) {
      final arcY = h * 0.35 - math.sin(giftToss * math.pi) * 10.0;
      final gx = w * 0.08 * (1 - giftToss * 0.5);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(gx, arcY, 8, 8),
          const Radius.circular(2),
        ),
        Paint()..color = ChristmasColors.gold,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SantaScooterPainter oldDelegate) =>
      oldDelegate.giftToss != giftToss;
}
