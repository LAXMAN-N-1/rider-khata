import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/formatters.dart';
import 'package:rider_khata/core/offline/sync_service.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';
import 'package:rider_khata/features/income/data/income_repository.dart';

enum DateFilterRange { today, last7Days, thisMonth, all }

final incomeRepositoryProvider = Provider<IncomeRepository>((ref) {
  return IncomeRepository(
    ref.read(apiClientProvider),
    db: ref.read(appDatabaseProvider),
    setOffline: (val) => ref.read(isOfflineProvider.notifier).state = val,
  );
});

final incomeRangeProvider = StateProvider<DateFilterRange>((ref) => DateFilterRange.last7Days);

final incomeListProvider = FutureProvider<IncomeListOut>((ref) async {
  final auth = ref.watch(authProvider);
  if (auth.status != AuthStatus.authenticated) {
    return const IncomeListOut(items: [], total: 0, limit: 100, offset: 0);
  }
  final range = ref.watch(incomeRangeProvider);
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

  return ref.read(incomeRepositoryProvider).listIncome(from: fromDate, to: toDate);
});
