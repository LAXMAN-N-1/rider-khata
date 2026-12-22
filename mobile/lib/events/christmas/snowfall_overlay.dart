import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Adaptive quality controller stepping particle count down (60 -> 30 -> 15 -> 0)
/// whenever average frame time exceeds 16 ms for at least 2 seconds.
class AdaptiveSnowQuality {
  static const List<int> tiers = <int>[60, 30, 15, 0];

  int _tierIndex = 0;
  DateTime? _overBudgetSince;

  int get particleCount => tiers[_tierIndex];

  /// Records a batch of frame durations in microseconds. Returns true if tier changed.
  bool recordFrameMicros(List<int> frameTotalMicros, {DateTime? now}) {
    if (frameTotalMicros.isEmpty || _tierIndex >= tiers.length - 1) {
      return false;
    }
    final avgMicros =
        frameTotalMicros.reduce((a, b) => a + b) / frameTotalMicros.length;
    final t = now ?? DateTime.now();

    if (avgMicros > 16000) {
      _overBudgetSince ??= t;
      if (t.difference(_overBudgetSince!) >= const Duration(seconds: 2)) {
        _tierIndex++;
        _overBudgetSince = null;
        return true;
      }
    } else {
      _overBudgetSince = null;
    }
    return false;
  }
}

class _SnowFlake {
  double x; // 0..1 normalized
  double y; // 0..1 normalized
  final double radius;
  final double speed; // vertical normalized/sec
  final double swayAmp;
  final double swayFreq;
  final double phase;
  final double opacity;
  final bool sparkle;

  _SnowFlake({
    required this.x,
    required this.y,
    required this.radius,
    required this.speed,
    required this.swayAmp,
    required this.swayFreq,
    required this.phase,
    required this.opacity,
    required this.sparkle,
  });
}

/// Low-overhead 3-layer snowfall overlay wrapped in [RepaintBoundary] & [IgnorePointer].
class SnowfallOverlay extends StatefulWidget {
  final Widget child;
  final bool enabled;
  final bool reduceMotion;

  const SnowfallOverlay({
    super.key,
    required this.child,
    this.enabled = true,
    this.reduceMotion = false,
  });

  @override
  State<SnowfallOverlay> createState() => _SnowfallOverlayState();
}

class _SnowfallOverlayState extends State<SnowfallOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final List<_SnowFlake> _flakes;
  final AdaptiveSnowQuality _quality = AdaptiveSnowQuality();
  AppLifecycleListener? _lifecycle;
  bool _appPaused = false;
  double _lastSeconds = 0;

  @override
  void initState() {
    super.initState();
    _flakes = _generateFlakes(60);
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 20),
    )..addListener(_onTick);

    _lifecycle = AppLifecycleListener(
      onPause: () {
        _appPaused = true;
        _syncTicker();
      },
      onInactive: () {
        _appPaused = true;
        _syncTicker();
      },
      onHide: () {
        _appPaused = true;
        _syncTicker();
      },
      onResume: () {
        _appPaused = false;
        _syncTicker();
      },
    );

    try {
      SchedulerBinding.instance.addTimingsCallback(_onFrameTimings);
    } catch (_) {
      // Safe no-op in environments without a live Scheduler timings hook.
    }

    _syncTicker();
  }

  List<_SnowFlake> _generateFlakes(int count) {
    final rng = math.Random(20261225);
    return List.generate(count, (i) {
      final layer = i % 3; // 0=far slow, 1=mid, 2=near soft
      final radius = switch (layer) {
        0 => 1.1 + rng.nextDouble() * 0.8,
        1 => 1.9 + rng.nextDouble() * 1.1,
        _ => 2.8 + rng.nextDouble() * 1.5,
      };
      final speed = switch (layer) {
        0 => 0.025 + rng.nextDouble() * 0.015,
        1 => 0.042 + rng.nextDouble() * 0.022,
        _ => 0.060 + rng.nextDouble() * 0.026,
      };
      final opacity = switch (layer) {
        0 => 0.24 + rng.nextDouble() * 0.14,
        1 => 0.34 + rng.nextDouble() * 0.16,
        _ => 0.40 + rng.nextDouble() * 0.18,
      };
      return _SnowFlake(
        x: rng.nextDouble(),
        y: rng.nextDouble(),
        radius: radius,
        speed: speed,
        swayAmp: 0.008 + rng.nextDouble() * 0.016,
        swayFreq: 0.8 + rng.nextDouble() * 1.2,
        phase: rng.nextDouble() * math.pi * 2,
        opacity: opacity,
        sparkle: i % 11 == 0,
      );
    });
  }

  void _onFrameTimings(List<FrameTiming> timings) {
    if (!mounted || !widget.enabled || widget.reduceMotion) return;
    final micros = timings.map((t) => t.totalSpan.inMicroseconds).toList();
    if (_quality.recordFrameMicros(micros) && mounted) {
      setState(() {});
      _syncTicker();
    }
  }

  void _onTick() {
    final nowSec = _controller.value * 20.0;
    var dt = nowSec - _lastSeconds;
    if (dt < 0) dt += 20.0;
    _lastSeconds = nowSec;
    if (dt > 0.2) dt = 0.016;

    final activeCount = _quality.particleCount;
    for (var i = 0; i < activeCount && i < _flakes.length; i++) {
      final f = _flakes[i];
      f.y = (f.y + f.speed * dt) % 1.04;
    }
  }

  void _syncTicker() {
    final shouldAnimate = widget.enabled &&
        !widget.reduceMotion &&
        !_appPaused &&
        _quality.particleCount > 0;
    if (shouldAnimate) {
      if (!_controller.isAnimating) {
        _controller.repeat();
      }
    } else {
      _controller.stop();
    }
  }

  @override
  void didUpdateWidget(covariant SnowfallOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enabled != widget.enabled ||
        oldWidget.reduceMotion != widget.reduceMotion) {
      _syncTicker();
    }
  }

  @override
  void dispose() {
    try {
      SchedulerBinding.instance.removeTimingsCallback(_onFrameTimings);
    } catch (_) {}
    _lifecycle?.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = (!widget.enabled || widget.reduceMotion)
        ? 0
        : _quality.particleCount;
    if (!widget.enabled || count == 0) {
      return widget.child;
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  return CustomPaint(
                    painter: _SnowPainter(
                      flakes: _flakes,
                      activeCount: count,
                      timeSec: _controller.value * 20.0,
                      isDark: isDark,
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SnowPainter extends CustomPainter {
  final List<_SnowFlake> flakes;
  final int activeCount;
  final double timeSec;
  final bool isDark;

  _SnowPainter({
    required this.flakes,
    required this.activeCount,
    required this.timeSec,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    final sparkPaint = Paint()..strokeCap = StrokeCap.round;

    for (var i = 0; i < activeCount && i < flakes.length; i++) {
      final f = flakes[i];
      final sway = math.sin(timeSec * f.swayFreq + f.phase) * f.swayAmp;
      final px = ((f.x + sway) % 1.0) * size.width;
      final py = (f.y - 0.02) * size.height;

      // Subtle cool snow tint on light cream vs crisp snow white on midnight
      final baseColor = isDark
          ? const Color(0xFFFFFFFF)
          : const Color(0xFF9AC5D8);
      final alpha = isDark ? f.opacity : (f.opacity * 0.65);

      paint.color = baseColor.withValues(alpha: alpha);
      canvas.drawCircle(Offset(px, py), f.radius, paint);

      if (f.sparkle) {
        final pulse = (math.sin(timeSec * 3.0 + f.phase) + 1) * 0.5;
        if (pulse > 0.55) {
          sparkPaint
            ..color = const Color(0xFFF2C14E).withValues(alpha: alpha * 0.9)
            ..strokeWidth = 1.0;
          final r = f.radius * 1.4;
          canvas.drawLine(Offset(px - r, py), Offset(px + r, py), sparkPaint);
          canvas.drawLine(Offset(px, py - r), Offset(px, py + r), sparkPaint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SnowPainter oldDelegate) =>
      oldDelegate.timeSec != timeSec ||
      oldDelegate.activeCount != activeCount ||
      oldDelegate.isDark != isDark;
}
