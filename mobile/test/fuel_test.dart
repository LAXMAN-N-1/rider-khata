import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/offline/app_database.dart';
import 'package:rider_khata/core/offline/sync_service.dart';
import 'package:rider_khata/core/storage/token_storage.dart';
import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/features/auth/data/auth_repository.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';
import 'package:rider_khata/features/entries/ui/add_entry_sheet.dart';
import 'package:rider_khata/features/fuel/data/fuel_repository.dart';
import 'package:rider_khata/features/fuel/providers/fuel_provider.dart';
import 'package:rider_khata/features/fuel/ui/fuel_screen.dart';
import 'package:rider_khata/features/home/data/dashboard_repository.dart';
import 'package:rider_khata/features/home/providers/dashboard_provider.dart';
import 'package:rider_khata/features/income/data/income_repository.dart';
import 'package:rider_khata/features/income/providers/income_provider.dart';
import 'package:rider_khata/features/reports/data/reports_repository.dart';
import 'package:rider_khata/features/reports/providers/reports_provider.dart';
import 'package:rider_khata/features/spends/data/spends_repository.dart';
import 'package:rider_khata/features/spends/providers/spends_provider.dart';
import 'package:rider_khata/features/targets/data/targets_repository.dart';
import 'package:rider_khata/features/targets/providers/targets_provider.dart';

class _MemTokenStore implements TokenStore {
  @override
  Future<void> clearToken() async {}

  @override
  Future<String?> readToken() async => 'jwt-fuel-test';

  @override
  Future<void> writeToken(String token) async {}
}

ApiClient _dummyClient() => ApiClient(
      readToken: () async => null,
      onUnauthorized: () async {},
    );

class _FakeAuthRepo extends AuthRepository {
  _FakeAuthRepo() : super(_dummyClient());

  @override
  Future<AppConfigOut> fetchAppConfig() async => const AppConfigOut(
        version: AppVersionOut(latestVersion: '1.1.0', minVersion: '1.0.0', apkUrl: ''),
        categories: [
          CategoryOut(
            id: 'cat-petrol',
            slug: 'petrol',
            systemKey: 'petrol',
            name: 'Petrol',
            icon: 'local_gas_station',
            color: '#E23744',
            sortOrder: 0,
            isDefault: true,
            createdAt: '',
          ),
        ],
        archivedCategories: [],
        categoryPalette: ['#E23744'],
        categoryIcons: ['local_gas_station'],
        targetTypes: [],
        limits: AppLimitsOut(
          incomeMaxPaise: 9999900,
          spendMinPaise: 100,
          spendMaxPaise: 9999900,
          targetMinPaise: 100,
          targetMaxPaise: 500000000,
          maxQuickAdds: 8,
        ),
        timezone: 'Asia/Kolkata',
        currency: CurrencyConfigOut(code: 'INR', symbol: '₹', locale: 'en_IN'),
        serverTime: '2026-12-22T14:00:00Z',
        events: [
          AppEventOut(
            id: 'christmas_2026',
            startsAt: '2026-12-15T00:00:00+05:30',
            endsAt: '2026-12-30T23:59:59+05:30',
            enabled: false,
          ),
        ],
      );

  @override
  Future<UserOut> getMe() async => const UserOut(
        id: 'u1',
        name: 'Ramesh',
        phone: '9876543210',
        zomatoId: 'ZOM1',
        dailyGoalPaise: 100000,
        reminderEnabled: true,
        reminderTime: '22:00:00',
        createdAt: '',
        updatedAt: '',
      );
}

class _FakeDashRepo extends DashboardRepository {
  _FakeDashRepo() : super(_dummyClient());

  @override
  Future<DashboardTodayOut> getToday({String? date}) async => const DashboardTodayOut(
        date: '2026-12-17',
        todayIncome: TodayIncomeSummary(
          orderEarningsPaise: 100000,
          incentivePaise: 0,
          tipsPaise: 0,
          totalPaise: 100000,
          ordersCount: 10,
          hoursWorked: '6.00',
        ),
        todaySpendPaise: 35000,
        netProfitPaise: 65000,
        keepPercent: '65.00',
        dailyGoalPaise: 100000,
        goalProgressPercent: '100.00',
        goalReached: true,
        last7Days: Last7DaysSummary(
          fromDate: '2026-12-11',
          toDate: '2026-12-17',
          incomePaise: 100000,
          spendPaise: 35000,
          savedPaise: 0,
        ),
        topTargets: [],
        recentSpends: [],
        fuel: DashboardFuelSummary(
          lastMileage: '60.0',
          averageMileage: '52.5',
          kmSinceLastFill: '45.0',
          fuelCostThisWeekPaise: 60000,
          lastOdometerKm: '10420.0',
          lastRatePerLitrePaise: 10000,
        ),
      );

  @override
  Future<List<QuickAddOut>> listQuickAdds() async => const [];
}

class _FakeFuelRepo extends FuelRepository {
  FuelLogCreate? lastCreated;
  String? confirmedId;

  _FakeFuelRepo() : super(_dummyClient());

  static const _vehicle = VehicleOut(
    id: 'veh-1',
    name: 'Activa 6G',
    fuelType: 'petrol',
    tankCapacityL: '5.30',
    initialOdometerKm: '10000.0',
    createdAt: '',
    updatedAt: '',
  );

  @override
  Future<UnlinkedPetrolSpendListOut> listUnlinkedPetrolSpends() async =>
      const UnlinkedPetrolSpendListOut(items: [], total: 0, totalAmountPaise: 0);

  @override
  Future<VehicleOut> getVehicle() async => _vehicle;

  @override
  Future<FuelSummaryOut> getSummary({
    required String period,
    String? date,
    String? from,
    String? to,
    String? vehicleId,
  }) async =>
      const FuelSummaryOut(
        period: 'month',
        vehicle: _vehicle,
        kmRidden: '420.0',
        litres: '8.00',
        fuelCostPaise: 80000,
        petrolBoughtPaise: 80000,
        calibrationStatus: 'ready',
        fullFillsCount: 2,
        fillsCount: 3,
        averageMileage: '52.5',
        averagePricePerLitrePaise: 10000,
        fuelCostPerKmPaise: 190,
        fuelPercentOfIncome: '12.00',
        earningsPerKmPaise: 2400,
        netAfterFuelPaise: 920000,
        lifetimeAvgMileage: '52.5',
        last5AvgMileage: '52.5',
        bestMileage: '60.0',
        worstMileage: '42.9',
        lastFillMileage: '60.0',
        lastFillVsAvgDelta: '7.5',
        lastRatePerLitrePaise: 10000,
        lastIsFullTank: true,
        lastOdometerKm: '10420.0',
        kmSinceLastFill: '45.0',
        validSegmentsCount: 2,
        totalFillsCount: 3,
        insights: [
          FuelInsightOut(
            code: 'best_mileage',
            title: 'Best mileage in this period: 60.0 km/l.',
            tone: 'positive',
          ),
        ],
      );

  @override
  Future<FuelMileageSeriesOut> getMileageSeries({
    required String period,
    String? date,
    String? vehicleId,
  }) async =>
      const FuelMileageSeriesOut(
        period: 'month',
        averageMileage: '52.5',
        lifetimeAvgMileage: '52.5',
        points: [
          FuelMileagePoint(
            logId: 'f2',
            date: '2026-12-12',
            odometerKm: '10150.0',
            distanceKm: '150.0',
            litres: '3.50',
            costPaise: 35000,
            mileageKmPerL: '42.9',
            costPerKmPaise: 233,
          ),
          FuelMileagePoint(
            logId: 'f4',
            date: '2026-12-17',
            odometerKm: '10420.0',
            distanceKm: '270.0',
            litres: '4.50',
            costPaise: 45000,
            mileageKmPerL: '60.0',
            costPerKmPaise: 167,
          ),
        ],
      );

  @override
  Future<FuelEstimateOut> getEstimate({String? vehicleId}) async => const FuelEstimateOut(
        vehicleId: 'veh-1',
        tankCapacityL: '5.30',
        averageMileageKmL: '52.5',
        lastFullOdometerKm: '10420.0',
        latestOdometerKm: '10465.0',
        kmSinceLastFull: '45.0',
        estimatedFuelLeftL: '4.44',
        estimatedRangeKm: '233.1',
        nextFillDate: '2026-12-20',
        lowRangeWarning: false,
        isEstimate: true,
      );

  @override
  Future<FuelLogListOut> listFuelLogs({
    String? from,
    String? to,
    String? vehicleId,
    int limit = 100,
    int offset = 0,
  }) async =>
      const FuelLogListOut(
        items: [
          FuelLogOut(
            id: 'f4',
            vehicleId: 'veh-1',
            logDate: '2026-12-17',
            odometerKm: '10420.0',
            litres: '2.50',
            pricePerLitrePaise: 10000,
            amountPaise: 25000,
            isFullTank: true,
            odometerReset: false,
            mileageConfirmed: false,
            mileageKmPerL: '60.0',
            costPerKmPaise: 167,
            isSuspicious: false,
            warnings: [],
            createdAt: '',
            updatedAt: '',
          ),
        ],
        total: 1,
        limit: 100,
        offset: 0,
      );

  @override
  Future<FuelLogOut> createFuelLog(FuelLogCreate payload) async {
    lastCreated = payload;
    return FuelLogOut(
      id: 'f-new',
      vehicleId: 'veh-1',
      logDate: payload.logDate ?? '2026-12-17',
      odometerKm: payload.odometerKm,
      litres: payload.litres,
      pricePerLitrePaise: payload.pricePerLitrePaise,
      amountPaise: payload.amountPaise,
      isFullTank: payload.isFullTank ?? true,
      odometerReset: payload.odometerReset ?? false,
      mileageConfirmed: false,
      mileageKmPerL: '40.0',
      createdAt: '',
      updatedAt: '',
    );
  }

  @override
  Future<FuelLogOut> confirmFuelLog(String id) async {
    confirmedId = id;
    return (await listFuelLogs()).items.first;
  }
}

class _FakeIncRepo extends IncomeRepository {
  _FakeIncRepo() : super(_dummyClient());
  @override
  Future<IncomeListOut> listIncome({String? from, String? to, int limit = 100, int offset = 0}) async =>
      const IncomeListOut(items: [], total: 0, limit: 100, offset: 0);
}

class _FakeSpdRepo extends SpendsRepository {
  _FakeSpdRepo() : super(_dummyClient());
  @override
  Future<SpendListOut> listSpends({
    String? from,
    String? to,
    String? category,
    String? categoryId,
    int limit = 100,
    int offset = 0,
  }) async =>
      const SpendListOut(items: [], total: 0, limit: 100, offset: 0);
}

class _FakeTargetsRepo extends TargetsRepository {
  _FakeTargetsRepo() : super(_dummyClient());
  @override
  Future<List<TargetOut>> listTargets() async => const [];
}

class _FakeReportsRepo extends ReportsRepository {
  _FakeReportsRepo() : super(_dummyClient());
  @override
  Future<ReportSummaryOut> getSummary({
    required String period,
    String? date,
    String? from,
    String? to,
  }) async =>
      const ReportSummaryOut(
        period: 'week',
        fromDate: '2026-12-14',
        toDate: '2026-12-20',
        prevFromDate: '2026-12-07',
        prevToDate: '2026-12-13',
        income: IncomeSplitTotals(
          orderEarningsPaise: 0,
          incentivePaise: 0,
          tipsPaise: 0,
          totalPaise: 0,
        ),
        spendTotalPaise: 0,
        netProfitPaise: 0,
        contributionsTotalPaise: 0,
        ordersCount: 0,
        hoursWorked: '0.00',
        changeVsPrevious: PeriodChangeOut(),
        insights: [],
      );

  @override
  Future<IncomeAnalysisOut> getIncomeAnalysis({
    required String period,
    String? date,
    String? from,
    String? to,
  }) async =>
      const IncomeAnalysisOut(
        period: 'week',
        fromDate: '2026-12-14',
        toDate: '2026-12-20',
        totalIncomePaise: 0,
        dailySeries: [],
        splitPercentages: IncomeSplitPercentages(
          orderEarnings: '0.00',
          incentive: '0.00',
          tips: '0.00',
        ),
        previousIncomeTotalPaise: 0,
      );

  @override
  Future<SpendAnalysisOut> getSpendAnalysis({
    required String period,
    String? date,
    String? from,
    String? to,
  }) async =>
      const SpendAnalysisOut(
        period: 'week',
        fromDate: '2026-12-14',
        toDate: '2026-12-20',
        totalPaise: 0,
        categories: [],
        dailySeries: [],
        previousSpendTotalPaise: 0,
      );
}

class _AuthBootstrapHost extends ConsumerStatefulWidget {
  final Widget child;
  final bool openFuelSheetButton;

  const _AuthBootstrapHost({
    required this.child,
    this.openFuelSheetButton = false,
  });

  @override
  ConsumerState<_AuthBootstrapHost> createState() => _AuthBootstrapHostState();
}

class _AuthBootstrapHostState extends ConsumerState<_AuthBootstrapHost> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(authProvider.notifier).bootstrap());
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    if (auth.status != AuthStatus.authenticated) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (widget.openFuelSheetButton) {
      // Pre-warm dashboard & fuel summary so AddEntrySheet sees lastOdo + prefilled rate
      ref.watch(dashboardTodayProvider);
      ref.watch(fuelSummaryProvider);
      return Scaffold(
        body: Center(
          child: ElevatedButton(
            onPressed: () => showAddEntrySheet(context, initialTab: 2),
            child: const Text('Open Fuel Sheet'),
          ),
        ),
      );
    }
    return widget.child;
  }
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    SharedPreferences.setMockInitialValues({});
  });

  test('FuelRepository.buildFuelCsv formats headers and mileage rows cleanly', () {
    final csv = FuelRepository.buildFuelCsv(const [
      FuelLogOut(
        id: 'f1',
        vehicleId: 'v1',
        logDate: '2026-12-17',
        odometerKm: '10420.0',
        litres: '2.50',
        pricePerLitrePaise: 10000,
        amountPaise: 25000,
        isFullTank: true,
        odometerReset: false,
        mileageConfirmed: false,
        mileageKmPerL: '60.0',
        costPerKmPaise: 167,
        pump: 'HP "Express"',
        note: 'Full tank',
        createdAt: '',
        updatedAt: '',
      ),
    ]);
    expect(csv, contains('Date,OdometerKm,Litres,PricePerLitreINR,AmountINR,FullTank,MileageKmPerL'));
    expect(csv, contains('2026-12-17,10420.0,2.50,100.00,250.00,Yes,60.0,1.67,"HP ""Express""","Full tank"'));
  });

  testWidgets('FuelScreen displays average mileage, LineChart, estimate card, and fill list', (
    tester,
  ) async {
    final fuelRepo = _FakeFuelRepo();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStoreProvider.overrideWithValue(_MemTokenStore()),
          authRepositoryProvider.overrideWithValue(_FakeAuthRepo()),
          appDatabaseProvider.overrideWith((ref) {
            final db = AppDatabase(NativeDatabase.memory());
            ref.onDispose(db.close);
            return db;
          }),
          dashboardRepositoryProvider.overrideWithValue(_FakeDashRepo()),
          fuelRepositoryProvider.overrideWithValue(fuelRepo),
          incomeRepositoryProvider.overrideWithValue(_FakeIncRepo()),
          spendsRepositoryProvider.overrideWithValue(_FakeSpdRepo()),
          targetsRepositoryProvider.overrideWithValue(_FakeTargetsRepo()),
          reportsRepositoryProvider.overrideWithValue(_FakeReportsRepo()),
        ],
        child: const MaterialApp(
          home: _AuthBootstrapHost(child: FuelScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('52.5 km/l'), findsOneWidget);
    expect(find.textContaining('Fuel left about 4.44 L'), findsOneWidget);
    expect(find.textContaining('Range about 233.1 km'), findsOneWidget);
    await tester.scrollUntilVisible(find.byType(LineChart), 250, scrollable: find.byType(Scrollable).first);
    expect(find.byType(LineChart), findsOneWidget);
    await tester.scrollUntilVisible(find.text('60.0 km/l'), 250, scrollable: find.byType(Scrollable).first);
    expect(find.text('60.0 km/l'), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
  });

  testWidgets('AddEntrySheet Fuel tab auto-calculates litres from amount & prefilled rate', (
    tester,
  ) async {
    final fuelRepo = _FakeFuelRepo();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStoreProvider.overrideWithValue(_MemTokenStore()),
          authRepositoryProvider.overrideWithValue(_FakeAuthRepo()),
          appDatabaseProvider.overrideWith((ref) {
            final db = AppDatabase(NativeDatabase.memory());
            ref.onDispose(db.close);
            return db;
          }),
          dashboardRepositoryProvider.overrideWithValue(_FakeDashRepo()),
          fuelRepositoryProvider.overrideWithValue(fuelRepo),
          incomeRepositoryProvider.overrideWithValue(_FakeIncRepo()),
          spendsRepositoryProvider.overrideWithValue(_FakeSpdRepo()),
          targetsRepositoryProvider.overrideWithValue(_FakeTargetsRepo()),
          reportsRepositoryProvider.overrideWithValue(_FakeReportsRepo()),
        ],
        child: const MaterialApp(
          home: _AuthBootstrapHost(
            openFuelSheetButton: true,
            child: SizedBox.shrink(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open Fuel Sheet'));
    await tester.pumpAndSettle();

    // Odometer (prefilled rate = 100.00 from dashboard fuel summary)
    await tester.enterText(find.widgetWithText(TextField, 'Odometer reading (km)'), '10620');
    await tester.enterText(find.widgetWithText(TextField, 'Amount (₹)'), '500');
    await tester.pumpAndSettle();

    // Litres auto-filled to 5.00 and live preview shows 200 km -> 40.0 km/l
    expect(find.text('5.00'), findsOneWidget);
    expect(find.textContaining('Since last fill: 200 km'), findsOneWidget);
    expect(find.textContaining('Mileage this tank: 40.0 km/l'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, AppStrings.save));
    await tester.pumpAndSettle();

    expect(fuelRepo.lastCreated?.odometerKm, '10620.0');
    expect(fuelRepo.lastCreated?.litres, '5.00');
    expect(fuelRepo.lastCreated?.amountPaise, 50000);
  });

  test('Offline fuel_log queue creates/updates/deletes cleanly in Drift DB', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    final client = _dummyClient();
    client.dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) => handler.reject(
          DioException(
            requestOptions: options,
            type: DioExceptionType.connectionError,
          ),
        ),
      ),
    );

    var offline = false;
    final repo = FuelRepository(client, db: db, setOffline: (v) => offline = v);
    final created = await repo.createFuelLog(
      const FuelLogCreate(
        logDate: '2026-12-17',
        odometerKm: '12000.0',
        litres: '3.00',
        pricePerLitrePaise: 10000,
        amountPaise: 30000,
        clientId: 'cid-fuel-1',
      ),
    );
    expect(offline, isTrue);
    expect(created.id, 'offline-cid-fuel-1');

    final queue = await db.getPendingItems();
    expect(queue.length, 1);
    final overlaid = applyOfflineFuelOverlay(const [], queue);
    expect(overlaid.length, 1);
    expect(overlaid.first.odometerKm, '12000.0');

    await repo.deleteFuelLog(created.id, clientId: 'cid-fuel-1');
    expect((await db.getPendingItems()).length, 0);
  });
}
