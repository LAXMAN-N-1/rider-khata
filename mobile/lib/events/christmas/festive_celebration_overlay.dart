import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:rider_khata/events/christmas/christmas_theme.dart';
import 'package:rider_khata/events/christmas/festive_feedback.dart';

/// Skippable celebration overlay shown once per event when Daily Goal is reached.
class GoalCelebrationOverlay extends StatefulWidget {
  final String? fontFamily;
  final bool reduceMotion;
  final VoidCallback onDismiss;

  const GoalCelebrationOverlay({
    super.key,
    this.fontFamily,
    this.reduceMotion = false,
    required this.onDismiss,
  });

  @override
  State<GoalCelebrationOverlay> createState() => _GoalCelebrationOverlayState();
}

class _GoalCelebrationOverlayState extends State<GoalCelebrationOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    triggerCelebrationHaptic();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
    if (!widget.reduceMotion) {
      _ctrl.forward();
    } else {
      _ctrl.value = 0.6;
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: widget.onDismiss,
      child: Stack(
        fit: StackFit.expand,
        children: [
          IgnorePointer(
            child: AnimatedBuilder(
              animation: _ctrl,
              builder: (context, _) {
                return CustomPaint(
                  painter: _CelebrationBurstPainter(progress: _ctrl.value),
                );
              },
            ),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Card(
                color: ChristmasColors.pine,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(22),
                  side: const BorderSide(color: ChristmasColors.gold, width: 2),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.auto_awesome,
                        color: ChristmasColors.gold,
                        size: 40,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Ho ho ho! Goal done!',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: widget.fontFamily,
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                          color: ChristmasColors.gold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'You hit your daily target. Ride safe and enjoy the rest of your shift!',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: ChristmasColors.snow, height: 1.35),
                      ),
                      const SizedBox(height: 14),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: ChristmasColors.cranberry,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: widget.onDismiss,
                        child: const Text('Awesome!'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CelebrationBurstPainter extends CustomPainter {
  final double progress;

  _CelebrationBurstPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height * 0.42;
    final fade = (1.0 - progress).clamp(0.0, 1.0);
    if (fade <= 0) return;

    const colors = [
      ChristmasColors.gold,
      ChristmasColors.snow,
      ChristmasColors.cranberry,
      ChristmasColors.forest,
    ];

    for (var i = 0; i < 24; i++) {
      final angle = (i / 24) * math.pi * 2;
      final dist = 30.0 + progress * (110.0 + (i % 4) * 35.0);
      final px = cx + math.cos(angle) * dist;
      final py = cy + math.sin(angle) * dist + progress * 35.0;
      final p = Paint()..color = colors[i % colors.length].withValues(alpha: fade * 0.9);
      if (i % 3 == 0) {
        // Tiny star
        canvas.drawCircle(Offset(px, py), 4.0, p);
      } else if (i % 3 == 1) {
        // Tiny gift box square
        canvas.drawRect(Rect.fromCenter(center: Offset(px, py), width: 7, height: 7), p);
      } else {
        // Snowflake diamond
        final d = Path()
          ..moveTo(px, py - 4)
          ..lineTo(px + 4, py)
          ..lineTo(px, py + 4)
          ..lineTo(px - 4, py)
          ..close();
        canvas.drawPath(d, p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CelebrationBurstPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// Gift-unwrap celebration dialog shown once per event when a savings/loan target completes.
Future<void> showTargetGiftUnwrapDialog(
  BuildContext context, {
  required String targetName,
  String? fontFamily,
}) {
  triggerCelebrationHaptic();
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.card_giftcard, color: ChristmasColors.cranberry, size: 28),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Gift Unlocked!',
              style: TextStyle(
                fontFamily: fontFamily,
                fontSize: 24,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      content: Text(
        'Target “$targetName” is 100% complete! Well done staying disciplined.',
        style: const TextStyle(fontSize: 15, height: 1.35),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Celebrate'),
        ),
      ],
    ),
  );
}
