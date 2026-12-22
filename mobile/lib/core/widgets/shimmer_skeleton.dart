import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rider_khata/events/event_controller.dart';

/// Soft pulsing skeleton block used in loading states across Rider Khata.
class ShimmerSkeleton extends ConsumerStatefulWidget {
  final Widget child;

  const ShimmerSkeleton({super.key, required this.child});

  @override
  ConsumerState<ShimmerSkeleton> createState() => _ShimmerSkeletonState();
}

class _ShimmerSkeletonState extends ConsumerState<ShimmerSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1250),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeEvent = ref.watch(activeEventProvider);
    final palette = activeEvent?.paletteFor(Theme.of(context).brightness);
    final baseColor = palette?.shimmerBase ??
        (isDark ? const Color(0xFF2B3040) : const Color(0xFFEDE8E3));
    final highlightColor = palette?.shimmerHighlight ??
        (isDark ? const Color(0xFF394055) : const Color(0xFFFAF7F4));

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final slide = (_controller.value * 2) - 0.5;
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            return LinearGradient(
              begin: Alignment(slide - 0.6, -0.2),
              end: Alignment(slide + 0.6, 0.2),
              colors: [baseColor, highlightColor, baseColor],
              stops: const [0.1, 0.5, 0.9],
            ).createShader(bounds);
          },
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

class SkeletonBar extends StatelessWidget {
  final double width;
  final double height;
  final double radius;

  const SkeletonBar({
    super.key,
    required this.width,
    required this.height,
    this.radius = 8,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2B3040) : const Color(0xFFEDE8E3),
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

class HomeSkeletonView extends StatelessWidget {
  const HomeSkeletonView({super.key});

  @override
  Widget build(BuildContext context) {
    return ShimmerSkeleton(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        physics: const NeverScrollableScrollPhysics(),
        children: [
          // Goal card skeleton
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const SkeletonBar(width: 84, height: 84, radius: 42),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        SkeletonBar(width: 96, height: 14),
                        SizedBox(height: 10),
                        SkeletonBar(width: 150, height: 22),
                        SizedBox(height: 8),
                        SkeletonBar(width: 110, height: 14),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Net profit card skeleton
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBar(width: 120, height: 14),
                  SizedBox(height: 10),
                  SkeletonBar(width: 170, height: 28),
                  SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      SkeletonBar(width: 84, height: 16),
                      SkeletonBar(width: 84, height: 16),
                      SkeletonBar(width: 72, height: 16),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Quick adds skeleton
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBar(width: 90, height: 16),
                  SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      SkeletonBar(width: 96, height: 36, radius: 18),
                      SkeletonBar(width: 108, height: 36, radius: 18),
                      SkeletonBar(width: 88, height: 36, radius: 18),
                      SkeletonBar(width: 100, height: 36, radius: 18),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Recent items skeleton
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBar(width: 130, height: 16),
                  SizedBox(height: 12),
                  SkeletonBar(width: double.infinity, height: 42, radius: 12),
                  SizedBox(height: 8),
                  SkeletonBar(width: double.infinity, height: 42, radius: 12),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class AnalyticsCardSkeleton extends StatelessWidget {
  final double chartHeight;

  const AnalyticsCardSkeleton({super.key, this.chartHeight = 148});

  @override
  Widget build(BuildContext context) {
    return ShimmerSkeleton(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SkeletonBar(width: 120, height: 14),
              const SizedBox(height: 10),
              const SkeletonBar(width: 150, height: 24),
              const SizedBox(height: 16),
              SkeletonBar(width: double.infinity, height: chartHeight, radius: 12),
            ],
          ),
        ),
      ),
    );
  }
}

class ListSkeletonView extends StatelessWidget {
  final int count;
  final bool scrollable;

  const ListSkeletonView({
    super.key,
    this.count = 4,
    this.scrollable = false,
  });

  @override
  Widget build(BuildContext context) {
    return ShimmerSkeleton(
      child: ListView.separated(
        shrinkWrap: !scrollable,
        physics: scrollable
            ? const AlwaysScrollableScrollPhysics()
            : const NeverScrollableScrollPhysics(),
        padding: scrollable
            ? const EdgeInsets.fromLTRB(16, 12, 16, 96)
            : EdgeInsets.zero,
        itemCount: count,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, _) => const Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    SkeletonBar(width: 128, height: 16),
                    SkeletonBar(width: 72, height: 16),
                  ],
                ),
                SizedBox(height: 10),
                SkeletonBar(width: 180, height: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
