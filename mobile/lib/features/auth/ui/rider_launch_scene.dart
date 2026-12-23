import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/core/widgets/brand_logo.dart';
import 'package:rider_khata/design/design.dart';

/// Layered vector Rider Ride-In launch scene with time-of-day sky, 3-layer
/// parallax skyline, moving road stripes, [MascotRenderer], tap-to-skip,
/// and calm cold-start server wakeup handling.
class RiderLaunchScene extends StatefulWidget {
  final MascotRenderer mascotRenderer;
  final bool isAuthReady;
  final bool isWakingServer;
  final String? error;
  final bool isQuickResume;
  final DateTime? localNowOverride;
  final Duration fullDuration;
  final Duration minReadyDuration;
  final Duration quickResumeDuration;
  final VoidCallback onRetry;
  final VoidCallback onCompleted;

  const RiderLaunchScene({
    super.key,
    required this.mascotRenderer,
    required this.isAuthReady,
    required this.isWakingServer,
    this.error,
    this.isQuickResume = false,
    this.localNowOverride,
    this.fullDuration = const Duration(milliseconds: 2400),
    this.minReadyDuration = const Duration(milliseconds: 1400),
    this.quickResumeDuration = const Duration(milliseconds: 800),
    required this.onRetry,
    required this.onCompleted,
  });

  @override
  State<RiderLaunchScene> createState() => _RiderLaunchSceneState();
}

class _RiderLaunchSceneState extends State<RiderLaunchScene>
    with TickerProviderStateMixin {
  late final AnimationController _rideInCtrl;
  late final AnimationController _cruiseLoopCtrl;
  Timer? _minReadyTimer;
  Timer? _maxLaunchTimer;
  bool _minTimeReached = false;
  bool _finished = false;
  bool _reduceMotion = false;
  late final LaunchTimeOfDay _timeSlot;

  @override
  void initState() {
    super.initState();
    _timeSlot = resolveLaunchTimeSlot(
      widget.localNowOverride ?? DateTime.now(),
    );
    final introDuration = widget.isQuickResume
        ? widget.quickResumeDuration
        : widget.fullDuration;

    _rideInCtrl = AnimationController(vsync: this, duration: introDuration);
    _cruiseLoopCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );

    _rideInCtrl.forward();
    _scheduleFinishTimers();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (widget.isWakingServer &&
        !_cruiseLoopCtrl.isAnimating &&
        !_reduceMotion) {
      _cruiseLoopCtrl.repeat();
    }
  }

  void _scheduleFinishTimers() {
    _minReadyTimer?.cancel();
    _maxLaunchTimer?.cancel();

    final minWait = widget.isQuickResume
        ? widget.quickResumeDuration
        : widget.minReadyDuration;

    _minReadyTimer = Timer(minWait, () {
      _minTimeReached = true;
      _maybeComplete();
    });

    _maxLaunchTimer = Timer(
      widget.isQuickResume ? widget.quickResumeDuration : widget.fullDuration,
      () {
        _minTimeReached = true;
        _maybeComplete();
      },
    );
  }

  @override
  void didUpdateWidget(covariant RiderLaunchScene oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isWakingServer && !_cruiseLoopCtrl.isAnimating) {
      if (!_reduceMotion) {
        _cruiseLoopCtrl.repeat();
      }
    } else if (!widget.isWakingServer && _cruiseLoopCtrl.isAnimating) {
      _cruiseLoopCtrl.stop();
    }

    if (widget.isAuthReady && _minTimeReached) {
      _maybeComplete(deferCallback: true);
    }
  }

  void _maybeComplete({bool deferCallback = false}) {
    if (_finished || !mounted) return;
    if (!widget.isAuthReady || widget.isWakingServer || widget.error != null) {
      return;
    }
    if (_minTimeReached) {
      _finish(deferCallback: deferCallback);
    }
  }

  void _handleTapSkip() {
    if (_finished || widget.error != null || widget.isWakingServer) return;
    if (widget.isAuthReady) {
      _finish();
    }
  }

  void _finish({bool deferCallback = false}) {
    if (_finished) return;
    _finished = true;
    _cruiseLoopCtrl.stop();
    _minReadyTimer?.cancel();
    _maxLaunchTimer?.cancel();
    if (deferCallback) {
      Future.microtask(() {
        if (mounted) widget.onCompleted();
      });
    } else {
      widget.onCompleted();
    }
  }

  @override
  void dispose() {
    _minReadyTimer?.cancel();
    _maxLaunchTimer?.cancel();
    _rideInCtrl.dispose();
    _cruiseLoopCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rkColors;
    final t = context.rkType;
    final r = context.rkRadii;
    final tier =
        Theme.of(context).extension<AppMotion>()?.tier ??
        AnimationTier.balanced;
    final reduce =
        MediaQuery.disableAnimationsOf(context) ||
        tier == AnimationTier.minimal;

    if (reduce) {
      _cruiseLoopCtrl.stop();
      if (widget.isAuthReady &&
          !widget.isWakingServer &&
          widget.error == null &&
          !_finished) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _finish());
      }
    }

    final skyPalette = _LaunchSkyPalette.resolve(c, _timeSlot);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _handleTapSkip,
      child: Scaffold(
        body: AnimatedBuilder(
          animation: Listenable.merge([_rideInCtrl, _cruiseLoopCtrl]),
          builder: (context, _) {
            final rawT = reduce ? 1.0 : _rideInCtrl.value;
            // Ride enters 0.0 -> 0.68, brakes to gentle wave 0.68 -> 1.0
            final enterFrac = widget.isWakingServer
                ? 0.52
                : Curves.easeOutCubic.transform((rawT / 0.72).clamp(0.0, 1.0));
            final brakingPhase = ((rawT - 0.62) / 0.16).clamp(0.0, 1.0);
            final arrived = !widget.isWakingServer && (reduce || rawT >= 0.72);
            final roadScroll = widget.isWakingServer
                ? _cruiseLoopCtrl.value
                : enterFrac * 2.0;

            final wheelSpin = widget.isWakingServer
                ? _cruiseLoopCtrl.value * 2 * math.pi * 2
                : enterFrac * 2 * math.pi * 3.5;

            final bob = reduce
                ? 0.0
                : math.sin(
                        (widget.isWakingServer ? _cruiseLoopCtrl.value : rawT) *
                            math.pi *
                            8,
                      ) *
                      (arrived ? 0.6 : 1.8);

            final lean = arrived
                ? 0.0
                : (widget.isWakingServer
                      ? 0.03
                      : (brakingPhase > 0 ? -0.05 * (1 - brakingPhase) : 0.06));

            final mascotState = MascotState(
              pose: arrived ? MascotPose.waving : MascotPose.riding,
              wheelPhase: wheelSpin,
              bobOffset: bob,
              leanRadians: lean,
              scarfFlutter:
                  rawT * math.pi * 6 + _cruiseLoopCtrl.value * math.pi * 4,
              headlightOn:
                  _timeSlot == LaunchTimeOfDay.night ||
                  _timeSlot == LaunchTimeOfDay.evening,
              facingRight: true,
              showExhaust: !arrived,
            );

            final titleOpacity = reduce
                ? 1.0
                : Curves.easeOut.transform(
                    ((rawT - 0.48) / 0.42).clamp(0.0, 1.0),
                  );

            return Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    skyPalette.skyTop,
                    skyPalette.skyMid,
                    skyPalette.skyBottom,
                  ],
                ),
              ),
              child: SafeArea(
                child: Column(
                  children: [
                    Expanded(
                      flex: 5,
                      child: Center(
                        child: Opacity(
                          opacity: titleOpacity,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Hero(
                                  tag: 'rk_brand_hero',
                                  child: Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: skyPalette.badgeScrim,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: c.flame.withValues(alpha: 0.45),
                                        width: 1.5,
                                      ),
                                    ),
                                    child: const RiderKhataLogo(
                                      size: 76,
                                      radius: 20,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  AppStrings.appName,
                                  textAlign: TextAlign.center,
                                  style: t.display.copyWith(
                                    fontSize: 32,
                                    color: skyPalette.textColor,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  AppStrings.tagline,
                                  textAlign: TextAlign.center,
                                  style: t.body.copyWith(
                                    color: skyPalette.mutedColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 4,
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final width = constraints.maxWidth;
                          final scooterWidth = 124.0;
                          final targetLeft = (width - scooterWidth) * 0.5;
                          final left = widget.isWakingServer
                              ? targetLeft
                              : (-scooterWidth +
                                    (targetLeft + scooterWidth) * enterFrac);

                          return Stack(
                            alignment: Alignment.bottomCenter,
                            children: [
                              Positioned.fill(
                                child: RepaintBoundary(
                                  child: CustomPaint(
                                    painter: _CityRoadPainter(
                                      timeSlot: _timeSlot,
                                      scrollProgress: roadScroll,
                                      skylineBack: skyPalette.skylineBack,
                                      skylineFront: skyPalette.skylineFront,
                                      windowColor: skyPalette.windowColor,
                                      roadColor: skyPalette.roadColor,
                                      stripeColor: skyPalette.stripeColor,
                                      orbColor: skyPalette.orbColor,
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                left: left,
                                bottom: 26,
                                child: widget.mascotRenderer.build(
                                  context,
                                  state: mascotState,
                                  size: const Size(124, 92),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (widget.error != null) ...[
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: c.surface,
                                borderRadius: r.mdRadius,
                                border: Border.all(color: c.destructive),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        AppIcons.alert,
                                        color: c.destructive,
                                        size: 18,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          widget.error!,
                                          style: t.body.copyWith(
                                            color: c.textPrimary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  RkButton(
                                    label: AppStrings.tryAgain,
                                    icon: AppIcons.refresh,
                                    compact: true,
                                    onPressed: widget.onRetry,
                                  ),
                                ],
                              ),
                            ),
                          ] else if (widget.isWakingServer) ...[
                            SizedBox(
                              width: 168,
                              child: ClipRRect(
                                borderRadius: r.pillRadius,
                                child: LinearProgressIndicator(
                                  minHeight: 5,
                                  backgroundColor: skyPalette.badgeScrim,
                                  color: c.aqua,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              AppStrings.wakingUpServer,
                              textAlign: TextAlign.center,
                              style: t.label.copyWith(
                                color: skyPalette.textColor,
                              ),
                            ),
                          ] else ...[
                            Text(
                              widget.isAuthReady
                                  ? AppStrings.tapAnywhereToContinue
                                  : AppStrings.checkingAccount,
                              textAlign: TextAlign.center,
                              style: t.caption.copyWith(
                                color: skyPalette.mutedColor,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _LaunchSkyPalette {
  final Color skyTop;
  final Color skyMid;
  final Color skyBottom;
  final Color skylineBack;
  final Color skylineFront;
  final Color windowColor;
  final Color roadColor;
  final Color stripeColor;
  final Color orbColor;
  final Color textColor;
  final Color mutedColor;
  final Color badgeScrim;

  const _LaunchSkyPalette({
    required this.skyTop,
    required this.skyMid,
    required this.skyBottom,
    required this.skylineBack,
    required this.skylineFront,
    required this.windowColor,
    required this.roadColor,
    required this.stripeColor,
    required this.orbColor,
    required this.textColor,
    required this.mutedColor,
    required this.badgeScrim,
  });

  factory _LaunchSkyPalette.resolve(AppColors c, LaunchTimeOfDay slot) {
    final isDark = c.brightness == Brightness.dark;
    switch (slot) {
      case LaunchTimeOfDay.morning:
        return _LaunchSkyPalette(
          skyTop: isDark
              ? Color.lerp(c.bg, c.violetSolid, 0.28)!
              : Color.lerp(c.bg, c.gold, 0.16)!,
          skyMid: isDark
              ? Color.lerp(c.surface, c.aqua, 0.12)!
              : Color.lerp(c.bg, c.aqua, 0.10)!,
          skyBottom: c.bg,
          skylineBack: Color.lerp(c.surfaceRaised, c.violet, 0.18)!,
          skylineFront: Color.lerp(c.surfaceRaised, c.flame, 0.10)!,
          windowColor: c.gold.withValues(alpha: 0.72),
          roadColor: isDark
              ? c.surface
              : Color.lerp(c.textPrimary, c.bg, 0.18)!,
          stripeColor: c.heroText.withValues(alpha: 0.7),
          orbColor: c.gold,
          textColor: c.textPrimary,
          mutedColor: c.textMuted,
          badgeScrim: c.surfaceRaised.withValues(alpha: 0.7),
        );
      case LaunchTimeOfDay.day:
        return _LaunchSkyPalette(
          skyTop: isDark
              ? Color.lerp(c.bg, c.violetSolid, 0.22)!
              : Color.lerp(c.bg, c.aqua, 0.12)!,
          skyMid: c.surfaceRaised,
          skyBottom: c.bg,
          skylineBack: c.outline.withValues(alpha: 0.7),
          skylineFront: c.surfaceRaised,
          windowColor: c.aqua.withValues(alpha: 0.45),
          roadColor: isDark
              ? c.surface
              : Color.lerp(c.textPrimary, c.bg, 0.16)!,
          stripeColor: c.heroText.withValues(alpha: 0.75),
          orbColor: c.flame,
          textColor: c.textPrimary,
          mutedColor: c.textMuted,
          badgeScrim: c.surfaceRaised.withValues(alpha: 0.7),
        );
      case LaunchTimeOfDay.evening:
        return _LaunchSkyPalette(
          skyTop: Color.lerp(c.heroStart, c.bg, 0.35)!,
          skyMid: Color.lerp(c.heroEnd, c.bg, 0.42)!,
          skyBottom: isDark ? c.bg : Color.lerp(c.heroEnd, c.bg, 0.28)!,
          skylineBack: Color.lerp(c.heroEnd, c.bg, 0.55)!,
          skylineFront: Color.lerp(c.bg, c.violetSolid, 0.32)!,
          windowColor: c.gold.withValues(alpha: 0.85),
          roadColor: Color.lerp(c.bg, c.violetSolid, 0.2)!,
          stripeColor: c.heroText.withValues(alpha: 0.72),
          orbColor: c.warning,
          textColor: c.heroText,
          mutedColor: c.heroText.withValues(alpha: 0.82),
          badgeScrim: c.heroScrim,
        );
      case LaunchTimeOfDay.night:
        return _LaunchSkyPalette(
          skyTop: c.bg,
          skyMid: Color.lerp(c.bg, c.heroEnd, 0.28)!,
          skyBottom: c.surface,
          skylineBack: c.surfaceRaised,
          skylineFront: c.surface,
          windowColor: c.gold.withValues(alpha: 0.90),
          roadColor: c.surfaceRaised,
          stripeColor: c.aqua.withValues(alpha: 0.65),
          orbColor: c.gold,
          textColor: isDark ? c.textPrimary : c.heroText,
          mutedColor: isDark ? c.textMuted : c.heroText.withValues(alpha: 0.82),
          badgeScrim: c.heroScrim,
        );
    }
  }
}

class _CityRoadPainter extends CustomPainter {
  final LaunchTimeOfDay timeSlot;
  final double scrollProgress;
  final Color skylineBack;
  final Color skylineFront;
  final Color windowColor;
  final Color roadColor;
  final Color stripeColor;
  final Color orbColor;

  const _CityRoadPainter({
    required this.timeSlot,
    required this.scrollProgress,
    required this.skylineBack,
    required this.skylineFront,
    required this.windowColor,
    required this.roadColor,
    required this.stripeColor,
    required this.orbColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final roadTop = size.height - 46;

    // Sun / dusk / crescent orb
    canvas.drawCircle(
      Offset(size.width * 0.80, size.height * 0.24),
      timeSlot == LaunchTimeOfDay.night ? 14 : 20,
      Paint()..color = orbColor.withValues(alpha: 0.28),
    );
    canvas.drawCircle(
      Offset(size.width * 0.80, size.height * 0.24),
      timeSlot == LaunchTimeOfDay.night ? 9 : 13,
      Paint()..color = orbColor.withValues(alpha: 0.88),
    );

    // Stars in night sky
    if (timeSlot == LaunchTimeOfDay.night) {
      final starPaint = Paint()..color = stripeColor.withValues(alpha: 0.65);
      for (final p in const [
        Offset(0.12, 0.14),
        Offset(0.28, 0.09),
        Offset(0.46, 0.18),
        Offset(0.62, 0.11),
      ]) {
        canvas.drawCircle(
          Offset(size.width * p.dx, size.height * p.dy),
          1.7,
          starPaint,
        );
      }
    }

    // Parallax layer 1 (distant buildings)
    _drawBuildings(
      canvas,
      size: size,
      roadTop: roadTop,
      parallaxOffset: (scrollProgress * 22) % 120,
      color: skylineBack,
      heights: const [66, 94, 58, 108, 76, 88],
      drawWindows: false,
    );

    // Parallax layer 2 (near buildings + glowing windows)
    _drawBuildings(
      canvas,
      size: size,
      roadTop: roadTop,
      parallaxOffset: (scrollProgress * 54) % 140,
      color: skylineFront,
      heights: const [48, 72, 42, 82, 56, 68],
      drawWindows:
          timeSlot == LaunchTimeOfDay.night ||
          timeSlot == LaunchTimeOfDay.evening,
    );

    // Road asphalt band
    canvas.drawRect(
      Rect.fromLTWH(0, roadTop, size.width, size.height - roadTop),
      Paint()..color = roadColor,
    );

    // Moving dashed lane stripes
    final stripePaint = Paint()
      ..color = stripeColor
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    const period = 44.0;
    final shift = (scrollProgress * 120) % period;
    for (double x = -period - shift; x < size.width + period; x += period) {
      canvas.drawLine(
        Offset(x, roadTop + 21),
        Offset(x + 20, roadTop + 21),
        stripePaint,
      );
    }
  }

  void _drawBuildings(
    Canvas canvas, {
    required Size size,
    required double roadTop,
    required double parallaxOffset,
    required Color color,
    required List<double> heights,
    required bool drawWindows,
  }) {
    final paint = Paint()..color = color;
    final winPaint = Paint()..color = windowColor;
    const blockW = 46.0;
    const gap = 8.0;
    const stride = blockW + gap;
    var i = 0;

    for (
      double x = -parallaxOffset - stride;
      x < size.width + stride;
      x += stride
    ) {
      final h = heights[i % heights.length];
      final rect = Rect.fromLTWH(x, roadTop - h, blockW, h);
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          rect,
          topLeft: const Radius.circular(4),
          topRight: const Radius.circular(4),
        ),
        paint,
      );
      if (drawWindows) {
        for (double wy = roadTop - h + 10; wy < roadTop - 14; wy += 14) {
          canvas.drawRect(Rect.fromLTWH(x + 9, wy, 7, 7), winPaint);
          canvas.drawRect(Rect.fromLTWH(x + 28, wy, 7, 7), winPaint);
        }
      }
      i++;
    }
  }

  @override
  bool shouldRepaint(covariant _CityRoadPainter old) =>
      old.scrollProgress != scrollProgress ||
      old.timeSlot != timeSlot ||
      old.skylineFront != skylineFront;
}
