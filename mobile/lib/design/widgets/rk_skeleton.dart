import 'package:flutter/material.dart';

import 'package:rider_khata/design/app_theme_builder.dart';
import 'package:rider_khata/design/widgets/rk_card.dart';

/// Layout-matched shimmer placeholder box using Design System v2 surface tones.
class RkSkeletonBox extends StatefulWidget {
  final double width;
  final double height;
  final double? radius;

  const RkSkeletonBox({
    super.key,
    required this.width,
    required this.height,
    this.radius,
  });

  @override
  State<RkSkeletonBox> createState() => _RkSkeletonBoxState();
}

class _RkSkeletonBoxState extends State<RkSkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1300),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.disableAnimationsOf(context);
    final duration = context.rkMotion.resolve(
      const Duration(milliseconds: 1300),
      reduceMotion: reduce,
    );
    if (duration == Duration.zero) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rkColors;
    final r = context.rkRadii;
    final boxRadius = BorderRadius.circular(widget.radius ?? r.sm);

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final color = Color.lerp(
          c.surfaceRaised,
          c.outline,
          _controller.value * 0.55,
        )!;
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(color: color, borderRadius: boxRadius),
        );
      },
    );
  }
}

/// Complete layout-matched skeleton card for list/home/analytics loading states.
class RkSkeletonCard extends StatelessWidget {
  final bool includeChart;

  const RkSkeletonCard({super.key, this.includeChart = false});

  @override
  Widget build(BuildContext context) {
    return RkCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const RkSkeletonBox(width: 140, height: 14),
          const SizedBox(height: 10),
          const RkSkeletonBox(width: 200, height: 28),
          const SizedBox(height: 12),
          if (includeChart) ...[
            const RkSkeletonBox(width: double.infinity, height: 112),
            const SizedBox(height: 10),
          ],
          const RkSkeletonBox(width: double.infinity, height: 12),
        ],
      ),
    );
  }
}
