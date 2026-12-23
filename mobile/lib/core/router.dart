import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:rider_khata/design/appearance_controller.dart';
import 'package:rider_khata/design/mascot/ride_buddy_controller.dart';
import 'package:rider_khata/design/appearance_screen.dart';
import 'package:rider_khata/events/event_theme.dart';
import 'package:rider_khata/features/achievements/ui/achievements_screen.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';
import 'package:rider_khata/features/auth/ui/login_screen.dart';
import 'package:rider_khata/features/auth/ui/onboarding_screen.dart';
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
    ref.listen<EventTheme?>(effectiveStyleEventProvider, (_, _) => notifyListeners());
  }
}

/// Tracks modal sheets, dialogs, and pushed sub-routes so [RideBuddyOverlay]
/// suppresses itself cleanly whenever another surface covers the main tabs.
class RideBuddyRouteObserver extends NavigatorObserver {
  final Ref _ref;
  RideBuddyRouteObserver(this._ref);

  bool _isOverlayRoute(Route<dynamic>? route) {
    if (route == null) return false;
    if (route is PopupRoute) return true;
    final name = route.settings.name;
    return name == '/fuel' ||
        name == '/appearance' ||
        name == '/battery-guide' ||
        name == '/manage-categories' ||
        name == '/achievements' ||
        name == '/onboarding';
  }

  void _delta(int amount) {
    Future.microtask(() {
      try {
        final ctrl = _ref.read(rkOverlayRouteCountProvider.notifier);
        ctrl.state = (ctrl.state + amount).clamp(0, 99);
      } catch (_) {
        // Container may already be disposed in tests.
      }
    });
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_isOverlayRoute(route)) _delta(1);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_isOverlayRoute(route)) _delta(-1);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_isOverlayRoute(route)) _delta(-1);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final removed = _isOverlayRoute(oldRoute) ? -1 : 0;
    final added = _isOverlayRoute(newRoute) ? 1 : 0;
    final net = removed + added;
    if (net != 0) _delta(net);
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier(ref);

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: refreshNotifier,
    observers: [RideBuddyRouteObserver(ref)],
    redirect: (context, state) {
      final authState = ref.read(authProvider);
      final splashDone = ref.read(splashDoneProvider);
      final location = state.matchedLocation;

      if (authState.status == AuthStatus.loading ||
          authState.isWakingServer ||
          !splashDone) {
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
      GoRoute(
        path: '/appearance',
        builder: (context, state) => const AppearanceScreen(),
      ),
      GoRoute(
        path: '/achievements',
        builder: (context, state) => const AchievementsScreen(),
      ),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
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
