import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/offline/app_database.dart';
import 'package:rider_khata/core/offline/sync_service.dart';
import 'package:rider_khata/core/storage/token_storage.dart';
import 'package:rider_khata/design/appearance_controller.dart';
import 'package:rider_khata/design/design.dart';
import 'package:rider_khata/design/preview/v2_preview_fixture.dart';
import 'package:rider_khata/events/christmas/christmas_theme.dart';
import 'package:rider_khata/events/event_controller.dart';
import 'package:rider_khata/features/auth/data/auth_repository.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';
import 'package:rider_khata/features/auth/ui/login_screen.dart';
import 'package:rider_khata/features/auth/ui/onboarding_screen.dart';
import 'package:rider_khata/features/auth/ui/register_screen.dart';
import 'package:rider_khata/features/entries/ui/add_entry_sheet.dart';
import 'package:rider_khata/features/fuel/data/fuel_repository.dart';
import 'package:rider_khata/features/fuel/providers/fuel_provider.dart';
import 'package:rider_khata/features/home/data/dashboard_repository.dart';
import 'package:rider_khata/features/home/providers/dashboard_provider.dart';
import 'package:rider_khata/features/home/ui/home_screen.dart';
import 'package:rider_khata/features/income/data/income_repository.dart';
import 'package:rider_khata/features/income/providers/income_provider.dart';
import 'package:rider_khata/features/income/ui/income_screen.dart';
import 'package:rider_khata/features/orders/data/orders_repository.dart';
import 'package:rider_khata/features/orders/providers/orders_provider.dart';
import 'package:rider_khata/features/orders/ui/add_order_sheet.dart';
import 'package:rider_khata/features/profile/ui/profile_screen.dart';
import 'package:rider_khata/features/reports/data/reports_repository.dart';
import 'package:rider_khata/features/reports/providers/reports_provider.dart';
import 'package:rider_khata/features/spends/data/spends_repository.dart';
import 'package:rider_khata/features/spends/providers/spends_provider.dart';
import 'package:rider_khata/features/targets/data/targets_repository.dart';
import 'package:rider_khata/features/targets/providers/targets_provider.dart';
import 'package:rider_khata/features/targets/ui/targets_screen.dart';
import 'package:rider_khata/features/spends/ui/spends_screen.dart';

const bool _captureShots = bool.fromEnvironment('CAPTURE_PHASE3_SHOTS');
const String _shotOutDir =
    '/Users/murari/.gemini/antigravity/brain/61bfee3a-5b44-4daf-bb64-64f8de0f5fa3';

ApiClient _dummyClient() =>
    ApiClient(readToken: () async => null, onUnauthorized: () async {});

class _MemToken implements TokenStore {
  @override
  Future<void> clearToken() async {}
  @override
  Future<String?> readToken() async => 'jwt-v2-preview';
  @override
  Future<void> writeToken(String token) async {}
}

AppConfigOut _previewConfig() => const AppConfigOut(
      version: AppVersionOut(
        latestVersion: '1.4.0',
        minVersion: '1.0.0',
        apkUrl: '',
      ),
      categories: [
        CategoryOut(
          id: 'c-petrol',
          slug: 'petrol',
          name: 'Petrol',
          icon: 'local_gas_station',
          color: '#E5486B',
          sortOrder: 0,
          isDefault: true,
          systemKey: 'petrol',
          createdAt: '',
        ),
        CategoryOut(
          id: 'c-food',
          slug: 'food',
          name: 'Food',
          icon: 'restaurant',
          color: '#FFB22E',
          sortOrder: 1,
          isDefault: true,
          systemKey: 'food',
          createdAt: '',
        ),
        CategoryOut(
          id: 'c-recharge',
          slug: 'recharge',
          name: 'Recharge',
          icon: 'phone_android',
          color: '#8B5CF6',
          sortOrder: 2,
          isDefault: true,
          systemKey: 'recharge',
          createdAt: '',
        ),
      ],
      archivedCategories: [],
      categoryPalette: ['#E5486B', '#FFB22E', '#8B5CF6', '#19D3C5'],
      categoryIcons: ['local_gas_station', 'restaurant', 'phone_android'],
      targetTypes: [
        TargetTypeOut(slug: 'loan', name: 'Loan'),
        TargetTypeOut(slug: 'emi', name: 'EMI'),
        TargetTypeOut(slug: 'savings', name: 'Savings'),
      ],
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
      serverTime: '2026-12-23T14:00:00Z',
      events: [
        AppEventOut(
          id: 'christmas_2026',
          startsAt: '2026-12-15T00:00:00+05:30',
          endsAt: '2026-12-30T23:59:59+05:30',
          enabled: true,
        ),
      ],
    );

class _FixtureAuthRepo extends AuthRepository {
  _FixtureAuthRepo() : super(_dummyClient());

  @override
  Future<AppConfigOut> fetchAppConfig() async => _previewConfig();

  @override
  Future<UserOut> getMe() async => const UserOut(
        id: 'u-fixture',
        name: 'Kiran Kumar',
        phone: '9876543210',
        zomatoId: 'ZOM404',
        dailyGoalPaise: V2PreviewFixture.dailyGoalPaise,
        reminderEnabled: true,
        reminderTime: '22:00:00',
        createdAt: '2026-12-01T00:00:00Z',
        updatedAt: '2026-12-23T00:00:00Z',
      );
}

class _FixtureOrdersRepo extends OrdersRepository {
  _FixtureOrdersRepo() : super(_dummyClient());

  @override
  Future<HomeMoneyOut> getHomeMoney({
    required String period,
    required String metric,
    String? date,
  }) async {
    final earned = period == 'week'
        ? V2PreviewFixture.weekTotalPaise
        : V2PreviewFixture.todayEarnedPaise;
    final spent = period == 'week' ? 46000 : V2PreviewFixture.todaySpendPaise;
    final net = earned - spent;
    return HomeMoneyOut(
      period: period,
      metric: metric,
      fromDate: period == 'week' ? '2026-12-21' : V2PreviewFixture.todayIso,
      toDate: period == 'week' ? '2026-12-27' : V2PreviewFixture.todayIso,
      prevFromDate: '2026-12-14',
      prevToDate: '2026-12-20',
      headlineAmountPaise: metric == 'profit' ? net : earned,
      earnedPaise: earned,
      spentPaise: spent,
      netProfitPaise: net,
      keepPercent: ((net * 100) / earned).toStringAsFixed(0),
      previousHeadlineAmountPaise: 305000,
      changePercent: period == 'week' ? '+14' : null,
      dailyGoalPaise: V2PreviewFixture.dailyGoalPaise,
      goalTargetForPeriodPaise: period == 'week'
          ? V2PreviewFixture.dailyGoalPaise * 7
          : V2PreviewFixture.dailyGoalPaise,
      goalProgressPercent: '${V2PreviewFixture.todayGoalPct}',
      goalReached: false,
      daysElapsed: period == 'week' ? 3 : 1,
      totalDaysInPeriod: period == 'week' ? 7 : 1,
      ordersCount: period == 'week'
          ? V2PreviewFixture.weekOrders
          : V2PreviewFixture.todayOrders,
      hoursWorked: period == 'week'
          ? '${V2PreviewFixture.weekHours}'
          : '${V2PreviewFixture.todayHours}',
      perOrderPaise: V2PreviewFixture.todayPerOrderPaise,
      dayKm: '${V2PreviewFixture.todayKm}',
      todayDutyState: 'in_progress',
      todayTallyStatus: 'matched',
      todayTallyLabel: 'Matched',
      todayOrdersCount: V2PreviewFixture.todayOrders,
      todayHoursWorked: '${V2PreviewFixture.todayHours}',
      todayDayKm: '${V2PreviewFixture.todayKm}',
      todayOrderKm: '41.2',
      todayPerOrderPaise: V2PreviewFixture.todayPerOrderPaise,
      dueSoonTargetsCount: 1,
      fuel: const DashboardFuelSummary(
        lastMileage: '44.8',
        averageMileage: '43.5',
        kmSinceLastFill: '92.0',
        fuelCostThisWeekPaise: 36000,
        estimatedFuelTodayPaise: 11200,
        netAfterFuelTodayPaise: 130800,
        estimatedRangeKm: '138.0',
        lowRangeWarning: false,
        lastOdometerKm: '24180.0',
        lastRatePerLitrePaise: 10940,
        fullFillsCount: 4,
        calibrationStatus: 'ready',
        fuelConfidence: 'verified',
      ),
      insights: const [
        SmartInsightOut(
          code: 'goal_gap',
          title: '₹80 short of today\'s ₹1,500 goal — 1 more double trip closes it',
          tone: 'info',
        ),
      ],
    );
  }

  @override
  Future<DayMetricsOut> getDayMetrics(String date) async => const DayMetricsOut(
        date: V2PreviewFixture.todayIso,
        dutyState: 'in_progress',
        earningsPaise: V2PreviewFixture.todayEarnedPaise,
        earningsSource: 'orders',
        spendPaise: V2PreviewFixture.todaySpendPaise,
        netProfitPaise: V2PreviewFixture.todayNetPaise,
        ordersCount: V2PreviewFixture.todayOrders,
        hoursWorked: '${V2PreviewFixture.todayHours}',
        orderKm: '41.2',
        dayKm: '${V2PreviewFixture.todayKm}',
        deadKm: '7.3',
        productiveKmPercent: '85',
        earningsPerKmPaise: 2928,
        payPerOrderKmPaise: 3447,
        incomeAfterFuelPaise: 130800,
        fuel: DayFuelMetrics(
          litres: '1.1',
          fuelUsedCostPaise: 11200,
          petrolBoughtPaise: 25000,
          dayMileageKmL: '44.8',
          costPerKmPaise: 231,
          confidence: 'verified',
        ),
        tally: DayTallySummary(
          status: 'matched',
          badgeLabel: 'Matched',
          ordersCountSum: 2,
          ordersPayoutSumPaise: 11800,
          dayEntryOrdersCount: 2,
          dayEntryOrderEarningsPaise: 11800,
        ),
        orders: [
          OrderOut(
            id: 'ord-1',
            orderDate: V2PreviewFixture.todayIso,
            orderedAt: '2026-12-23T13:10:00Z',
            payoutPaise: V2PreviewFixture.addOrderPayoutPaise,
            tipPaise: V2PreviewFixture.addOrderTipPaise,
            totalPaise:
                V2PreviewFixture.addOrderPayoutPaise + V2PreviewFixture.addOrderTipPaise,
            pickupKm: '3.5',
            dropKm: '3.9',
            orderKm: '7.4',
            orderCount: V2PreviewFixture.addOrderCount,
            kind: 'delivered',
            kmMode: 'split',
            restaurant: 'Paradise Biryani',
            perOrderPaise: V2PreviewFixture.addOrderPerOrderPaise,
            payPerKmPaise: 1590,
            createdAt: '2026-12-23T13:10:00Z',
            updatedAt: '2026-12-23T13:10:00Z',
          ),
        ],
      );

  @override
  Future<DayMetricsListOut> listDays({String? from, String? to}) async =>
      DayMetricsListOut(
        fromDate: '2026-12-21',
        toDate: '2026-12-27',
        items: [
          for (final d in V2PreviewFixture.weekDays.where((w) => !w.isFuture))
            DayMetricsOut(
              date: d.date,
              dutyState: 'ended',
              earningsPaise: d.earningsPaise,
              ordersCount: d.orders,
              hoursWorked: '${d.hours}',
              orderKm: '${d.dayKm}',
              dayKm: '${d.dayKm}',
              fuel: const DayFuelMetrics(),
              tally: const DayTallySummary(
                status: 'matched',
                badgeLabel: 'Matched',
              ),
            ),
        ],
      );
}

class _FixtureDashRepo extends DashboardRepository {
  _FixtureDashRepo() : super(_dummyClient());

  @override
  Future<DashboardTodayOut> getToday({required String date}) async =>
      DashboardTodayOut(
        date: V2PreviewFixture.todayIso,
        todayIncome: const TodayIncomeSummary(
          orderEarningsPaise: 128000,
          incentivePaise: 10000,
          tipsPaise: 4000,
          totalPaise: V2PreviewFixture.todayEarnedPaise,
          ordersCount: V2PreviewFixture.todayOrders,
          hoursWorked: '${V2PreviewFixture.todayHours}',
        ),
        todaySpendPaise: V2PreviewFixture.todaySpendPaise,
        netProfitPaise: V2PreviewFixture.todayNetPaise,
        keepPercent: '82',
        dailyGoalPaise: V2PreviewFixture.dailyGoalPaise,
        goalProgressPercent: '${V2PreviewFixture.todayGoalPct}',
        goalReached: false,
        last7Days: const Last7DaysSummary(
          fromDate: '2026-12-21',
          toDate: '2026-12-27',
          incomePaise: V2PreviewFixture.weekTotalPaise,
          spendPaise: 46000,
          savedPaise: 80000,
        ),
        topTargets: const [],
        recentSpends: const [],
      );

  @override
  Future<List<QuickAddOut>> listQuickAdds() async => const [
        QuickAddOut(
          id: 'qa-1',
          label: 'Petrol',
          amountPaise: 25000,
          category: 'petrol',
          sortOrder: 0,
          createdAt: '',
          updatedAt: '',
        ),
        QuickAddOut(
          id: 'qa-2',
          label: 'Lunch',
          amountPaise: 12000,
          category: 'food',
          sortOrder: 1,
          createdAt: '',
          updatedAt: '',
        ),
        QuickAddOut(
          id: 'qa-3',
          label: 'Recharge',
          amountPaise: 29900,
          category: 'recharge',
          sortOrder: 2,
          createdAt: '',
          updatedAt: '',
        ),
      ];
}

class _FixtureIncRepo extends IncomeRepository {
  _FixtureIncRepo() : super(_dummyClient());

  @override
  Future<IncomeListOut> listIncome({
    String? from,
    String? to,
    int limit = 100,
    int offset = 0,
  }) async =>
      const IncomeListOut(items: [], total: 0, limit: 100, offset: 0);
}

class _FixtureSpdRepo extends SpendsRepository {
  _FixtureSpdRepo() : super(_dummyClient());

  @override
  Future<SpendListOut> listSpends({
    String? from,
    String? to,
    String? category,
    int limit = 100,
    int offset = 0,
  }) async =>
      const SpendListOut(
        items: [
          SpendOut(
            id: 'sp-1',
            entryDate: V2PreviewFixture.todayIso,
            amountPaise: 25000,
            category: 'petrol',
            categoryName: 'Petrol',
            categoryColor: '#E5486B',
            categoryIcon: 'local_gas_station',
            note: 'HP Fuel Station',
            createdAt: '',
            updatedAt: '',
          ),
          SpendOut(
            id: 'sp-2',
            entryDate: '2026-12-22',
            amountPaise: 9000,
            category: 'food',
            categoryName: 'Food',
            categoryColor: '#FFB22E',
            categoryIcon: 'restaurant',
            note: 'Dinner break',
            createdAt: '',
            updatedAt: '',
          ),
        ],
        total: 2,
        limit: 100,
        offset: 0,
      );
}

class _FixtureTgtRepo extends TargetsRepository {
  _FixtureTgtRepo() : super(_dummyClient());

  @override
  Future<List<TargetOut>> listTargets() async => [
        TargetOut(
          id: 't-1',
          name: V2PreviewFixture.targets[0].name,
          type: 'emi',
          totalAmountPaise: V2PreviewFixture.targets[0].totalPaise,
          paidPaise: V2PreviewFixture.targets[0].paidPaise,
          remainingPaise: V2PreviewFixture.targets[0].remainingPaise,
          progressPercent: '${V2PreviewFixture.targets[0].progressPct}',
          dailyNeededPaise: V2PreviewFixture.targets[0].dailyNeededPaise,
          estimatedFinishDate: '2027-01-04',
          deadline: '2027-01-05',
          status: 'active',
          createdAt: '',
          updatedAt: '',
        ),
        TargetOut(
          id: 't-2',
          name: V2PreviewFixture.targets[1].name,
          type: 'savings',
          totalAmountPaise: V2PreviewFixture.targets[1].totalPaise,
          paidPaise: V2PreviewFixture.targets[1].paidPaise,
          remainingPaise: V2PreviewFixture.targets[1].remainingPaise,
          progressPercent: '${V2PreviewFixture.targets[1].progressPct}',
          dailyNeededPaise: V2PreviewFixture.targets[1].dailyNeededPaise,
          estimatedFinishDate: '2027-02-19',
          deadline: '2027-01-31',
          status: 'active',
          createdAt: '',
          updatedAt: '',
        ),
      ];
}

class _FixtureFuelRepo extends FuelRepository {
  _FixtureFuelRepo() : super(_dummyClient());

  @override
  Future<FuelSummaryOut> getSummary({
    required String period,
    String? date,
    String? from,
    String? to,
    String? vehicleId,
  }) async =>
      const FuelSummaryOut(
        period: 'week',
        vehicle: VehicleOut(
          id: 'v-1',
          name: 'My bike',
          fuelType: 'petrol',
          tankCapacityL: '10.0',
          createdAt: '',
          updatedAt: '',
        ),
        kmRidden: '113.5',
        litres: '2.6',
        fuelCostPaise: 36000,
        fillsCount: 1,
        averageMileage: '43.5',
        lastRatePerLitrePaise: 10940,
        lastIsFullTank: true,
        lastOdometerKm: '24180.0',
        lifetimeAvgMileage: '43.5',
      );
}

class _FixtureRepRepo extends ReportsRepository {
  _FixtureRepRepo() : super(_dummyClient());

  @override
  Future<ReportSummaryOut> getSummary({
    required String period,
    String? date,
    String? from,
    String? to,
  }) async =>
      const ReportSummaryOut(
        period: 'week',
        fromDate: '2026-12-21',
        toDate: '2026-12-27',
        prevFromDate: '2026-12-14',
        prevToDate: '2026-12-20',
        income: IncomeSplitTotals(
          orderEarningsPaise: 308000,
          incentivePaise: 25000,
          tipsPaise: 15000,
          totalPaise: V2PreviewFixture.weekTotalPaise,
        ),
        spendTotalPaise: 46000,
        netProfitPaise: 302000,
        contributionsTotalPaise: 80000,
        ordersCount: V2PreviewFixture.weekOrders,
        hoursWorked: '${V2PreviewFixture.weekHours}',
        changeVsPrevious: PeriodChangeOut(incomePercent: '+14'),
        insights: [],
      );

  @override
  Future<IncomeAnalysisOut> getIncomeAnalysis({
    required String period,
    String? date,
    String? from,
    String? to,
  }) async =>
      IncomeAnalysisOut(
        period: 'week',
        fromDate: '2026-12-21',
        toDate: '2026-12-27',
        totalIncomePaise: V2PreviewFixture.weekTotalPaise,
        dailySeries: [
          for (final d in V2PreviewFixture.weekDays)
            DailyIncomePoint(
              date: d.date,
              orderEarningsPaise: d.earningsPaise ?? 0,
              incentivePaise: 0,
              tipsPaise: 0,
              totalPaise: d.earningsPaise ?? 0,
              ordersCount: d.orders,
              hoursWorked: '${d.hours}',
            ),
        ],
        splitPercentages: const IncomeSplitPercentages(
          orderEarnings: '88',
          incentive: '8',
          tips: '4',
        ),
        perOrderPaise: 7565,
        perHourPaise: V2PreviewFixture.weekPerHourPaise,
        previousIncomeTotalPaise: 305000,
        changePercent: '+14',
        orderMix: const [
          OrderMixItemOut(
            orderCount: 1,
            label: 'Single',
            tripsCount: 18,
            ordersCount: 18,
            sharePercent: '56',
            totalPayoutPaise: 93600,
            avgPayoutPerTripPaise: 5200,
            avgPayoutPerOrderPaise: 5200,
            avgPayPerKmPaise: 1450,
          ),
          OrderMixItemOut(
            orderCount: 2,
            label: 'Double',
            tripsCount: 14,
            ordersCount: 28,
            sharePercent: '44',
            totalPayoutPaise: 162400,
            avgPayoutPerTripPaise: 11600,
            avgPayoutPerOrderPaise: 5800,
            avgPayPerKmPaise: 1590,
          ),
        ],
        orderMixInsight: 'Doubles pay ₹6 more per order than singles',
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
        fromDate: '2026-12-21',
        toDate: '2026-12-27',
        totalPaise: 46000,
        categories: [
          SpendCategoryBreakdownItem(
            category: 'petrol',
            categoryName: 'Petrol',
            color: '#E5486B',
            icon: 'local_gas_station',
            amountPaise: 34000,
            percent: '74',
          ),
          SpendCategoryBreakdownItem(
            category: 'food',
            categoryName: 'Food',
            color: '#FFB22E',
            icon: 'restaurant',
            amountPaise: 12000,
            percent: '26',
          ),
        ],
        dailySeries: [],
        previousSpendTotalPaise: 50000,
        changePercent: '-8',
      );
}

class _TestBoot extends ConsumerStatefulWidget {
  final Widget child;
  const _TestBoot({required this.child});
  @override
  ConsumerState<_TestBoot> createState() => _TestBootState();
}

class _TestBootState extends ConsumerState<_TestBoot> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(authProvider.notifier).bootstrap());
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

Future<void> _loadBundleFonts() async {
  final jakartaLoader = FontLoader('PlusJakartaSans')
    ..addFont(rootBundle.load('assets/fonts/PlusJakartaSans.ttf'));
  await jakartaLoader.load();

  final christmasLoader = FontLoader('MountainsOfChristmas')
    ..addFont(
      rootBundle.load('assets/events/christmas/fonts/MountainsofChristmas-Bold.ttf'),
    );
  await christmasLoader.load();

  final lucideLoader = FontLoader('packages/lucide_icons_flutter/Lucide')
    ..addFont(
      rootBundle.load('packages/lucide_icons_flutter/assets/lucide.ttf'),
    );
  await lucideLoader.load();
}

Future<void> _pumpFramedScreen(
  WidgetTester tester, {
  required GlobalKey boundaryKey,
  required Widget screen,
  required Brightness brightness,
  required bool useChristmasStyle,
  double textScale = 1.0,
  double pixelRatio = 1.0,
  bool authenticated = true,
  String earningsView = 'day',
}) async {
  tester.view.physicalSize = Size(390 * pixelRatio, 844 * pixelRatio);
  tester.view.devicePixelRatio = pixelRatio;

  final eventCtrl = EventController(
    deviceNowUtc: () => DateTime.utc(
      2026,
      12,
      useChristmasStyle ? 23 : 1,
      14,
      0,
      0,
    ),
    persistPrefs: false,
  );
  final appCtrl = AppearanceController(persistPrefs: false);
  await appCtrl.setStyle(
    useChristmasStyle ? ThemeStyle.event : ThemeStyle.regular,
    scheduledEvent: useChristmasStyle ? christmas2026Event : null,
  );

  final childWidget = authenticated ? _TestBoot(child: screen) : screen;

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        tokenStoreProvider.overrideWithValue(_MemToken()),
        authRepositoryProvider.overrideWithValue(_FixtureAuthRepo()),
        eventControllerProvider.overrideWith((_) => eventCtrl),
        appearanceProvider.overrideWith((_) => appCtrl),
        earningsViewModeProvider.overrideWith((_) => earningsView),
        appDatabaseProvider.overrideWith((ref) {
          final db = AppDatabase(NativeDatabase.memory());
          ref.onDispose(db.close);
          return db;
        }),
        ordersRepositoryProvider.overrideWithValue(_FixtureOrdersRepo()),
        dashboardRepositoryProvider.overrideWithValue(_FixtureDashRepo()),
        fuelRepositoryProvider.overrideWithValue(_FixtureFuelRepo()),
        incomeRepositoryProvider.overrideWithValue(_FixtureIncRepo()),
        spendsRepositoryProvider.overrideWithValue(_FixtureSpdRepo()),
        targetsRepositoryProvider.overrideWithValue(_FixtureTgtRepo()),
        reportsRepositoryProvider.overrideWithValue(_FixtureRepRepo()),
      ],
      child: MediaQuery(
        data: MediaQueryData(
          size: const Size(390, 844),
          devicePixelRatio: pixelRatio,
          disableAnimations: true,
          textScaler: TextScaler.linear(textScale),
        ),
        child: RepaintBoundary(
          key: boundaryKey,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppThemeBuilder.build(
              brightness: brightness,
              event: useChristmasStyle ? christmas2026Event : null,
              animationTier: AnimationTier.minimal,
            ),
            home: childWidget,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _exportShot(
  WidgetTester tester,
  GlobalKey boundaryKey,
  String fileName,
) async {
  if (!_captureShots) return;
  final boundary =
      boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final img = await boundary.toImage(pixelRatio: 2.0);
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    img.dispose();
    if (bytes != null) {
      await File('$_shotOutDir/$fileName')
          .writeAsBytes(bytes.buffer.asUint8List());
    }
  });
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await _loadBundleFonts();
  });

  group('Phase 3 Goldens: 2 Styles x 2 Modes', () {
    final cases = <(String key, Widget screen, bool authed)>[
      ('home', const HomeScreen(), true),
      ('earnings', const IncomeScreen(), true),
      (
        'add_order',
        const Scaffold(body: SafeArea(child: AddOrderSheet())),
        true,
      ),
      ('targets', const TargetsScreen(), true),
    ];

    for (final useXmas in [false, true]) {
      for (final brightness in [Brightness.light, Brightness.dark]) {
        final styleName = useXmas ? 'event' : 'regular';
        final modeName = brightness == Brightness.dark ? 'dark' : 'light';
        for (final item in cases) {
          testWidgets(
            'Golden ${item.$1} ($styleName / $modeName)',
            (tester) async {
              addTearDown(tester.view.reset);
              final key = GlobalKey();
              await _pumpFramedScreen(
                tester,
                boundaryKey: key,
                screen: item.$2,
                brightness: brightness,
                useChristmasStyle: useXmas,
                authenticated: item.$3,
              );
              expect(
                tester.takeException(),
                isNull,
                reason: '${item.$1} $styleName $modeName threw an exception',
              );

              await expectLater(
                find.byKey(key),
                matchesGoldenFile(
                  'goldens/phase3_${item.$1}_${styleName}_$modeName.png',
                ),
              );

              await tester.pumpWidget(const SizedBox.shrink());
              await tester.pump(const Duration(milliseconds: 20));
            },
          );
        }
      }
    }
  });

  group('Phase 3 TextScaler(1.3) Overflow & Screenshot Verification', () {
    testWidgets(
      'All restyled Phase 3 screens render with 0 overflows at TextScaler 1.3x',
      (tester) async {
        addTearDown(tester.view.reset);

        final screens = <(String name, Widget widget, String earningsView)>[
          ('Home', const HomeScreen(), 'day'),
          ('EarningsDay', const IncomeScreen(), 'day'),
          ('EarningsWeek', const IncomeScreen(), 'week'),
          ('Spends', const SpendsScreen(), 'day'),
          ('Targets', const TargetsScreen(), 'day'),
          (
            'AddOrder',
            const Scaffold(body: SafeArea(child: AddOrderSheet())),
            'day',
          ),
          (
            'AddEntryIncome',
            const Scaffold(body: SafeArea(child: AddEntrySheet(initialTab: 0))),
            'day',
          ),
          (
            'AddEntrySpend',
            const Scaffold(body: SafeArea(child: AddEntrySheet(initialTab: 1))),
            'day',
          ),
          ('Profile', const ProfileScreen(), 'day'),
          ('Login', const LoginScreen(), 'day'),
          ('Register', const RegisterScreen(), 'day'),
          ('Onboarding', const OnboardingScreen(), 'day'),
        ];

        for (final brightness in [Brightness.light, Brightness.dark]) {
          for (final entry in screens) {
            final key = GlobalKey();
            await _pumpFramedScreen(
              tester,
              boundaryKey: key,
              screen: entry.$2,
              brightness: brightness,
              useChristmasStyle: false,
              textScale: 1.3,
              earningsView: entry.$3,
            );
            expect(
              tester.takeException(),
              isNull,
              reason: '${entry.$1} ($brightness) overflowed at 1.3x text scale',
            );
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pump(const Duration(milliseconds: 20));
          }
        }
      },
    );

    testWidgets(
      'Export optional Phase 3 PNG previews cleanly',
      (tester) async {
        addTearDown(tester.view.reset);
        final shots = <(String shot, Widget widget, Brightness mode, String ev)>[
          ('phase3_home_dark.png', const HomeScreen(), Brightness.dark, 'day'),
          (
            'phase3_home_light.png',
            const HomeScreen(),
            Brightness.light,
            'day',
          ),
          (
            'phase3_earnings_dark.png',
            const IncomeScreen(),
            Brightness.dark,
            'week',
          ),
          (
            'phase3_spends_light.png',
            const SpendsScreen(),
            Brightness.light,
            'day',
          ),
          (
            'phase3_targets_dark.png',
            const TargetsScreen(),
            Brightness.dark,
            'day',
          ),
        ];

        for (final s in shots) {
          final key = GlobalKey();
          await _pumpFramedScreen(
            tester,
            boundaryKey: key,
            screen: s.$2,
            brightness: s.$3,
            useChristmasStyle: false,
            pixelRatio: 2.0,
            earningsView: s.$4,
          );
          expect(tester.takeException(), isNull);
          await _exportShot(tester, key, s.$1);
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(milliseconds: 20));
        }
      },
    );
  });
}
