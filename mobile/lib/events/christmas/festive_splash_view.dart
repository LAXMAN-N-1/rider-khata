import 'dart:async';

import 'package:flutter/material.dart';

import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/events/christmas/christmas_theme.dart';
import 'package:rider_khata/events/christmas/festive_widgets.dart';
import 'package:rider_khata/events/christmas/snowfall_overlay.dart';
import 'package:rider_khata/events/event_theme.dart';

/// 2.5-second tap-to-skip festive splash scene shown during the Christmas event.
class FestiveSplashBody extends StatefulWidget {
  final EventTheme event;
  final String? firstName;
  final String? error;
  final bool isWakingServer;
  final VoidCallback onRetry;
  final VoidCallback onFinishedOrSkipped;

  const FestiveSplashBody({
    super.key,
    required this.event,
    this.firstName,
    this.error,
    this.isWakingServer = false,
    required this.onRetry,
    required this.onFinishedOrSkipped,
  });

  @override
  State<FestiveSplashBody> createState() => _FestiveSplashBodyState();
}

class _FestiveSplashBodyState extends State<FestiveSplashBody>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  Timer? _autoHoldTimer;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..forward();

    _autoHoldTimer = Timer(const Duration(milliseconds: 2500), _finish);
  }

  void _finish() {
    if (_completed) return;
    _completed = true;
    widget.onFinishedOrSkipped();
  }

  @override
  void dispose() {
    _autoHoldTimer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final riderLabel = (widget.firstName != null && widget.firstName!.trim().isNotEmpty)
        ? widget.firstName!.trim()
        : 'Rider';

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _finish,
      child: Scaffold(
        body: SnowfallOverlay(
          enabled: !reduceMotion,
          reduceMotion: reduceMotion,
          child: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFF07111F),
                  ChristmasColors.midnight,
                  Color(0xFF102A2E),
                ],
              ),
            ),
            child: SafeArea(
              child: Stack(
                children: [
                  // Twinkling Star of Bethlehem
                  Positioned(
                    top: 38,
                    right: 44,
                    child: AnimatedBuilder(
                      animation: _ctrl,
                      builder: (context, _) {
                        final pulse = reduceMotion
                            ? 1.0
                            : 0.88 + 0.16 * (1 - (_ctrl.value - 0.5).abs() * 2);
                        return CustomPaint(
                          size: const Size(52, 52),
                          painter: BethlehemStarPainter(
                            color: ChristmasColors.gold,
                            glowScale: pulse,
                          ),
                        );
                      },
                    ),
                  ),
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ScaleTransition(
                            scale: reduceMotion
                                ? const AlwaysStoppedAnimation(1.0)
                                : CurvedAnimation(
                                    parent: _ctrl,
                                    curve: const Interval(
                                      0.0,
                                      0.45,
                                      curve: Curves.easeOutBack,
                                    ),
                                  ),
                            child: const SantaHatLogo(size: 96, radius: 24),
                          ),
                          const SizedBox(height: 22),
                          FadeTransition(
                            opacity: reduceMotion
                                ? const AlwaysStoppedAnimation(1.0)
                                : CurvedAnimation(
                                    parent: _ctrl,
                                    curve: const Interval(0.32, 0.72, curve: Curves.easeOut),
                                  ),
                            child: Column(
                              children: [
                                Text(
                                  '${widget.event.greetingTitle}, $riderLabel',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: widget.event.displayFontFamily,
                                    fontSize: 32,
                                    fontWeight: FontWeight.w700,
                                    color: ChristmasColors.gold,
                                    height: 1.15,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  AppStrings.appName,
                                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                        color: ChristmasColors.snow,
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 24),
                          if (widget.error != null) ...[
                            Text(
                              widget.error!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: ChristmasColors.softRed),
                            ),
                            const SizedBox(height: 12),
                            FilledButton(
                              onPressed: widget.onRetry,
                              child: const Text(AppStrings.retry),
                            ),
                          ] else if (widget.isWakingServer) ...[
                            const SizedBox(
                              width: 150,
                              child: LinearProgressIndicator(
                                minHeight: 4,
                                color: ChristmasColors.gold,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              AppStrings.wakingUpServer,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: ChristmasColors.snow.withValues(alpha: 0.9),
                              ),
                            ),
                          ] else
                            Text(
                              AppStrings.tapAnywhereToContinue,
                              style: TextStyle(
                                fontSize: 12,
                                color: ChristmasColors.snow.withValues(alpha: 0.65),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
