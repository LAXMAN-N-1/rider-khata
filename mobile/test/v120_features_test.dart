import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/categories_helper.dart';
import 'package:rider_khata/core/km_expression.dart';
import 'package:rider_khata/core/offline/app_database.dart';
import 'package:rider_khata/core/offline/sync_service.dart';
import 'package:rider_khata/core/storage/token_storage.dart';
import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/features/auth/data/auth_repository.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';
import 'package:rider_khata/features/fuel/data/fuel_repository.dart';
import 'package:rider_khata/features/fuel/providers/fuel_provider.dart';
import 'package:rider_khata/features/fuel/ui/fuel_screen.dart';
import 'package:rider_khata/features/home/data/dashboard_repository.dart';
import 'package:rider_khata/features/home/providers/dashboard_provider.dart';
import 'package:rider_khata/features/home/ui/home_screen.dart';
import 'package:rider_khata/features/income/data/income_repository.dart';
import 'package:rider_khata/features/income/providers/income_provider.dart';
import 'package:rider_khata/features/orders/data/orders_repository.dart';
import 'package:rider_khata/features/orders/providers/orders_provider.dart';
import 'package:rider_khata/features/orders/ui/add_order_sheet.dart';
import 'package:rider_khata/features/orders/ui/duty_sheets.dart';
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
  Future<String?> readToken() async => 'jwt-v120';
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
        version: AppVersionOut(latestVersion: '1.2.0', minVersion: '1.0.0', apkUrl: ''),
        categories: [
          CategoryOut(
            id: 'c-petrol',
            slug: 'petrol',
            systemKey: 'petrol',
            name: 'Petrol',
            icon: 'local_gas_station',
            color: '#E23744',
            sortOrder: 0,
            isDefault: true,
            createdAt: '',
          ),
          CategoryOut(
            id: 'c-food',
            slug: 'food',
            systemKey: 'food',
            name: 'Food',
            icon: 'restaurant',
            color: '#F59E0B',
            sortOrder: 1,
            isDefault: true,
            createdAt: '',
          ),
        ],
        archivedCategories: [],
        categoryPalette: ['#E23744', '#F59E0B', '#16A34A', '#0284C7'],
        categoryIcons: ['local_gas_station', 'restaurant', 'content_cut', 'movie'],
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
        name: 'Vikram Singh',
        phone: '9876543210',
        zomatoId: 'ZOM42',
        dailyGoalPaise: 120000,
        reminderEnabled: true,
        reminderTime: '22:00:00',
        createdAt: '',
        updatedAt: '',
      );
}

class _FakeOrdersRepo extends OrdersRepository {
  OrderCreate? lastCreatedOrder;

  _FakeOrdersRepo() : super(_dummyClient());

  @override
  Future<OrderOut> createOrder(OrderCreate payload) async {
    lastCreatedOrder = payload;
    return OrderOut(
      id: 'ord-1',
      orderDate: payload.orderDate ?? '2026-12-18',
      orderedAt: '2026-12-18T12:00:00+05:30',
      payoutPaise: payload.payoutPaise,
      tipPaise: payload.tipPaise ?? 0,
      totalPaise: payload.payoutPaise + (payload.tipPaise ?? 0),
      pickupKm: payload.pickupKm ?? '0.0',
      dropKm: payload.dropKm ?? '0.0',
      orderKm: '4.5',
      orderCount: payload.orderCount ?? 1,
      kind: payload.kind ?? 'delivered',
      clientId: payload.clientId,
      createdAt: '',
      updatedAt: '',
    );
  }

  @override
  Future<DayMetricsOut> getDayMetrics(String date) async => DayMetricsOut(
        date: date,
        dutyState: 'in_progress',
        earningsPaise: 20000,
        earningsSource: 'orders',
        spendPaise: 0,
        netProfitPaise: 20000,
        ordersCount: 3,
        hoursWorked: '2.00',
        orderKm: '15.0',
        fuel: const DayFuelMetrics(),
        tally: const DayTallySummary(
          status: 'open',
          badgeLabel: 'Open (3 orders)',
          ordersPayoutSumPaise: 20000,
          ordersTipSumPaise: 2000,
          ordersCountSum: 3,
        ),
        orders: const [],
      );

  @override
  Future<HomeMoneyOut> getHomeMoney({
    required String period,
    required String metric,
    String? date,
  }) async {
    final earned = period == 'week' ? 420000 : 120000;
    final spent = period == 'week' ? 90000 : 25000;
    final net = earned - spent;
    final headline = metric == 'earnings' ? earned : net;
    return HomeMoneyOut(
      period: period,
      metric: metric,
      fromDate: '2026-12-14',
      toDate: '2026-12-18',
      prevFromDate: '2026-12-07',
      prevToDate: '2026-12-13',
      headlineAmountPaise: headline,
      earnedPaise: earned,
      spentPaise: spent,
      netProfitPaise: net,
      keepPercent: '79.17',
      previousHeadlineAmountPaise: 0,
      dailyGoalPaise: 120000,
      goalTargetForPeriodPaise: period == 'week' ? 600000 : 120000,
      goalProgressPercent: '100.00',
      goalReached: true,
      daysElapsed: period == 'week' ? 5 : 1,
      totalDaysInPeriod: period == 'week' ? 7 : 1,
      ordersCount: 14,
      hoursWorked: '7.50',
      todayDutyState: 'in_progress',
      todayTallyStatus: 'open',
      todayTallyLabel: 'Open (3 orders)',
      todayOrdersCount: 3,
      todayHoursWorked: '2.00',
      todayOrderKm: '15.0',
      todayPerOrderPaise: 6667,
    );
  }
}

class _FakeDashRepo extends DashboardRepository {
  _FakeDashRepo() : super(_dummyClient());
  @override
  Future<DashboardTodayOut> getToday({required String date}) async => DashboardTodayOut(
        date: date,
        todayIncome: const TodayIncomeSummary(
          orderEarningsPaise: 0,
          incentivePaise: 0,
          tipsPaise: 0,
          totalPaise: 0,
          ordersCount: 0,
          hoursWorked: '0.00',
        ),
        todaySpendPaise: 0,
        netProfitPaise: 0,
        keepPercent: '0.00',
        dailyGoalPaise: 120000,
        goalProgressPercent: '0.00',
        goalReached: false,
        last7Days: Last7DaysSummary(
          fromDate: date,
          toDate: date,
          incomePaise: 0,
          spendPaise: 0,
          savedPaise: 0,
        ),
        topTargets: const [],
        recentSpends: const [],
      );

  @override
  Future<List<QuickAddOut>> listQuickAdds() async => const [];
}

class _FakeUncalibratedFuelRepo extends FuelRepository {
  _FakeUncalibratedFuelRepo() : super(_dummyClient());

  static const _veh = VehicleOut(
    id: 'v1',
    name: 'Splendor+',
    fuelType: 'petrol',
    tankCapacityL: '9.80',
    createdAt: '',
    updatedAt: '',
  );

  @override
  Future<VehicleOut> getVehicle() async => _veh;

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
        vehicle: _veh,
        kmRidden: '76.0',
        litres: '0.89',
        fuelCostPaise: 69700,
        petrolBoughtPaise: 69700,
        calibrationStatus: 'need_fills',
        fullFillsCount: 1,
        fillsCount: 1,
        kmCoverageDays: 1,
        totalLoggedDays: 3,
      );

  @override
  Future<FuelMileageSeriesOut> getMileageSeries({
    required String period,
    String? date,
    String? vehicleId,
  }) async =>
      const FuelMileageSeriesOut(period: 'month', points: []);

  @override
  Future<FuelEstimateOut> getEstimate({String? vehicleId}) async =>
      const FuelEstimateOut(vehicleId: 'v1', tankCapacityL: '9.80', isEstimate: true);

  @override
  Future<FuelLogListOut> listFuelLogs({
    String? from,
    String? to,
    String? vehicleId,
    int limit = 100,
    int offset = 0,
  }) async =>
      const FuelLogListOut(items: [], total: 0, limit: 100, offset: 0);

  @override
  Future<UnlinkedPetrolSpendListOut> listUnlinkedPetrolSpends() async =>
      const UnlinkedPetrolSpendListOut(
        total: 2,
        totalAmountPaise: 59500,
        items: [
          UnlinkedPetrolSpendOut(
            id: 'sp-1',
            entryDate: '2026-12-17',
            amountPaise: 25000,
            category: 'petrol',
            note: 'Quick petrol',
            createdAt: '',
          ),
          UnlinkedPetrolSpendOut(
            id: 'sp-2',
            entryDate: '2026-12-18',
            amountPaise: 34500,
            category: 'petrol',
            createdAt: '',
          ),
        ],
      );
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
    int limit = 100,
    int offset = 0,
  }) async =>
      const SpendListOut(items: [], total: 0, limit: 100, offset: 0);
}

class _FakeTgtRepo extends TargetsRepository {
  _FakeTgtRepo() : super(_dummyClient());
  @override
  Future<List<TargetOut>> listTargets() async => const [];
}

class _FakeRepRepo extends ReportsRepository {
  _FakeRepRepo() : super(_dummyClient());
  @override
  Future<ReportSummaryOut> getSummary({required String period, String? date, String? from, String? to}) async =>
      const ReportSummaryOut(
        period: 'week',
        fromDate: '2026-12-14',
        toDate: '2026-12-20',
        prevFromDate: '2026-12-07',
        prevToDate: '2026-12-13',
        income: IncomeSplitTotals(orderEarningsPaise: 0, incentivePaise: 0, tipsPaise: 0, totalPaise: 0),
        spendTotalPaise: 0,
        netProfitPaise: 0,
        contributionsTotalPaise: 0,
        ordersCount: 0,
        hoursWorked: '0.00',
        changeVsPrevious: PeriodChangeOut(),
        insights: [],
      );
  @override
  Future<IncomeAnalysisOut> getIncomeAnalysis({required String period, String? date, String? from, String? to}) async =>
      const IncomeAnalysisOut(
        period: 'week',
        fromDate: '2026-12-14',
        toDate: '2026-12-20',
        totalIncomePaise: 0,
        dailySeries: [],
        splitPercentages: IncomeSplitPercentages(orderEarnings: '0.00', incentive: '0.00', tips: '0.00'),
        previousIncomeTotalPaise: 0,
      );
  @override
  Future<SpendAnalysisOut> getSpendAnalysis({required String period, String? date, String? from, String? to}) async =>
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

class _BootstrapHost extends ConsumerStatefulWidget {
  final Widget child;
  const _BootstrapHost({required this.child});
  @override
  ConsumerState<_BootstrapHost> createState() => _BootstrapHostState();
}

class _BootstrapHostState extends ConsumerState<_BootstrapHost> {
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
    return widget.child;
  }
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    SharedPreferences.setMockInitialValues({});
  });

  test('CategoriesHelper autoSuggestForName, firstUnusedColor, and sort order work cleanly', () {
    final cfg = const AppConfigOut(
      version: AppVersionOut(latestVersion: '1.2.0', minVersion: '1.0.0', apkUrl: ''),
      categories: [
        CategoryOut(
          id: 'c3',
          slug: 'other',
          systemKey: 'other',
          name: 'Other',
          icon: 'category',
          color: '#6B7280',
          sortOrder: 9,
          isDefault: true,
          createdAt: '',
        ),
        CategoryOut(
          id: 'c2',
          slug: 'food',
          systemKey: 'food',
          name: 'Food',
          icon: 'restaurant',
          color: '#F59E0B',
          sortOrder: 2,
          isDefault: true,
          createdAt: '',
        ),
        CategoryOut(
          id: 'c1',
          slug: 'petrol',
          systemKey: 'petrol',
          name: 'Petrol',
          icon: 'local_gas_station',
          color: '#E23744',
          sortOrder: 5,
          isDefault: true,
          createdAt: '',
        ),
        CategoryOut(
          id: 'c4',
          slug: 'tea',
          name: 'Tea',
          icon: 'local_cafe',
          color: '#D97706',
          sortOrder: 3,
          isDefault: false,
          createdAt: '',
        ),
      ],
      archivedCategories: [],
      categoryPalette: ['#E23744', '#F59E0B', '#D97706', '#16A34A', '#6B7280'],
      categoryIcons: [],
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
    );

    expect(CategoriesHelper.autoSuggestForName('Hair cut', cfg)?.icon, 'content_cut');
    expect(CategoriesHelper.autoSuggestForName('Movie night', cfg)?.icon, 'movie');
    expect(CategoriesHelper.autoSuggestForName('Chai & samosa', cfg)?.icon, 'local_cafe');
    expect(CategoriesHelper.autoSuggestForName('Random xyz', cfg), isNull);

    // #E23744, #F59E0B, #D97706 are used -> picks #16A34A
    expect(CategoriesHelper.firstUnusedColor(cfg), '#16A34A');

    // Petrol always first, then higher usage count ('tea'), then 'food', then Other always last
    final sorted = CategoriesHelper.effectiveCategories(
      cfg,
      usageCounts: {'other': 99, 'food': 2, 'tea': 10, 'petrol': 1},
    );
    expect(sorted.map((e) => e.slug).toList(), ['petrol', 'tea', 'food', 'other']);
  });

  testWidgets('AddOrderSheet submits order payout and pickup/drop km cleanly', (tester) async {
    final ordersRepo = _FakeOrdersRepo();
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
          ordersRepositoryProvider.overrideWithValue(ordersRepo),
          dashboardRepositoryProvider.overrideWithValue(_FakeDashRepo()),
          incomeRepositoryProvider.overrideWithValue(_FakeIncRepo()),
          spendsRepositoryProvider.overrideWithValue(_FakeSpdRepo()),
          targetsRepositoryProvider.overrideWithValue(_FakeTgtRepo()),
          reportsRepositoryProvider.overrideWithValue(_FakeRepRepo()),
        ],
        child: MaterialApp(
          home: _BootstrapHost(
            child: Builder(
              builder: (ctx) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => showAddOrderSheet(ctx),
                    child: const Text('Open Add Order'),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open Add Order'));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, 'Trip payout (₹)'), '62');
    await tester.enterText(find.widgetWithText(TextField, 'Pickup (km)'), '1.3');
    await tester.enterText(find.widgetWithText(TextField, 'Drop (km)'), '3.0');
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();

    expect(ordersRepo.lastCreatedOrder?.payoutPaise, 6200);
    expect(ordersRepo.lastCreatedOrder?.pickupKm, '1.3');
    expect(ordersRepo.lastCreatedOrder?.dropKm, '3.0');
    expect(ordersRepo.lastCreatedOrder?.orderCount, 1);
  });

  test('KM expression parser evaluates sums, ignores trailing +, and rejects invalid syntax', () {
    final sum = evaluateKmExpression('2.1+1.4', maxKm: 30.0);
    expect(sum.isValid, isTrue);
    expect(sum.isExpression, isTrue);
    expect(sum.formattedOneDecimal, '3.5');

    final trailing = evaluateKmExpression('2+', maxKm: 30.0);
    expect(trailing.isValid, isTrue);
    expect(trailing.formattedOneDecimal, '2.0');

    expect(evaluateKmExpression('2a+1', maxKm: 30.0).isValid, isFalse);
    expect(evaluateKmExpression('2++1', maxKm: 30.0).isValid, isFalse);
    expect(evaluateKmExpression('-2', maxKm: 30.0).isValid, isFalse);
    expect(evaluateKmExpression('25+10', maxKm: 30.0).isValid, isFalse);
  });

  testWidgets('AddOrderSheet Double order with expression and live summary saves accurately', (
    tester,
  ) async {
    final ordersRepo = _FakeOrdersRepo();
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
          ordersRepositoryProvider.overrideWithValue(ordersRepo),
          dashboardRepositoryProvider.overrideWithValue(_FakeDashRepo()),
          incomeRepositoryProvider.overrideWithValue(_FakeIncRepo()),
          spendsRepositoryProvider.overrideWithValue(_FakeSpdRepo()),
          targetsRepositoryProvider.overrideWithValue(_FakeTgtRepo()),
          reportsRepositoryProvider.overrideWithValue(_FakeRepRepo()),
        ],
        child: MaterialApp(
          home: _BootstrapHost(
            child: Builder(
              builder: (ctx) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => showAddOrderSheet(ctx),
                    child: const Text('Open Multi Order'),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open Multi Order'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('2 Orders'));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, 'Trip payout (₹)'), '118');
    await tester.enterText(find.widgetWithText(TextField, 'Pickup (km)'), '1.0+0.8');
    await tester.enterText(find.widgetWithText(TextField, 'Drop (km)'), '3.1+2.5');
    await tester.pumpAndSettle();

    expect(find.text('= 1.8 km'), findsOneWidget);
    expect(find.text('= 5.6 km'), findsOneWidget);
    expect(find.text('2 orders'), findsOneWidget);
    expect(find.textContaining('₹59 per order'), findsOneWidget);
    expect(find.textContaining('7.4 km'), findsOneWidget);
    expect(find.textContaining('₹16 per km'), findsOneWidget);

    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Save'));
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();

    expect(ordersRepo.lastCreatedOrder?.orderCount, 2);
    expect(ordersRepo.lastCreatedOrder?.kmMode, 'split');
    expect(ordersRepo.lastCreatedOrder?.payoutPaise, 11800);
    expect(ordersRepo.lastCreatedOrder?.pickupKm, '1.8');
    expect(ordersRepo.lastCreatedOrder?.dropKm, '5.6');
  });

  testWidgets('EndDutySheet live tally shows Matched, Missing, and Check dynamically', (
    tester,
  ) async {
    const dayWithOrders = DayMetricsOut(
      date: '2026-12-18',
      dutyState: 'in_progress',
      earningsPaise: 20000,
      earningsSource: 'orders',
      spendPaise: 0,
      netProfitPaise: 20000,
      ordersCount: 3,
      hoursWorked: '2.00',
      orderKm: '15.0',
      fuel: DayFuelMetrics(),
      tally: DayTallySummary(
        status: 'open',
        badgeLabel: 'Open (3 orders)',
        ordersPayoutSumPaise: 20000,
        ordersTipSumPaise: 2000,
        ordersCountSum: 3,
      ),
      orders: [],
    );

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
          ordersRepositoryProvider.overrideWithValue(_FakeOrdersRepo()),
        ],
        child: MaterialApp(
          home: _BootstrapHost(
            child: Builder(
              builder: (ctx) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => showEndDutySheet(
                      ctx,
                      day: dayWithOrders,
                      lastOdometerKm: '43420.0',
                    ),
                    child: const Text('End Duty Now'),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('End Duty Now'));
    await tester.pumpAndSettle();

    // Pre-filled 200 & 3 -> Matched!
    expect(find.textContaining('Matched with logged orders!'), findsOneWidget);

    // Edit day total up to 330 and 5 orders -> Missing ₹130 (2 orders not logged)
    await tester.enterText(find.widgetWithText(TextField, AppStrings.orderEarningsLabel), '330');
    await tester.enterText(find.widgetWithText(TextField, 'Zomato orders'), '5');
    await tester.pumpAndSettle();
    expect(find.textContaining('Missing ₹130 (2 orders not logged)'), findsOneWidget);

    // Edit lower than orders -> Check warning
    await tester.enterText(find.widgetWithText(TextField, AppStrings.orderEarningsLabel), '150');
    await tester.pumpAndSettle();
    expect(find.textContaining('Check: logged orders exceed day total'), findsOneWidget);
  });

  testWidgets('Home money card switches Week/Month and Profit/Earned & Fuel shows calibration gate', (
    tester,
  ) async {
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
          ordersRepositoryProvider.overrideWithValue(_FakeOrdersRepo()),
          dashboardRepositoryProvider.overrideWithValue(_FakeDashRepo()),
          fuelRepositoryProvider.overrideWithValue(_FakeUncalibratedFuelRepo()),
          incomeRepositoryProvider.overrideWithValue(_FakeIncRepo()),
          spendsRepositoryProvider.overrideWithValue(_FakeSpdRepo()),
          targetsRepositoryProvider.overrideWithValue(_FakeTgtRepo()),
          reportsRepositoryProvider.overrideWithValue(_FakeRepRepo()),
        ],
        child: const MaterialApp(
          home: _BootstrapHost(child: HomeScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Hi, Vikram'), findsOneWidget);
    expect(find.text('+₹950'), findsOneWidget);

    // Switch Today -> Week & Profit -> Earned
    await tester.tap(find.text('Week'));
    await tester.pumpAndSettle();
    expect(find.text('Net Profit (Week)'), findsOneWidget);
    expect(find.text('+₹3,300'), findsOneWidget);

    await tester.tap(find.text('Earned'));
    await tester.pumpAndSettle();
    expect(find.text('Earnings (Week)'), findsOneWidget);
    expect(find.text('₹4,200'), findsOneWidget);

    // Verify FuelScreen calibration gate + unlinked petrol banner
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
          ordersRepositoryProvider.overrideWithValue(_FakeOrdersRepo()),
          dashboardRepositoryProvider.overrideWithValue(_FakeDashRepo()),
          fuelRepositoryProvider.overrideWithValue(_FakeUncalibratedFuelRepo()),
          incomeRepositoryProvider.overrideWithValue(_FakeIncRepo()),
          spendsRepositoryProvider.overrideWithValue(_FakeSpdRepo()),
          targetsRepositoryProvider.overrideWithValue(_FakeTgtRepo()),
          reportsRepositoryProvider.overrideWithValue(_FakeRepRepo()),
        ],
        child: const MaterialApp(
          home: _BootstrapHost(child: FuelScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('-- km/l'), findsOneWidget);
    expect(find.textContaining('Need 2 full fills (1 of 2 done)'), findsOneWidget);
    expect(find.textContaining('Add odometer to 2 petrol spends (₹595)'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
  });

  test('ApiException.fromDio hides raw Dio validateStatus text on 500 HTML/text body', () {
    final dioErr = DioException(
      requestOptions: RequestOptions(path: '/api/v1/home'),
      response: Response(
        requestOptions: RequestOptions(path: '/api/v1/home'),
        statusCode: 500,
        data: '<html>500 Internal Server Error</html>',
      ),
      type: DioExceptionType.badResponse,
      message: 'This exception was thrown because the response has a status code of 500 and RequestOptions.validateStatus...',
    );
    final apiErr = ApiException.fromDio(dioErr);
    expect(apiErr.detail.contains('validateStatus'), isFalse);
    expect(apiErr.statusCode, 500);
  });

  testWidgets('Home shows day_entry_only note and hides Missing badge when only day entry exists', (
    tester,
  ) async {
    final fakeOrders = _SpyOrdersRepo(onUpsert: (_, _) {});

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
          ordersRepositoryProvider.overrideWithValue(fakeOrders),
          dashboardRepositoryProvider.overrideWithValue(_FakeDashRepo()),
          fuelRepositoryProvider.overrideWithValue(_FakeUncalibratedFuelRepo()),
          incomeRepositoryProvider.overrideWithValue(_FakeIncRepo()),
          spendsRepositoryProvider.overrideWithValue(_FakeSpdRepo()),
          targetsRepositoryProvider.overrideWithValue(_FakeTgtRepo()),
          reportsRepositoryProvider.overrideWithValue(_FakeRepRepo()),
        ],
        child: const MaterialApp(
          home: _BootstrapHost(child: HomeScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Using your day entry. Add orders to compare.'), findsOneWidget);
    expect(find.textContaining('Missing'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
  });

  testWidgets('Edit day total uses upsertDayEntry, preserves clientId, and rejects >24h', (
    tester,
  ) async {
    String? savedClientId;
    int? savedOrderEarningsPaise;

    final fakeOrders = _SpyOrdersRepo(
      onUpsert: (date, payload) {
        savedClientId = payload.clientId;
        savedOrderEarningsPaise = payload.orderEarningsPaise;
      },
    );

    const dayEntryOnly = DayMetricsOut(
      date: '2026-12-18',
      dutyState: 'ended',
      earningsPaise: 101000,
      earningsSource: 'day_entry',
      spendPaise: 0,
      netProfitPaise: 101000,
      ordersCount: 24,
      hoursWorked: '8.00',
      dayEntryId: 'inc-1',
      dayEntryClientId: 'cid-existing-123',
      fuel: DayFuelMetrics(),
      tally: DayTallySummary(
        status: 'day_entry_only',
        badgeLabel: 'Day Summary',
        tallyNote: 'Using your day entry. Add orders to compare.',
        dayEntryOrderEarningsPaise: 101000,
        dayEntryOrdersCount: 24,
      ),
      orders: [],
    );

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
          ordersRepositoryProvider.overrideWithValue(fakeOrders),
        ],
        child: MaterialApp(
          home: _BootstrapHost(
            child: Builder(
              builder: (ctx) => Scaffold(
                body: ElevatedButton(
                  onPressed: () => showEndDutySheet(ctx, day: dayEntryOnly),
                  child: const Text('Edit Day Total'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Edit Day Total'));
    await tester.pumpAndSettle();

    // Entering 27 hours must fail validation and NOT save
    await tester.ensureVisible(find.widgetWithText(TextField, 'Hours'));
    await tester.enterText(find.widgetWithText(TextField, 'Hours'), '27');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Close Day & Save'));
    await tester.tap(find.text('Close Day & Save'));
    await tester.pumpAndSettle();
    expect(savedOrderEarningsPaise, isNull);
    expect(find.text('Hours worked cannot exceed 24 hours in a day'), findsOneWidget);

    // Valid hours (8.0) + edited amount (1200) -> saves via upsertDayEntry with existing clientId
    await tester.ensureVisible(find.widgetWithText(TextField, 'Hours'));
    await tester.enterText(find.widgetWithText(TextField, 'Hours'), '8');
    await tester.ensureVisible(find.widgetWithText(TextField, AppStrings.orderEarningsLabel));
    await tester.enterText(find.widgetWithText(TextField, AppStrings.orderEarningsLabel), '1200');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Close Day & Save'));
    await tester.tap(find.text('Close Day & Save'));
    await tester.pumpAndSettle();

    expect(savedOrderEarningsPaise, 120000);
    expect(savedClientId, 'cid-existing-123');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
  });
}

class _SpyOrdersRepo extends _FakeOrdersRepo {
  final void Function(String date, DayEntryUpsertRequest payload) onUpsert;
  _SpyOrdersRepo({required this.onUpsert});

  @override
  Future<HomeMoneyOut> getHomeMoney({
    required String period,
    required String metric,
    String? date,
  }) async =>
      const HomeMoneyOut(
        period: 'today',
        metric: 'profit',
        fromDate: '2026-12-18',
        toDate: '2026-12-18',
        prevFromDate: '2026-12-17',
        prevToDate: '2026-12-17',
        headlineAmountPaise: 101000,
        earnedPaise: 101000,
        spentPaise: 0,
        netProfitPaise: 101000,
        keepPercent: '100.00',
        previousHeadlineAmountPaise: 0,
        dailyGoalPaise: 120000,
        goalTargetForPeriodPaise: 120000,
        goalProgressPercent: '84.17',
        goalReached: false,
        daysElapsed: 1,
        totalDaysInPeriod: 1,
        ordersCount: 24,
        hoursWorked: '8.00',
        todayDutyState: 'ended',
        todayTallyStatus: 'day_entry_only',
        todayTallyLabel: 'Day Summary',
        todayTallyNote: 'Using your day entry. Add orders to compare.',
        todayEarningsSource: 'day_entry',
        todayOrdersCount: 24,
        todayHoursWorked: '8.00',
      );

  @override
  Future<DayMetricsOut> upsertDayEntry(String date, DayEntryUpsertRequest payload) async {
    onUpsert(date, payload);
    return DayMetricsOut(
      date: date,
      dutyState: 'ended',
      earningsPaise: payload.orderEarningsPaise ?? 0,
      earningsSource: 'day_entry',
      spendPaise: 0,
      netProfitPaise: payload.orderEarningsPaise ?? 0,
      ordersCount: payload.ordersCount ?? 0,
      hoursWorked: payload.hoursWorked ?? '0.00',
      dayEntryId: 'inc-1',
      dayEntryClientId: payload.clientId,
      fuel: const DayFuelMetrics(),
      tally: const DayTallySummary(status: 'day_entry_only', badgeLabel: 'Day Summary'),
      orders: const [],
    );
  }
}
