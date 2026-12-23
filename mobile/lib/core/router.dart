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
        pageBuilder: (context, state) => _authTransitionPage(
          context: context,
          state: state,
          child: const LoginScreen(),
        ),
      ),
      GoRoute(
        path: '/register',
        pageBuilder: (context, state) => _authTransitionPage(
          context: context,
          state: state,
          child: const RegisterScreen(),
          fromRight: true,
        ),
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

Page<void> _authTransitionPage({
  required BuildContext context,
  required GoRouterState state,
  required Widget child,
  bool fromRight = false,
}) {
  final reduceMotion = MediaQuery.disableAnimationsOf(context);
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration:
        reduceMotion ? Duration.zero : const Duration(milliseconds: 300),
    reverseTransitionDuration:
        reduceMotion ? Duration.zero : const Duration(milliseconds: 240),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (reduceMotion) return child;
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      final offset = Tween<Offset>(
        begin: Offset(fromRight ? 0.08 : -0.08, 0),
        end: Offset.zero,
      ).animate(curved);
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(position: offset, child: child),
      );
    },
  );
}
