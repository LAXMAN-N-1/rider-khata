import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:rider_khata/design/app_theme_builder.dart';
import 'package:rider_khata/events/christmas/christmas_theme.dart';
import 'package:rider_khata/events/event_theme.dart';

/// Semantic posture of the Rider Khata mascot across Splash and Ride Buddy.
enum MascotPose { idle, riding, waving, celebrating }

/// Ambient time-of-day lighting slot for Launch and Ride Buddy scenes.
enum LaunchTimeOfDay { morning, day, evening, night }

/// Maps local device hour into [LaunchTimeOfDay]:
/// Morning (05–11), Day (11–17), Evening (17–20), Night (20–05).
LaunchTimeOfDay resolveLaunchTimeSlot(DateTime localNow) {
  final h = localNow.hour;
  if (h >= 5 && h < 11) return LaunchTimeOfDay.morning;
  if (h >= 11 && h < 17) return LaunchTimeOfDay.day;
  if (h >= 17 && h < 20) return LaunchTimeOfDay.evening;
  return LaunchTimeOfDay.night;
}

/// Immutable frame state consumed by any [MascotRenderer] implementation.
class MascotState {
  final MascotPose pose;
  final double wheelPhase;
  final double bobOffset;
  final double leanRadians;
  final double scarfFlutter;
  final bool headlightOn;
  final bool facingRight;
  final bool showExhaust;

  const MascotState({
    this.pose = MascotPose.riding,
    this.wheelPhase = 0.0,
    this.bobOffset = 0.0,
    this.leanRadians = 0.0,
    this.scarfFlutter = 0.0,
    this.headlightOn = false,
    this.facingRight = true,
    this.showExhaust = true,
  });
}

/// Render abstraction so today's layered `CustomPainter` vector artwork can be
/// swapped cleanly for Rive or Lottie assets later without touching screens.
abstract class MascotRenderer {
  String get id;

  Widget build(
    BuildContext context, {
    required MascotState state,
    Size size = const Size(124, 92),
  });
}

/// Resolves the active [MascotRenderer] from the current Style (`Event` vs `Regular`).
MascotRenderer resolveMascotRenderer(EventTheme? activeEvent) {
  if (activeEvent != null && activeEvent.id.startsWith('christmas')) {
    return const FestiveSantaMascotRenderer();
  }
  return const VectorScooterMascotRenderer();
}

/// Original neutral delivery-scooter vector mascot using Design System v2
/// Flame, Violet, and Aqua tokens (zero competitor brand colors or logos).
class VectorScooterMascotRenderer implements MascotRenderer {
  const VectorScooterMascotRenderer();

  @override
  String get id => 'vector_scooter_v2';

  @override
  Widget build(
    BuildContext context, {
    required MascotState state,
    Size size = const Size(124, 92),
  }) {
    final c = context.rkColors;
    return RepaintBoundary(
      key: const ValueKey('mascot_regular_scooter'),
      child: CustomPaint(
        size: size,
        painter: _VectorScooterPainter(
          state: state,
          flame: c.flame,
          violet: c.violet,
          aqua: c.aqua,
          gold: c.gold,
          bodyInk: c.textPrimary,
          surface: c.surface,
        ),
      ),
    );
  }
}

/// Holiday skin reusing the exact [MascotRenderer] interface during active
/// Christmas event windows.
class FestiveSantaMascotRenderer implements MascotRenderer {
  const FestiveSantaMascotRenderer();

  @override
  String get id => 'festive_santa_v2';

  @override
  Widget build(
    BuildContext context, {
    required MascotState state,
    Size size = const Size(124, 92),
  }) {
    return RepaintBoundary(
      key: const ValueKey('mascot_santa_scooter'),
      child: CustomPaint(
        size: size,
        painter: _VectorScooterPainter(
          state: state,
          flame: ChristmasColors.cranberry,
          violet: ChristmasColors.forest,
          aqua: ChristmasColors.gold,
          gold: ChristmasColors.gold,
          bodyInk: ChristmasColors.snow,
          surface: ChristmasColors.pine,
          festiveHat: true,
        ),
      ),
    );
  }
}

class _VectorScooterPainter extends CustomPainter {
  final MascotState state;
  final Color flame;
  final Color violet;
  final Color aqua;
  final Color gold;
  final Color bodyInk;
  final Color surface;
  final bool festiveHat;

  const _VectorScooterPainter({
    required this.state,
    required this.flame,
    required this.violet,
    required this.aqua,
    required this.gold,
    required this.bodyInk,
    required this.surface,
    this.festiveHat = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 124.0;
    final sy = size.height / 92.0;

    canvas.save();
    if (!state.facingRight) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    canvas.scale(sx, sy);

    final wheelLeft = const Offset(34, 72);
    final wheelRight = const Offset(92, 72);
    const wheelR = 13.5;

    // Ground shadow
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(63, 86), width: 78, height: 7),
      Paint()..color = bodyInk.withValues(alpha: 0.14),
    );

    // Soft exhaust puffs while riding
    if (state.showExhaust && state.pose == MascotPose.riding) {
      final puffPhase = (state.wheelPhase % (2 * math.pi)) / (2 * math.pi);
      for (var i = 0; i < 2; i++) {
        final t = (puffPhase + i * 0.45) % 1.0;
        final puffPaint = Paint()
          ..color = bodyInk.withValues(alpha: (1 - t) * 0.24);
        canvas.drawCircle(
          Offset(14 - t * 14, 65 - t * 7),
          3.2 + t * 3.0,
          puffPaint,
        );
      }
    }

    canvas.save();
    canvas.translate(0, state.bobOffset);
    if (state.leanRadians != 0) {
      canvas.translate(62, 72);
      canvas.rotate(state.leanRadians);
      canvas.translate(-62, -72);
    }

    // Warm headlight beam when evening/night
    if (state.headlightOn) {
      final beamPath = Path()
        ..moveTo(98, 46)
        ..lineTo(156, 30)
        ..lineTo(156, 78)
        ..close();
      canvas.drawPath(
        beamPath,
        Paint()
          ..shader = LinearGradient(
            colors: [gold.withValues(alpha: 0.42), gold.withValues(alpha: 0.0)],
          ).createShader(const Rect.fromLTWH(98, 30, 58, 48)),
      );
    }

    // Tires & rotating spokes
    for (final center in [wheelLeft, wheelRight]) {
      canvas.drawCircle(
        center,
        wheelR,
        Paint()..color = bodyInk.withValues(alpha: 0.88),
      );
      canvas.drawCircle(center, 7.6, Paint()..color = surface);
      canvas.drawCircle(
        center,
        7.6,
        Paint()
          ..color = violet
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
      final spokePaint = Paint()
        ..color = aqua
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round;
      for (var s = 0; s < 3; s++) {
        final angle = state.wheelPhase + (s * math.pi / 3);
        final dx = math.cos(angle) * 6.4;
        final dy = math.sin(angle) * 6.4;
        canvas.drawLine(
          center - Offset(dx, dy),
          center + Offset(dx, dy),
          spokePaint,
        );
      }
      canvas.drawCircle(center, 2.3, Paint()..color = flame);
    }

    // Rear neutral parcel box (original Violet + Aqua badge trim)
    final boxRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(16, 34, 27, 23),
      const Radius.circular(5),
    );
    canvas.drawRRect(boxRect, Paint()..color = violet);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(20, 41, 19, 4),
        const Radius.circular(2),
      ),
      Paint()..color = aqua,
    );

    // Scooter chassis & mudguards (Flame hero trim)
    final bodyPath = Path()
      ..moveTo(22, 62)
      ..quadraticBezierTo(34, 52, 50, 58)
      ..lineTo(74, 58)
      ..quadraticBezierTo(88, 36, 98, 42)
      ..lineTo(100, 58)
      ..quadraticBezierTo(90, 68, 72, 68)
      ..lineTo(28, 68)
      ..close();
    canvas.drawPath(bodyPath, Paint()..color = flame);

    // Handlebar stem & headlight
    canvas.drawLine(
      const Offset(84, 34),
      const Offset(91, 52),
      Paint()
        ..color = bodyInk.withValues(alpha: 0.78)
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      const Offset(80, 34),
      const Offset(90, 34),
      Paint()
        ..color = bodyInk
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      const Offset(98, 46),
      4.0,
      Paint()..color = state.headlightOn ? gold : aqua,
    );

    // Rider legs & torso
    canvas.drawPath(
      Path()
        ..moveTo(52, 46)
        ..lineTo(66, 56)
        ..lineTo(64, 65),
      Paint()
        ..color = violet
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    // Rider jacket (Aqua/Flame high-visibility stripe)
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(47, 25, 19, 23),
        const Radius.circular(8),
      ),
      Paint()..color = flame,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(49, 34, 15, 4),
        const Radius.circular(2),
      ),
      Paint()..color = aqua,
    );

    // Fluttering scarf tail
    final scarfEndY = 30.0 + math.sin(state.scarfFlutter) * 3.5;
    final scarfPath = Path()
      ..moveTo(50, 27)
      ..quadraticBezierTo(
        40,
        26 + math.cos(state.scarfFlutter) * 2,
        31,
        scarfEndY,
      );
    canvas.drawPath(
      scarfPath,
      Paint()
        ..color = gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );

    // Rider arm: gripping handlebar OR friendly raised wave when braked!
    final armPaint = Paint()
      ..color = bodyInk.withValues(alpha: 0.9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.2
      ..strokeCap = StrokeCap.round;
    if (state.pose == MascotPose.waving ||
        state.pose == MascotPose.celebrating) {
      final waveTip = Offset(78, 12 + math.sin(state.scarfFlutter) * 2.5);
      canvas.drawPath(
        Path()
          ..moveTo(62, 29)
          ..quadraticBezierTo(72, 24, waveTip.dx, waveTip.dy),
        armPaint,
      );
      canvas.drawCircle(waveTip, 3.0, Paint()..color = gold);
    } else {
      canvas.drawLine(const Offset(62, 30), const Offset(82, 34), armPaint);
    }

    // Helmet & visor (or Santa hat trim when Event active)
    const headCenter = Offset(59, 17);
    canvas.drawCircle(headCenter, 9.2, Paint()..color = violet);
    canvas.drawArc(
      Rect.fromCircle(center: headCenter, radius: 7.4),
      -0.35,
      1.1,
      false,
      Paint()
        ..color = aqua
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0
        ..strokeCap = StrokeCap.round,
    );
    if (festiveHat) {
      final hatPath = Path()
        ..moveTo(50, 14)
        ..quadraticBezierTo(58, 1, 68, 14)
        ..close();
      canvas.drawPath(hatPath, Paint()..color = ChristmasColors.cranberry);
      canvas.drawCircle(
        const Offset(54, 6),
        2.6,
        Paint()..color = ChristmasColors.snow,
      );
    }

    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _VectorScooterPainter old) =>
      old.state.pose != state.pose ||
      old.state.wheelPhase != state.wheelPhase ||
      old.state.bobOffset != state.bobOffset ||
      old.state.leanRadians != state.leanRadians ||
      old.state.scarfFlutter != state.scarfFlutter ||
      old.state.headlightOn != state.headlightOn ||
      old.state.facingRight != state.facingRight ||
      old.flame != flame ||
      old.violet != violet;
}
