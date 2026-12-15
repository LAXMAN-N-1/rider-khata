import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/formatters.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';
import 'package:rider_khata/features/home/data/dashboard_repository.dart';

final dashboardRepositoryProvider = Provider<DashboardRepository>((ref) {
  return DashboardRepository(ref.read(apiClientProvider));
});

final dashboardTodayProvider = FutureProvider<DashboardTodayOut>((ref) async {
  final auth = ref.watch(authProvider);
  if (auth.status != AuthStatus.authenticated) {
    throw StateError('Not authenticated');
  }
  return ref.read(dashboardRepositoryProvider).getToday(
        date: IstDateHelper.todayIstString(),
      );
});

final quickAddsProvider = FutureProvider<List<QuickAddOut>>((ref) async {
  final auth = ref.watch(authProvider);
  if (auth.status != AuthStatus.authenticated) {
    return const [];
  }
  return ref.read(dashboardRepositoryProvider).listQuickAdds();
});
