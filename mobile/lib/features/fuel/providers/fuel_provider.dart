import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/formatters.dart';
import 'package:rider_khata/core/offline/sync_service.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';
import 'package:rider_khata/features/fuel/data/fuel_repository.dart';

final fuelRepositoryProvider = Provider<FuelRepository>((ref) {
  return FuelRepository(
    ref.read(apiClientProvider),
    db: ref.read(appDatabaseProvider),
    setOffline: (val) => ref.read(isOfflineProvider.notifier).state = val,
  );
});

/// Period toggle on Fuel screen: 'week' | 'month' | 'all'
final fuelPeriodProvider = StateProvider<String>((ref) => 'month');

final vehicleProvider = FutureProvider<VehicleOut>((ref) async {
  final auth = ref.watch(authProvider);
  if (auth.status != AuthStatus.authenticated) {
    throw StateError('Not authenticated');
  }
  return ref.read(fuelRepositoryProvider).getVehicle();
});

final fuelSummaryProvider = FutureProvider<FuelSummaryOut>((ref) async {
  final auth = ref.watch(authProvider);
  if (auth.status != AuthStatus.authenticated) {
    throw StateError('Not authenticated');
  }
  final period = ref.watch(fuelPeriodProvider);
  return ref.read(fuelRepositoryProvider).getSummary(
        period: period,
        date: IstDateHelper.todayIstString(),
      );
});

final fuelMileageSeriesProvider = FutureProvider<FuelMileageSeriesOut>((ref) async {
  final auth = ref.watch(authProvider);
  if (auth.status != AuthStatus.authenticated) {
    throw StateError('Not authenticated');
  }
  final period = ref.watch(fuelPeriodProvider);
  return ref.read(fuelRepositoryProvider).getMileageSeries(
        period: period,
        date: IstDateHelper.todayIstString(),
      );
});

final fuelEstimateProvider = FutureProvider<FuelEstimateOut>((ref) async {
  final auth = ref.watch(authProvider);
  if (auth.status != AuthStatus.authenticated) {
    throw StateError('Not authenticated');
  }
  return ref.read(fuelRepositoryProvider).getEstimate();
});

final fuelLogsListProvider = FutureProvider<FuelLogListOut>((ref) async {
  final auth = ref.watch(authProvider);
  if (auth.status != AuthStatus.authenticated) {
    return const FuelLogListOut(items: [], total: 0, limit: 100, offset: 0);
  }
  return ref.read(fuelRepositoryProvider).listFuelLogs(limit: 200);
});

final unlinkedPetrolProvider = FutureProvider<UnlinkedPetrolSpendListOut>((ref) async {
  final auth = ref.watch(authProvider);
  if (auth.status != AuthStatus.authenticated) {
    return const UnlinkedPetrolSpendListOut(items: [], total: 0, totalAmountPaise: 0);
  }
  return ref.read(fuelRepositoryProvider).listUnlinkedPetrolSpends();
});
