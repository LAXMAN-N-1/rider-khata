import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rider_khata/core/router.dart';
import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/core/theme.dart';
import 'package:rider_khata/design/appearance_controller.dart';
import 'package:rider_khata/design/widgets/rk_circular_reveal.dart';
import 'package:rider_khata/events/christmas/snowfall_overlay.dart';
import 'package:rider_khata/events/event_controller.dart';
import 'package:rider_khata/events/event_theme.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: RiderKhataApp()));
}

class RiderKhataApp extends ConsumerWidget {
  const RiderKhataApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final legacyThemeMode = ref.watch(themeModeProvider);
    final appearance = ref.watch(appearanceProvider);
    final scheduledEvent = ref.watch(eventControllerProvider).scheduledEvent;
    final legacyActiveEvent = ref.watch(activeEventProvider);
    final activeEvent = scheduledEvent != null
        ? appearance.resolveActiveEvent(scheduledEvent)
        : legacyActiveEvent;
    final revealTrigger = ref.watch(styleCircularRevealProvider);
    final effectiveThemeMode = appearance.themeMode != ThemeMode.system
        ? appearance.themeMode
        : legacyThemeMode;

    return MaterialApp.router(
      title: AppStrings.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(
        event: activeEvent,
        highContrast: appearance.highContrast,
        animationTier: appearance.animationTier,
      ),
      darkTheme: AppTheme.dark(
        event: activeEvent,
        highContrast: appearance.highContrast,
        animationTier: appearance.animationTier,
      ),
      themeMode: effectiveThemeMode,
      routerConfig: router,
      builder: (context, child) {
        final reduceMotion = MediaQuery.disableAnimationsOf(context);
        final snowEnabled =
            activeEvent?.hasEffect(EventEffect.snowfall) == true;
        return RkCircularRevealHost(
          revealTrigger: revealTrigger,
          child: AnimatedTheme(
            data: Theme.of(context),
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 450),
            child: SnowfallOverlay(
              enabled: snowEnabled,
              reduceMotion: reduceMotion,
              child: child ?? const SizedBox.shrink(),
            ),
          ),
        );
      },
    );
  }
}
