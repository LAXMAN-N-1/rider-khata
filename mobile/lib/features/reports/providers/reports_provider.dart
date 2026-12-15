import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/formatters.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';
import 'package:rider_khata/features/reports/data/reports_repository.dart';

final reportsRepositoryProvider = Provider<ReportsRepository>((ref) {
  return ReportsRepository(ref.read(apiClientProvider));
});

final reportPeriodProvider = StateProvider<String>((ref) => 'week');

final reportSummaryProvider = FutureProvider<ReportSummaryOut>((ref) async {
  final auth = ref.watch(authProvider);
  if (auth.status != AuthStatus.authenticated) {
    throw StateError('Not authenticated');
  }
  final period = ref.watch(reportPeriodProvider);
  return ref.read(reportsRepositoryProvider).getSummary(
        period: period,
        date: IstDateHelper.todayIstString(),
      );
});

final incomeAnalysisProvider = FutureProvider<IncomeAnalysisOut>((ref) async {
  final auth = ref.watch(authProvider);
  if (auth.status != AuthStatus.authenticated) {
    throw StateError('Not authenticated');
  }
  final period = ref.watch(reportPeriodProvider);
  return ref.read(reportsRepositoryProvider).getIncomeAnalysis(
        period: period,
        date: IstDateHelper.todayIstString(),
      );
});

final spendAnalysisProvider = FutureProvider<SpendAnalysisOut>((ref) async {
  final auth = ref.watch(authProvider);
  if (auth.status != AuthStatus.authenticated) {
    throw StateError('Not authenticated');
  }
  final period = ref.watch(reportPeriodProvider);
  return ref.read(reportsRepositoryProvider).getSpendAnalysis(
        period: period,
        date: IstDateHelper.todayIstString(),
      );
});
