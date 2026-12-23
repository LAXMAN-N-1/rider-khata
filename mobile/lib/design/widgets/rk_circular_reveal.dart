import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Clips [child] inside a smoothly expanding circle from [centerOffset] for
/// the 500ms `Profile > Appearance` style transition. Falls back cleanly to a
/// full rect when [progress] >= 1.0 or animation is disabled.
class RkCircularRevealClipper extends CustomClipper<Path> {
  final double progress;
  final Offset centerOffset;

  const RkCircularRevealClipper({
    required this.progress,
    required this.centerOffset,
  });

  @override
  Path getClip(Size size) {
    final p = progress.clamp(0.0, 1.0);
    if (p >= 0.999) {
      return Path()..addRect(Offset.zero & size);
    }
    final distances = [
      (centerOffset - Offset.zero).distance,
      (centerOffset - Offset(size.width, 0)).distance,
      (centerOffset - Offset(0, size.height)).distance,
      (centerOffset - Offset(size.width, size.height)).distance,
    ];
    final maxRadius = distances.reduce(math.max);
    return Path()
      ..addOval(Rect.fromCircle(center: centerOffset, radius: maxRadius * p));
  }

  @override
  bool shouldReclip(covariant RkCircularRevealClipper oldClipper) {
    return oldClipper.progress != progress ||
        oldClipper.centerOffset != centerOffset;
  }
}

/// Overlay runner that performs a circular reveal burst when switching styles.
class RkCircularRevealHost extends StatefulWidget {
  final Widget child;
  final ValueNotifier<Offset?> revealTrigger;
  final Color? ringColor;
  final Duration duration;

  const RkCircularRevealHost({
    super.key,
    required this.child,
    required this.revealTrigger,
    this.ringColor,
    this.duration = const Duration(milliseconds: 500),
  });

  @override
  State<RkCircularRevealHost> createState() => _RkCircularRevealHostState();
}

class _RkCircularRevealHostState extends State<RkCircularRevealHost>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Offset? _origin;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    widget.revealTrigger.addListener(_onReveal);
  }

  @override
  void didUpdateWidget(covariant RkCircularRevealHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.revealTrigger != widget.revealTrigger) {
      oldWidget.revealTrigger.removeListener(_onReveal);
      widget.revealTrigger.addListener(_onReveal);
    }
  }

  void _onReveal() {
    final origin = widget.revealTrigger.value;
    if (origin == null || !mounted) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      return;
    }
    setState(() => _origin = origin);
    _controller.forward(from: 0.0);
  }

  @override
  void dispose() {
    widget.revealTrigger.removeListener(_onReveal);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        if (_origin == null || !_controller.isAnimating) {
          return child!;
        }
        final curved = Curves.easeOutCubic.transform(_controller.value);
        return ClipPath(
          clipper: RkCircularRevealClipper(
            progress: curved,
            centerOffset: _origin!,
          ),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}
