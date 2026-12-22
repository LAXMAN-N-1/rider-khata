import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/core/theme.dart';
import 'package:rider_khata/core/widgets/brand_logo.dart';
import 'package:rider_khata/events/christmas/festive_splash_view.dart';
import 'package:rider_khata/events/event_controller.dart';
import 'package:rider_khata/events/event_theme.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _introController;
  late final Animation<double> _logoScale;
  late final Animation<double> _logoFade;
  late final Animation<Offset> _textSlide;
  late final Animation<double> _textFade;

  @override
  void initState() {
    super.initState();
    _introController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _logoScale = CurvedAnimation(
      parent: _introController,
      curve: const Interval(0.0, 0.72, curve: Curves.easeOutBack),
    ).drive(Tween<double>(begin: 0.72, end: 1.0));
    _logoFade = CurvedAnimation(
      parent: _introController,
      curve: const Interval(0.0, 0.55, curve: Curves.easeOut),
    );
    _textSlide = CurvedAnimation(
      parent: _introController,
      curve: const Interval(0.25, 1.0, curve: Curves.easeOutCubic),
    ).drive(Tween<Offset>(begin: const Offset(0, 0.28), end: Offset.zero));
    _textFade = CurvedAnimation(
      parent: _introController,
      curve: const Interval(0.30, 1.0, curve: Curves.easeOut),
    );

    _introController.forward();
    Future.microtask(() => ref.read(authProvider.notifier).bootstrap());
  }

  @override
  void dispose() {
    _introController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final activeEvent = ref.watch(activeEventProvider);
    if (activeEvent != null && activeEvent.hasEffect(EventEffect.festiveSplash)) {
      final firstName = auth.user?.name.trim().split(RegExp(r'\s+')).firstOrNull;
      return FestiveSplashBody(
        event: activeEvent,
        firstName: firstName,
        error: auth.bootstrapError,
        onRetry: () => ref.read(authProvider.notifier).bootstrap(),
        onFinishedOrSkipped: () {
          if (mounted) {
            ref.read(splashDoneProvider.notifier).state = true;
          }
        },
      );
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gradientTop = isDark
        ? const Color(0xFF232738)
        : const Color(0xFFFFF1ED);
    final gradientBottom = Theme.of(context).scaffoldBackgroundColor;

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [gradientTop, gradientBottom],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FadeTransition(
                    opacity: _logoFade,
                    child: ScaleTransition(
                      scale: _logoScale,
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.primaryRed.withValues(
                            alpha: isDark ? 0.16 : 0.12,
                          ),
                        ),
                        child: const RiderKhataLogo(size: 92, radius: 24),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  FadeTransition(
                    opacity: _textFade,
                    child: SlideTransition(
                      position: _textSlide,
                      child: Column(
                        children: [
                          Text(
                            AppStrings.appName,
                            style: Theme.of(context)
                                .textTheme
                                .headlineSmall
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            AppStrings.tagline,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  color: isDark
                                      ? AppColors.darkMuted
                                      : AppColors.lightMuted,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  if (auth.bootstrapError != null) ...[
                    Text(
                      auth.bootstrapError!,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () => ref.read(authProvider.notifier).bootstrap(),
                      icon: const Icon(Icons.refresh_outlined),
                      label: const Text(AppStrings.retry),
                    ),
                  ] else ...[
                    SizedBox(
                      width: 140,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: const LinearProgressIndicator(
                          minHeight: 5,
                          color: AppColors.primaryRed,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      AppStrings.checkingAccount,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
