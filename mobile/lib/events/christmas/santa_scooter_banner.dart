import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:rider_khata/events/christmas/christmas_theme.dart';
import 'package:rider_khata/events/christmas/festive_feedback.dart';

/// 20 curated, funny & rider-friendly holiday notes revealed by Santa.
const List<String> christmasRiderMessages = <String>[
  'Ho ho ho! Even Santa gets stuck behind a slow auto on double trips — ride safe!',
  'Santa checked his odometer twice: reindeer eat grass, your bike runs on petrol — log every fill!',
  'Tip prediction: big smiles at the gate boost Christmas tips more than turbo speed!',
  'Santa’s 5-min masala chai rule: never skip warm tea on cold night shifts!',
  'Traffic signal red? Stretch your shoulders — Santa orders you zero neck pain tonight!',
  'Check tyre air & brakes before the dinner rush — Santa’s workshop inspected your luck!',
  'Double order in the rain? Keep your phone dry and take corners easy, champ!',
  'Santa says: tracking every ₹20 chai saves ₹1,000 by New Year!',
  'No sleigh today — Santa parked his red scooty outside a biryani shop for the smell!',
  'Protect your battery in chilly air — lower brightness slightly between trips.',
  'Customer note says “dont ring bell, baby sleeping”? Mission stealth mode activated!',
  'Slow and steady beats red lights every night — reach home safely to your family!',
  'Best mileage tip: smooth throttle from signals saves fuel faster than magic!',
  'You delivered happiness to dozens of tables today — treat yourself to a warm snack!',
  'Keep a small dry cloth in your bag in case winter mist hits your visor.',
  'Santa peeked at your hustle: every rupee set aside brings that target closer!',
  'Helmet strap locked, mirrors set, heart calm — ready for a great holiday shift!',
  'Lost an extra 5 minutes at a restaurant? Breathe easy, the next trip balances it out!',
  'Warm wishes to you and your loved ones this festive season!',
  'May your tank stay full, your tips be kind, and your net profit shine bright!',
];

enum SantaActivity {
  scootyZoom(
    badge: 'Scooty Rush',
    caption: 'Santa zooming a double delivery! Tap for a gift & shortcut',
  ),
  chaiBreak(
    badge: 'Chai Break',
    caption: 'Santa’s 5-min hot chai break — tap to chat or log spend',
  ),
  jugglingGifts(
    badge: 'Gift Juggle',
    caption: 'Santa juggling 3 orders with zero spills! Tap to open gift',
  ),
  fuelCheck(
    badge: 'Fuel Stop',
    caption: 'Santa checking mileage & tank! Tap to open Fuel or tip',
  ),
  goalCheer(
    badge: 'Tip Counter',
    caption: 'Santa cheering your earnings & savings! Tap for quick log',
  );

  final String badge;
  final String caption;
  const SantaActivity({required this.badge, required this.caption});
}

/// Interactive festive Santa widget that performs random funny rider activities
/// on Home and opens a compact gift + quick-shortcut helper when tapped.
class SantaScooterBanner extends StatefulWidget {
  final bool reduceMotion;
  final String? fontFamily;
  final VoidCallback? onAddOrder;
  final VoidCallback? onOpenFuel;
  final VoidCallback? onAddSpend;

  const SantaScooterBanner({
    super.key,
    this.reduceMotion = false,
    this.fontFamily,
    this.onAddOrder,
    this.onOpenFuel,
    this.onAddSpend,
  });

  @override
  State<SantaScooterBanner> createState() => _SantaScooterBannerState();
}

class _SantaScooterBannerState extends State<SantaScooterBanner>
    with TickerProviderStateMixin {
  late final AnimationController _rideCtrl;
  late final AnimationController _loopCtrl;
  Timer? _activityTimer;
  final math.Random _rng = math.Random();
  late SantaActivity _activity;
  int _msgOffset = 0;

  @override
  void initState() {
    super.initState();
    _activity = widget.reduceMotion
        ? SantaActivity.values.first
        : SantaActivity.values[_rng.nextInt(SantaActivity.values.length)];
    _rideCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 5800),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted && !widget.reduceMotion) {
          _scheduleNextSwitch(delay: const Duration(seconds: 7));
        }
      });

    _loopCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );

    if (!widget.reduceMotion) {
      _startCurrentActivityAnimation();
      _scheduleNextSwitch(delay: const Duration(seconds: 12));
    }
  }

  void _startCurrentActivityAnimation() {
    if (widget.reduceMotion) return;
    if (_activity == SantaActivity.scootyZoom) {
      _loopCtrl.stop();
      _rideCtrl.forward(from: 0);
    } else {
      _rideCtrl.stop();
      if (!_loopCtrl.isAnimating) {
        _loopCtrl.repeat();
      }
    }
  }

  void _scheduleNextSwitch({Duration delay = const Duration(seconds: 14)}) {
    _activityTimer?.cancel();
    _activityTimer = Timer(delay, () {
      if (!mounted || widget.reduceMotion) return;
      _nextRandomActivity();
    });
  }

  void _nextRandomActivity() {
    final others = SantaActivity.values.where((a) => a != _activity).toList();
    setState(() {
      _activity = others[_rng.nextInt(others.length)];
      _msgOffset++;
    });
    _startCurrentActivityAnimation();
    if (_activity != SantaActivity.scootyZoom) {
      _scheduleNextSwitch();
    }
  }

  @override
  void didUpdateWidget(covariant SantaScooterBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reduceMotion != widget.reduceMotion) {
      if (widget.reduceMotion) {
        _activityTimer?.cancel();
        _rideCtrl.stop();
        _loopCtrl.stop();
      } else {
        _startCurrentActivityAnimation();
        _scheduleNextSwitch();
      }
    }
  }

  @override
  void dispose() {
    _activityTimer?.cancel();
    _rideCtrl.dispose();
    _loopCtrl.dispose();
    super.dispose();
  }

  void _openGiftDialog() {
    triggerGiftHaptic();
    var msgIdx =
        (DateTime.now().minute + DateTime.now().second + _msgOffset) %
            christmasRiderMessages.length;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final message = christmasRiderMessages[msgIdx];
          final hasActions = widget.onAddOrder != null ||
              widget.onOpenFuel != null ||
              widget.onAddSpend != null;
          return AlertDialog(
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
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 68,
                      height: 46,
                      decoration: BoxDecoration(
                        color: ChristmasColors.forest.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: CustomPaint(
                        painter: _SantaScenePainter(
                          activity: _activity,
                          progress: 0.45,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Mood: ${_activity.badge}',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: Theme.of(ctx).colorScheme.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  message,
                  style: const TextStyle(fontSize: 15, height: 1.4),
                ),
                if (hasActions) ...[
                  const SizedBox(height: 14),
                  const Text(
                    'Santa’s quick shortcuts:',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      if (widget.onAddOrder != null)
                        ActionChip(
                          avatar: const Icon(Icons.delivery_dining_outlined, size: 16),
                          label: const Text('Add Order'),
                          onPressed: () {
                            Navigator.of(ctx).pop();
                            widget.onAddOrder!.call();
                          },
                        ),
                      if (widget.onAddSpend != null)
                        ActionChip(
                          avatar: const Icon(Icons.local_cafe_outlined, size: 16),
                          label: const Text('Add Spend'),
                          onPressed: () {
                            Navigator.of(ctx).pop();
                            widget.onAddSpend!.call();
                          },
                        ),
                      if (widget.onOpenFuel != null)
                        ActionChip(
                          avatar: const Icon(Icons.local_gas_station_outlined, size: 16),
                          label: const Text('Fuel'),
                          onPressed: () {
                            Navigator.of(ctx).pop();
                            widget.onOpenFuel!.call();
                          },
                        ),
                    ],
                  ),
                ],
              ],
            ),
            actions: [
              TextButton.icon(
                onPressed: () {
                  triggerGiftHaptic();
                  setDialogState(() {
                    msgIdx = (msgIdx + 1) % christmasRiderMessages.length;
                  });
                },
                icon: const Icon(Icons.shuffle, size: 17),
                label: const Text('Next joke'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Thanks, Santa!'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final mutedColor = isDark ? const Color(0xFFB5C4D4) : const Color(0xFF3E5C52);

    return Semantics(
      button: true,
      label: 'Santa helper: ${_activity.caption}',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: _openGiftDialog,
          child: Container(
            height: 60,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: (isDark ? ChristmasColors.darkPineCard : ChristmasColors.snow)
                  .withValues(alpha: 0.94),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: ChristmasColors.gold.withValues(alpha: 0.6),
              ),
            ),
            child: Row(
              children: [
                if (_activity == SantaActivity.scootyZoom && !widget.reduceMotion) ...[
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        return Stack(
                          alignment: Alignment.centerLeft,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(right: 4),
                              child: Text(
                                _activity.caption,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: mutedColor,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            AnimatedBuilder(
                              animation: _rideCtrl,
                              builder: (context, _) {
                                final t = _rideCtrl.value;
                                final travelW =
                                    (constraints.maxWidth - 76).clamp(40.0, 420.0);
                                final dx = -10 + (travelW + 20) * t;
                                return Transform.translate(
                                  offset: Offset(dx, 0),
                                  child: SizedBox(
                                    width: 76,
                                    height: 50,
                                    child: CustomPaint(
                                      painter: _SantaScenePainter(
                                        activity: SantaActivity.scootyZoom,
                                        progress: t,
                                      ),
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
                ] else ...[
                  SizedBox(
                    width: 68,
                    height: 50,
                    child: AnimatedBuilder(
                      animation: _loopCtrl,
                      builder: (context, _) {
                        return CustomPaint(
                          painter: _SantaScenePainter(
                            activity: _activity,
                            progress: widget.reduceMotion ? 0.35 : _loopCtrl.value,
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                              decoration: BoxDecoration(
                                color: ChristmasColors.cranberry.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                _activity.badge,
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: ChristmasColors.cranberry,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _activity.caption,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.8,
                            color: mutedColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                IconButton(
                  tooltip: 'Next Santa trick',
                  constraints: const BoxConstraints(minWidth: 40, minHeight: 48),
                  padding: EdgeInsets.zero,
                  visualDensity: VisualDensity.compact,
                  onPressed: () {
                    triggerGiftHaptic();
                    _nextRandomActivity();
                  },
                  icon: Icon(
                    Icons.autorenew_rounded,
                    size: 19,
                    color: ChristmasColors.gold,
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.only(right: 2),
                  child: Icon(
                    Icons.card_giftcard,
                    color: ChristmasColors.cranberry,
                    size: 22,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SantaScenePainter extends CustomPainter {
  final SantaActivity activity;
  final double progress;

  _SantaScenePainter({
    required this.activity,
    required this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    switch (activity) {
      case SantaActivity.scootyZoom:
        _paintScootyZoom(canvas, size, progress);
      case SantaActivity.chaiBreak:
        _paintChaiBreak(canvas, size, progress);
      case SantaActivity.jugglingGifts:
        _paintJuggle(canvas, size, progress);
      case SantaActivity.fuelCheck:
        _paintFuelCheck(canvas, size, progress);
      case SantaActivity.goalCheer:
        _paintGoalCheer(canvas, size, progress);
    }
  }

  void _drawSantaHeadAndHat(Canvas canvas, double cx, double cy, {bool glasses = false}) {
    // Beard
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, cy + 5.0), width: 11.5, height: 8.5),
      Paint()..color = ChristmasColors.snow,
    );
    // Face
    canvas.drawCircle(
      Offset(cx, cy),
      6.0,
      Paint()..color = const Color(0xFFFFD8BE),
    );
    // Tiny cute cheeks & glasses
    canvas.drawCircle(
      Offset(cx - 2.2, cy + 0.8),
      1.2,
      Paint()..color = const Color(0xFFFCA5A5),
    );
    canvas.drawCircle(
      Offset(cx + 2.2, cy + 0.8),
      1.2,
      Paint()..color = const Color(0xFFFCA5A5),
    );
    if (glasses) {
      final gp = Paint()
        ..color = ChristmasColors.gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1;
      canvas.drawCircle(Offset(cx - 2.1, cy - 0.6), 1.8, gp);
      canvas.drawCircle(Offset(cx + 2.1, cy - 0.6), 1.8, gp);
    }
    // Red Santa hat + cuff + pom
    final hat = Path()
      ..moveTo(cx - 6.5, cy - 3.5)
      ..lineTo(cx + 1.0, cy - 12.0)
      ..lineTo(cx + 6.5, cy - 3.5)
      ..close();
    canvas.drawPath(hat, Paint()..color = ChristmasColors.cranberry);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, cy - 3.2), width: 13.5, height: 3.4),
        const Radius.circular(1.7),
      ),
      Paint()..color = ChristmasColors.snow,
    );
    canvas.drawCircle(Offset(cx - 5.8, cy - 9.2), 2.3, Paint()..color = ChristmasColors.snow);
  }

  void _paintScootyZoom(Canvas canvas, Size size, double t) {
    final w = size.width;
    final h = size.height;
    final bounce = math.sin(t * math.pi * 10) * 1.1;

    // Wheels
    final wheelPaint = Paint()..color = const Color(0xFF1F2937);
    final rimPaint = Paint()..color = ChristmasColors.snow;
    canvas.drawCircle(Offset(w * 0.24, h * 0.80), 6.2, wheelPaint);
    canvas.drawCircle(Offset(w * 0.24, h * 0.80), 2.4, rimPaint);
    canvas.drawCircle(Offset(w * 0.72, h * 0.80), 6.2, wheelPaint);
    canvas.drawCircle(Offset(w * 0.72, h * 0.80), 2.4, rimPaint);

    // Exhaust puffs
    for (var i = 0; i < 2; i++) {
      final px = w * 0.08 - i * 5.0;
      final py = h * 0.72 - ((t * 10 + i * 0.5) % 1.0) * 6.0;
      canvas.drawCircle(
        Offset(px, py),
        2.2 + i,
        Paint()..color = ChristmasColors.snow.withValues(alpha: 0.45),
      );
    }

    // Chassis + headlight glow
    final body = Path()
      ..moveTo(w * 0.20, h * 0.74 + bounce)
      ..lineTo(w * 0.56, h * 0.74 + bounce)
      ..lineTo(w * 0.66, h * 0.52 + bounce)
      ..lineTo(w * 0.75, h * 0.72 + bounce)
      ..lineTo(w * 0.64, h * 0.76 + bounce)
      ..close();
    canvas.drawPath(body, Paint()..color = ChristmasColors.cranberry);
    canvas.drawCircle(
      Offset(w * 0.71, h * 0.54 + bounce),
      4.5,
      Paint()..color = ChristmasColors.gold.withValues(alpha: 0.45),
    );

    // Festive crate
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.14, h * 0.48 + bounce, 16, 15),
        const Radius.circular(3),
      ),
      Paint()..color = ChristmasColors.forest,
    );
    canvas.drawRect(
      Rect.fromLTWH(w * 0.14 + 6, h * 0.48 + bounce, 4, 15),
      Paint()..color = ChristmasColors.gold,
    );

    // Santa torso & head
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.47, h * 0.56 + bounce), width: 14, height: 17),
      Paint()..color = ChristmasColors.cranberry,
    );
    _drawSantaHeadAndHat(canvas, w * 0.49, h * 0.34 + bounce);

    // Tossed gift hovering playfully
    final toss = (t > 0.30 && t < 0.85) ? ((t - 0.30) / 0.55) : 0.0;
    if (toss > 0) {
      final arcY = h * 0.30 - math.sin(toss * math.pi) * 11.0;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(w * 0.06, arcY, 8, 8),
          const Radius.circular(2),
        ),
        Paint()..color = ChristmasColors.gold,
      );
    }
  }

  void _paintChaiBreak(Canvas canvas, Size size, double t) {
    final w = size.width;
    final h = size.height;
    final bob = math.sin(t * math.pi * 2) * 1.4;

    // Santa body sitting cozily
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.38, h * 0.68), width: 22, height: 22),
      Paint()..color = ChristmasColors.cranberry,
    );
    _drawSantaHeadAndHat(canvas, w * 0.38, h * 0.38 + bob * 0.4, glasses: true);

    // Warm clay chai kulhad cup
    final cupX = w * 0.72;
    final cupY = h * 0.62 + bob;
    final cup = Path()
      ..moveTo(cupX - 7, cupY - 5)
      ..lineTo(cupX + 7, cupY - 5)
      ..lineTo(cupX + 5, cupY + 7)
      ..lineTo(cupX - 5, cupY + 7)
      ..close();
    canvas.drawPath(cup, Paint()..color = const Color(0xFFD97706));
    canvas.drawLine(
      Offset(cupX - 6, cupY - 5),
      Offset(cupX + 6, cupY - 5),
      Paint()
        ..color = ChristmasColors.gold
        ..strokeWidth = 1.8,
    );

    // Rising chai steam puffs
    for (var i = 0; i < 3; i++) {
      final sProg = (t + i * 0.33) % 1.0;
      final sx = cupX + math.sin(sProg * math.pi * 2) * 3.0;
      final sy = cupY - 8.0 - sProg * 14.0;
      canvas.drawCircle(
        Offset(sx, sy),
        2.0,
        Paint()..color = ChristmasColors.snow.withValues(alpha: (1 - sProg) * 0.65),
      );
    }
  }

  void _paintJuggle(Canvas canvas, Size size, double t) {
    final w = size.width;
    final h = size.height;

    // Santa body & cheerful arms
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.50, h * 0.72), width: 20, height: 20),
      Paint()..color = ChristmasColors.cranberry,
    );
    _drawSantaHeadAndHat(canvas, w * 0.50, h * 0.44);

    // 3 juggling gifts orbiting overhead in figure/arc
    const giftColors = [
      ChristmasColors.gold,
      ChristmasColors.forest,
      ChristmasColors.softRed,
    ];
    for (var i = 0; i < 3; i++) {
      final angle = t * math.pi * 2 + (i * math.pi * 2 / 3);
      final gx = w * 0.50 + math.cos(angle) * 20.0;
      final gy = h * 0.32 + math.sin(angle) * 9.0;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(gx, gy), width: 8, height: 8),
          const Radius.circular(2),
        ),
        Paint()..color = giftColors[i],
      );
    }
  }

  void _paintFuelCheck(Canvas canvas, Size size, double t) {
    final w = size.width;
    final h = size.height;
    final pulse = 0.7 + 0.3 * math.sin(t * math.pi * 2);

    // Cute mini petrol dispenser
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.14, h * 0.30, 16, 30),
        const Radius.circular(4),
      ),
      Paint()..color = ChristmasColors.forest,
    );
    canvas.drawRect(
      Rect.fromLTWH(w * 0.17, h * 0.35, 10, 8),
      Paint()..color = ChristmasColors.gold.withValues(alpha: pulse),
    );

    // Santa holding hose with gold star bubble
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.62, h * 0.70), width: 18, height: 20),
      Paint()..color = ChristmasColors.cranberry,
    );
    _drawSantaHeadAndHat(canvas, w * 0.62, h * 0.42, glasses: true);
    canvas.drawLine(
      Offset(w * 0.30, h * 0.52),
      Offset(w * 0.48, h * 0.66),
      Paint()
        ..color = ChristmasColors.pine
        ..strokeWidth = 2.0,
    );
  }

  void _paintGoalCheer(Canvas canvas, Size size, double t) {
    final w = size.width;
    final h = size.height;
    final hop = math.sin(t * math.pi * 4).abs() * 3.0;

    // Green coin sack next to Santa
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.72, h * 0.72), width: 18, height: 18),
      Paint()..color = ChristmasColors.forest,
    );
    canvas.drawCircle(
      Offset(w * 0.72, h * 0.52 - (t * 8) % 6),
      3.5,
      Paint()..color = ChristmasColors.gold,
    );

    // Hopping Santa cheering
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.40, h * 0.70 - hop), width: 18, height: 20),
      Paint()..color = ChristmasColors.cranberry,
    );
    _drawSantaHeadAndHat(canvas, w * 0.40, h * 0.42 - hop);
  }

  @override
  bool shouldRepaint(covariant _SantaScenePainter oldDelegate) =>
      oldDelegate.activity != activity || oldDelegate.progress != progress;
}
