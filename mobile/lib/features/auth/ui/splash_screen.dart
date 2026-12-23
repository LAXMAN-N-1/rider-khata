import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rider_khata/design/appearance_controller.dart';
import 'package:rider_khata/design/design.dart';
import 'package:rider_khata/events/christmas/festive_splash_view.dart';
import 'package:rider_khata/events/event_theme.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';
import 'package:rider_khata/features/auth/ui/rider_launch_scene.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(authProvider.notifier).bootstrap());
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final activeEvent = ref.watch(effectiveStyleEventProvider);
    final authReady = auth.status != AuthStatus.loading && !auth.isWakingServer;

    if (activeEvent != null &&
        activeEvent.hasEffect(EventEffect.festiveSplash)) {
      final firstName =
          auth.user?.name.trim().split(RegExp(r'\s+')).firstOrNull;
      return FestiveSplashBody(
        event: activeEvent,
        firstName: firstName,
        error: auth.bootstrapError,
        isWakingServer: auth.isWakingServer,
        onRetry: () => ref.read(authProvider.notifier).bootstrap(),
        onFinishedOrSkipped: () {
          if (mounted) {
            ref.read(splashDoneProvider.notifier).state = true;
          }
        },
      );
    }

    return RiderLaunchScene(
      mascotRenderer: resolveMascotRenderer(activeEvent),
      isAuthReady: authReady,
      isWakingServer: auth.isWakingServer,
      error: auth.bootstrapError,
      onRetry: () => ref.read(authProvider.notifier).bootstrap(),
      onCompleted: () {
        if (mounted) {
          ref.read(splashDoneProvider.notifier).state = true;
        }
      },
    );
  }
}
