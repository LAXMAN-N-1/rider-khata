import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/formatters.dart';
import 'package:rider_khata/core/offline/sync_service.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';
import 'package:rider_khata/features/fuel/providers/fuel_provider.dart';
import 'package:rider_khata/features/home/providers/dashboard_provider.dart';
import 'package:rider_khata/features/income/providers/income_provider.dart';
import 'package:rider_khata/features/orders/providers/orders_provider.dart';
import 'package:rider_khata/features/reports/providers/reports_provider.dart';
import 'package:rider_khata/features/spends/data/spends_repository.dart';
import 'package:rider_khata/features/targets/providers/targets_provider.dart';

final spendsRepositoryProvider = Provider<SpendsRepository>((ref) {
  return SpendsRepository(
    ref.read(apiClientProvider),
    db: ref.read(appDatabaseProvider),
    setOffline: (val) => ref.read(isOfflineProvider.notifier).state = val,
  );
});

final spendRangeProvider = StateProvider<DateFilterRange>((ref) => DateFilterRange.last7Days);
final spendCategoryFilterProvider = StateProvider<String?>((ref) => null);

final spendsListProvider = FutureProvider<SpendListOut>((ref) async {
  final auth = ref.watch(authProvider);
  if (auth.status != AuthStatus.authenticated) {
    return const SpendListOut(items: [], total: 0, limit: 100, offset: 0);
  }
  final range = ref.watch(spendRangeProvider);
  final category = ref.watch(spendCategoryFilterProvider);
  final now = IstDateHelper.nowIst();
  final todayStr = IstDateHelper.formatYyyyMmDd(now);

  String? fromDate;
  String? toDate;
  switch (range) {
    case DateFilterRange.today:
      fromDate = todayStr;
      toDate = todayStr;
    case DateFilterRange.last7Days:
      fromDate = IstDateHelper.formatYyyyMmDd(now.subtract(const Duration(days: 6)));
      toDate = todayStr;
    case DateFilterRange.thisMonth:
      fromDate = IstDateHelper.formatYyyyMmDd(DateTime(now.year, now.month, 1));
      toDate = todayStr;
    case DateFilterRange.all:
      break;
  }

  return ref.read(spendsRepositoryProvider).listSpends(
        from: fromDate,
        to: toDate,
        category: category,
      );
});

void refreshAllLedgerData(WidgetRef ref) {
  ref.invalidate(dashboardTodayProvider);
  ref.invalidate(homeMoneyProvider);
  ref.invalidate(dayMetricsProvider);
  ref.invalidate(recentDaysProvider);
  ref.invalidate(quickAddsProvider);
  ref.invalidate(incomeListProvider);
  ref.invalidate(spendsListProvider);
  ref.invalidate(targetsListProvider);
  ref.invalidate(reportSummaryProvider);
  ref.invalidate(incomeAnalysisProvider);
  ref.invalidate(spendAnalysisProvider);
  ref.invalidate(vehicleProvider);
  ref.invalidate(fuelSummaryProvider);
  ref.invalidate(fuelMileageSeriesProvider);
  ref.invalidate(fuelEstimateProvider);
  ref.invalidate(fuelLogsListProvider);
  ref.invalidate(unlinkedPetrolProvider);
}
