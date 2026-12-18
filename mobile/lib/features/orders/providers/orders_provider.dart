import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/formatters.dart';
import 'package:rider_khata/core/offline/sync_service.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';
import 'package:rider_khata/features/orders/data/orders_repository.dart';

final ordersRepositoryProvider = Provider<OrdersRepository>((ref) {
  return OrdersRepository(
    ref.read(apiClientProvider),
    db: ref.read(appDatabaseProvider),
    setOffline: (val) => ref.read(isOfflineProvider.notifier).state = val,
  );
});

class _PersistedChoiceNotifier extends StateNotifier<String> {
  final String _prefsKey;
  final Set<String> _allowed;

  _PersistedChoiceNotifier(this._prefsKey, String initial, this._allowed) : super(initial) {
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefsKey);
      if (saved != null && _allowed.contains(saved) && mounted) {
        state = saved;
      }
    } catch (_) {
      // Ignore in headless tests without SharedPreferences channel
    }
  }

  Future<void> select(String value) async {
    if (!_allowed.contains(value) || state == value) return;
    state = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, value);
    } catch (_) {}
  }
}

/// Home money card period toggle: 'today' | 'week' | 'month'
final homePeriodProvider = StateNotifierProvider<_PersistedChoiceNotifier, String>(
  (_) => _PersistedChoiceNotifier('home_period_pref', 'today', {'today', 'week', 'month'}),
);

/// Home money card metric toggle: 'profit' | 'earnings'
final homeMetricProvider = StateNotifierProvider<_PersistedChoiceNotifier, String>(
  (_) => _PersistedChoiceNotifier('home_metric_pref', 'profit', {'profit', 'earnings'}),
);

/// Unified Home money & duty summary provider.
final homeMoneyProvider = FutureProvider<HomeMoneyOut>((ref) async {
  final auth = ref.watch(authProvider);
  if (auth.status != AuthStatus.authenticated) {
    throw StateError('Not authenticated');
  }
  final period = ref.watch(homePeriodProvider);
  final metric = ref.watch(homeMetricProvider);
  return ref.read(ordersRepositoryProvider).getHomeMoney(
        period: period,
        metric: metric,
        date: IstDateHelper.todayIstString(),
      );
});

/// Earnings tab toggle: 'day' | 'week' | 'month'
final earningsViewModeProvider = StateProvider<String>((ref) => 'day');

/// Selected date in Earnings Day view (YYYY-MM-DD in IST)
final selectedDayDateProvider = StateProvider<String>((ref) => IstDateHelper.todayIstString());

/// Single source of truth day metrics (orders, tally, km, fuel allocation)
final dayMetricsProvider = FutureProvider.family<DayMetricsOut, String>((ref, dateStr) async {
  final auth = ref.watch(authProvider);
  if (auth.status != AuthStatus.authenticated) {
    throw StateError('Not authenticated');
  }
  return ref.read(ordersRepositoryProvider).getDayMetrics(dateStr);
});

/// Recent days list (last 14 days by default)
final recentDaysProvider = FutureProvider<DayMetricsListOut>((ref) async {
  final auth = ref.watch(authProvider);
  if (auth.status != AuthStatus.authenticated) {
    return DayMetricsListOut(
      fromDate: IstDateHelper.todayIstString(),
      toDate: IstDateHelper.todayIstString(),
      items: const [],
    );
  }
  final now = IstDateHelper.nowIst();
  final from = IstDateHelper.formatYyyyMmDd(now.subtract(const Duration(days: 13)));
  final to = IstDateHelper.formatYyyyMmDd(now);
  return ref.read(ordersRepositoryProvider).listDays(from: from, to: to);
});
