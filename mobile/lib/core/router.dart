import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:rider_khata/events/event_controller.dart';
import 'package:rider_khata/events/event_theme.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';
import 'package:rider_khata/features/auth/ui/login_screen.dart';
import 'package:rider_khata/features/auth/ui/register_screen.dart';
import 'package:rider_khata/features/auth/ui/splash_screen.dart';
import 'package:rider_khata/features/fuel/ui/fuel_screen.dart';
import 'package:rider_khata/features/home/ui/app_shell.dart';
import 'package:rider_khata/features/profile/ui/battery_guide_screen.dart';
import 'package:rider_khata/features/profile/ui/manage_categories_screen.dart';

class _RouterRefreshNotifier extends ChangeNotifier {
  _RouterRefreshNotifier(Ref ref) {
    ref.listen<AuthState>(authProvider, (_, _) => notifyListeners());
    ref.listen<bool>(splashDoneProvider, (_, _) => notifyListeners());
    ref.listen<EventTheme?>(activeEventProvider, (_, _) => notifyListeners());
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier(ref);

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final authState = ref.read(authProvider);
      final activeEvent = ref.read(activeEventProvider);
      final splashDone = ref.read(splashDoneProvider);
      final holdFestiveSplash =
          activeEvent?.hasEffect(EventEffect.festiveSplash) == true && !splashDone;
      final location = state.matchedLocation;

      if (authState.status == AuthStatus.loading || holdFestiveSplash) {
        return location == '/splash' ? null : '/splash';
      }

      if (authState.status == AuthStatus.unauthenticated) {
        if (location == '/login' || location == '/register') return null;
        return '/login';
      }

      if (authState.status == AuthStatus.authenticated) {
        if (location == '/splash' || location == '/login' || location == '/register') {
          return '/home';
        }
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/home',
        builder: (context, state) => const AppShell(),
      ),
      GoRoute(
        path: '/battery-guide',
        builder: (context, state) => const BatteryGuideScreen(),
      ),
      GoRoute(
        path: '/manage-categories',
        builder: (context, state) => const ManageCategoriesScreen(),
      ),
      GoRoute(
        path: '/fuel',
        builder: (context, state) => const FuelScreen(),
      ),
    ],
  );
});
