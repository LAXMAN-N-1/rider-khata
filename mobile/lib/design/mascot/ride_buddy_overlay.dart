import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/design/app_icons.dart';
import 'package:rider_khata/design/app_theme_builder.dart';
import 'package:rider_khata/design/appearance_controller.dart';
import 'package:rider_khata/design/mascot/mascot_renderer.dart';
import 'package:rider_khata/design/mascot/ride_buddy_controller.dart';
import 'package:rider_khata/events/christmas/festive_feedback.dart';

/// Evaluates position, tangent angle, ascent wheelie tilt, and pose along a
/// multi-stage CubicBezier flight path across the calm upper screen margins.
@immutable
class RideBuddyFrame {
  final Offset position;
  final double rotationRadians;
  final MascotPose pose;
  final double bubbleOpacity;
  final bool showExhaust;

  const RideBuddyFrame({
    required this.position,
    required this.rotationRadians,
    required this.pose,
    required this.bubbleOpacity,
    required this.showExhaust,
  });
}

/// Pure geometry evaluator kept public for deterministic unit & bounds tests.
class RideBuddyPathEvaluator {
  static const double mascotWidth = 92;
  static const double mascotHeight = 68;
  static const double bottomForbiddenZone = 110;

  /// Evaluates normalized progress [t] (`0.0..1.0`) inside [viewport].
  static RideBuddyFrame evaluate({
    required double t,
    required Size viewport,
    required double topPadding,
    bool celebrating = false,
  }) {
    final clampedT = t.clamp(0.0, 1.0);
    final minY = topPadding + 52.0;
    final maxAllowedBottomY = math.max(
      minY + mascotHeight + 12.0,
      viewport.height - bottomForbiddenZone - mascotHeight,
    );
    // Keep flight gracefully in the upper/mid-upper canvas clear of FABs & nav.
    final laneLowY = math.min(
      maxAllowedBottomY,
      math.max(minY + 46.0, viewport.height * 0.34),
    );
    final perchY = math.min(maxAllowedBottomY, minY + 12.0);
    final perchX = (viewport.width - mascotWidth - 20.0)
        .clamp(16.0, math.max(16.0, viewport.width - mascotWidth - 16.0))
        .toDouble();

    if (clampedT < 0.34) {
      // Phase 1: Ride in from left off-screen -> climb S-curve to upper-right perch.
      final u = clampedT / 0.34;
      final p0 = Offset(-mascotWidth - 8, laneLowY);
      final p1 = Offset(viewport.width * 0.25, laneLowY + 18);
      final p2 = Offset(perchX * 0.52, perchY - 12);
      final p3 = Offset(perchX, perchY);

      final pos = _cubicBezier(p0, p1, p2, p3, u);
      final tangent = _cubicBezierDerivative(p0, p1, p2, p3, u);
      final rawAngle = math.atan2(tangent.dy, math.max(1.0, tangent.dx));
      final ascentBoost = tangent.dy < -4 ? -0.06 : 0.0;
      final settleBlend = u > 0.80 ? (1.0 - (u - 0.80) / 0.20) : 1.0;

      return RideBuddyFrame(
        position: Offset(
          pos.dx,
          pos.dy.clamp(minY, maxAllowedBottomY).toDouble(),
        ),
        rotationRadians: ((rawAngle + ascentBoost) * settleBlend).clamp(
          -0.34,
          0.34,
        ),
        pose: u > 0.90 ? MascotPose.waving : MascotPose.riding,
        bubbleOpacity: u > 0.78 ? ((u - 0.78) / 0.22).clamp(0.0, 1.0) : 0.0,
        showExhaust: u < 0.88,
      );
    }

    if (clampedT <= 0.72) {
      // Phase 2: Pause cleanly on calm perch, wave with anchored speech bubble.
      final u = (clampedT - 0.34) / 0.38;
      final bubbleIn = (u / 0.14).clamp(0.0, 1.0);
      final bubbleOut = u > 0.86
          ? (1.0 - (u - 0.86) / 0.14).clamp(0.0, 1.0)
          : 1.0;
      return RideBuddyFrame(
        position: Offset(
          perchX,
          perchY.clamp(minY, maxAllowedBottomY).toDouble(),
        ),
        rotationRadians: 0.0,
        pose: celebrating ? MascotPose.celebrating : MascotPose.waving,
        bubbleOpacity: math.min(bubbleIn, bubbleOut),
        showExhaust: false,
      );
    }

    // Phase 3: Dip slightly and zoom smoothly off right edge.
    final u = (clampedT - 0.72) / 0.28;
    final p0 = Offset(perchX, perchY);
    final p1 = Offset(perchX + 36, perchY + 18);
    final p2 = Offset(viewport.width + 12, perchY - 8);
    final p3 = Offset(viewport.width + mascotWidth + 24, laneLowY * 0.82);

    final pos = _cubicBezier(p0, p1, p2, p3, u);
    final tangent = _cubicBezierDerivative(p0, p1, p2, p3, u);
    final rawAngle = math.atan2(tangent.dy, math.max(1.0, tangent.dx));

    return RideBuddyFrame(
      position: Offset(
        pos.dx,
        pos.dy.clamp(minY, maxAllowedBottomY).toDouble(),
      ),
      rotationRadians: rawAngle.clamp(-0.32, 0.32),
      pose: MascotPose.riding,
      bubbleOpacity: 0.0,
      showExhaust: true,
    );
  }

  static Offset _cubicBezier(
    Offset p0,
    Offset p1,
    Offset p2,
    Offset p3,
    double t,
  ) {
    final mt = 1.0 - t;
    final mt2 = mt * mt;
    final t2 = t * t;
    return p0 * (mt2 * mt) +
        p1 * (3 * mt2 * t) +
        p2 * (3 * mt * t2) +
        p3 * (t2 * t);
  }

  static Offset _cubicBezierDerivative(
    Offset p0,
    Offset p1,
    Offset p2,
    Offset p3,
    double t,
  ) {
    final mt = 1.0 - t;
    return (p1 - p0) * (3 * mt * mt) +
        (p2 - p1) * (6 * mt * t) +
        (p3 - p2) * (3 * t * t);
  }
}

/// Overlay rendering the passing scooter buddy + speech bubble without ever
/// blocking taps outside the bike hitbox.
class RideBuddyOverlay extends ConsumerStatefulWidget {
  final MascotRenderer? rendererOverride;
  final DateTime? nowOverride;
  final VoidCallback? onBuddyTapped;

  const RideBuddyOverlay({
    super.key,
    this.rendererOverride,
    this.nowOverride,
    this.onBuddyTapped,
  });

  @override
  ConsumerState<RideBuddyOverlay> createState() => _RideBuddyOverlayState();
}

class _RideBuddyOverlayState extends ConsumerState<RideBuddyOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _flightCtrl;
  int _activeVisitId = -1;
  bool _celebratingTap = false;
  Timer? _tapCelebrateTimer;

  @override
  void initState() {
    super.initState();
    final config = ref.read(rideBuddyConfigProvider);
    _flightCtrl =
        AnimationController(vsync: this, duration: config.tripDuration)
          ..addStatusListener((status) {
            if (status == AnimationStatus.completed && mounted) {
              ref.read(rideBuddyProvider.notifier).finishVisit();
            }
          });
  }

  void _syncVisit(RideBuddyState buddyState) {
    if (!buddyState.isActive) {
      if (_flightCtrl.isAnimating) {
        _flightCtrl.stop();
        _flightCtrl.reset();
      }
      return;
    }
    if (buddyState.visitId != _activeVisitId) {
      _activeVisitId = buddyState.visitId;
      _celebratingTap = false;
      _flightCtrl.duration = ref.read(rideBuddyConfigProvider).tripDuration;
      _flightCtrl.forward(from: 0.0);
    }
  }

  void _onTapBike() {
    final appearance = ref.read(appearanceProvider);
    if (appearance.hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
    if (appearance.soundsEnabled) {
      playGentleFestiveJingle(enabled: true);
    }
    ref.read(rideBuddyProvider.notifier).handleBuddyTap();
    widget.onBuddyTapped?.call();

    // Gently extend pause around the greeting perch when tapped.
    if (_flightCtrl.value > 0.56 && _flightCtrl.value < 0.72) {
      _flightCtrl.value = 0.50;
      _flightCtrl.forward();
    }
    setState(() => _celebratingTap = true);
    _tapCelebrateTimer?.cancel();
    _tapCelebrateTimer = Timer(const Duration(milliseconds: 700), () {
      if (mounted) setState(() => _celebratingTap = false);
    });
  }

  @override
  void dispose() {
    _tapCelebrateTimer?.cancel();
    _flightCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final buddyState = ref.watch(rideBuddyProvider);
    _syncVisit(buddyState);

    if (!buddyState.isActive) {
      return const SizedBox.shrink();
    }

    final activeEvent = ref.watch(effectiveStyleEventProvider);
    final renderer =
        widget.rendererOverride ?? resolveMascotRenderer(activeEvent);
    final topPad = MediaQuery.paddingOf(context).top;
    final utcNow = (widget.nowOverride ?? DateTime.now()).toUtc();
    final hourIst = utcNow.add(const Duration(hours: 5, minutes: 30)).hour;
    final headlightOn = hourIst >= 17 || hourIst < 6;

    return LayoutBuilder(
      builder: (context, constraints) {
        final viewport = Size(constraints.maxWidth, constraints.maxHeight);
        if (viewport.isEmpty) return const SizedBox.shrink();

        return AnimatedBuilder(
          animation: _flightCtrl,
          builder: (context, _) {
            final t = _flightCtrl.value;
            final frame = RideBuddyPathEvaluator.evaluate(
              t: t,
              viewport: viewport,
              topPadding: topPad,
              celebrating: _celebratingTap,
            );
            final mascotState = MascotState(
              pose: frame.pose,
              wheelPhase: t * math.pi * 16,
              bobOffset: math.sin(t * math.pi * 14) * 1.4,
              leanRadians: frame.rotationRadians,
              scarfFlutter: t * math.pi * 12,
              headlightOn: headlightOn,
              facingRight: true,
              showExhaust: frame.showExhaust,
            );

            final bubbleWidth = math.min(238.0, viewport.width - 48.0);
            final bubbleTop =
                frame.position.dy + RideBuddyPathEvaluator.mascotHeight + 6.0;
            final bubbleLeft =
                (frame.position.dx +
                        RideBuddyPathEvaluator.mascotWidth -
                        bubbleWidth)
                    .clamp(
                      16.0,
                      math.max(16.0, viewport.width - bubbleWidth - 16.0),
                    )
                    .toDouble();

            return Stack(
              fit: StackFit.expand,
              clipBehavior: Clip.none,
              children: [
                if (frame.bubbleOpacity > 0.02 && buddyState.message.isNotEmpty)
                  Positioned(
                    left: bubbleLeft,
                    top: bubbleTop,
                    width: bubbleWidth,
                    child: Opacity(
                      opacity: frame.bubbleOpacity,
                      child: _BuddySpeechBubble(
                        message: buddyState.message,
                        onDismiss: () =>
                            ref.read(rideBuddyProvider.notifier).finishVisit(),
                      ),
                    ),
                  ),
                Positioned(
                  left: frame.position.dx,
                  top: frame.position.dy,
                  width: RideBuddyPathEvaluator.mascotWidth,
                  height: RideBuddyPathEvaluator.mascotHeight,
                  child: Semantics(
                    button: true,
                    label: buddyState.message.isEmpty
                        ? AppStrings.buddyTapHint
                        : buddyState.message,
                    child: GestureDetector(
                      key: const ValueKey('ride_buddy_hitbox'),
                      behavior: HitTestBehavior.opaque,
                      onTap: _onTapBike,
                      child: renderer.build(
                        context,
                        state: mascotState,
                        size: const Size(
                          RideBuddyPathEvaluator.mascotWidth,
                          RideBuddyPathEvaluator.mascotHeight,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _BuddySpeechBubble extends StatelessWidget {
  final String message;
  final VoidCallback onDismiss;

  const _BuddySpeechBubble({required this.message, required this.onDismiss});

  @override
  Widget build(BuildContext context) {
    final c = context.rkColors;
    final t = context.rkType;
    final r = context.rkRadii;
    final shadows = context.rkShadows;

    return IgnorePointer(
      ignoring: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        decoration: BoxDecoration(
          color: c.surfaceRaised,
          borderRadius: r.mdRadius,
          border: Border.all(color: c.violet.withValues(alpha: 0.45)),
          boxShadow: shadows.card,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(AppIcons.bike, size: 16, color: c.violet),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: t.label.copyWith(color: c.textPrimary),
              ),
            ),
            Semantics(
              button: true,
              label: AppStrings.buddyDismissHint,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onDismiss,
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(AppIcons.close, size: 14, color: c.textMuted),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
